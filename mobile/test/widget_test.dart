import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_reading/api.dart';
import 'package:shared_reading/main.dart';

ReadingApi previewApi(bool audio, List<String> requests) {
  var phase='asking', position=1;
  return ReadingApi(base:'http://127.0.0.1/api',client:MockClient((request) async {
    final path=request.url.path;
    requests.add(path);
    if(path.endsWith('/health'))return http.Response(jsonEncode({'fixture_audio_available':audio}),200);
    if(path.endsWith('/events')){
      switch(jsonDecode(request.body)['kind']){
        case 'question_played': phase='waiting'; break;
        case 'answered': phase='revealed'; break;
        case 'agree': if(position==3){phase='done';} else {position++;phase='asking';} break;
      }
    }
    return http.Response(jsonEncode({'session_id':'guest','position':position, 'phase':phase,
      if(phase!='done') 'turn':{'turn_id':'turn-$position','question':'सवाल $position','attempt':0},
      if(phase=='revealed') 'reveal':{'evidence':'उत्तर $position','source_quote':'தமிழ் $position'},
    }),200,headers:{'content-type':'application/json; charset=utf-8'});
  }));
}
Future<void> tapText(WidgetTester tester,String text)async{
  final target=find.text(text);
  await tester.ensureVisible(target);
  await tester.tap(target);
  await tester.pumpAndSettle();
}
void main() {
  testWidgets('landing screen offers sample without photo or access code', (tester) async {
    final api=previewApi(false,[]);
    await tester.pumpWidget(ReadingApp(previewApi:api));
    await tester.pumpAndSettle();
    expect(find.textContaining("No speech clips in this copy"),findsOneWidget);
    expect(find.text('नमूना कहानी · Try a sample'), findsOneWidget);
    expect(find.text('Private pilot access code'), findsNothing);
    expect(find.textContaining('Photograph page'), findsNothing);
    expect(find.textContaining('Choose page'), findsNothing);
    expect(find.textContaining('not been independently reviewed'), findsOneWidget);
    expect(find.textContaining('AI से बनी हिन्दी आवाज़'), findsOneWidget);
    expect(find.textContaining('स्वतंत्र समीक्षा'), findsOneWidget);
    expect(find.textContaining('यह पढ़ने का मूल्यांकन नहीं है।'), findsOneWidget);
    expect(find.text('Different languages.\nOne story.'), findsOneWidget);
    api.dispose();
  });

  testWidgets('zero clips completes all three text turns without audio requests', (tester) async {
    final requests=<String>[];
    final api=previewApi(false,requests);
    await tester.pumpWidget(ReadingApp(previewApi:api));
    await tapText(tester,'नमूना कहानी · Try a sample');
    for(var turn=1;turn<=3;turn++){
      expect(find.text('सवाल $turn'),findsOneWidget);
      expect(find.textContaining('Audio is unavailable in this copy'),findsOneWidget);
      expect(find.textContaining('इस प्रति में ऑडियो उपलब्ध नहीं है'),findsOneWidget);
      expect(find.text('सवाल सुनें · Listen to question'),findsNothing);
      expect(find.text('தமிழ் $turn'),findsNothing);
      await tapText(tester,'मैंने सवाल पढ़ लिया · I read the question');
      await tapText(tester,'जवाब सुन लिया · Reveal the page');
      expect(find.text('தமிழ் $turn'),findsOneWidget);
      expect(find.text('पन्ना सुनें · Hear the page'),findsNothing);
      await tapText(tester,'आगे बढ़ें · Continue together');
    }
    expect(find.textContaining('You read together today.'),findsOneWidget);
    expect(requests.where((p)=>p.contains('/audio/')),isEmpty);
    api.dispose();
  });
  testWidgets('complete private audio set offers playback controls', (tester) async {
    final api=previewApi(true,[]);
    await tester.pumpWidget(ReadingApp(previewApi:api));
    await tester.pumpAndSettle();
    expect(find.textContaining('Prepared speech is available in this copy'),findsOneWidget);
    expect(find.textContaining('No speech clips in this copy'),findsNothing);
    await tapText(tester,'नमूना कहानी · Try a sample');
    expect(find.text('सवाल सुनें · Listen to question'),findsOneWidget);
    expect(find.textContaining('Audio is unavailable in this copy'),findsNothing);
    await tapText(tester,'मैंने सवाल पढ़ लिया · I read the question');
    await tapText(tester,'जवाब सुन लिया · Reveal the page');
    expect(find.text('पन्ना सुनें · Hear the page'),findsOneWidget);
    api.dispose();
  });
}
