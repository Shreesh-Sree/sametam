import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_reading/api.dart';
import 'package:shared_reading/main.dart';

class ShellHarness {
  ShellHarness({this.auth = false, this.failDelete = false});
  final bool auth, failDelete;
  final requests = <String>[];
  Map<String, dynamic>? fixture;
  int deletes = 0;
  String phase = 'asking';
  late final api = ReadingApi(
    base: 'http://127.0.0.1/api',
    client: MockClient((request) async {
      final path = request.url.path;
      requests.add('${request.method} $path');
      if (path.endsWith('/health'))
        return http.Response(
          jsonEncode({
            'auth_enabled': auth,
            'auth_provider': auth ? 'google' : null,
            'fixture_audio_available': false,
          }),
          200,
        );
      if (request.method == 'DELETE') {
        deletes++;
        return http.Response('', failDelete && deletes == 1 ? 502 : 204);
      }
      if (path.endsWith('/sessions')) {
        fixture = jsonDecode(request.body);
        phase = 'asking';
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
            phase = 'done';
            break;
        }
      }
      return http.Response(
        jsonEncode({
          'session_id': 'guest',
          'position': 1,
          'phase': phase,
          if (phase != 'done')
            'turn': {
              'turn_id': 'turn-1',
              'question': 'मीना ने कितने बीज बोए?',
              'attempt': 0,
            },
          if (phase == 'revealed')
            'reveal': {
              'evidence': 'मीना ने तीन बीज बोए।',
              'source_quote': 'மீனா மூன்று விதைகளை நட்டாள்.',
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
      expect(find.text('Text-only copy · audio unavailable'), findsOneWidget);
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
    'interface language is localized independently of source/listening pair',
    (t) async {
      viewport(t);
      final h = ShellHarness();
      await t.pumpWidget(SametamShell(previewApi: h.api));
      await t.pumpAndSettle();
      await tapId(t, 'interface-hindi');
      expect(find.text('Google से जारी रखें'), findsOneWidget);
      await tapId(t, 'guest-preview');
      expect(find.text('मुख्य पृष्ठ'), findsOneWidget);
      await tapId(t, 'nav-settings');
      expect(find.text('ऐप की भाषा'), findsOneWidget);
      await tapId(t, 'interface-tamil');
      expect(find.text('செயலியின் மொழி'), findsOneWidget);
      expect(find.text('கதையின் மொழி'), findsOneWidget);
      expect(find.text('பெற்றோர் கேட்கும் மொழி'), findsOneWidget);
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
        92,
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
