// The reading screens speak the language the parent picked. Hindi must never
// appear for anyone else. Marathi shares its script, so Marathi is checked
// word by word and every other language by script as well.
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_reading/api.dart';
import 'package:shared_reading/main.dart';
import 'package:shared_reading/reading_copy.dart';

import 'look_test.dart' show loadAppFonts;
import 'shell_test.dart'
    show ShellHarness, demoSource, demoWording, tapId, viewport;

final _devanagari = RegExp(r'[\u0900-\u0963\u0966-\u097f]+');
Set<String> wordsIn(Iterable<String> lines) => {
  for (final line in lines)
    for (final m in _devanagari.allMatches(line)) m.group(0)!,
};

/// Hindi lines that are not in [Say]: the error, the offline notice and the
/// lines on the opening screen.
const _otherHindi = [
  'अभी यह काम नहीं हुआ। फिर कोशिश करें।',
  'अपने बच्चे के साथ कहानी पढ़ें।',
  'इस प्रति में तैयार आवाज़ उपलब्ध है। आवाज़ उपलब्ध नहीं है। पाठ पढ़ें।',
  'केवल ऑफ़लाइन नमूना (लाइव कॉल नहीं)। इस काल्पनिक कहानी, अनूदित पाठ और से बनी '
      'हिन्दी आवाज़ की स्वतंत्र समीक्षा धाराप्रवाह बोलने वालों ने अभी नहीं की है। '
      'यह पढ़ने का मूल्यांकन नहीं है। अर्थ',
];

class Server {
  Server(this.parent);
  final ParentLanguage parent;
  bool failing = false;
  String phase = 'asking';
  late final api = ReadingApi(
    base: 'http://127.0.0.1/api',
    client: MockClient((request) async {
      final path = request.url.path;
      if (path.endsWith('/health')) {
        return http.Response(
          jsonEncode({
            'fixture_audio_available': false,
            'fixture_parent_languages': [
              for (final p in ParentLanguage.values) p.code,
            ],
          }),
          200,
        );
      }
      if (failing) return http.Response('', 503);
      if (request.method == 'DELETE') return http.Response('', 204);
      if (path.endsWith('/sessions')) phase = 'asking';
      if (path.endsWith('/events')) {
        phase = switch (jsonDecode(request.body)['kind']) {
          'question_played' => 'waiting',
          'answered' => 'revealed',
          _ => 'done',
        };
      }
      final wording = demoWording[parent.code]!.first;
      return http.Response(
        jsonEncode({
          'session_id': 's',
          'parent_lang': parent.code,
          'position': 1,
          'phase': phase,
          if (phase != 'done')
            'turn': {'turn_id': 't', 'question': wording[0], 'attempt': 0},
          if (phase == 'revealed')
            'reveal': {
              'evidence': wording[1],
              'source_quote': demoSource.first,
            },
        }),
        200,
        headers: {'content-type': 'application/json; charset=utf-8'},
      );
    }),
  );
}

/// Everything on the screen, drawn or spoken by a screen reader.
List<String> shown(WidgetTester t) {
  final lines = <String>[
    for (final r in t.renderObjectList<RenderParagraph>(
      find.byType(RichText, skipOffstage: false),
    ))
      r.text.toPlainText(),
  ];
  void walk(SemanticsNode node) {
    lines.addAll([node.label, node.value, node.hint, node.tooltip]);
    node.visitChildren((child) {
      walk(child);
      return true;
    });
  }

  walk(t.binding.renderViews.single.owner!.semanticsOwner!.rootSemanticsNode!);
  return lines;
}

/// A line may only break at a space, never inside a word.
void wholeWords(WidgetTester t, String where) {
  for (final r in t.renderObjectList<RenderParagraph>(find.byType(RichText))) {
    final text = r.text.toPlainText();
    final painter = TextPainter(
      text: r.text,
      textDirection: TextDirection.ltr,
      textScaler: r.textScaler,
    )..layout(maxWidth: r.constraints.maxWidth);
    for (int at = 0; at < text.length;) {
      final end = painter.getLineBoundary(TextPosition(offset: at)).end;
      if (end >= text.length || end <= at) break;
      expect(
        '${text[end - 1]}${text[end]}',
        contains(RegExp(r'[\s,/-]')),
        reason: '$where splits "$text" at $end',
      );
      at = text[end] == '\n' ? end + 1 : end;
    }
    painter.dispose();
  }
}

void main() {
  setUpAll(loadAppFonts);
  final marathi = wordsIn([
    for (final line in Say.values)
      line.others[ParentLanguage.marathi.index - 1] ?? '',
    for (final pair in demoWording['mr-IN']!) ...pair,
    ParentLanguage.marathi.draft,
    ParentLanguage.marathi.label,
  ]);
  final hindi = wordsIn([
    for (final line in Say.values) line.hindi,
    ParentLanguage.hindi.draft,
    ..._otherHindi,
  ]);

  void noHindi(Iterable<String> lines, ParentLanguage parent, String where) {
    final words = wordsIn(lines);
    if (parent != ParentLanguage.marathi) {
      expect(words, isEmpty, reason: '${parent.code}, $where');
    }
    // Words that Marathi and Hindi share are allowed only for Marathi.
    expect(
      words.intersection(hindi).difference(marathi),
      isEmpty,
      reason: '${parent.code}, $where',
    );
    if (parent == ParentLanguage.marathi) {
      expect(words.difference(marathi), isEmpty, reason: where);
    }
  }

  test('each line has one entry per language, in order, with English', () {
    final scripts = {
      ParentLanguage.tamil: RegExp(r'[\u0b80-\u0bff]'),
      ParentLanguage.telugu: RegExp(r'[\u0c00-\u0c7f]'),
      ParentLanguage.malayalam: RegExp(r'[\u0d00-\u0d7f]'),
      ParentLanguage.kannada: RegExp(r'[\u0c80-\u0cff]'),
      ParentLanguage.bengali: RegExp(r'[\u0980-\u09ff]'),
      ParentLanguage.marathi: _devanagari,
      ParentLanguage.gujarati: RegExp(r'[\u0a80-\u0aff]'),
      ParentLanguage.punjabi: RegExp(r'[\u0a00-\u0a7f]'),
      ParentLanguage.odia: RegExp(r'[\u0b00-\u0b7f]'),
    };
    for (final line in Say.values) {
      expect(line.others.length, 9, reason: line.name);
      for (final MapEntry(key: parent, value: script) in scripts.entries) {
        final own = line.others[parent.index - 1];
        expect(line.label(parent), endsWith(line.english));
        if (own == null) {
          expect(line.label(parent), line.english);
        } else {
          expect(own, matches(script), reason: '${line.name} ${parent.code}');
        }
        noHindi([line.label(parent), line.alone(parent)], parent, line.name);
      }
    }
  });

  for (final size in const [Size(360, 800), Size(390, 844)]) {
    for (final ui in ['English', 'हिन्दी', 'தமிழ்']) {
      testWidgets('choices say draft before Start, $ui at $size', (t) async {
        final semantics = t.ensureSemantics();
        viewport(t, size: size);
        final h = ShellHarness(multilingual: true);
        await t.pumpWidget(SametamShell(previewApi: h.api));
        await t.pumpAndSettle();
        await tapId(t, 'guest-preview');
        await tapId(t, 'nav-settings');
        await t.tap(find.text(ui).first);
        await t.pumpAndSettle();
        await tapId(t, 'nav-library');
        final note = t.getRect(find.byKey(const ValueKey('languages-draft')));
        final start = t.getRect(find.byKey(const ValueKey('start-story')));
        expect(note.top, greaterThanOrEqualTo(0));
        expect(note.bottom, lessThan(start.top));
        for (final parent in ParentLanguage.values) {
          expect(
            t.getSemantics(find.byKey(ValueKey('parent-${parent.code}'))).label,
            '${parent.englishName}, ${parent.nativeName}. Unchecked draft',
          );
        }
        semantics.dispose();
        h.api.dispose();
      });
    }
  }

  for (final parent in ParentLanguage.values) {
    for (final (name, size, scale) in [
      ('phone', const Size(390, 844), 1.0),
      ('large text', const Size(360, 800), 2.0),
      ('small phone, large text', const Size(320, 640), 2.0),
      ('tablet', const Size(820, 1180), 1.0),
    ]) {
      testWidgets('${parent.code} reading words, $name', (t) async {
        final semantics = t.ensureSemantics();
        viewport(t, size: size);
        t.platformDispatcher.textScaleFactorTestValue = scale;
        addTearDown(t.platformDispatcher.clearTextScaleFactorTestValue);
        final server = Server(parent);
        await t.pumpWidget(
          MaterialApp(
            home: ReadingHome(
              previewApi: server.api,
              parentLanguage: parent,
              onExit: () {},
            ),
          ),
        );
        await t.pumpAndSettle();

        void check(String where, List<Say> expected) {
          final lines = shown(t);
          for (final line in expected) {
            expect(
              lines,
              contains(line.label(parent)),
              reason: '${parent.code}, $where: ${line.name}',
            );
          }
          expect(
            lines.any((l) => l.contains('Unchecked draft')) ||
                where.startsWith('opening'),
            isTrue,
            reason: '$where has no draft label',
          );
          wholeWords(t, '${parent.code}, $where');
          if (parent != ParentLanguage.hindi) noHindi(lines, parent, where);
        }

        check('opening', [Say.sample, Say.backToPreview]);
        server.failing = true;
        await tapId(t, 'sample');
        expect(find.textContaining('Creation was not confirmed'), findsOne);
        check('opening error', [Say.sample]);
        server.failing = false;
        await tapId(t, 'sample');
        check('question', [Say.readQuestion, Say.noAudio]);
        server.failing = true;
        await tapId(t, 'text-fallback');
        expect(find.textContaining('Please try again'), findsOne);
        check('question error', [Say.readQuestion]);
        server.failing = false;
        await tapId(t, 'text-fallback');
        check('lift', [Say.lift, Say.skip]);
        server.failing = true;
        await tapId(t, 'answer-heard');
        expect(find.textContaining('Please try again'), findsOne);
        check('lift error', [Say.lift]);
        server.failing = false;
        await tapId(t, 'answer-heard');
        check('meaning', [Say.next, Say.again, Say.skip, Say.endSession]);
        expect(find.text(Say.storySays.alone(parent)), findsOne);
        server.failing = true;
        await tapId(t, 'end-session');
        expect(find.textContaining('Please try again'), findsOne);
        check('delete error', [Say.endSession]);
        server.failing = false;
        await tapId(t, 'next');
        check('ending', [Say.another]);
        expect(find.text(Say.finished.alone(parent)), findsOne);
        expect(t.takeException(), isNull);
        semantics.dispose();
        server.api.dispose();
      });
    }
  }
}
