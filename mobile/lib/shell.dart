import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import 'api.dart';
import 'parent_fonts.dart';
import 'reading.dart' show ReadingHome, brand;
import 'design/components.dart';
import 'design/cover.dart';
import 'design/tokens.dart';
import 'shell_copy.dart';

enum ShellPage { welcome, home, library, settings, reading }

class SametamShell extends StatefulWidget {
  const SametamShell({
    super.key,
    this.previewApi,
    this.fontLoader = loadParentFont,
  });
  final ReadingApi? previewApi;
  final ParentFontLoader fontLoader;
  @override
  State<SametamShell> createState() => _SametamShellState();
}

class _SametamShellState extends State<SametamShell> {
  late final ReadingApi api;
  ShellPage page = ShellPage.welcome;
  InterfaceLanguage language = InterfaceLanguage.english;
  ParentLanguage parentLanguage = ParentLanguage.hindi;
  ParentLanguage? loadingParent;
  String? fontError;
  Set<ParentLanguage> supportedParents = {};
  bool healthPending = false, healthFailed = false;
  bool get selectedAudio => audio && parentLanguage == ParentLanguage.hindi;
  bool large = false, reduce = false, audio = false, authConfigured = false;
  String t(String key) => ShellCopy(language).t(key);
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
    refreshCapabilities();
  }

  Future<void> refreshCapabilities() async {
    if (healthPending) return;
    setState(() {
      healthPending = true;
      healthFailed = false;
    });
    final result = await api.previewCapabilities();
    if (!mounted) return;
    setState(() {
      healthPending = false;
      healthFailed = result == null;
      if (result != null) {
        supportedParents = result.parents;
        authConfigured = result.googleConfigured;
        audio = result.audioAvailable;
      }
    });
  }

  @override
  void dispose() {
    if (widget.previewApi == null) api.dispose();
    super.dispose();
  }

  void go(ShellPage next) {
    setState(() => page = next);
  }

  Future<void> chooseParent(ParentLanguage next) async {
    if (loadingParent != null) return;
    setState(() {
      loadingParent = next;
      fontError = null;
    });
    try {
      // A timeout completes this operation once; a late completion cannot
      // change the selected language or clear a newer attempt.
      await widget.fontLoader(next).timeout(parentFontDeadline);
      if (mounted) setState(() => parentLanguage = next);
    } catch (_) {
      if (mounted) setState(() => fontError = t('fontError'));
    } finally {
      if (mounted) setState(() => loadingParent = null);
    }
  }

  // Presentation only below this line. State and rules live above.

  static const nameFont = {
    ParentLanguage.telugu: 'NameTelugu',
    ParentLanguage.malayalam: 'NameMalayalam',
    ParentLanguage.kannada: 'NameKannada',
    ParentLanguage.bengali: 'NameBangla',
    ParentLanguage.gujarati: 'NameGujarati',
    ParentLanguage.punjabi: 'NameGurmukhi',
    ParentLanguage.odia: 'NameOdia',
  };

  Widget gap([double h = 16]) => SizedBox(height: h);
  Widget text(
    String s, {
    double size = 16,
    Color color = Tone.ink,
    FontWeight weight = FontWeight.w400,
    double height = 1.45,
  }) => WholeWords(
    s,
    style: Face.ui(size, color: color, weight: weight, height: height),
  );
  Widget small(String s) => text(s, size: 14.5, color: Tone.quiet);
  Widget title(String s, {double size = 34, Color color = Tone.ink}) =>
      Semantics(
        header: true,
        child: WholeWords(s, style: Face.book(size, color: color)),
      );
  Widget button(
    String id,
    String label,
    VoidCallback? run, {
    ActionTone tone = ActionTone.primary,
    IconData? icon,
  }) => SametamAction(
    key: ValueKey(id),
    id: id,
    label: label,
    onPressed: run,
    tone: tone,
    icon: icon,
  );

  Widget languagePicker({bool onCloth = false}) =>
      InlineChoice<InterfaceLanguage>(
        options: const [
          (InterfaceLanguage.english, 'English'),
          (InterfaceLanguage.hindi, 'हिन्दी'),
          (InterfaceLanguage.tamil, 'தமிழ்'),
        ],
        value: language,
        onCloth: onCloth,
        idFor: (lang) => 'interface-${lang.name}',
        onChanged: (lang) => setState(() => language = lang),
      );

  Widget wordmark({double size = 30, Color color = Tone.ink}) => Text.rich(
    TextSpan(
      text: brand,
      children: [
        TextSpan(
          text: '  समेतम्',
          style: TextStyle(fontSize: size * .72),
        ),
      ],
    ),
    style: Face.book(size, color: color, height: 1.25),
  );

  Widget welcomeWords() => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      title(t('welcome'), size: Space.isWide(context) ? 46 : 36),
      gap(12),
      text(t('intro'), size: 17),
      gap(24),
      button(
        'guest-preview',
        t('guest'),
        () => go(ShellPage.home),
        icon: Icons.menu_book_outlined,
      ),
      gap(8),
      small(t('guestNote')),
      const Rule(),
      // A button that can't work is only shown where sign-in is set up.
      if (authConfigured) ...[
        button('google-sign-in', t('google'), null),
        gap(8),
      ],
      small(t(authConfigured ? 'authClientUnavailable' : 'authUnavailable')),
      gap(12),
      small(t('disclosure')),
    ],
  );

  Widget clothWords() => Align(
    alignment: Alignment.topLeft,
    child: Padding(
      padding: EdgeInsets.fromLTRB(
        Space.margin(context),
        18 + MediaQuery.paddingOf(context).top,
        12,
        0,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          wordmark(size: 34, color: Tone.sheet),
          gap(2),
          Transform.translate(
            offset: const Offset(-10, 0),
            child: languagePicker(onCloth: true),
          ),
        ],
      ),
    ),
  );

  Widget welcome() => Scaffold(
    body: LayoutBuilder(
      builder: (context, box) {
        final margin = Space.margin(context);
        final scale = MediaQuery.textScalerOf(context).scale(1);
        final wide = Space.isWide(context);
        if (wide && box.maxWidth > box.maxHeight) {
          return Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(flex: 9, child: LiftedSilk(child: clothWords())),
              Expanded(
                flex: 11,
                child: SafeArea(
                  left: false,
                  child: Center(
                    child: SingleChildScrollView(
                      padding: EdgeInsets.symmetric(
                        horizontal: margin,
                        vertical: 32,
                      ),
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 520),
                        child: welcomeWords(),
                      ),
                    ),
                  ),
                ),
              ),
            ],
          );
        }
        final hero =
            (box.maxHeight * (wide ? .5 : .42)).clamp(
              250.0,
              wide ? 720.0 : 390.0,
            ) +
            (scale - 1) * 90;
        return SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              SizedBox(
                height: hero,
                child: LiftedSilk(child: clothWords()),
              ),
              SafeArea(
                top: false,
                child: Padding(
                  padding: EdgeInsets.fromLTRB(
                    margin,
                    wide ? 40 : 20,
                    margin,
                    28,
                  ),
                  child: Center(
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 560),
                      child: welcomeWords(),
                    ),
                  ),
                ),
              ),
            ],
          ),
        );
      },
    ),
  );

  Widget fact(String label, String value, {String? family}) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      text(label, size: 14, color: Tone.quiet, height: 1.35),
      Text(
        value,
        style: Face.ui(
          18,
          weight: FontWeight.w600,
          height: 1.35,
        ).copyWith(fontFamilyFallback: [?family, ...Face.uiFallback]),
      ),
    ],
  );

  Widget pair() {
    final facts = [
      fact(t('source'), t('tamil')),
      fact(
        t('listening'),
        parentLanguage == ParentLanguage.hindi
            ? t('hindi')
            : parentLanguage.label,
        family: parentLanguage.font,
      ),
    ];
    if (MediaQuery.textScalerOf(context).scale(1) > 1.3) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [facts[0], gap(10), facts[1]],
      );
    }
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(child: facts[0]),
        const SizedBox(width: 16),
        Expanded(child: facts[1]),
      ],
    );
  }

  /// The ten reading languages, each in its own script.
  Widget pairing({bool heading = true}) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      pair(),
      gap(24),
      if (heading) ...[title(t('pick'), size: 26), gap(14)],
      if (healthPending) ...[
        const LinearProgressIndicator(
          minHeight: 2,
          color: Tone.silk,
          backgroundColor: Tone.rule,
        ),
        gap(8),
        small(t('healthLoading')),
      ],
      if (healthFailed || (!healthPending && supportedParents.isEmpty)) ...[
        Notice(t(healthFailed ? 'healthRetry' : 'healthEmpty'), trouble: true),
        gap(12),
        button(
          'retry-capabilities',
          t('retryCapabilities'),
          refreshCapabilities,
          tone: ActionTone.secondary,
          icon: Icons.refresh_rounded,
        ),
      ],
      if (supportedParents.isNotEmpty) ...[
        KeyedSubtree(
          key: const ValueKey('languages-draft'),
          child: small(t('allDraft')),
        ),
        gap(10),
      ],
      TileGrid(
        children: [
          for (final parent in ParentLanguage.values)
            if (supportedParents.contains(parent))
              LanguageTile(
                key: ValueKey('parent-${parent.code}'),
                id: 'parent-${parent.code}',
                native: parent.nativeName,
                name: parent.englishName,
                note: 'Unchecked draft',
                family: nameFont[parent] ?? parent.font,
                selected: parentLanguage == parent,
                loading: loadingParent == parent,
                onTap: loadingParent == null
                    ? () => chooseParent(parent)
                    : null,
              ),
        ],
      ),
      gap(12),
      if (loadingParent != null) small(t('fontLoading')),
      if (fontError != null) Notice(fontError!, trouble: true),
      Text(
        '${parentLanguage.nativeName} · Unchecked draft',
        style: Face.ui(15, weight: FontWeight.w600).copyWith(
          fontFamilyFallback: [parentLanguage.font, ...Face.uiFallback],
        ),
      ),
      small(t('draft')),
    ],
  );

  bool get canStart =>
      supportedParents.contains(parentLanguage) &&
      !healthPending &&
      loadingParent == null;

  Widget startButton() => button(
    'start-story',
    t('start'),
    canStart ? () => go(ShellPage.reading) : null,
    icon: Icons.arrow_forward_rounded,
  );

  // Keep the disclosure next to the action, not behind a pinned footer.
  Widget disclosedStart() => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      SizedBox(
        key: const ValueKey('start-draft-disclosure'),
        child: small(t('startDraft')),
      ),
      gap(8),
      startButton(),
    ],
  );

  Widget step(int number, String name, String help) => Row(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      SizedBox(
        width: 38,
        child: ExcludeSemantics(
          child: Text('$number', style: Face.book(30, color: Tone.silk)),
        ),
      ),
      Expanded(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            text(t(name), size: 18, weight: FontWeight.w700, height: 1.3),
            text(t(help), color: Tone.quiet),
          ],
        ),
      ),
    ],
  );

  /// How a turn goes. It is a real sequence, so it is numbered.
  Widget steps() {
    final all = [
      step(1, 'stepAsk', 'stepAskHelp'),
      step(2, 'stepAnswer', 'stepAnswerHelp'),
      step(3, 'stepLift', 'stepLiftHelp'),
    ];
    if (Space.isWide(context) &&
        MediaQuery.textScalerOf(context).scale(1) < 1.4) {
      return Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          for (final (i, one) in all.indexed) ...[
            if (i > 0) const SizedBox(width: 20),
            Expanded(child: one),
          ],
        ],
      );
    }
    return Column(
      children: [
        for (final (i, one) in all.indexed) ...[if (i > 0) gap(18), one],
      ],
    );
  }

  Widget masthead() => Row(
    mainAxisAlignment: MainAxisAlignment.spaceBetween,
    children: [
      Flexible(
        child: FittedBox(
          fit: BoxFit.scaleDown,
          alignment: Alignment.centerLeft,
          child: wordmark(size: 24),
        ),
      ),
      const SizedBox(width: 12),
      Flexible(
        child: WholeWords(
          t('guestOnly'),
          textAlign: TextAlign.end,
          style: Face.ui(
            13,
            color: Tone.quiet,
            weight: FontWeight.w600,
            height: 1.3,
          ),
        ),
      ),
    ],
  );

  /// One column on phones; picture and words side by side on tablets.
  Widget spread(Widget picture, Widget words) {
    if (!Space.isWide(context)) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [picture, gap(28), words],
      );
    }
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(flex: 5, child: picture),
        const SizedBox(width: 44),
        Expanded(flex: 6, child: words),
      ],
    );
  }

  Widget home() {
    final wide = Space.isWide(context);
    final open = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (wide) ...[title(t('homeTitle'), size: 46), gap(36)],
        title(t('garden'), size: 28),
        gap(4),
        text(t('gardenDesc'), color: Tone.quiet),
        gap(18),
        button(
          'open-library',
          t('openLibrary'),
          () => go(ShellPage.library),
          icon: Icons.menu_book_outlined,
        ),
      ],
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        masthead(),
        gap(wide ? 48 : 24),
        if (wide)
          Row(
            children: [
              const Expanded(child: Center(child: StoryCover(height: 470))),
              const SizedBox(width: 40),
              Expanded(child: open),
            ],
          )
        else ...[
          title(t('homeTitle')),
          gap(24),
          const Center(child: StoryCover(height: 292)),
          gap(28),
          open,
        ],
        Rule(space: wide ? 48 : 28),
        steps(),
      ],
    );
  }

  bool get pinnedStart =>
      page == ShellPage.library &&
      !Space.isWide(context) &&
      MediaQuery.sizeOf(context).height >= 800 &&
      MediaQuery.textScalerOf(context).scale(1) <= 1.15;

  Widget audioLine() => Notice(
    t(selectedAudio ? 'audioPrivate' : 'textOnly'),
    icon: selectedAudio ? Icons.volume_up_outlined : Icons.volume_off_outlined,
  );

  Widget library() {
    final wide = Space.isWide(context);
    final about = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        title(t('garden'), size: wide ? 38 : 29),
        gap(4),
        text(t('gardenDesc'), color: Tone.quiet),
        gap(12),
        audioLine(),
      ],
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        small(t('oneStory')),
        gap(16),
        if (wide)
          spread(
            Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Center(child: StoryCover(height: 430)),
                gap(28),
                about,
              ],
            ),
            Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [pairing(), gap(24), disclosedStart()],
            ),
          )
        else ...[
          if (MediaQuery.textScalerOf(context).scale(1) > 1.5)
            about
          else
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const StoryCover(height: 150),
                const SizedBox(width: 20),
                Expanded(child: about),
              ],
            ),
          const Rule(),
          pairing(),
          if (!pinnedStart) ...[gap(20), disclosedStart()],
        ],
        const Rule(),
        small(t('disclosure')),
      ],
    );
  }

  Widget settingSwitch(
    String id,
    String label,
    String help,
    bool value,
    ValueChanged<bool> change,
  ) => Semantics(
    key: ValueKey(id),
    identifier: id,
    child: SwitchListTile(
      value: value,
      onChanged: change,
      contentPadding: EdgeInsets.zero,
      title: text(label, size: 18, weight: FontWeight.w600),
      subtitle: small(help),
      activeThumbColor: Tone.sheet,
      activeTrackColor: Tone.silk,
      inactiveThumbColor: Tone.quiet,
      inactiveTrackColor: Tone.sheet,
      trackOutlineColor: const WidgetStatePropertyAll(Tone.edge),
    ),
  );

  Widget settings() {
    final wide = Space.isWide(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        title(t('settings'), size: wide ? 48 : 34),
        gap(24),
        text(t('interface'), size: 18, weight: FontWeight.w600),
        Transform.translate(
          offset: const Offset(-10, 0),
          child: languagePicker(),
        ),
        small(t('interfaceHelp')),
        const Rule(),
        settingSwitch(
          'large-text',
          t('largeText'),
          t('largeHelp'),
          large,
          (v) => setState(() => large = v),
        ),
        gap(8),
        settingSwitch(
          'reduce-motion',
          t('motion'),
          t('motionHelp'),
          reduce,
          (v) => setState(() => reduce = v),
        ),
        gap(8),
        small(t('temporary')),
        const Rule(),
        pairing(),
        const Rule(),
        title(t('noRecording'), size: 24),
        gap(10),
        small(t('noActive')),
        gap(20),
        button(
          'end-guest',
          t('endGuest'),
          () => go(ShellPage.welcome),
          tone: ActionTone.secondary,
        ),
      ],
    );
  }

  Widget navItem(ShellPage p, String label, IconData icon, IconData filled) {
    final selected = p == page;
    final color = selected ? Tone.silk : Tone.quiet;
    var style = Face.ui(
      13,
      color: color,
      height: 1.2,
      weight: selected ? FontWeight.w700 : FontWeight.w500,
    );
    // Three items share a phone's width; the tablet rail is 104 wide.
    final room = Space.isWide(context)
        ? 104.0
        : (MediaQuery.sizeOf(context).width -
                  MediaQuery.paddingOf(context).horizontal) /
              3;
    style = style.copyWith(
      fontSize:
          13 *
          wholeWordScale(
            label,
            style,
            MediaQuery.textScalerOf(context),
            room - 8,
          ),
    );
    return Semantics(
      key: ValueKey('nav-${p.name}'),
      identifier: 'nav-${p.name}',
      button: true,
      selected: selected,
      child: InkWell(
        onTap: () => go(p),
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 64, minWidth: 64),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 4),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(selected ? filled : icon, color: color, size: 25),
                gap(3),
                Text(label, textAlign: TextAlign.center, style: style),
              ],
            ),
          ),
        ),
      ),
    );
  }

  List<Widget> navItems() => [
    navItem(ShellPage.home, t('home'), Icons.home_outlined, Icons.home_rounded),
    navItem(
      ShellPage.library,
      t('library'),
      Icons.menu_book_outlined,
      Icons.menu_book_rounded,
    ),
    navItem(
      ShellPage.settings,
      t('settings'),
      Icons.tune_rounded,
      Icons.tune_rounded,
    ),
  ];

  Widget guestShell(BuildContext context) {
    final wide = Space.isWide(context), margin = Space.margin(context);
    final body = SingleChildScrollView(
      key: ValueKey('shell-${page.name}'),
      padding: EdgeInsets.fromLTRB(margin, wide ? 40 : 18, margin, 32),
      child: Center(
        child: ConstrainedBox(
          constraints: BoxConstraints(
            maxWidth: !wide
                ? 560
                : page == ShellPage.settings
                ? 620
                : 940,
          ),
          child: switch (page) {
            ShellPage.home => home(),
            ShellPage.library => library(),
            _ => settings(),
          },
        ),
      ),
    );
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, result) {
        if (!didPop)
          go(page == ShellPage.home ? ShellPage.welcome : ShellPage.home);
      },
      child: Scaffold(
        body: SafeArea(
          bottom: false,
          child: wide
              ? Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    SizedBox(
                      width: 104,
                      child: SingleChildScrollView(
                        padding: const EdgeInsets.only(top: 36),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            for (final item in navItems()) ...[item, gap(8)],
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(
                      width: 1,
                      child: ColoredBox(color: Tone.rule),
                    ),
                    Expanded(child: body),
                  ],
                )
              : body,
        ),
        bottomNavigationBar: wide
            ? null
            : DecoratedBox(
                decoration: const BoxDecoration(
                  color: Tone.paper,
                  border: Border(top: BorderSide(color: Tone.rule)),
                ),
                child: SafeArea(
                  top: false,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      if (pinnedStart)
                        Padding(
                          padding: EdgeInsets.fromLTRB(margin, 12, margin, 4),
                          child: disclosedStart(),
                        ),
                      IntrinsicHeight(
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            for (final item in navItems())
                              Expanded(child: item),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) => MaterialApp(
    title: brand,
    debugShowCheckedModeBanner: false,
    theme: sametamTheme(),
    builder: (context, child) {
      final system = MediaQuery.of(context);
      return MediaQuery(
        data: system.copyWith(
          disableAnimations: system.disableAnimations || reduce,
          textScaler: large
              ? TextScaler.linear(math.max(1.15, system.textScaler.scale(1)))
              : system.textScaler,
        ),
        child: child ?? const SizedBox.shrink(),
      );
    },
    home: Builder(
      builder: (context) => page == ShellPage.welcome
          ? welcome()
          : page == ShellPage.reading
          ? ReadingHome(
              key: const ValueKey('active-reading'),
              previewApi: api,
              startOnOpen: true,
              parentLanguage: parentLanguage,
              onExit: () => go(ShellPage.home),
            )
          : guestShell(context),
    ),
  );
}
