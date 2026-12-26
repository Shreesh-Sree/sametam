import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import 'api.dart';
import 'parent_fonts.dart';
import 'reading.dart' show ReadingHome, brand;
import 'silk.dart';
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

  String choiceName(ParentLanguage parent) {
    if (parent.coreFont || parent == parentLanguage) return parent.nativeName;
    final translated = <ParentLanguage, List<String>>{
      ParentLanguage.telugu: ['तेलुगू', 'தெலுங்கு'],
      ParentLanguage.malayalam: ['मलयालम', 'மலையாளம்'],
      ParentLanguage.kannada: ['कन्नड़', 'கன்னடம்'],
      ParentLanguage.bengali: ['बंगाली', 'வங்காளம்'],
      ParentLanguage.gujarati: ['गुजराती', 'குஜராத்தி'],
      ParentLanguage.punjabi: ['पंजाबी', 'பஞ்சாபி'],
      ParentLanguage.odia: ['ओड़िया', 'ஒடியா'],
    };
    return language == InterfaceLanguage.english
        ? parent.englishName
        : translated[parent]![language.index - 1];
  }

  TextStyle choiceStyle(ParentLanguage parent) => TextStyle(
    fontFamilyFallback: [
      if (parent == parentLanguage) parent.font,
      ...indicFallback,
    ],
  );

  Widget gap([double h = 16]) => SizedBox(height: h);
  Widget text(
    String s, {
    double size = 15,
    Color color = SilkColors.ink,
    FontWeight weight = FontWeight.w400,
  }) => Text(
    s,
    style: TextStyle(
      fontSize: size,
      height: 1.5,
      color: color,
      fontWeight: weight,
    ),
  );
  Widget title(String s, {Color color = SilkColors.ink, double size = 34}) =>
      Text(
        s,
        style: TextStyle(
          color: color,
          fontSize: size,
          height: 1.22,
          fontWeight: FontWeight.w800,
          letterSpacing: -.65,
        ),
      );
  Widget button(
    String id,
    String label,
    VoidCallback? run, {
    bool secondary = false,
    IconData? icon,
  }) => Semantics(
    key: ValueKey(id),
    identifier: id,
    child: ConstrainedBox(
      constraints: const BoxConstraints(minHeight: 60),
      child: secondary
          ? OutlinedButton(
              onPressed: run,
              style: OutlinedButton.styleFrom(
                foregroundColor: SilkColors.deep,
                side: const BorderSide(color: SilkColors.deep, width: 1.4),
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 15,
                ),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
              ),
              child: buttonLabel(label, icon),
            )
          : FilledButton(
              onPressed: run,
              style: FilledButton.styleFrom(
                backgroundColor: SilkColors.deep,
                foregroundColor: SilkColors.paper,
                disabledBackgroundColor: const Color(0xffd8e5e1),
                disabledForegroundColor: SilkColors.deep,
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 15,
                ),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
              ),
              child: buttonLabel(label, icon),
            ),
    ),
  );
  Widget buttonLabel(String s, IconData? icon) => Row(
    mainAxisAlignment: MainAxisAlignment.center,
    children: [
      if (icon != null) ...[Icon(icon, size: 21), const SizedBox(width: 10)],
      Flexible(
        child: Text(
          s,
          textAlign: TextAlign.center,
          style: const TextStyle(
            fontSize: 16,
            fontWeight: FontWeight.w700,
            height: 1.35,
          ),
        ),
      ),
    ],
  );
  Widget languagePicker() => Wrap(
    spacing: 8,
    runSpacing: 8,
    children: [
      for (final (lang, name) in [
        (InterfaceLanguage.english, 'English'),
        (InterfaceLanguage.hindi, 'हिन्दी'),
        (InterfaceLanguage.tamil, 'தமிழ்'),
      ])
        Semantics(
          key: ValueKey('interface-${lang.name}'),
          identifier: 'interface-${lang.name}',
          child: ChoiceChip(
            label: Text(
              name,
              style: const TextStyle(fontWeight: FontWeight.w600),
            ),
            selected: language == lang,
            selectedColor: SilkColors.lit,
            labelPadding: const EdgeInsets.symmetric(
              horizontal: 9,
              vertical: 7,
            ),
            materialTapTargetSize: MaterialTapTargetSize.padded,
            onSelected: (_) => setState(() => language = lang),
          ),
        ),
    ],
  );
  Widget garden({double height = 145}) => ExcludeSemantics(
    child: SizedBox(
      height: height,
      width: double.infinity,
      child: CustomPaint(painter: const GardenPainter()),
    ),
  );
  Widget silkHeader(String heading) => CustomPaint(
    painter: const SilkPainter(),
    child: Padding(
      padding: const EdgeInsets.fromLTRB(24, 16, 24, 50),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: text(
                  brand,
                  size: 22,
                  color: SilkColors.zari,
                  weight: FontWeight.w800,
                ),
              ),
              const Icon(
                Icons.auto_stories_rounded,
                color: SilkColors.zari,
                size: 25,
              ),
            ],
          ),
          gap(8),
          title(heading, color: SilkColors.paper, size: 29),
        ],
      ),
    ),
  );
  Widget welcome() => Scaffold(
    body: SafeArea(
      left: false,
      right: false,
      child: SingleChildScrollView(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 640),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                CustomPaint(
                  painter: const SilkPainter(),
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(24, 22, 24, 47),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        text(
                          brand,
                          size: 26,
                          color: SilkColors.zari,
                          weight: FontWeight.w800,
                        ),
                        gap(16),
                        title(t('welcome'), color: SilkColors.paper, size: 42),
                        gap(9),
                        text(
                          t('tagline'),
                          size: 17,
                          color: SilkColors.paper,
                          weight: FontWeight.w600,
                        ),
                        gap(12),
                        garden(height: 112),
                      ],
                    ),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(24, 22, 24, 30),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      text(t('intro'), size: 16),
                      gap(17),
                      button(
                        'google-sign-in',
                        t('google'),
                        null,
                        icon: Icons.account_circle_outlined,
                      ),
                      gap(8),
                      text(
                        t(
                          authConfigured
                              ? 'authClientUnavailable'
                              : 'authUnavailable',
                        ),
                        size: 13,
                      ),
                      gap(18),
                      button(
                        'guest-preview',
                        t('guest'),
                        () => go(ShellPage.home),
                        secondary: true,
                        icon: Icons.arrow_forward_rounded,
                      ),
                      gap(8),
                      text(t('guestNote'), size: 13),
                      gap(8),
                      text(
                        t(selectedAudio ? 'audioPrivate' : 'textOnly'),
                        size: 13,
                      ),
                      gap(20),
                      text(t('interface'), size: 15, weight: FontWeight.w700),
                      gap(8),
                      languagePicker(),
                      gap(20),
                      text(t('disclosure'), size: 13),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    ),
  );
  Widget divider() =>
      const Divider(color: Color(0xffb9cec7), height: 32, thickness: 1);
  Widget pairing() => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                text(t('source'), size: 12, weight: FontWeight.w700),
                gap(4),
                text(t('tamil'), size: 17, weight: FontWeight.w800),
              ],
            ),
          ),
          const Padding(
            padding: EdgeInsets.fromLTRB(12, 17, 12, 0),
            child: Icon(Icons.arrow_forward_rounded, color: SilkColors.deep),
          ),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                text(t('listening'), size: 12, weight: FontWeight.w700),
                gap(4),
                Text(
                  parentLanguage == ParentLanguage.hindi
                      ? t('hindi')
                      : parentLanguage.label,
                  style: choiceStyle(parentLanguage).copyWith(
                    fontSize: 17,
                    fontWeight: FontWeight.w800,
                    color: SilkColors.ink,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
      gap(10),
      text(t('fixed'), size: 13),
      gap(10),
      if (healthPending) text(t('healthLoading'), size: 13),
      if (healthFailed || (!healthPending && supportedParents.isEmpty)) ...[
        text(t(healthFailed ? 'healthRetry' : 'healthEmpty'), size: 13),
        gap(8),
        button(
          'retry-capabilities',
          t('retryCapabilities'),
          refreshCapabilities,
          secondary: true,
        ),
      ],
      Wrap(
        spacing: 8,
        runSpacing: 8,
        children: [
          for (final parent in ParentLanguage.values)
            if (supportedParents.contains(parent))
              Semantics(
                identifier: 'parent-${parent.code}',
                key: ValueKey('parent-${parent.code}'),
                child: ChoiceChip(
                  label: Text(
                    '${choiceName(parent)} · Unchecked draft',
                    style: choiceStyle(parent),
                  ),
                  selected: parentLanguage == parent,
                  onSelected: loadingParent == null
                      ? (_) => chooseParent(parent)
                      : null,
                ),
              ),
        ],
      ),
      gap(8),
      if (loadingParent != null) ...[
        const LinearProgressIndicator(),
        text(t('fontLoading'), size: 13),
      ],
      if (fontError != null)
        text(
          fontError!,
          size: 13,
          color: SilkColors.pink,
          weight: FontWeight.w700,
        ),
      text(t('draft'), size: 13),
    ],
  );
  Widget story({required bool featured}) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      garden(height: featured ? 128 : 166),
      gap(16),
      title(t('garden'), size: 28),
      gap(8),
      text(t('gardenDesc')),
      divider(),
      pairing(),
      gap(13),
      Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(
            selectedAudio
                ? Icons.volume_up_outlined
                : Icons.volume_off_outlined,
            size: 20,
            color: SilkColors.deep,
          ),
          const SizedBox(width: 8),
          Expanded(
            child: text(
              t(selectedAudio ? 'audioPrivate' : 'textOnly'),
              size: 13,
            ),
          ),
        ],
      ),
      gap(18),
      button(
        featured ? 'open-library' : 'start-story',
        t(featured ? 'openLibrary' : 'start'),
        featured ||
                (supportedParents.contains(parentLanguage) &&
                    !healthPending &&
                    loadingParent == null)
            ? () => go(featured ? ShellPage.library : ShellPage.reading)
            : null,
        icon: Icons.arrow_forward_rounded,
      ),
    ],
  );
  Widget home() => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      silkHeader(t('homeTitle')),
      Padding(
        padding: const EdgeInsets.fromLTRB(24, 22, 24, 30),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Container(
                  width: 10,
                  height: 10,
                  decoration: const BoxDecoration(
                    color: SilkColors.pink,
                    shape: BoxShape.circle,
                  ),
                ),
                const SizedBox(width: 9),
                Expanded(
                  child: text(
                    t('guestOnly'),
                    size: 13,
                    weight: FontWeight.w800,
                  ),
                ),
              ],
            ),
            gap(12),
            text(t('homeSub'), size: 17),
            divider(),
            text(t('prepared'), size: 14, weight: FontWeight.w700),
            gap(12),
            story(featured: true),
            gap(20),
            text(t('disclosure'), size: 13),
          ],
        ),
      ),
    ],
  );
  Widget library() => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      silkHeader(t('library')),
      Padding(
        padding: const EdgeInsets.fromLTRB(24, 22, 24, 30),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            text(t('oneStory'), size: 13, weight: FontWeight.w800),
            gap(12),
            story(featured: false),
            divider(),
            text(t('disclosure'), size: 13),
          ],
        ),
      ),
    ],
  );
  Widget settingSwitch(
    String id,
    String label,
    String help,
    bool value,
    ValueChanged<bool> change,
  ) => Semantics(
    key: ValueKey(id),
    identifier: id,
    child: ConstrainedBox(
      constraints: const BoxConstraints(minHeight: 64),
      child: SwitchListTile(
        value: value,
        onChanged: change,
        contentPadding: EdgeInsets.zero,
        title: text(label, size: 18, weight: FontWeight.w700),
        subtitle: text(help, size: 13),
        activeThumbColor: SilkColors.deep,
        activeTrackColor: SilkColors.lit,
      ),
    ),
  );
  Widget settings() => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      silkHeader(t('settings')),
      Padding(
        padding: const EdgeInsets.fromLTRB(24, 22, 24, 30),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            text(t('interface'), size: 20, weight: FontWeight.w800),
            gap(8),
            text(t('interfaceHelp'), size: 13),
            gap(12),
            languagePicker(),
            divider(),
            text(t('reading'), size: 13, weight: FontWeight.w800),
            gap(12),
            pairing(),
            divider(),
            settingSwitch(
              'large-text',
              t('largeText'),
              t('largeHelp'),
              large,
              (v) => setState(() => large = v),
            ),
            divider(),
            settingSwitch(
              'reduce-motion',
              t('motion'),
              t('motionHelp'),
              reduce,
              (v) => setState(() => reduce = v),
            ),
            divider(),
            text(t('temporary'), size: 13),
            gap(18),
            text(t('privacy'), size: 13, weight: FontWeight.w800),
            gap(10),
            text(t('noRecording'), size: 17, weight: FontWeight.w700),
            gap(9),
            text(t('noActive'), size: 13),
            gap(16),
            button(
              'end-guest',
              t('endGuest'),
              () => go(ShellPage.welcome),
              secondary: true,
              icon: Icons.logout_rounded,
            ),
          ],
        ),
      ),
    ],
  );
  Widget navItem(ShellPage p, String label, IconData icon) {
    final selected = p == page;
    return Expanded(
      child: Semantics(
        key: ValueKey('nav-${p.name}'),
        identifier: 'nav-${p.name}',
        button: true,
        selected: selected,
        child: InkWell(
          onTap: () => go(p),
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 74),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Container(
                  width: 36,
                  height: 4,
                  color: selected ? SilkColors.pink : Colors.transparent,
                ),
                gap(6),
                Icon(icon, color: SilkColors.deep, size: 24),
                gap(3),
                Text(
                  label,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 12,
                    height: 1.2,
                    fontWeight: selected ? FontWeight.w800 : FontWeight.w500,
                    color: SilkColors.ink,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget guestShell() => PopScope(
    canPop: false,
    onPopInvokedWithResult: (didPop, result) {
      if (!didPop)
        go(page == ShellPage.home ? ShellPage.welcome : ShellPage.home);
    },
    child: Scaffold(
      body: SafeArea(
        left: false,
        right: false,
        bottom: false,
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 640),
            child: SingleChildScrollView(
              key: ValueKey('shell-${page.name}'),
              child: page == ShellPage.home
                  ? home()
                  : page == ShellPage.library
                  ? library()
                  : settings(),
            ),
          ),
        ),
      ),
      bottomNavigationBar: SafeArea(
        top: false,
        child: Container(
          color: SilkColors.paper,
          child: Row(
            children: [
              navItem(ShellPage.home, t('home'), Icons.home_outlined),
              navItem(
                ShellPage.library,
                t('library'),
                Icons.auto_stories_outlined,
              ),
              navItem(
                ShellPage.settings,
                t('settings'),
                Icons.settings_outlined,
              ),
            ],
          ),
        ),
      ),
    ),
  );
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
    home: page == ShellPage.welcome
        ? welcome()
        : page == ShellPage.reading
        ? ReadingHome(
            key: const ValueKey('active-reading'),
            previewApi: api,
            startOnOpen: true,
            parentLanguage: parentLanguage,
            onExit: () => go(ShellPage.home),
          )
        : guestShell(),
  );
}

/// Abstract original textile-garden motif. No seeds, people or numeric facts
/// from the actual story are depicted, so the art never gives away an answer.
class GardenPainter extends CustomPainter {
  const GardenPainter();
  @override
  void paint(Canvas c, Size s) {
    c.drawRect(Offset.zero & s, Paint()..color = SilkColors.deep);
    final zari = Paint()
      ..color = SilkColors.zari
      ..strokeWidth = 2.5
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round;
    final light = Paint()..color = SilkColors.paper.withValues(alpha: .10);
    for (double x = -s.height; x < s.width + s.height; x += 14) {
      c.drawLine(
        Offset(x, 0),
        Offset(x + s.height, s.height),
        light..strokeWidth = 1,
      );
    }
    final w = s.width, h = s.height;
    c.drawPath(
      Path()
        ..moveTo(w * .04, h * .86)
        ..cubicTo(w * .28, h * .06, w * .64, h * .94, w * .96, h * .16),
      zari,
    );
    final leaf = Paint()..color = SilkColors.silk;
    c.drawPath(
      Path()
        ..moveTo(w * .28, h * .59)
        ..cubicTo(w * .04, h * .45, w * .13, h * .1, w * .38, h * .42)
        ..close(),
      leaf,
    );
    c.drawPath(
      Path()
        ..moveTo(w * .62, h * .52)
        ..cubicTo(w * .51, h * .03, w * .85, h * .04, w * .78, h * .42)
        ..close(),
      leaf,
    );
    c.drawPath(
      Path()
        ..moveTo(w * .28, h * .59)
        ..cubicTo(w * .04, h * .45, w * .13, h * .1, w * .38, h * .42)
        ..close(),
      zari,
    );
    c.drawPath(
      Path()
        ..moveTo(w * .62, h * .52)
        ..cubicTo(w * .51, h * .03, w * .85, h * .04, w * .78, h * .42)
        ..close(),
      zari,
    );
    c.drawRect(Rect.fromLTWH(0, h - 9, w, 9), Paint()..color = SilkColors.pink);
    c.drawLine(Offset(0, h - 9), Offset(w, h - 9), zari);
  }

  @override
  bool shouldRepaint(covariant GardenPainter old) => false;
}
