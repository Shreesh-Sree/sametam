import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';

import 'api.dart';
import 'playback.dart';
import 'silk.dart';
import 'parent_fonts.dart';
import 'reading_copy.dart';
import 'design/buta.dart';
import 'design/components.dart';
import 'design/tokens.dart';

const brand = String.fromEnvironment('APP_NAME', defaultValue: 'Sametam');

/// Choose a readable size using the same actual font/scaler and width as
/// the rendered paragraph. A word may only wrap at whitespace.
double fittedQuestionSize(
  String text,
  TextStyle style,
  TextScaler scaler,
  double width,
  double height,
  double preferred, {
  double minimum = 22,
}) {
  for (double size = preferred; size >= minimum; size -= 1) {
    final candidate = style.copyWith(fontSize: size);
    final painter = TextPainter(
      text: TextSpan(text: text, style: candidate),
      textDirection: TextDirection.ltr,
      textScaler: scaler,
    )..layout(maxWidth: width);
    bool whole = true;
    int offset = 0;
    while (offset < text.length) {
      final line = painter.getLineBoundary(TextPosition(offset: offset));
      if (line.end <= offset) {
        whole = false;
        break;
      }
      if (line.end < text.length &&
          !RegExp(r'\s').hasMatch(text[line.end]) &&
          !RegExp(r'\s').hasMatch(text[line.end - 1])) {
        whole = false;
        break;
      }
      offset = line.end;
      while (offset < text.length && RegExp(r'\s').hasMatch(text[offset])) {
        offset++;
      }
    }
    final fits = whole && painter.height <= height + .01;
    painter.dispose();
    if (fits) return size;
  }
  return minimum;
}

// Flutter Web's explicitly enabled semantics sets accessibleNavigation even
// when the browser requests normal motion. Do not mistake that for a motion
// preference. Native assistive-navigation suppression remains unchanged.
@visibleForTesting
bool shouldReduceReadingMotion({
  required bool disableAnimations,
  required bool accessibleNavigation,
  required bool isWeb,
}) => disableAnimations || (!isWeb && accessibleNavigation);

class ReadingApp extends StatelessWidget {
  const ReadingApp({super.key, this.previewApi});
  final ReadingApi? previewApi;
  @override
  Widget build(BuildContext context) => MaterialApp(
    title: brand,
    debugShowCheckedModeBanner: false,
    theme: sametamTheme(),
    home: ReadingHome(previewApi: previewApi),
  );
}

class ReadingHome extends StatefulWidget {
  const ReadingHome({
    super.key,
    this.previewApi,
    this.startOnOpen = false,
    this.onExit,
    this.previewStopAudio,
    this.previewPlayback,
    this.parentLanguage = ParentLanguage.hindi,
  });
  final ReadingApi? previewApi;
  final bool startOnOpen;
  final VoidCallback? onExit;
  @visibleForTesting
  final Future<void> Function()? previewStopAudio;
  @visibleForTesting
  final ReadingPlayback Function()? previewPlayback;
  final ParentLanguage parentLanguage;
  @override
  State<ReadingHome> createState() => _ReadingHomeState();
}

class _Grip {
  _Grip(this.side, this.start);
  final int side;
  final double start;
  double lift = 0;
}

class _ReadingHomeState extends State<ReadingHome> {
  late final ReadingApi api;
  final scroll = ScrollController();
  ReadingPlayback? playback;
  final pointers = <int, _Grip>{};
  bool busy = false, audioAvailable = false, fired = false;
  bool? previewHasAudio;
  ReadingReply? session;
  String? error;
  bool deleteError = false, answerError = false;
  int _generation = 0;
  bool _active(int generation, ReadingReply? expected) =>
      mounted && generation == _generation && identical(session, expected);
  final deleteRetryKey = GlobalKey(), answerRetryKey = GlobalKey();
  bool get waiting => session?.phase == 'waiting';
  bool get reduceMotion => shouldReduceReadingMotion(
    disableAnimations: MediaQuery.disableAnimationsOf(context),
    accessibleNavigation: MediaQuery.accessibleNavigationOf(context),
    isWeb: kIsWeb,
  );
  @override
  void initState() {
    super.initState();
    api =
        widget.previewApi ??
        ReadingApi(
          base: const String.fromEnvironment('API_BASE').isNotEmpty
              ? const String.fromEnvironment('API_BASE')
              : kIsWeb
              ? '${Uri.base.origin}/api'
              : 'http://10.0.2.2:8080',
        );
    unawaited(checkPreviewAudio());
    if (widget.startOnOpen) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) unawaited(startFixture());
      });
    }
  }

  Future<void> checkPreviewAudio() async {
    final available = await api.fixtureAudioAvailable(
      parent: widget.parentLanguage,
    );
    if (mounted && session == null) setState(() => previewHasAudio = available);
  }

  @override
  void dispose() {
    ++_generation;
    scroll.dispose();
    // Detached cleanup cannot block navigation; avoid surfacing a plugin
    // teardown failure as an unhandled asynchronous error.
    final old = playback;
    if (old != null) {
      unawaited(retirePlayback(old, detached: true).catchError((Object _) {}));
    }
    if (widget.previewApi == null) api.dispose();
    super.dispose();
  }

  void resetScroll() {
    if (scroll.hasClients) scroll.jumpTo(0);
  }

  void clearGesture() {
    pointers.clear();
    fired = false;
  }

  Future<void> action(
    Future<void> Function(int generation) task, {
    bool deleting = false,
    bool answering = false,
  }) async {
    if (!mounted || busy) return;
    final generation = ++_generation;
    setState(() {
      busy = true;
      error = null;
      deleteError = false;
      answerError = false;
    });
    try {
      await task(generation);
    } catch (_) {
      if (mounted && generation == _generation) {
        setState(() {
          // A response can fail after both grips were released while pending.
          // Unlatch every pointer so a fresh gesture can retry the same API event.
          clearGesture();
          error = 'अभी यह काम नहीं हुआ। फिर कोशिश करें। / Please try again.';
          if (session == null) {
            error =
                '$error Creation was not confirmed. Access expires after 30 minutes of inactivity; cleanup follows.';
          }
          deleteError = deleting;
          answerError = answering;
        });
        if (deleting) showRetryGroup(deleteRetryKey);
        if (answering) showRetryGroup(answerRetryKey);
      }
    } finally {
      if (mounted && generation == _generation) setState(() => busy = false);
    }
  }

  void showRetryGroup(GlobalKey retryKey) {
    final failedId = session?.sessionId;
    final generation = _generation;
    // Do this once after the newly inserted error has a layout. No focus
    // changes, animation or scroll listener: the parent can scroll normally.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted ||
          generation != _generation ||
          !(retryKey == deleteRetryKey ? deleteError : answerError) ||
          error == null ||
          session?.sessionId != failedId)
        return;
      final target = retryKey.currentContext;
      if (target == null) return;
      final scrollable = Scrollable.maybeOf(target);
      final box = target.findRenderObject();
      if (scrollable == null || box is! RenderBox || !box.hasSize) return;
      final fits = box.size.height <= scrollable.position.viewportDimension;
      unawaited(
        Scrollable.ensureVisible(
          target,
          alignment: fits ? .5 : 0,
          duration: Duration.zero,
        ),
      );
    });
  }

  Future<void> startFixture() => action((generation) async {
    final previous = session;
    final parent = widget.parentLanguage;
    bool active() =>
        _active(generation, previous) && widget.parentLanguage == parent;
    await loadParentFont(parent);
    if (!active()) return;
    final hasAudio = await api.fixtureAudioAvailable(parent: parent);
    if (!active()) return;
    final value = await api.fixture(parent: parent);
    if (!active()) {
      // Do not adopt a detached reply; shared API can confirm retirement.
      await api.retireAbandoned(value);
      return;
    }
    if (mounted) {
      resetScroll();
      setState(() {
        session = value;
        audioAvailable = hasAudio;
        previewHasAudio = hasAudio;
        clearGesture();
      });
    }
  });
  Future<void> move(String kind) => action((generation) async {
    final old = session;
    if (old == null || kind == 'answered' && old.phase != 'waiting') return;
    final value = await api.event(
      old,
      kind,
      shouldContinue: () => _active(generation, old),
    );
    if (!_active(generation, old)) return;
    if (value.parentLang != widget.parentLanguage.code &&
        !(widget.parentLanguage == ParentLanguage.hindi &&
            value.parentLang == null)) {
      throw StateError('Unexpected parent language');
    }
    if (kind == 'answered') {
      final quote = value.reveal?['source_quote'],
          meaning = value.reveal?['evidence'];
      if (value.phase != 'revealed' ||
          value.sessionId != old.sessionId ||
          value.turnId != old.turnId ||
          quote is! String ||
          quote.trim().isEmpty ||
          meaning is! String ||
          meaning.trim().isEmpty)
        throw StateError('Invalid reveal');
    }
    if (mounted) {
      if (value.turnId != old.turnId ||
          value.phase == 'revealed' ||
          value.phase == 'done')
        resetScroll();
      setState(() {
        session = value;
        clearGesture();
      });
    }
  }, answering: kind == 'answered');
  Future<void> retirePlayback(
    ReadingPlayback clip, {
    bool detached = false,
  }) async {
    try {
      final attempt = clip.retire();
      await (detached ? attempt : attempt.timeout(const Duration(seconds: 5)));
      if (identical(playback, clip)) playback = null;
    } catch (_) {
      // A timeout or retryable failure must not drop ownership. Only a
      // driver-confirmed terminal outcome can be released without success.
      if (clip is PlaybackRetirementStatus &&
          (clip as PlaybackRetirementStatus).retirementTerminal &&
          identical(playback, clip)) {
        playback = null;
      }
      rethrow;
    }
  }

  Future<void> listen(String kind) => action((generation) async {
    final old = session;
    if (old == null || !audioAvailable) return;
    final previous = playback;
    if (previous != null) {
      // Retry the original cleanup before requesting or allocating a new
      // clip. A retryable failure leaves the original reference in place.
      await retirePlayback(previous);
      if (!_active(generation, old)) return;
    }
    final bytes = await api.audio(old, kind);
    if (!_active(generation, old)) return;
    final clip = widget.previewPlayback?.call() ?? await acquirePlayback();
    if (!_active(generation, old)) {
      // Acquiring a native player can await cleanup of a previous reader.
      // A detached reader may not adopt or start that new player.
      try {
        await retirePlayback(clip);
      } catch (_) {}
      return;
    }
    playback = clip;
    try {
      await Future.wait<void>([
        clip.start(bytes).timeout(const Duration(seconds: 5)),
        clip.completed.timeout(const Duration(seconds: 60)),
      ], eagerError: true);
    } finally {
      // Each attempt owns its player. Retirement clears the web media source
      // synchronously before the controls are restored, including when the
      // browser's play promise is still pending.
      await retirePlayback(clip);
    }
    // Retirement on widget disposal may also settle the completion future.
    // Only an operation still owned by this mounted reader can advance it.
    if (!_active(generation, old)) return;
    if (kind == 'question' && old.phase == 'asking') {
      final value = await api.event(
        old,
        'question_played',
        shouldContinue: () => _active(generation, old),
      );
      if (!_active(generation, old)) return;
      if (value.parentLang != widget.parentLanguage.code &&
          !(widget.parentLanguage == ParentLanguage.hindi &&
              value.parentLang == null)) {
        throw StateError('Unexpected parent language');
      }
      setState(() => session = value);
    }
  });
  Future<void> finish() => action((generation) async {
    final old = session;
    if (old != null) await api.delete(old);
    if (!_active(generation, old)) return;
    if (audioAvailable || playback != null) {
      // DELETE (or confirmed 404) is authoritative. Optional player
      // teardown cannot turn a confirmed deletion into an apparent failure
      // or indefinitely hold the user inside the reader.
      try {
        final stop = widget.previewStopAudio;
        final clip = playback;
        if (stop != null) {
          await stop().timeout(const Duration(seconds: 5));
        } else if (clip != null) {
          await retirePlayback(clip);
        }
      } catch (_) {
        // Widget disposal still performs the normal player cleanup.
      }
    }
    if (_active(generation, old)) {
      resetScroll();
      setState(() {
        session = null;
        clearGesture();
      });
      widget.onExit?.call();
    }
  }, deleting: true);
  void lift() {
    if (waiting && !busy) unawaited(move('answered'));
  }

  void down(int side, PointerDownEvent event) {
    if (!waiting || busy || fired) return;
    if (pointers.values.any((p) => p.side == side) || pointers.length >= 2) {
      setState(clearGesture);
      return;
    }
    setState(() => pointers[event.pointer] = _Grip(side, event.position.dy));
  }

  void drag(PointerMoveEvent event) {
    final p = pointers[event.pointer];
    if (p == null || busy || !waiting || fired) return;
    setState(
      () => p.lift = (p.start - event.position.dy).clamp(0.0, 96.0).toDouble(),
    );
    if (pointers.length == 2 && pointers.values.every((p) => p.lift >= 24)) {
      fired = true;
      lift();
    }
  }

  void up(PointerEvent event) {
    if (fired && busy)
      return; // Hold the opaque lifted hem while the request is pending.
    if (pointers.containsKey(event.pointer) && mounted) setState(clearGesture);
  }

  // Presentation only below this line. The turn, gesture, audio and deletion
  // rules above decide what may be shown.

  /// Which clip the person asked for. It only labels the audio line.
  String? speaking;
  Future<void> speak(String kind) async {
    if (busy) return;
    setState(() => speaking = kind);
    await listen(kind);
    if (mounted) setState(() => speaking = null);
  }

  /// The controls speak the language the parent picked, never another one.
  String say(Say line) => line.label(widget.parentLanguage);
  String get trouble {
    const hindi = 'अभी यह काम नहीं हुआ। फिर कोशिश करें। / Please try again.';
    return widget.parentLanguage == ParentLanguage.hindi
        ? error!
        : error!.replaceFirst(hindi, say(Say.retry));
  }

  Widget gap([double h = 16]) => SizedBox(height: h);
  List<String> get voices => [widget.parentLanguage.font, ...Face.uiFallback];
  String? get progressWord => Say.question.alone(widget.parentLanguage);

  /// A headline in the parent's script. The book face draws Hindi, Marathi and
  /// Tamil; the other scripts use their own Anek.
  TextStyle headline(double size) {
    final own = widget.parentLanguage.font;
    final style = Face.book(size);
    return style.copyWith(
      fontFamilyFallback: [...Face.bookFallback, own],
      height: widget.parentLanguage.coreFont ? null : Face.leading(own),
      fontWeight: widget.parentLanguage.coreFont ? null : FontWeight.w600,
    );
  }

  Widget small(String s, {bool cloth = false, double size = 14.5}) =>
      WholeWords(
        s,
        style: Face.ui(
          size,
          color: cloth ? Tone.sheet : Tone.quiet,
        ).copyWith(fontFamilyFallback: voices),
      );
  Widget button(
    String id,
    String label,
    VoidCallback? onTap, {
    bool cloth = false,
    ActionTone tone = ActionTone.primary,
    IconData? icon,
    bool working = false,
  }) => SametamAction(
    key: ValueKey(id),
    id: id,
    label: label,
    onPressed: busy ? null : onTap,
    onCloth: cloth,
    tone: tone,
    icon: icon,
    busy: working,
  );
  Widget errorNote({bool cloth = false}) => error == null
      ? const SizedBox.shrink()
      : Padding(
          padding: const EdgeInsets.symmetric(vertical: 6),
          child: Notice(trouble, trouble: true, onCloth: cloth),
        );

  Widget listenButton(String kind, {bool cloth = false}) => button(
    kind == 'question' ? 'listen-question' : 'listen-page',
    kind == 'question' ? say(Say.hearQuestion) : say(Say.hearPage),
    () => speak(kind),
    cloth: cloth,
    tone: ActionTone.secondary,
    icon: Icons.volume_up_outlined,
    working: speaking == kind,
  );

  bool get hindi => widget.parentLanguage == ParentLanguage.hindi;
  Widget introWords() => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Semantics(
        header: true,
        child: fittedReveal(
          'Different languages.\nOne story.',
          Face.book(38),
          Space.isWide(context) ? 48 : 38,
        ),
      ),
      gap(10),
      if (hindi)
        Text(
          'अपने बच्चे के साथ कहानी पढ़ें।',
          style: Face.ui(20, weight: FontWeight.w600),
        ),
      Text('Read together, in your own language.', style: Face.ui(17)),
      gap(20),
      button(
        'sample',
        say(Say.sample),
        startFixture,
        icon: Icons.menu_book_outlined,
      ),
      if (busy) ...[
        gap(12),
        const LinearProgressIndicator(
          minHeight: 2,
          color: Tone.silk,
          backgroundColor: Tone.rule,
        ),
      ],
      if (widget.onExit != null) ...[
        gap(8),
        button(
          'back-preview',
          say(Say.backToPreview),
          finish,
          tone: ActionTone.quiet,
        ),
      ],
      const Rule(),
      small(
        previewHasAudio == true
            ? 'Prepared speech is available in this copy.${hindi ? ' / इस प्रति में तैयार आवाज़ उपलब्ध है।' : ''}'
            : previewHasAudio == false
            ? 'No speech clips in this copy. Read by text.${hindi ? ' / इस प्रति में आवाज़ उपलब्ध नहीं है। पाठ पढ़ें।' : ''}'
            : 'Read the story by text.${hindi ? ' / कहानी का पाठ पढ़ें।' : ''}',
      ),
      gap(10),
      small(
        'Guest preview only. No sign-in, microphone or photo uploads. You decide together. The child answers aloud in the room; no recording, scoring or timer.',
      ),
      gap(10),
      small(
        'Offline sample only (no live AI calls). The synthetic story, translated wording and generated Hindi speech have not been independently reviewed by fluent speakers. Not a reading assessment.',
      ),
      if (hindi) ...[
        gap(10),
        small(
          'केवल ऑफ़लाइन नमूना (लाइव AI कॉल नहीं)। इस काल्पनिक कहानी, अनूदित पाठ और AI से बनी हिन्दी आवाज़ की स्वतंत्र समीक्षा धाराप्रवाह हिन्दी और तमिल बोलने वालों ने अभी नहीं की है। यह पढ़ने का मूल्यांकन नहीं है।',
        ),
      ],
    ],
  );

  Widget intro() => Padding(
    padding: EdgeInsets.fromLTRB(
      Space.margin(context),
      24,
      Space.margin(context),
      32,
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(child: Text(brand, style: Face.book(26))),
            const Buta(height: 72),
          ],
        ),
        gap(16),
        introWords(),
      ],
    ),
  );

  double gripLift(int side) =>
      pointers.values.where((p) => p.side == side).fold(0.0, (v, p) => p.lift);

  /// [gutter] keeps a strip of cloth beside the grip for scrolling.
  Widget grip(int side, {double gutter = 0}) {
    final enabled = waiting && (!busy || fired);
    final amount = gripLift(side);
    final held = amount > 0 || pointers.values.any((p) => p.side == side);
    return Semantics(
      identifier: 'lift-grip-$side',
      excludeSemantics: true,
      child: RawGestureDetector(
        // The grips, not the surrounding scroll view, own pointers that start
        // on an enabled grip. Raw pointer IDs still determine the two-hand gate.
        behavior: HitTestBehavior.opaque,
        excludeFromSemantics: true,
        gestures: <Type, GestureRecognizerFactory>{
          if (waiting && !busy)
            EagerGestureRecognizer:
                GestureRecognizerFactoryWithHandlers<EagerGestureRecognizer>(
                  () => EagerGestureRecognizer(),
                  (_) {},
                ),
        },
        child: Listener(
          key: ValueKey('grip-$side'),
          behavior: HitTestBehavior.opaque,
          onPointerDown: (e) => down(side, e),
          onPointerMove: drag,
          onPointerUp: up,
          onPointerCancel: up,
          child: Transform.translate(
            offset: Offset(
              0,
              reduceMotion ? 0 : -(amount / 2).clamp(0, 36).toDouble(),
            ),
            child: Container(
              width: 76,
              constraints: const BoxConstraints(minHeight: 88),
              padding: const EdgeInsets.symmetric(vertical: 8),
              decoration: BoxDecoration(
                color: enabled ? (held ? Tone.lit : Tone.zari) : Tone.deep,
                border: Border.all(color: Tone.zari, width: 1.5),
                // Flush with the screen edge, where each hand already is, unless
                // the cloth itself has to scroll.
                borderRadius: gutter > 0
                    ? BorderRadius.circular(10)
                    : side == 0
                    ? const BorderRadius.horizontal(right: Radius.circular(10))
                    : const BorderRadius.horizontal(left: Radius.circular(10)),
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(
                    Icons.keyboard_arrow_up_rounded,
                    size: 32,
                    color: enabled ? Tone.ink : Tone.zari,
                  ),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 5),
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(
                        side == 0
                            ? '${Say.you.alone(widget.parentLanguage)}\nYou'
                            : '${Say.child.alone(widget.parentLanguage)}\nChild',
                        textAlign: TextAlign.center,
                        textScaler: MediaQuery.textScalerOf(
                          context,
                        ).clamp(maxScaleFactor: 1.5),
                        style: Face.ui(
                          14,
                          color: enabled ? Tone.ink : Tone.sheet,
                          weight: FontWeight.w700,
                          height: 1.2,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget cover(ReadingReply value, double height) {
    final asking = value.phase == 'asking';
    final width = MediaQuery.sizeOf(context).width;
    final wide = Space.isWide(context);
    final scale = MediaQuery.textScalerOf(context).scale(1);
    final compact = height < 700 || (height < 850 && scale > 1.1);
    final size = wide ? 92.0 : (width * .165).clamp(50.0, 70.0).toDouble();
    // At high text scales, let the entire opaque cloth scroll rather than
    // allocating the question whatever space remains after the large controls.
    final scrollWhole = scale >= 1.3 || height < 600;
    final side = wide ? 56.0 : 24.0;
    final gutter = scrollWhole ? 18.0 : 0.0;
    final questionText = value.turn?['question'] as String? ?? '';
    final questionStyle = TextStyle(
      inherit: false,
      letterSpacing: 0,
      fontFamily: widget.parentLanguage.font,
      fontFamilyFallback: const ['AnekLatin'],
      color: Tone.sheet,
      height: Face.leading(widget.parentLanguage.font),
      fontWeight: FontWeight.w700,
    );
    Widget questionBody(double width, double availableHeight) => Semantics(
      identifier: 'prepared-question',
      header: true,
      child: Text(
        questionText,
        key: const ValueKey('prepared-question'),
        style: questionStyle.copyWith(
          fontSize: fittedQuestionSize(
            questionText,
            questionStyle,
            MediaQuery.textScalerOf(context),
            width,
            availableHeight,
            scrollWhole ? 34 : size,
            minimum: scrollWhole ? 12 : 22,
          ),
        ),
      ),
    );
    Widget inset(Widget child) => Padding(
      padding: EdgeInsets.symmetric(horizontal: side),
      child: child,
    );
    final question = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        WholeWords(
          widget.parentLanguage.draft,
          style: Face.ui(
            14,
            color: Tone.sheet,
            height: 1.3,
          ).copyWith(fontFamilyFallback: voices),
        ),
        if (scrollWhole)
          WholeWords(
            say(Say.scroll),
            style: Face.ui(14, color: Tone.zari, height: 1.4),
          ),
        gap(compact ? 8 : 18),
        if (scrollWhole)
          LayoutBuilder(
            builder: (context, c) => questionBody(c.maxWidth, double.infinity),
          )
        else
          Expanded(
            child: LayoutBuilder(
              builder: (context, c) => Align(
                alignment: const Alignment(-1, -.35),
                child: questionBody(c.maxWidth, c.maxHeight),
              ),
            ),
          ),
        gap(compact ? 8 : 16),
        if (audioAvailable)
          listenButton('question', cloth: true)
        else
          Notice(
            say(Say.noAudio),
            onCloth: true,
            icon: Icons.volume_off_outlined,
          ),
      ],
    );
    // On a phone, very large words need the full width, under the two tabs.
    final roomy = scale >= 1.6 && width < 480;
    final lifting = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        button(
          'answer-heard',
          say(Say.lift),
          waiting ? lift : null,
          cloth: true,
        ),
        if (!compact) ...[
          gap(6),
          WholeWords(
            say(Say.liftHelp),
            textAlign: TextAlign.center,
            style: Face.ui(13.5, color: Tone.sheet, height: 1.3),
          ),
        ],
      ],
    );
    final cloth = SizedBox(
      width: double.infinity,
      child: CustomPaint(
        key: const ValueKey('opaque-cloth'),
        painter: SilkPainter(
          peek: 10,
          woven: true,
          leftLift: reduceMotion ? 0 : gripLift(0) / 2,
          rightLift: reduceMotion ? 0 : gripLift(1) / 2,
          maxLift: 60,
        ),
        child: Padding(
          padding: EdgeInsets.only(top: compact ? 14 : 22, bottom: 58),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              inset(
                Align(
                  alignment: Alignment.centerLeft,
                  child: StitchProgress(
                    position: value.position,
                    total: 3,
                    word: progressWord,
                  ),
                ),
              ),
              gap(compact ? 8 : 16),
              if (scrollWhole)
                inset(question)
              else
                Expanded(child: inset(question)),
              gap(compact ? 10 : 20),
              if (asking) ...[
                inset(
                  button(
                    'text-fallback',
                    say(Say.readQuestion),
                    () => move('question_played'),
                    cloth: true,
                  ),
                ),
              ] else
                inset(
                  WholeWords(
                    compact ? say(Say.hearChildShort) : say(Say.hearChild),
                    textAlign: TextAlign.center,
                    style: Face.ui(
                      compact ? 16 : 19,
                      color: Tone.sheet,
                      weight: FontWeight.w600,
                      height: 1.3,
                    ),
                  ),
                ),
              gap(compact ? 8 : 14),
              // The tabs arrive when they work, after the question is read.
              if (!asking)
                Column(
                  key: answerRetryKey,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    if (answerError) inset(errorNote(cloth: true)),
                    Row(
                      // Labels can wrap differently at 200%; align the grip targets,
                      // not their variable-height labels, so both remain reachable.
                      crossAxisAlignment: CrossAxisAlignment.center,
                      children: [
                        SizedBox(width: gutter),
                        grip(0, gutter: gutter),
                        const SizedBox(width: 10),
                        Expanded(child: roomy ? const SizedBox() : lifting),
                        const SizedBox(width: 10),
                        grip(1, gutter: gutter),
                        SizedBox(width: gutter),
                      ],
                    ),
                    if (roomy) ...[gap(12), inset(lifting)],
                  ],
                ),
              SizedBox(
                height: compact ? 8 : 12,
                child: busy
                    ? Center(
                        child: inset(
                          const LinearProgressIndicator(
                            minHeight: 3,
                            color: Tone.zari,
                            backgroundColor: Tone.deep,
                          ),
                        ),
                      )
                    : null,
              ),
              if (!answerError && error != null)
                inset(
                  compact
                      ? Notice(say(Say.retry), trouble: true, onCloth: true)
                      : errorNote(cloth: true),
                ),
              // Large words stack, so none has to break in the middle.
              inset(
                Flex(
                  direction: scrollWhole ? Axis.vertical : Axis.horizontal,
                  crossAxisAlignment: scrollWhole
                      ? CrossAxisAlignment.stretch
                      : CrossAxisAlignment.center,
                  children: [
                    for (final (id, line, share, act) in [
                      if (!asking) ('skip', Say.skip, 2, () => move('skip')),
                      (
                        'end-session',
                        compact || width < 420 ? Say.endShort : Say.end,
                        3,
                        finish,
                      ),
                    ])
                      Flexible(
                        flex: scrollWhole ? 0 : share,
                        fit: scrollWhole ? FlexFit.loose : FlexFit.tight,
                        child: button(
                          id,
                          say(line),
                          act,
                          cloth: true,
                          tone: ActionTone.quiet,
                        ),
                      ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
    if (!scrollWhole) return SizedBox(height: height, child: cloth);
    return SingleChildScrollView(
      key: const ValueKey('scrollable-cloth'),
      controller: scroll,
      child: ConstrainedBox(
        constraints: BoxConstraints(minHeight: height),
        child: cloth,
      ),
    );
  }

  Widget fittedReveal(String text, TextStyle style, double preferred) =>
      LayoutBuilder(
        builder: (context, constraints) => Text(
          text,
          style: style.copyWith(
            fontSize: fittedQuestionSize(
              text,
              style,
              MediaQuery.textScalerOf(context),
              constraints.maxWidth,
              double.infinity,
              preferred,
              minimum: 10,
            ),
          ),
        ),
      );

  Widget reveal(ReadingReply value) {
    final size = MediaQuery.sizeOf(context);
    final tablet = Space.isWide(context);
    // Two pages side by side need width; upright tablets read downwards.
    final wide = tablet && size.width > size.height;
    final large = MediaQuery.textScalerOf(context).scale(1) >= 1.3;
    final again = value.turn?['attempt'] == 0;
    final page = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ExcludeSemantics(
          child: SizedBox(
            key: const ValueKey('revealed-garden-art'),
            height: tablet ? 92 : 60,
            child: const CustomPaint(painter: GardenPageArt()),
          ),
        ),
        gap(20),
        Semantics(
          header: true,
          child: fittedReveal(
            Say.storySays.alone(widget.parentLanguage),
            headline(30),
            tablet ? 42 : 30,
          ),
        ),
        Text('From the page', style: Face.ui(16, color: Tone.quiet)),
        gap(18),
        Text(
          'மூலத் தமிழ் / Original Tamil',
          style: Face.ui(14.5, color: Tone.quiet),
        ),
        gap(6),
        Container(
          key: const ValueKey('source-line'),
          padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 14),
          color: Tone.lit,
          child: fittedReveal(
            value.reveal?['source_quote'] ?? '',
            const TextStyle(
              inherit: false,
              letterSpacing: 0,
              fontFamily: 'TiroTamil',
              fontFamilyFallback: ['AnekTamil'],
              color: Tone.ink,
              height: 1.6,
              fontWeight: FontWeight.w400,
            ),
            tablet ? 38 : 26,
          ),
        ),
      ],
    );
    final meaning = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Stack(
          children: [
            const Positioned(
              left: 0,
              top: 0,
              bottom: 0,
              width: 14,
              child: ExcludeSemantics(
                child: CustomPaint(painter: StitchPainter()),
              ),
            ),
            Padding(
              padding: const EdgeInsets.only(left: 26),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (!wide) gap(18),
                  WholeWords(
                    hindi
                        ? 'हिन्दी अर्थ / Prepared Hindi meaning'
                        : 'Prepared meaning · ${widget.parentLanguage.label}',
                    style: Face.ui(
                      14.5,
                      color: Tone.quiet,
                    ).copyWith(fontFamilyFallback: voices),
                  ),
                  gap(4),
                  KeyedSubtree(
                    key: const ValueKey('meaning-line'),
                    child: fittedReveal(
                      value.reveal?['evidence'] ?? '',
                      TextStyle(
                        inherit: false,
                        letterSpacing: 0,
                        fontFamily: widget.parentLanguage.font,
                        fontFamilyFallback: const ['AnekLatin'],
                        color: Tone.ink,
                        height: Face.leading(widget.parentLanguage.font),
                        fontWeight: FontWeight.w700,
                      ),
                      tablet ? 46 : 33,
                    ),
                  ),
                  gap(6),
                  small(widget.parentLanguage.draft),
                ],
              ),
            ),
          ],
        ),
        gap(20),
        if (audioAvailable) listenButton('evidence'),
        if (!deleteError) errorNote(),
        gap(16),
        button('next', say(Say.next), () => move('agree')),
        gap(8),
        Flex(
          direction: large ? Axis.vertical : Axis.horizontal,
          crossAxisAlignment: large
              ? CrossAxisAlignment.stretch
              : CrossAxisAlignment.center,
          children: [
            for (final (id, label, kind) in [
              if (again) ('read-again', say(Say.again), 'read_again'),
              ('skip', say(Say.skip), 'skip'),
            ])
              Flexible(
                flex: large ? 0 : 1,
                fit: large ? FlexFit.loose : FlexFit.tight,
                child: button(
                  id,
                  label,
                  () => move(kind),
                  tone: ActionTone.quiet,
                ),
              ),
          ],
        ),
        const Rule(space: 8),
        deleteRetryGroup(
          'end-session',
          say(Say.endSession),
          tone: ActionTone.quiet,
        ),
      ],
    );
    final margin = Space.margin(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        GatheredCloth(
          reduceMotion: reduceMotion,
          position: value.position,
          word: progressWord,
        ),
        Padding(
          padding: EdgeInsets.fromLTRB(margin, tablet ? 36 : 18, margin, 24),
          child: Center(
            child: ConstrainedBox(
              constraints: BoxConstraints(maxWidth: wide ? 1000 : 640),
              child: wide
                  ? Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(child: page),
                        const SizedBox(width: 36),
                        Expanded(
                          child: Padding(
                            padding: const EdgeInsets.only(top: 24),
                            child: meaning,
                          ),
                        ),
                      ],
                    )
                  : Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [page, meaning],
                    ),
            ),
          ),
        ),
      ],
    );
  }

  Widget deleteRetryGroup(
    String id,
    String label, {
    ActionTone tone = ActionTone.primary,
  }) => Column(
    key: deleteRetryKey,
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      if (deleteError) errorNote(),
      button(id, label, finish, tone: tone),
    ],
  );

  Widget done(double height) => ConstrainedBox(
    constraints: BoxConstraints(minHeight: height),
    child: Padding(
      padding: EdgeInsets.symmetric(
        horizontal: Space.margin(context),
        vertical: 32,
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Center(child: Buta(height: (height * .32).clamp(120, 300))),
          gap(28),
          Semantics(
            header: true,
            child: fittedReveal(
              Say.finished.alone(widget.parentLanguage),
              headline(30),
              Space.isWide(context) ? 50 : 38,
            ),
          ),
          gap(6),
          Text(
            'You read together today.',
            style: Face.ui(20, color: Tone.quiet),
          ),
          gap(6),
          small(widget.parentLanguage.draft),
          gap(28),
          if (!deleteError) errorNote(),
          deleteRetryGroup('finish', say(Say.another)),
        ],
      ),
    ),
  );

  @override
  Widget build(BuildContext context) {
    final value = session;
    final covered =
        value != null && value.phase != 'done' && value.phase != 'revealed';
    return PopScope(
      canPop: widget.onExit == null,
      onPopInvokedWithResult: (didPop, result) {
        if (!didPop && widget.onExit != null && !busy) unawaited(finish());
      },
      child: Scaffold(
        // The status bar sits on silk while the page is covered or gathered.
        backgroundColor: covered || value?.phase == 'revealed'
            ? Tone.deep
            : Tone.paper,
        body: SafeArea(
          left: false,
          right: false,
          child: Container(
            color: Tone.paper,
            width: double.infinity,
            height: double.infinity,
            child: LayoutBuilder(
              builder: (context, constraints) => covered
                  ? cover(value, constraints.maxHeight)
                  : SingleChildScrollView(
                      controller: scroll,
                      child: value == null
                          ? Center(
                              child: ConstrainedBox(
                                constraints: const BoxConstraints(
                                  maxWidth: 600,
                                ),
                                child: Column(children: [errorNote(), intro()]),
                              ),
                            )
                          : value.phase == 'done'
                          ? Center(
                              child: ConstrainedBox(
                                constraints: const BoxConstraints(
                                  maxWidth: 520,
                                ),
                                child: done(constraints.maxHeight),
                              ),
                            )
                          : value.reveal != null
                          ? TweenAnimationBuilder<double>(
                              key: ValueKey('reveal-${value.turnId}'),
                              tween: Tween(
                                begin: reduceMotion ? 0.0 : 1.0,
                                end: 1.0,
                              ),
                              duration: reduceMotion
                                  ? const Duration(milliseconds: 90)
                                  : Duration.zero,
                              builder: (context, opacity, child) =>
                                  Opacity(opacity: opacity, child: child),
                              child: reveal(value),
                            )
                          : cover(value, constraints.maxHeight),
                    ),
            ),
          ),
        ),
      ),
    );
  }
}
