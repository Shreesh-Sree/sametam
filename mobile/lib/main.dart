import 'dart:async';
import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'api.dart';

const brand = String.fromEnvironment('APP_NAME', defaultValue: 'Sametam');
const ink = Color(0xff243529), paper = Color(0xfffaf5ea), accent = Color(0xffa64c32);
void main() {
  WidgetsFlutterBinding.ensureInitialized();
  if (kIsWeb) WidgetsBinding.instance.ensureSemantics();
  runApp(const ReadingApp());
}
class ReadingApp extends StatelessWidget {
  const ReadingApp({super.key,this.previewApi});
  final ReadingApi? previewApi;
  @override Widget build(BuildContext context)=>MaterialApp(
      title: brand, debugShowCheckedModeBanner:false,
      theme:ThemeData(useMaterial3:true,colorScheme:ColorScheme.fromSeed(seedColor:ink,brightness:Brightness.light),
        scaffoldBackgroundColor:paper, fontFamily:'NotoSans',fontFamilyFallback:const ['NotoSansDevanagari','NotoSansTamil'],
        filledButtonTheme:FilledButtonThemeData(style:FilledButton.styleFrom(minimumSize:const Size.fromHeight(64),shape:RoundedRectangleBorder(borderRadius:BorderRadius.circular(24))))),
      home: ReadingHome(previewApi:previewApi));
}
class ReadingHome extends StatefulWidget {const ReadingHome({super.key,this.previewApi}); final ReadingApi? previewApi; @override State<ReadingHome> createState()=>_ReadingHomeState();}
class _ReadingHomeState extends State<ReadingHome> {
  late final ReadingApi api;
  final player=AudioPlayer();
  ReadingReply? session;
  bool busy=false, audioAvailable=false;
  bool? previewHasAudio;
  String? error;
  @override void initState(){super.initState();api=widget.previewApi??ReadingApi(base:const String.fromEnvironment('API_BASE',defaultValue:'' ).isNotEmpty?const String.fromEnvironment('API_BASE'):kIsWeb?'${Uri.base.origin}/api':'http://10.0.2.2:8080'); unawaited(checkPreviewAudio());}
  Future<void> checkPreviewAudio() async { final available=await api.fixtureAudioAvailable(); if(mounted)setState(()=>previewHasAudio=available); }
  @override void dispose(){player.dispose();if(widget.previewApi==null)api.dispose();super.dispose();}
  Future<void> action(Future<void> Function() task) async {
    if(busy)return;setState((){busy=true;error=null;});
    try{await task();}catch(_){if(mounted)setState(()=>error='अभी यह काम नहीं हुआ। फिर कोशिश करें। / Please try again.');}
    finally{if(mounted)setState(()=>busy=false);}
  }
  Future<void> startFixture()=>action(()async{final hasAudio=await api.fixtureAudioAvailable();final value=await api.fixture();if(mounted)setState((){session=value;audioAvailable=hasAudio;previewHasAudio=hasAudio;});});
  Future<void> move(String kind)=>action(()async{final old=session;if(old==null)return;final value=await api.event(old,kind);if(mounted)setState(()=>session=value);});
  Future<void> listen(String kind)=>action(()async {
    final old=session;if(old==null||!audioAvailable)return;
    final bytes=await api.audio(old,kind);
    await player.stop();
    final completed=player.onPlayerComplete.first.timeout(const Duration(seconds:60));
    await player.play(BytesSource(bytes,mimeType:'audio/wav'));
    await completed;
    if(kind=='question'&&old.phase=='asking'){
      final value=await api.event(old,'question_played');
      if(mounted)setState(()=>session=value);
    }
  });
  Future<void> finish()=>action(()async{final old=session;if(old!=null)await api.delete(old);if(audioAvailable)await player.stop();if(mounted)setState(()=>session=null);});
  Widget button(String id,String label,IconData icon,VoidCallback? handler,{bool secondary=false})=>Semantics(identifier:id,button:true,label:label,child:secondary?OutlinedButton.icon(onPressed:busy?null:handler,icon:Icon(icon,size:27),label:Text(label),style:OutlinedButton.styleFrom(minimumSize:const Size.fromHeight(60),shape:RoundedRectangleBorder(borderRadius:BorderRadius.circular(22)))):FilledButton.icon(onPressed:busy?null:handler,icon:Icon(icon,size:27),label:Text(label)));
  Widget intro()=>Column(crossAxisAlignment:CrossAxisAlignment.stretch,children:[
    const SizedBox(height:12),const Icon(Icons.auto_stories_rounded,size:76,color:ink),
    const SizedBox(height:20),Text('Different languages.\nOne story.',textAlign:TextAlign.center,style:Theme.of(context).textTheme.headlineLarge?.copyWith(color:ink,fontWeight:FontWeight.w700)),
    const SizedBox(height:14),const Text('अपने बच्चे के साथ कहानी पढ़ें।\nRead together, in your own language.',textAlign:TextAlign.center,style:TextStyle(fontSize:19,color:ink)),
    const SizedBox(height:27),button('sample','नमूना कहानी · Try a sample',Icons.play_arrow_rounded,startFixture),
    const SizedBox(height:18),const Text('Guest preview only. No sign-in, microphone or photo uploads. You decide together.',textAlign:TextAlign.center,style:TextStyle(color:ink)),const SizedBox(height:8),Text(previewHasAudio==true?'Prepared speech is available in this copy. / इस प्रति में तैयार आवाज़ उपलब्ध है।':previewHasAudio==false?'No speech clips in this copy. Read by text. / इस प्रति में आवाज़ उपलब्ध नहीं है। पाठ पढ़ें।':'Read the story by text. / कहानी का पाठ पढ़ें।',textAlign:TextAlign.center,style:const TextStyle(color:ink)),const SizedBox(height:16),const Text('Offline sample only (no live AI calls). The synthetic story, translated wording and generated Hindi speech have not been independently reviewed by fluent speakers. Not a reading assessment.',textAlign:TextAlign.center,style:TextStyle(fontSize:13,color:ink)),const SizedBox(height:8),const Text('केवल ऑफ़लाइन नमूना (लाइव AI कॉल नहीं)। इस काल्पनिक कहानी, अनूदित पाठ और AI से बनी हिन्दी आवाज़ की स्वतंत्र समीक्षा धाराप्रवाह हिन्दी और तमिल बोलने वालों ने अभी नहीं की है। यह पढ़ने का मूल्यांकन नहीं है।',textAlign:TextAlign.center,style:TextStyle(fontSize:13,color:ink))]);
  Widget turn(ReadingReply value){
    if(value.phase=='done')return Column(children:[const Icon(Icons.favorite_rounded,size:80,color:accent),const SizedBox(height:20),const Text('आज की कहानी पूरी हुई।\nYou read together today.',textAlign:TextAlign.center,style:TextStyle(fontSize:27,fontWeight:FontWeight.bold)),const SizedBox(height:25),button('finish','नई कहानी · Another story',Icons.auto_stories,finish)]);
    final asking=value.phase=='asking', waiting=value.phase=='waiting';
    return Column(crossAxisAlignment:CrossAxisAlignment.stretch,children:[
      Text('STORY TIME · ${value.position}',style:const TextStyle(color:accent,letterSpacing:2,fontWeight:FontWeight.w600)),const SizedBox(height:18),
      Container(padding:const EdgeInsets.all(25),decoration:BoxDecoration(color:Colors.white,borderRadius:BorderRadius.circular(30)),child:Column(children:[Icon(waiting?Icons.hearing:Icons.record_voice_over_rounded,size:64,color:ink),const SizedBox(height:20),Text(value.turn?['question']??'',style:const TextStyle(fontSize:27,height:1.5,fontWeight:FontWeight.w600),textAlign:TextAlign.center)])),
      const SizedBox(height:20),if(audioAvailable)button('listen-question','सवाल सुनें · Listen to question',Icons.volume_up,()=>listen('question'))else const Text('इस प्रति में ऑडियो उपलब्ध नहीं है। सवाल और कहानी का पाठ पढ़ें। / Audio is unavailable in this copy. Read the question and page text.',textAlign:TextAlign.center,style:TextStyle(fontSize:14,color:ink)),
      if(asking) ...[const SizedBox(height:12),button('text-fallback','मैंने सवाल पढ़ लिया · I read the question',Icons.visibility,()=>move('question_played'),secondary:true)],
      if(waiting) ...[const SizedBox(height:16),const Text('बच्चे का जवाब सुनें।\nListen to your child, then reveal the page.',style:TextStyle(fontSize:20),textAlign:TextAlign.center),const SizedBox(height:12),button('answer-heard','जवाब सुन लिया · Reveal the page',Icons.arrow_forward_rounded,()=>move('answered'))],
      if(value.phase=='revealed') ...[const SizedBox(height:18),Container(padding:const EdgeInsets.all(24),decoration:BoxDecoration(color:const Color(0xffe3eadb),borderRadius:BorderRadius.circular(26)),child:Column(children:[const Text('कहानी क्या कहती है · From the page',style:TextStyle(fontWeight:FontWeight.bold,color:ink)),const SizedBox(height:12),Text(value.reveal?['evidence']??'',textAlign:TextAlign.center,style:const TextStyle(fontSize:24,color:ink)),const SizedBox(height:12),Text(value.reveal?['source_quote']??'',textAlign:TextAlign.center)])),if(audioAvailable)...[const SizedBox(height:16),button('listen-page','पन्ना सुनें · Hear the page',Icons.volume_up,()=>listen('evidence'))],const SizedBox(height:12),button('next','आगे बढ़ें · Continue together',Icons.arrow_forward,()=>move('agree')),const SizedBox(height:12),if(value.turn?['attempt']==0)button('read-again','फिर पढ़ें · Read again',Icons.refresh,()=>move('read_again'),secondary:true)],
      if(!asking)...[const SizedBox(height:12),button('skip','छोड़ें · Skip',Icons.skip_next,()=>move('skip'),secondary:true)],
      const SizedBox(height:10),TextButton(onPressed:busy?null:finish,child:const Text('समाप्त करें और मिटाएँ · End and delete session'))]);
  }
  @override Widget build(BuildContext context)=>Scaffold(appBar:AppBar(backgroundColor:paper,title:Text(brand,style:const TextStyle(color:ink,fontWeight:FontWeight.w800)),centerTitle:true),body:SafeArea(child:Center(child:ConstrainedBox(constraints:const BoxConstraints(maxWidth:540),child:SingleChildScrollView(padding:const EdgeInsets.fromLTRB(20,12,20,32),child:Column(crossAxisAlignment:CrossAxisAlignment.stretch,children:[if(busy)const LinearProgressIndicator(),if(error!=null)Padding(padding:const EdgeInsets.symmetric(vertical:12),child:Text(error!,style:const TextStyle(color:accent))),session==null?intro():turn(session!)]))))));
}
