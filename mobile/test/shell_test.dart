import 'dart:async';

import 'package:flutter/services.dart';

import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_reading/api.dart';
import 'package:shared_reading/design/components.dart';
import 'package:shared_reading/main.dart';
import 'package:shared_reading/parent_fonts.dart';

const demoSource = [
  'மீனா மூன்று விதைகளை நட்டாள்.',
  'மழைக்குப் பிறகு மீனா செடிகளுக்குத் தண்ணீர் ஊற்றவில்லை.',
  'மீனா தன் நண்பன் அருணுடன் செடிகளைப் பகிர்ந்தாள்.',
];
const demoWording = {
  'hi-IN': [
    ['मीना ने कितने बीज बोए?', 'मीना ने तीन बीज बोए।'],
    [
      'बारिश के बाद मीना ने क्या नहीं किया?',
      'बारिश के बाद मीना ने पौधों को पानी नहीं दिया।',
    ],
    [
      'मीना ने किसके साथ पौधे बाँटे?',
      'मीना ने अपने दोस्त अरुण के साथ पौधे बाँटे।',
    ],
  ],
  'ta-IN': [
    ['மீனா எத்தனை விதைகளை நட்டாள்?', 'மீனா மூன்று விதைகளை நட்டாள்.'],
    [
      'மழைக்குப் பிறகு மீனா என்ன செய்யவில்லை?',
      'மழைக்குப் பிறகு மீனா செடிகளுக்குத் தண்ணீர் ஊற்றவில்லை.',
    ],
    [
      'மீனா யாருடன் செடிகளைப் பகிர்ந்தாள்?',
      'மீனா தன் நண்பன் அருணுடன் செடிகளைப் பகிர்ந்தாள்.',
    ],
  ],
  'te-IN': [
    ['మీనా ఎన్ని విత్తనాలు నాటింది?', 'మీనా మూడు విత్తనాలు నాటింది.'],
    [
      'వర్షం తర్వాత మీనా ఏమి చేయలేదు?',
      'వర్షం తర్వాత మీనా మొక్కలకు నీళ్లు పోయలేదు.',
    ],
    [
      'మీనా ఎవరితో మొక్కలను పంచుకుంది?',
      'మీనా తన స్నేహితుడు అరుణ్‌తో మొక్కలను పంచుకుంది.',
    ],
  ],
  'ml-IN': [
    ['മീന എത്ര വിത്തുകൾ നട്ടു?', 'മീന മൂന്ന് വിത്തുകൾ നട്ടു.'],
    [
      'മഴയ്ക്കുശേഷം മീന എന്താണ് ചെയ്യാതിരുന്നത്?',
      'മഴയ്ക്കുശേഷം മീന ചെടികൾക്ക് വെള്ളം ഒഴിച്ചില്ല.',
    ],
    [
      'മീന ആരുമായാണ് ചെടികൾ പങ്കിട്ടത്?',
      'മീന തന്റെ സുഹൃത്ത് അരുണുമായി ചെടികൾ പങ്കിട്ടു.',
    ],
  ],
  'kn-IN': [
    ['ಮೀನಾ ಎಷ್ಟು ಬೀಜಗಳನ್ನು ನೆಟ್ಟಳು?', 'ಮೀನಾ ಮೂರು ಬೀಜಗಳನ್ನು ನೆಟ್ಟಳು.'],
    ['ಮಳೆಯ ನಂತರ ಮೀನಾ ಏನು ಮಾಡಲಿಲ್ಲ?', 'ಮಳೆಯ ನಂತರ ಮೀನಾ ಗಿಡಗಳಿಗೆ ನೀರು ಹಾಕಲಿಲ್ಲ.'],
    [
      'ಮೀನಾ ಯಾರೊಂದಿಗೆ ಗಿಡಗಳನ್ನು ಹಂಚಿಕೊಂಡಳು?',
      'ಮೀನಾ ತನ್ನ ಗೆಳೆಯ ಅರುಣ್ ಜೊತೆ ಗಿಡಗಳನ್ನು ಹಂಚಿಕೊಂಡಳು.',
    ],
  ],
  'bn-IN': [
    ["মীনা কতটি বীজ রোপণ করেছিল?", "মীনা তিনটি বীজ রোপণ করেছিল।"],
    ["বৃষ্টির পরে মীনা কী করেনি?", "বৃষ্টির পরে মীনা গাছগুলিতে জল দেয়নি।"],
    [
      "মীনা কার সঙ্গে গাছগুলি ভাগ করে নিয়েছিল?",
      "মীনা তার বন্ধু অরুণের সঙ্গে গাছগুলি ভাগ করে নিয়েছিল।",
    ],
  ],
  'mr-IN': [
    ["मीनाने किती बिया लावल्या?", "मीनाने तीन बिया लावल्या."],
    [
      "पाऊस पडल्यानंतर मीनाने काय केले नाही?",
      "पाऊस पडल्यानंतर मीनाने रोपांना पाणी घातले नाही.",
    ],
    [
      "मीनाने कोणासोबत रोपे वाटून घेतली?",
      "मीनाने तिचा मित्र अरुण याच्यासोबत रोपे वाटून घेतली.",
    ],
  ],
  'gu-IN': [
    ["મીનાએ કેટલાં બીજ વાવ્યાં?", "મીનાએ ત્રણ બીજ વાવ્યાં."],
    [
      "વરસાદ પછી મીનાએ શું ન કર્યું?",
      "વરસાદ પછી મીનાએ છોડને પાણી આપ્યું નહીં.",
    ],
    [
      "મીનાએ કોની સાથે છોડ વહેંચ્યા?",
      "મીનાએ તેના મિત્ર અરુણ સાથે છોડ વહેંચ્યા.",
    ],
  ],
  'pa-IN': [
    ["ਮੀਨਾ ਨੇ ਕਿੰਨੇ ਬੀਜ ਬੀਜੇ?", "ਮੀਨਾ ਨੇ ਤਿੰਨ ਬੀਜ ਬੀਜੇ।"],
    [
      "ਮੀਂਹ ਪੈਣ ਤੋਂ ਬਾਅਦ ਮੀਨਾ ਨੇ ਕੀ ਨਹੀਂ ਕੀਤਾ?",
      "ਮੀਂਹ ਪੈਣ ਤੋਂ ਬਾਅਦ ਮੀਨਾ ਨੇ ਪੌਦਿਆਂ ਨੂੰ ਪਾਣੀ ਨਹੀਂ ਦਿੱਤਾ।",
    ],
    ["ਮੀਨਾ ਨੇ ਕਿਸ ਨਾਲ ਪੌਦੇ ਵੰਡੇ?", "ਮੀਨਾ ਨੇ ਆਪਣੇ ਦੋਸਤ ਅਰੁਣ ਨਾਲ ਪੌਦੇ ਵੰਡੇ।"],
  ],
  'or-IN': [
    ["ମୀନା କେତୋଟି ମଞ୍ଜି ପୋତିଲା?", "ମୀନା ତିନୋଟି ମଞ୍ଜି ପୋତିଲା।"],
    [
      "ବର୍ଷା ପରେ ମୀନା କ’ଣ କଲା ନାହିଁ?",
      "ବର୍ଷା ପରେ ମୀନା ଗଛଗୁଡ଼ିକୁ ପାଣି ଦେଲା ନାହିଁ।",
    ],
    [
      "ମୀନା କାହା ସହିତ ଗଛଗୁଡ଼ିକ ବାଣ୍ଟିଲା?",
      "ମୀନା ତା’ର ବନ୍ଧୁ ଅରୁଣ ସହିତ ଗଛଗୁଡ଼ିକ ବାଣ୍ଟିଲା।",
    ],
  ],
};

class ShellHarness {
  ShellHarness({
    this.auth = false,
    this.failDelete = false,
    this.multilingual = false,
    this.healthFailures = 0,
  });
  final bool auth, failDelete, multilingual;
  final int healthFailures;
  int healthCalls = 0;
  int position = 1;
  final requests = <String>[];
  Map<String, dynamic>? fixture;
  int deletes = 0;
  String phase = 'asking';
  late final api = ReadingApi(
    base: 'http://127.0.0.1/api',
    client: MockClient((request) async {
      final path = request.url.path;
      requests.add('${request.method} $path');
      if (path.endsWith('/health')) {
        if (++healthCalls <= healthFailures) return http.Response('', 503);
        return http.Response(
          jsonEncode({
            'auth_enabled': auth,
            'auth_provider': auth ? 'google' : null,
            'fixture_audio_available': false,
            if (multilingual)
              'fixture_parent_languages': ParentLanguage.values
                  .map((p) => p.code)
                  .toList(),
          }),
          200,
        );
      }
      if (request.method == 'DELETE') {
        deletes++;
        return http.Response('', failDelete && deletes == 1 ? 502 : 204);
      }
      if (path.endsWith('/sessions')) {
        fixture = jsonDecode(request.body);
        phase = 'asking';
        position = 1;
      }
      if (path.endsWith('/events')) {
        switch (jsonDecode(request.body)['kind']) {
          case 'question_played':
            phase = 'waiting';
            break;
          case 'answered':
            phase = 'revealed';
            break;
          case 'agree':
            if (multilingual && position < 3) {
              position++;
              phase = 'asking';
            } else {
              phase = 'done';
            }
            break;
        }
      }
      final lang = fixture?['parent_lang'] ?? 'hi-IN';
      final wording = demoWording[lang]!;
      return http.Response(
        jsonEncode({
          'session_id': 'guest',
          'parent_lang': lang,
          'position': position,
          'phase': phase,
          if (phase != 'done')
            'turn': {
              'turn_id': 'turn-$position',
              'question': wording[position - 1][0],
              'attempt': 0,
            },
          if (phase == 'revealed')
            'reveal': {
              'evidence': wording[position - 1][1],
              'source_quote': demoSource[position - 1],
            },
        }),
        200,
        headers: {'content-type': 'application/json; charset=utf-8'},
      );
    }),
  );
}

Future<void> tapText(WidgetTester tester, String label) async {
  final target = find.text(label);
  await Scrollable.ensureVisible(tester.element(target), alignment: .5);
  await tester.pumpAndSettle();
  await tester.tap(target);
  await tester.pumpAndSettle();
}

Future<void> tapId(WidgetTester tester, String id) async {
  final target = find.byKey(ValueKey(id));
  await Scrollable.ensureVisible(tester.element(target), alignment: .5);
  await tester.pumpAndSettle();
  await tester.tap(target);
  await tester.pumpAndSettle();
}

void viewport(WidgetTester t, {Size size = const Size(390, 844)}) {
  t.view.physicalSize = size;
  t.view.devicePixelRatio = 1;
  addTearDown(t.view.resetPhysicalSize);
  addTearDown(t.view.resetDevicePixelRatio);
}

Future<void> openReading(WidgetTester t) async {
  await tapId(t, 'guest-preview');
  await tapId(t, 'open-library');
  await tapId(t, 'start-story');
}

void main() {
  WidgetController.hitTestWarningShouldBeFatal = true;
  testWidgets(
    'login-first, no credential collection, configured server cannot fake Google client',
    (t) async {
      viewport(t);
      final h = ShellHarness(auth: true);
      await t.pumpWidget(SametamShell(previewApi: h.api));
      await t.pumpAndSettle();
      expect(find.textContaining('Sign-in server configured'), findsOneWidget);
      final google = t.widget<FilledButton>(
        find
            .ancestor(
              of: find.text('Continue with Google'),
              matching: find.byType(FilledButton),
            )
            .first,
      );
      expect(google.onPressed, isNull);
      expect(find.text('Explore guest preview'), findsOneWidget);
      expect(h.requests.where((p) => p.contains('/auth/')), isEmpty);
      expect(find.byType(TextField), findsNothing);
      h.api.dispose();
    },
  );
  testWidgets(
    'guest library has exactly one real fixture, no fabricated photo/live controls or count hints',
    (t) async {
      viewport(t);
      final h = ShellHarness();
      await t.pumpWidget(SametamShell(previewApi: h.api));
      await t.pumpAndSettle();
      expect(
        find.textContaining('Google sign-in is unavailable'),
        findsOneWidget,
      );
      // No dead sign-in button where sign-in isn't set up.
      expect(find.text('Continue with Google'), findsNothing);
      await tapId(t, 'guest-preview');
      expect(find.text('GUEST PREVIEW'), findsOneWidget);
      await tapId(t, 'open-library');
      expect(find.text('One prepared story'), findsOneWidget);
      expect(find.text('Meena’s garden'), findsOneWidget);
      expect(find.textContaining('reading moments'), findsNothing);
      expect(find.text('Tamil · தமிழ்'), findsOneWidget);
      expect(find.text('Hindi · हिन्दी'), findsOneWidget);
      expect(find.text('Text-only copy · audio unavailable'), findsOneWidget);
      expect(find.textContaining('Photograph page'), findsNothing);
      expect(find.textContaining('Upload'), findsNothing);
      expect(h.requests.where((p) => p.contains('/sessions')), isEmpty);
      h.api.dispose();
    },
  );
  testWidgets(
    'transient health failure is visible and retry restores all ten draft languages',
    (t) async {
      viewport(t);
      final h = ShellHarness(multilingual: true, healthFailures: 1);
      await t.pumpWidget(SametamShell(previewApi: h.api));
      await t.pumpAndSettle();
      expect(h.healthCalls, 1);
      await tapId(t, 'guest-preview');
      await tapId(t, 'open-library');
      expect(find.byKey(const ValueKey('parent-hi-IN')), findsNothing);
      expect(
        find.text('Could not check available reading languages. Please retry.'),
        findsOneWidget,
      );
      final start = find.descendant(
        of: find.byKey(const ValueKey('start-story')),
        matching: find.byType(FilledButton),
      );
      expect(t.widget<FilledButton>(start).onPressed, isNull);
      expect(h.fixture, isNull);
      await tapId(t, 'retry-capabilities');
      expect(h.healthCalls, 2);
      expect(find.byKey(const ValueKey('retry-capabilities')), findsNothing);
      for (final language in ParentLanguage.values) {
        expect(find.byKey(ValueKey('parent-${language.code}')), findsOneWidget);
      }
      await tapId(t, 'parent-ta-IN');
      await tapId(t, 'start-story');
      expect(h.fixture?['parent_lang'], 'ta-IN');
      expect(
        h.requests.where(
          (p) =>
              p.contains('/auth/') ||
              p.contains('/photo') ||
              p.contains('/audio/'),
        ),
        isEmpty,
      );
      await tapText(t, 'मैंने सवाल पढ़ लिया · I read the question');
      await tapText(t, 'साथ में उठाएँ / Lift together');
      expect(find.text('மீனா மூன்று விதைகளை நட்டாள்.'), findsNWidgets(2));
      await tapText(t, 'समाप्त करें और मिटाएँ · End and delete session');
      expect(h.deletes, 1);
      expect(t.takeException(), isNull);
      h.api.dispose();
    },
  );
  testWidgets(
    'interface language is localized independently of source/listening pair',
    (t) async {
      viewport(t);
      final h = ShellHarness();
      await t.pumpWidget(SametamShell(previewApi: h.api));
      await t.pumpAndSettle();
      await tapId(t, 'interface-hindi');
      expect(find.text('अतिथि पूर्वावलोकन देखें'), findsOneWidget);
      await tapId(t, 'guest-preview');
      expect(find.text('मुख्य पृष्ठ'), findsOneWidget);
      await tapId(t, 'nav-settings');
      expect(find.text('ऐप की भाषा'), findsOneWidget);
      await tapId(t, 'interface-tamil');
      expect(find.text('செயலியின் மொழி'), findsOneWidget);
      expect(find.text('கதையின் மொழி'), findsOneWidget);
      expect(find.text('பெற்றோர் படிக்கும் மொழி'), findsOneWidget);
      expect(find.text('இந்தி · हिन्दी'), findsOneWidget);
      await tapId(t, 'nav-library');
      expect(find.text('மீனாவின் தோட்டம்'), findsOneWidget);
      expect(find.textContaining('வாசிப்புத் தருணங்கள்'), findsNothing);
      await tapId(t, 'nav-settings');
      await tapId(t, 'interface-hindi');
      await tapId(t, 'nav-library');
      expect(find.text('मीना का बगीचा'), findsOneWidget);
      expect(find.textContaining('छोटे प्रसंग'), findsNothing);
      await tapId(t, 'start-story');
      expect(h.fixture, {
        'fixture_id': 'garden',
        'page_lang': 'ta-IN',
        'parent_lang': 'hi-IN',
      });
      expect(find.text('मीना ने कितने बीज बोए?'), findsOneWidget);
      h.api.dispose();
    },
  );
  testWidgets(
    'local font load pending blocks session; failure retains previous language and retry works',
    (t) async {
      viewport(t);
      final h = ShellHarness(multilingual: true);
      final pending = Completer<void>();
      int attempts = 0;
      await t.pumpWidget(
        SametamShell(
          previewApi: h.api,
          fontLoader: (parent) {
            if (parent != ParentLanguage.telugu) return Future.value();
            attempts++;
            return attempts == 1 ? pending.future : Future.value();
          },
        ),
      );
      await t.pumpAndSettle();
      await tapId(t, 'guest-preview');
      await tapId(t, 'open-library');
      final chip = find.byKey(const ValueKey('parent-te-IN'));
      await t.ensureVisible(chip);
      await t.tap(chip);
      await t.pump();
      expect(find.text('Loading the selected local script…'), findsOneWidget);
      final start = find.descendant(
        of: find.byKey(const ValueKey('start-story')),
        matching: find.byType(FilledButton),
      );
      expect(t.widget<FilledButton>(start).onPressed, isNull);
      expect(h.fixture, isNull);
      pending.completeError(StateError('missing local asset'));
      await t.pumpAndSettle();
      expect(
        find.textContaining('selected local font could not load'),
        findsOneWidget,
      );
      expect(t.widget<FilledButton>(start).onPressed, isNotNull);
      expect(h.fixture, isNull);
      await tapId(t, 'parent-te-IN');
      expect(attempts, 2);
      expect(
        find.textContaining('selected local font could not load'),
        findsNothing,
      );
      expect(t.widget<FilledButton>(start).onPressed, isNotNull);
      expect(find.text('తెలుగు · Unchecked draft'), findsOneWidget);
      h.api.dispose();
    },
  );
  testWidgets(
    'stalled font expires; previous choice remains usable and stale completion is ignored',
    (t) async {
      viewport(t);
      final h = ShellHarness(multilingual: true);
      final stalled = Completer<void>();
      var attempts = 0;
      await t.pumpWidget(
        SametamShell(
          previewApi: h.api,
          fontLoader: (parent) {
            if (parent == ParentLanguage.telugu && ++attempts == 1)
              return stalled.future;
            return Future.value();
          },
        ),
      );
      await t.pumpAndSettle();
      await tapId(t, 'guest-preview');
      await tapId(t, 'open-library');
      final chip = find.byKey(const ValueKey('parent-te-IN'));
      await t.ensureVisible(chip);
      await t.tap(chip);
      await t.pump();
      final start = find.descendant(
        of: find.byKey(const ValueKey('start-story')),
        matching: find.byType(FilledButton),
      );
      await t.pump(const Duration(seconds: 9));
      expect(t.widget<FilledButton>(start).onPressed, isNull);
      expect(h.fixture, isNull);
      await t.pump(const Duration(seconds: 1));
      await t.pumpAndSettle();
      expect(t.widget<FilledButton>(start).onPressed, isNotNull);
      expect(find.textContaining('previous loaded language'), findsOneWidget);
      expect(
        t
            .widget<LanguageTile>(find.byKey(const ValueKey('parent-hi-IN')))
            .selected,
        isTrue,
      );
      await tapId(t, 'parent-te-IN');
      expect(attempts, 2);
      await tapId(t, 'parent-ta-IN');
      stalled.complete();
      await t.pumpAndSettle();
      await tapId(t, 'start-story');
      expect(h.fixture?['parent_lang'], 'ta-IN');
      h.api.dispose();
    },
  );
  // Exercise the actual bundled font files, not Flutter's default Ahem font.
  group('real-font prepared question geometry', () {
    setUpAll(() async {
      final families = {
        'AnekLatin': 'anek_latin/AnekLatin.ttf',
        'AnekDevanagari': 'anek_devanagari/AnekDevanagari.ttf',
        'AnekTamil': 'anek_tamil/AnekTamil.ttf',
        'TiroDevanagariHindi': 'tiro_devanagarihindi/TiroDevanagariHindi.ttf',
        'TiroTamil': 'tiro_tamil/TiroTamil.ttf',
      };
      for (final entry in families.entries) {
        final loader = FontLoader(entry.key)
          ..addFont(rootBundle.load('fonts/${entry.value}'));
        await loader.load();
      }
      // Prime the same production registration cache before measuring. Actual
      // first-selection network/lazy behavior is exercised in Chromium.
      for (final parent in ParentLanguage.values) {
        await loadParentFont(parent);
      }
    });
    for (final size in [
      const Size(390, 844),
      const Size(360, 640),
      const Size(375, 667),
      const Size(412, 915),
      const Size(320, 568),
    ]) {
      for (final parent in ParentLanguage.values) {
        for (final scale in [1.0, 2.0]) {
          testWidgets(
            '${parent.code} three rendered questions at $size scale $scale',
            (t) async {
              viewport(t, size: size);
              t.platformDispatcher.textScaleFactorTestValue = scale;
              addTearDown(t.platformDispatcher.clearTextScaleFactorTestValue);
              final h = ShellHarness(multilingual: true);
              await t.pumpWidget(SametamShell(previewApi: h.api));
              await t.pumpAndSettle();
              await tapId(t, 'guest-preview');
              await tapId(t, 'open-library');
              await tapId(t, 'parent-${parent.code}');
              await tapId(t, 'start-story');
              void checkWholeWords(Finder f) {
                final box = t.getRect(f);
                final rendered = t.renderObject<RenderParagraph>(
                  find.descendant(of: f, matching: find.byType(RichText)),
                );
                final painter = TextPainter(
                  text: rendered.text,
                  textDirection: rendered.textDirection,
                  textScaler: rendered.textScaler,
                  textAlign: rendered.textAlign,
                  locale: rendered.locale,
                  strutStyle: rendered.strutStyle,
                  textWidthBasis: rendered.textWidthBasis,
                  textHeightBehavior: rendered.textHeightBehavior,
                )..layout(maxWidth: rendered.size.width);
                final q = t.widget<Text>(f).data!;
                int offset = 0;
                while (offset < q.length) {
                  final range = painter.getLineBoundary(
                    TextPosition(offset: offset),
                  );
                  expect(range.end, greaterThan(offset));
                  if (range.end < q.length) {
                    expect(
                      RegExp(r'\s').hasMatch(q[range.end]) ||
                          RegExp(r'\s').hasMatch(q[range.end - 1]),
                      isTrue,
                      reason: 'broken word: $q at ${range.end}',
                    );
                  }
                  offset = range.end;
                  while (offset < q.length && RegExp(r'\s').hasMatch(q[offset]))
                    offset++;
                }
                expect(painter.height, lessThanOrEqualTo(box.height + 1));
                painter.dispose();
              }

              for (int n = 0; n < 3; n++) {
                final f = find.byKey(const ValueKey('prepared-question'));
                final text = t.widget<Text>(f);
                expect(text.data, demoWording[parent.code]![n][0]);
                expect(find.text(parent.draft), findsOneWidget);
                final box = t.getRect(f);
                checkWholeWords(f);
                if (size.width >= 360 && scale < 1.3) {
                  expect(box.top, greaterThanOrEqualTo(0));
                  expect(box.bottom, lessThanOrEqualTo(size.height));
                  expect(
                    find.byKey(const ValueKey('scrollable-cloth')),
                    findsNothing,
                  );
                } else {
                  expect(
                    find.textContaining('Scroll for more'),
                    findsOneWidget,
                  );
                  await t.ensureVisible(f);
                  await t.pumpAndSettle();
                }
                expect(find.byKey(const ValueKey('source-line')), findsNothing);
                await tapText(t, 'मैंने सवाल पढ़ लिया · I read the question');
                await tapText(t, 'साथ में उठाएँ / Lift together');
                for (final key in ['source-line', 'meaning-line']) {
                  final line = find.descendant(
                    of: find.byKey(ValueKey(key)),
                    matching: find.byType(Text),
                  );
                  expect(line, findsOneWidget);
                  checkWholeWords(line);
                }
                expect(find.text(parent.draft), findsOneWidget);
                await tapText(t, 'आगे बढ़ें · Continue together');
              }
              await tapText(t, 'नई कहानी · Another story');
              expect(h.deletes, 1);
              expect(t.takeException(), isNull);
              h.api.dispose();
            },
          );
        }
      }
    }
  });
  for (final parent in ParentLanguage.values) {
    testWidgets(
      'prepared parent ${parent.code}: three real script turns, exact source, safe delete',
      (t) async {
        viewport(t);
        final h = ShellHarness(multilingual: true);
        await t.pumpWidget(SametamShell(previewApi: h.api));
        await t.pumpAndSettle();
        await tapId(t, 'guest-preview');
        await tapId(t, 'open-library');
        expect(find.byKey(const ValueKey('parent-as-IN')), findsNothing);
        await tapId(t, 'parent-${parent.code}');
        await tapId(t, 'start-story');
        expect(h.fixture, {
          'fixture_id': 'garden',
          'page_lang': 'ta-IN',
          'parent_lang': parent.code,
        });
        for (int i = 0; i < 3; i++) {
          final wording = demoWording[parent.code]![i];
          expect(find.text(wording[0]), findsOneWidget);
          expect(find.text(wording[1]), findsNothing);
          for (final quote in demoSource) {
            expect(find.text(quote), findsNothing);
          }
          expect(find.text('सवाल सुनें · Listen to question'), findsNothing);
          await tapText(t, 'मैंने सवाल पढ़ लिया · I read the question');
          expect(find.byKey(const ValueKey('source-line')), findsNothing);
          await tapText(t, 'साथ में उठाएँ / Lift together');
          expect(
            find.text(demoSource[i]),
            parent == ParentLanguage.tamil ? findsNWidgets(2) : findsOneWidget,
          );
          expect(
            find.text(wording[1]),
            parent == ParentLanguage.tamil ? findsNWidgets(2) : findsOneWidget,
          );
          for (int j = 0; j < 3; j++) {
            if (j != i) expect(find.text(demoSource[j]), findsNothing);
          }
          expect(find.text('पन्ना सुनें · Hear the page'), findsNothing);
          await tapText(t, 'आगे बढ़ें · Continue together');
        }
        await tapText(t, 'नई कहानी · Another story');
        expect(h.deletes, 1);
        expect(
          h.requests.where(
            (p) =>
                p.contains('/audio/') ||
                p.contains('/auth/') ||
                p.contains('/photo'),
          ),
          isEmpty,
        );
        expect(t.takeException(), isNull);
        h.api.dispose();
      },
    );
  }
  testWidgets(
    'guest session delete failure remains on silk core and retry exits safely',
    (t) async {
      viewport(t);
      final h = ShellHarness(failDelete: true);
      await t.pumpWidget(SametamShell(previewApi: h.api));
      await t.pumpAndSettle();
      await openReading(t);
      await tapText(t, 'मैंने सवाल पढ़ लिया · I read the question');
      await tapText(t, 'साथ में उठाएँ / Lift together');
      expect(find.text('மீனா மூன்று விதைகளை நட்டாள்.'), findsOneWidget);
      await tapText(t, 'समाप्त करें और मिटाएँ · End and delete session');
      expect(h.deletes, 1);
      expect(find.textContaining('Please try again.'), findsOneWidget);
      expect(find.byKey(const ValueKey('source-line')), findsOneWidget);
      await tapText(t, 'समाप्त करें और मिटाएँ · End and delete session');
      expect(h.deletes, 2);
      expect(find.text('GUEST PREVIEW'), findsOneWidget);
      expect(find.byKey(const ValueKey('source-line')), findsNothing);
      h.api.dispose();
    },
  );
  testWidgets(
    'settings large text and reduced motion carry into reading without changing fixture',
    (t) async {
      viewport(t);
      final h = ShellHarness();
      await t.pumpWidget(SametamShell(previewApi: h.api));
      await t.pumpAndSettle();
      await tapId(t, 'guest-preview');
      await tapId(t, 'nav-settings');
      await tapId(t, 'large-text');
      await tapId(t, 'reduce-motion');
      expect(
        MediaQuery.textScalerOf(t.element(find.text('Large text'))).scale(1),
        greaterThanOrEqualTo(1.15),
      );
      expect(
        MediaQuery.disableAnimationsOf(t.element(find.text('Reduce motion'))),
        isTrue,
      );
      await tapId(t, 'nav-library');
      await tapId(t, 'start-story');
      await tapText(t, 'मैंने सवाल पढ़ लिया · I read the question');
      await tapText(t, 'साथ में उठाएँ / Lift together');
      expect(
        t.getSize(find.byKey(const ValueKey('gathered-cloth'))).height,
        closeTo(92 * 1.15, .1),
      );
      expect(h.fixture?['page_lang'], 'ta-IN');
      expect(h.fixture?['parent_lang'], 'hi-IN');
      expect(t.takeException(), isNull);
      h.api.dispose();
    },
  );
  testWidgets('full guest shell preserves system 200% text and retry gate', (
    t,
  ) async {
    viewport(t);
    t.platformDispatcher.textScaleFactorTestValue = 2;
    addTearDown(t.platformDispatcher.clearTextScaleFactorTestValue);
    final h = ShellHarness(failDelete: true);
    await t.pumpWidget(SametamShell(previewApi: h.api));
    await t.pumpAndSettle();
    await openReading(t);
    final q = find.text('मीना ने कितने बीज बोए?');
    expect(find.byKey(const ValueKey('scrollable-cloth')), findsOneWidget);
    expect(MediaQuery.textScalerOf(t.element(q)).scale(1), 2);
    await Scrollable.ensureVisible(t.element(q), alignment: 0);
    await t.pumpAndSettle();
    expect(t.getRect(q).top, inInclusiveRange(-1.0, 844.0));
    await Scrollable.ensureVisible(t.element(q), alignment: 1);
    await t.pumpAndSettle();
    expect(t.getRect(q).bottom, inInclusiveRange(0.0, 845.0));
    expect(find.byKey(const ValueKey('source-line')), findsNothing);
    await tapText(t, 'मैंने सवाल पढ़ लिया · I read the question');
    await tapText(t, 'साथ में उठाएँ / Lift together');
    expect(find.text('மீனா மூன்று விதைகளை நட்டாள்.'), findsOneWidget);
    await tapText(t, 'आगे बढ़ें · Continue together');
    await tapText(t, 'नई कहानी · Another story');
    expect(h.deletes, 1);
    expect(find.textContaining('Please try again'), findsOneWidget);
    await tapText(t, 'नई कहानी · Another story');
    expect(h.deletes, 2);
    expect(find.byKey(const ValueKey('nav-home')), findsOneWidget);
    expect(t.takeException(), isNull);
    h.api.dispose();
  });
  testWidgets(
    'system back deletes active session instead of leaking hidden guest state',
    (t) async {
      viewport(t);
      final h = ShellHarness();
      await t.pumpWidget(SametamShell(previewApi: h.api));
      await t.pumpAndSettle();
      await openReading(t);
      await t.binding.handlePopRoute();
      await t.pumpAndSettle();
      expect(h.deletes, 1);
      expect(find.text('GUEST PREVIEW'), findsOneWidget);
      h.api.dispose();
    },
  );
  testWidgets('small and large shell navigation remains usable', (t) async {
    viewport(t, size: const Size(320, 568));
    final h = ShellHarness();
    await t.pumpWidget(SametamShell(previewApi: h.api));
    await t.pumpAndSettle();
    await tapId(t, 'guest-preview');
    await tapId(t, 'nav-settings');
    await tapId(t, 'large-text');
    await tapId(t, 'nav-library');
    await tapId(t, 'start-story');
    await tapText(t, 'मैंने सवाल पढ़ लिया · I read the question');
    await tapText(t, 'साथ में उठाएँ / Lift together');
    expect(find.byKey(const ValueKey('source-line')), findsOneWidget);
    await tapText(t, 'समाप्त करें और मिटाएँ · End and delete session');
    expect(h.deletes, 1);
    expect(t.takeException(), isNull);
    t.view.physicalSize = const Size(768, 1024);
    await t.pumpAndSettle();
    await tapId(t, 'nav-library');
    expect(find.text('Meena’s garden'), findsOneWidget);
    expect(t.takeException(), isNull);
    h.api.dispose();
  });
}
