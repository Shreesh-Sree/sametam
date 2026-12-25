import 'package:flutter_test/flutter_test.dart';
import 'package:shared_reading/api.dart';
void main(){test('pre-reveal parser discards accidental evidence',(){final reply=ReadingReply.fromJson({'session_id':'s','phase':'asking','position':1,'turn':{'turn_id':'t','question':'What happened?'},'reveal':{'evidence':'hidden'}});expect(reply.reveal,isNull);});test('reveal is available only at its stage',(){final reply=ReadingReply.fromJson({'session_id':'s','phase':'revealed','position':1,'turn':{'turn_id':'t'},'reveal':{'evidence':'source'}});expect(reply.reveal?['evidence'],'source');});}
