import 'dart:convert';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_reading/api.dart';

void main() {
  for (final kind in ['question_played','answered','skip','agree','read_again','not_sure']) {
    test('lost reply preserves event identity: $kind', () async {
      final ids=<String>[];
      final api=ReadingApi(base:'http://example.test',client:MockClient((request) async {
        final event=jsonDecode(request.body);
        ids.add(event['event_id'] as String);
        if(ids.length==1)throw http.ClientException('lost reply');
        return http.Response(jsonEncode({'session_id':'s','phase':'waiting','position':1,'turn':{'turn_id':'t'}}),200);
      }));
      final reply=ReadingReply.fromJson({'session_id':'s','phase':'asking','position':1,'turn':{'turn_id':'t'}});
      expect((await api.event(reply,kind)).phase,'waiting');
      expect(ids.length,2);
      expect(ids.first,ids.last);
      api.dispose();
    });
  }
  test('conflict recovers server state', () async {
    final api=ReadingApi(base:'http://example.test',client:MockClient((req) async {
      if(req.method=='POST')return http.Response('{}',409);
      return http.Response(jsonEncode({'session_id':'s','phase':'revealed','position':1,'turn':{'turn_id':'t'},'reveal':{'evidence':'source'}}),200);
    }));
    final reply=ReadingReply.fromJson({'session_id':'s','phase':'waiting','position':1,'turn':{'turn_id':'t'}});
    expect((await api.event(reply,'answered')).phase,'revealed');
    api.dispose();
  });
}
