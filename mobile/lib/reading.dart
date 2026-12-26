import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';

import 'api.dart';
import 'playback.dart';
import 'silk.dart';
import 'parent_fonts.dart';

const brand = String.fromEnvironment('APP_NAME', defaultValue: 'Sametam');
const noAudio =
    'इस प्रति में ऑडियो उपलब्ध नहीं है। सवाल और कहानी का पाठ पढ़ें। / Audio is unavailable in this copy. Read the question and page text.';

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
    theme: ThemeData(
      useMaterial3: true,
      visualDensity: VisualDensity.standard,
      scaffoldBackgroundColor: SilkColors.canvas,
      colorScheme: ColorScheme.fromSeed(
        seedColor: SilkColors.silk,
      ).copyWith(primary: SilkColors.deep, onPrimary: SilkColors.paper),
      fontFamily: 'NotoSans',
      fontFamilyFallback: indicFallback,
    ),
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

  Widget deleteRetryGroup(String id, String label, {bool secondary = false}) =>
      Column(
        key: deleteRetryKey,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (deleteError) errorNote(),
          button(id, label, finish, secondary: secondary),
        ],
      );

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

  Widget gap([double h = 16]) => SizedBox(height: h);
  Widget small(String s, {bool cloth = false}) => Text(
    s,
    textAlign: TextAlign.center,
    style: TextStyle(
      color: cloth ? SilkColors.paper : SilkColors.ink,
      fontSize: 13,
      height: 1.5,
      fontFamilyFallback: [widget.parentLanguage.font, ...indicFallback],
    ),
  );
  Widget button(
    String id,
    String label,
    VoidCallback? onTap, {
    bool cloth = false,
    bool secondary = false,
  }) => Semantics(
    identifier: id,
    child: ConstrainedBox(
      constraints: const BoxConstraints(minHeight: 60),
      child: secondary
          ? OutlinedButton(
              onPressed: busy ? null : onTap,
              style: OutlinedButton.styleFrom(
                foregroundColor: cloth ? SilkColors.paper : SilkColors.deep,
                side: BorderSide(
                  color: cloth ? SilkColors.zari : SilkColors.deep,
                  width: 1.5,
                ),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
                padding: const EdgeInsets.symmetric(
                  vertical: 10,
                  horizontal: 8,
                ),
              ),
              child: Text(
                label,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontWeight: FontWeight.w600,
                  fontSize: 15,
                ),
              ),
            )
          : FilledButton(
              onPressed: busy ? null : onTap,
              style: FilledButton.styleFrom(
                backgroundColor: cloth ? SilkColors.zari : SilkColors.deep,
                foregroundColor: cloth ? SilkColors.ink : SilkColors.paper,
                disabledBackgroundColor: cloth
                    ? SilkColors.deep
                    : SilkColors.canvas,
                disabledForegroundColor: cloth
                    ? SilkColors.paper
                    : SilkColors.deep,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
                padding: const EdgeInsets.symmetric(
                  vertical: 10,
                  horizontal: 8,
                ),
              ),
              child: Text(
                label,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontWeight: FontWeight.w700,
                  fontSize: 17,
                ),
              ),
            ),
    ),
  );
  Widget errorNote({bool cloth = false}) => error == null
      ? const SizedBox.shrink()
      : Padding(
          padding: const EdgeInsets.symmetric(vertical: 6),
          child: Text(
            error!,
            textAlign: TextAlign.center,
            style: TextStyle(
              color: cloth ? SilkColors.zari : SilkColors.pink,
              fontWeight: FontWeight.w700,
              fontSize: 14,
            ),
          ),
        );
  Widget intro() => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      CustomPaint(
        painter: const SilkPainter(),
        child: const Padding(
          padding: EdgeInsets.fromLTRB(24, 26, 24, 58),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                brand,
                style: TextStyle(
                  color: SilkColors.zari,
                  fontSize: 23,
                  fontWeight: FontWeight.w800,
                ),
              ),
              SizedBox(height: 22),
              Text(
                'Different languages.\nOne story.',
                style: TextStyle(
                  color: SilkColors.paper,
                  fontSize: 42,
                  height: 1.12,
                  fontWeight: FontWeight.w800,
                ),
              ),
              SizedBox(height: 18),
              Text(
                'अपने बच्चे के साथ कहानी पढ़ें।',
                style: TextStyle(
                  color: SilkColors.paper,
                  fontSize: 24,
                  height: 1.35,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
        ),
      ),
      Padding(
        padding: const EdgeInsets.fromLTRB(24, 26, 24, 32),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Text(
              'Read together, in your own language.',
              style: TextStyle(
                color: SilkColors.ink,
                fontSize: 20,
                height: 1.4,
                fontWeight: FontWeight.w700,
              ),
            ),
            gap(16),
            button('sample', 'नमूना कहानी · Try a sample', startFixture),
            gap(12),
            small(
              'Guest preview only. No sign-in, microphone or photo uploads. You decide together. The child answers aloud in the room; no recording, scoring or timer.',
            ),
            gap(10),
            small(
              'Offline sample only (no live AI calls). The synthetic story, translated wording and generated Hindi speech have not been independently reviewed by fluent speakers. Not a reading assessment.',
            ),
            gap(8),
            small(
              'केवल ऑफ़लाइन नमूना (लाइव AI कॉल नहीं)। इस काल्पनिक कहानी, अनूदित पाठ और AI से बनी हिन्दी आवाज़ की स्वतंत्र समीक्षा धाराप्रवाह हिन्दी और तमिल बोलने वालों ने अभी नहीं की है। यह पढ़ने का मूल्यांकन नहीं है।',
            ),
            gap(8),
            small(
              previewHasAudio == true
                  ? 'Prepared speech is available in this copy. / इस प्रति में तैयार आवाज़ उपलब्ध है।'
                  : previewHasAudio == false
                  ? 'No speech clips in this copy. Read by text. / इस प्रति में आवाज़ उपलब्ध नहीं है। पाठ पढ़ें।'
                  : 'Read the story by text. / कहानी का पाठ पढ़ें।',
            ),
            if (widget.onExit != null) ...[
              gap(12),
              button(
                'back-preview',
                'पूर्वावलोकन पर लौटें / Back to preview',
                finish,
                secondary: true,
              ),
            ],
          ],
        ),
      ),
    ],
  );
  double gripLift(int side) =>
      pointers.values.where((p) => p.side == side).fold(0.0, (v, p) => p.lift);

  Widget grip(int side) {
    final enabled = waiting && (!busy || fired);
    final amount = gripLift(side);
    return Semantics(
      identifier: 'lift-grip-$side',
      excludeSemantics: true,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          RawGestureDetector(
            // The grips, not the surrounding scroll view, own pointers that start
            // on an enabled grip. Raw pointer IDs still determine the two-hand gate.
            behavior: HitTestBehavior.opaque,
            excludeFromSemantics: true,
            gestures: <Type, GestureRecognizerFactory>{
              if (waiting && !busy)
                EagerGestureRecognizer:
                    GestureRecognizerFactoryWithHandlers<
                      EagerGestureRecognizer
                    >(() => EagerGestureRecognizer(), (_) {}),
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
                  width: 60,
                  height: 68,
                  decoration: BoxDecoration(
                    color: enabled ? SilkColors.zari : SilkColors.deep,
                    border: Border.all(color: SilkColors.zari, width: 2),
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(
                        Icons.keyboard_arrow_up_rounded,
                        size: 34,
                        color: enabled ? SilkColors.ink : SilkColors.zari,
                      ),
                      Container(
                        width: 26,
                        height: 4,
                        decoration: BoxDecoration(
                          color: enabled ? SilkColors.ink : SilkColors.zari,
                          borderRadius: BorderRadius.circular(4),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
          SizedBox(
            width: 60,
            child: Text(
              side == 0 ? 'आप\nYou' : 'बच्चा\nChild',
              textAlign: TextAlign.center,
              style: const TextStyle(
                color: SilkColors.paper,
                fontWeight: FontWeight.w700,
                fontSize: 11,
                height: 1.15,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget cover(ReadingReply value, double height) {
    final asking = value.phase == 'asking';
    final compact =
        height < 650 ||
        (height < 850 && MediaQuery.textScalerOf(context).scale(1) > 1.1);
    final size = (MediaQuery.sizeOf(context).width * .145)
        .clamp(50.0, 66.0)
        .toDouble();
    // At high text scales, let the entire opaque cloth scroll rather than
    // allocating the question whatever space remains after the large controls.
    final scrollWhole =
        MediaQuery.textScalerOf(context).scale(1) >= 1.3 || height < 600;
    final questionText = value.turn?['question'] as String? ?? '';
    final questionStyle = TextStyle(
      inherit: false,
      letterSpacing: 0,
      fontFamily: widget.parentLanguage.font,
      fontFamilyFallback: const ['NotoSans'],
      color: SilkColors.paper,
      height: 1.28,
      fontWeight: FontWeight.w700,
    );
    Widget questionBody(double width, double availableHeight) => Semantics(
      identifier: 'prepared-question',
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
            scrollWhole ? 32 : size,
            minimum: scrollWhole ? 12 : 22,
          ),
        ),
      ),
    );
    final question = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const Text(
          'सवाल · QUESTION',
          style: TextStyle(
            color: SilkColors.zari,
            fontSize: 14,
            letterSpacing: 1.8,
            fontWeight: FontWeight.w700,
          ),
        ),
        Text(
          widget.parentLanguage.draft,
          style: TextStyle(
            fontFamilyFallback: [widget.parentLanguage.font, ...indicFallback],
            color: SilkColors.paper,
            fontSize: 12,
            height: 1.25,
          ),
        ),
        if (scrollWhole)
          const Text(
            'नीचे स्क्रॉल करें · Scroll for more',
            style: TextStyle(color: SilkColors.zari, fontSize: 13),
          ),
        gap(compact ? 5 : 9),
        if (scrollWhole)
          LayoutBuilder(
            builder: (context, c) => questionBody(c.maxWidth, double.infinity),
          )
        else
          Expanded(
            child: LayoutBuilder(
              builder: (context, c) => questionBody(c.maxWidth, c.maxHeight),
            ),
          ),
        gap(compact ? 5 : 10),
        if (audioAvailable)
          button(
            'listen-question',
            'सवाल सुनें · Listen to question',
            () => listen('question'),
            cloth: true,
            secondary: true,
          )
        else
          small(
            compact
                ? 'ऑडियो नहीं / Audio is unavailable in this copy.'
                : noAudio,
            cloth: true,
          ),
      ],
    );
    final cloth = SizedBox(
      width: double.infinity,
      child: CustomPaint(
        key: const ValueKey('opaque-cloth'),
        painter: SilkPainter(
          leftLift: reduceMotion ? 0 : gripLift(0) / 2,
          rightLift: reduceMotion ? 0 : gripLift(1) / 2,
        ),
        child: Padding(
          padding: EdgeInsets.fromLTRB(17, compact ? 10 : 16, 17, 46),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  const Expanded(
                    child: Text(
                      brand,
                      style: TextStyle(
                        color: SilkColors.zari,
                        fontSize: 22,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                  Text(
                    '${value.position} / 3',
                    style: const TextStyle(
                      color: SilkColors.paper,
                      fontSize: 17,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ],
              ),
              gap(compact ? 6 : 12),
              if (scrollWhole) question else Expanded(child: question),
              gap(compact ? 4 : 12),
              if (asking) ...[
                button(
                  'text-fallback',
                  'मैंने सवाल पढ़ लिया · I read the question',
                  () => move('question_played'),
                  cloth: true,
                ),
                gap(8),
              ],
              if (!compact || !asking)
                Text(
                  asking
                      ? 'पहले सवाल पढ़ें। / Read the question first.'
                      : compact
                      ? 'बच्चे का जवाब सुनें / Hear their answer'
                      : 'बच्चे का जवाब सुनें। / Listen to your child.',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: SilkColors.paper,
                    fontSize: compact ? 15 : 18,
                    height: 1.25,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              gap(compact ? 3 : 7),
              Column(
                key: answerRetryKey,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (answerError) errorNote(cloth: true),
                  Row(
                    // Labels can wrap differently at 200%; align the grip targets,
                    // not their variable-height labels, so both remain reachable.
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      grip(0),
                      const SizedBox(width: 7),
                      Expanded(
                        child: button(
                          'answer-heard',
                          'साथ में उठाएँ / Lift together',
                          waiting ? lift : null,
                          cloth: true,
                        ),
                      ),
                      const SizedBox(width: 7),
                      grip(1),
                    ],
                  ),
                ],
              ),
              gap(6),
              if (compact)
                small('दोनों उठाएँ या दबाएँ / Lift both or tap', cloth: true)
              else
                small(
                  'दोनों पीले किनारे उठाएँ, या बीच का बटन दबाएँ। / Lift both grips, or tap the middle.',
                  cloth: true,
                ),
              if (busy) ...[
                gap(6),
                const LinearProgressIndicator(
                  color: SilkColors.zari,
                  backgroundColor: SilkColors.deep,
                ),
              ],
              if (!answerError)
                if (compact && error != null)
                  small('फिर कोशिश करें / Please try again.', cloth: true)
                else
                  errorNote(cloth: true),
              gap(compact ? 3 : 7),
              Row(
                children: [
                  if (!asking) ...[
                    Expanded(
                      child: button(
                        'skip',
                        'छोड़ें · Skip',
                        () => move('skip'),
                        cloth: true,
                        secondary: true,
                      ),
                    ),
                    const SizedBox(width: 7),
                  ],
                  Expanded(
                    flex: 2,
                    child: button(
                      'end-session',
                      compact
                          ? 'मिटाएँ / End & delete'
                          : 'समाप्त करें और मिटाएँ · End and delete',
                      finish,
                      cloth: true,
                      secondary: true,
                    ),
                  ),
                ],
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

  Widget reveal(ReadingReply value) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      GatheredCloth(reduceMotion: reduceMotion, position: value.position),
      Padding(
        padding: const EdgeInsets.fromLTRB(24, 22, 24, 30),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Text(
              'कहानी क्या कहती है',
              style: TextStyle(
                color: SilkColors.ink,
                fontFamily: 'NotoSansDevanagari',
                fontSize: 29,
                fontWeight: FontWeight.w800,
                height: 1.35,
              ),
            ),
            const Text(
              'FROM THE PAGE',
              style: TextStyle(
                color: SilkColors.deep,
                fontSize: 13,
                letterSpacing: 1.8,
                fontWeight: FontWeight.w700,
              ),
            ),
            gap(12),
            ExcludeSemantics(
              child: SizedBox(
                key: const ValueKey('revealed-garden-art'),
                height: 82,
                child: CustomPaint(painter: const GardenPageArt()),
              ),
            ),
            gap(12),
            const Text(
              'மூலத் தமிழ் / Original Tamil',
              style: TextStyle(
                color: SilkColors.deep,
                fontSize: 14,
                fontWeight: FontWeight.w700,
              ),
            ),
            gap(9),
            Container(
              key: const ValueKey('source-line'),
              padding: const EdgeInsets.symmetric(vertical: 15, horizontal: 13),
              color: SilkColors.lit,
              child: fittedReveal(
                value.reveal?['source_quote'] ?? '',
                const TextStyle(
                  inherit: false,
                  letterSpacing: 0,
                  fontFamily: 'NotoSansTamil',
                  color: SilkColors.ink,
                  height: 1.7,
                  fontWeight: FontWeight.w600,
                ),
                24,
              ),
            ),
            Align(
              alignment: Alignment.centerLeft,
              child: Padding(
                padding: const EdgeInsets.only(left: 17),
                child: SizedBox(
                  width: 9,
                  height: 35,
                  child: CustomPaint(painter: StitchPainter()),
                ),
              ),
            ),
            Text(
              widget.parentLanguage == ParentLanguage.hindi
                  ? 'हिन्दी अर्थ / Prepared Hindi meaning'
                  : 'Prepared meaning · ${widget.parentLanguage.label}',
              style: TextStyle(
                fontFamilyFallback: [
                  widget.parentLanguage.font,
                  ...indicFallback,
                ],
                color: SilkColors.deep,
                fontSize: 14,
                fontWeight: FontWeight.w700,
              ),
            ),
            gap(9),
            Container(
              key: const ValueKey('meaning-line'),
              padding: const EdgeInsets.symmetric(vertical: 15, horizontal: 13),
              decoration: const BoxDecoration(
                color: SilkColors.paper,
                border: Border(
                  left: BorderSide(color: SilkColors.pink, width: 4),
                ),
              ),
              child: fittedReveal(
                value.reveal?['evidence'] ?? '',
                TextStyle(
                  inherit: false,
                  letterSpacing: 0,
                  fontFamily: widget.parentLanguage.font,
                  fontFamilyFallback: const ['NotoSans'],
                  color: SilkColors.ink,
                  height: 1.5,
                  fontWeight: FontWeight.w700,
                ),
                31,
              ),
            ),
            gap(8),
            small(widget.parentLanguage.draft),
            gap(18),
            if (audioAvailable)
              button(
                'listen-page',
                'पन्ना सुनें · Hear the page',
                () => listen('evidence'),
                secondary: true,
              )
            else
              small(noAudio),
            if (!deleteError) errorNote(),
            gap(16),
            button(
              'next',
              'आगे बढ़ें · Continue together',
              () => move('agree'),
            ),
            gap(11),
            if (value.turn?['attempt'] == 0 &&
                MediaQuery.textScalerOf(context).scale(1) < 1.3)
              Row(
                children: [
                  Expanded(
                    child: button(
                      'read-again',
                      'फिर पढ़ें · Read again',
                      () => move('read_again'),
                      secondary: true,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: button(
                      'skip',
                      'छोड़ें · Skip',
                      () => move('skip'),
                      secondary: true,
                    ),
                  ),
                ],
              )
            else ...[
              if (value.turn?['attempt'] == 0) ...[
                button(
                  'read-again',
                  'फिर पढ़ें · Read again',
                  () => move('read_again'),
                  secondary: true,
                ),
                gap(11),
              ],
              button(
                'skip',
                'छोड़ें · Skip',
                () => move('skip'),
                secondary: true,
              ),
            ],
            gap(11),
            deleteRetryGroup(
              'end-session',
              'समाप्त करें और मिटाएँ · End and delete session',
              secondary: true,
            ),
          ],
        ),
      ),
    ],
  );
  Widget done() => Padding(
    padding: const EdgeInsets.fromLTRB(24, 45, 24, 30),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const Text(
          'आज की कहानी पूरी हुई।',
          style: TextStyle(
            fontFamily: 'NotoSansDevanagari',
            fontSize: 40,
            height: 1.3,
            fontWeight: FontWeight.w700,
            color: SilkColors.ink,
          ),
        ),
        gap(12),
        const Text(
          'You read together today.',
          style: TextStyle(fontSize: 23, color: SilkColors.deep),
        ),
        gap(30),
        if (!deleteError) errorNote(),
        deleteRetryGroup('finish', 'नई कहानी · Another story'),
      ],
    ),
  );
  @override
  Widget build(BuildContext context) {
    final value = session;
    return PopScope(
      canPop: widget.onExit == null,
      onPopInvokedWithResult: (didPop, result) {
        if (!didPop && widget.onExit != null && !busy) unawaited(finish());
      },
      child: Scaffold(
        body: SafeArea(
          left: false,
          right: false,
          child: LayoutBuilder(
            builder: (context, constraints) => Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 760),
                child:
                    value != null &&
                        value.phase != 'done' &&
                        value.phase != 'revealed'
                    ? cover(value, constraints.maxHeight)
                    : SingleChildScrollView(
                        controller: scroll,
                        child: value == null
                            ? Column(
                                children: [
                                  if (busy)
                                    const LinearProgressIndicator(
                                      color: SilkColors.pink,
                                    ),
                                  errorNote(),
                                  intro(),
                                ],
                              )
                            : value.phase == 'done'
                            ? done()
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
      ),
    );
  }
}
