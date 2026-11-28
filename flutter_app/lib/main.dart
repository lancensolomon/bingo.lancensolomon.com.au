import 'dart:async';
import 'dart:math';
import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:audioplayers/audioplayers.dart';
import 'package:wakelock_plus/wakelock_plus.dart';
import 'game.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final prefs = await SharedPreferences.getInstance();
  runApp(BingoApp(prefs: prefs));
}
class BingoApp extends StatelessWidget {
  const BingoApp({super.key, required this.prefs});
  final SharedPreferences prefs;
  @override
  Widget build(BuildContext context) => MaterialApp(
    debugShowCheckedModeBanner: false,
    title: 'Bingo Caller',
    theme: ThemeData.dark(useMaterial3: true).copyWith(
      scaffoldBackgroundColor: const Color(0xff101827),
      colorScheme: const ColorScheme.dark(primary: Color(0xff34d399), onPrimary: Color(0xff052e25), surface: Color(0xff1e293b))),
    home: Caller(prefs: prefs));
}
class Caller extends StatefulWidget {
  const Caller({super.key, required this.prefs});
  final SharedPreferences prefs;
  @override
  State<Caller> createState() => _CallerState();
}
class _CallerState extends State<Caller> {
  late BingoGame game;
  late bool sound;
  final player = AudioPlayer();
  bool busy = false;
  @override
  void initState() {
    super.initState();
    final total = widget.prefs.getInt('total') == 75 ? 75 : 90;
    final balls = (widget.prefs.getStringList('balls') ?? []).map(int.tryParse).whereType<int>().where((n)=>n>=1 && n<=total).toSet().toList();
    game = BingoGame(total: total, balls: balls);
    sound = widget.prefs.getBool('sound') ?? true;
    unawaited(WakelockPlus.enable().catchError((Object e) {}));
  }
  Future<void> save() async {
    await widget.prefs.setInt('total', game.total);
    await widget.prefs.setStringList('balls', game.balls.map((n)=>'$n').toList());
    await widget.prefs.setBool('sound', sound);
  }
  Uint8List ding() {
    const rate = 22050, count = 14332;
    final b = ByteData(44+count*2);
    void str(int offset,String s){for(var i=0;i<s.length;i++){b.setUint8(offset+i,s.codeUnitAt(i));}}
    str(0,'RIFF'); b.setUint32(4,36+count*2,Endian.little); str(8,'WAVE'); str(12,'fmt ');
    b.setUint32(16,16,Endian.little); b.setUint16(20,1,Endian.little); b.setUint16(22,1,Endian.little);
    b.setUint32(24,rate,Endian.little); b.setUint32(28,rate*2,Endian.little); b.setUint16(32,2,Endian.little); b.setUint16(34,16,Endian.little);
    str(36,'data'); b.setUint32(40,count*2,Endian.little);
    for(var i=0;i<count;i++){final t=i/rate; final v=(sin(2*pi*880*t)+.4*sin(2*pi*1320*t))*exp(-7*t)*min(1,t/.01)*10000; b.setInt16(44+i*2,v.round(),Endian.little);}
    return b.buffer.asUint8List();
  }
  Future<void> draw() async {
    if(busy || game.balls.length==game.total)return;
    setState((){busy=true;game.draw();});
    try {
      unawaited(HapticFeedback.mediumImpact().catchError((Object e) {}));
      if(sound){try{await player.stop();await player.play(BytesSource(ding(),mimeType:'audio/wav'));}catch(_){await SystemSound.play(SystemSoundType.click);}}
      await save();
    } finally {if(mounted)setState(()=>busy=false);}
  }
  Future<void> reset([int? total]) async {
    if(busy)return;
    final ok=game.balls.isEmpty || await showDialog<bool>(context:context,builder:(c)=>AlertDialog(title:const Text('Start a new game?'),content:const Text('All called balls will be cleared.'),actions:[TextButton(onPressed:()=>Navigator.pop(c,false),child:const Text('Cancel')),FilledButton(onPressed:()=>Navigator.pop(c,true),child:const Text('New game'))]))==true;
    if(!mounted||!ok)return;
    setState(()=>game=BingoGame(total:total??game.total));await save();
  }
  @override
  void dispose(){unawaited(player.dispose());unawaited(WakelockPlus.disable().catchError((Object e) {}));super.dispose();}
  @override
  Widget build(BuildContext context){
    final current=game.current;
    return Scaffold(appBar:AppBar(title:const Text('BINGO / Caller'),actions:[
      DropdownButton<int>(value:game.total,items:[75,90].map((n)=>DropdownMenuItem(value:n,child:Text('$n balls'))).toList(),onChanged:busy?null:(n){if(n!=null&&n!=game.total)reset(n);}),
      IconButton(tooltip:sound?'Mute':'Unmute',onPressed:busy?null:(){setState(()=>sound=!sound);unawaited(save());},icon:Icon(sound?Icons.volume_up:Icons.volume_off)),
      IconButton(tooltip:'New game',onPressed:busy?null:()=>reset(),icon:const Icon(Icons.restart_alt))]),
      body:SafeArea(child:LayoutBuilder(builder:(context, constraints)=>SingleChildScrollView(padding:const EdgeInsets.all(16),child:Center(child:ConstrainedBox(constraints:const BoxConstraints(maxWidth:1100),child:Column(children:[
        const Text('CURRENT BALL',style:TextStyle(letterSpacing:3)),
        const SizedBox(height:16),
        Semantics(liveRegion:true,label:current==null?'No ball called':game.label(current),child:AnimatedSwitcher(duration:const Duration(milliseconds:220),child:Container(key:ValueKey(current),width:constraints.maxWidth<600?180:240,height:constraints.maxWidth<600?180:240,decoration:BoxDecoration(color:Colors.white,shape:BoxShape.circle,border:Border.all(color:const Color(0xff34d399),width:8)),child:Center(child:Column(mainAxisSize:MainAxisSize.min,children:[if(current!=null&&game.total==75)Text(game.label(current).split(' ').first,style:const TextStyle(color:Colors.black,fontSize:24,fontWeight:FontWeight.bold)),Text(current?.toString()??'–',style:const TextStyle(color:Color(0xff101827),fontSize:84,fontWeight:FontWeight.w900,height:1))]))))),
        const SizedBox(height:20),
        SizedBox(width:550,height:76,child:FilledButton(onPressed:busy||game.balls.length==game.total?null:draw,child:Text(game.balls.length==game.total?'All balls called':'Draw next ball',style:const TextStyle(fontSize:26,fontWeight:FontWeight.bold)))),
        const SizedBox(height:12),Text('${game.balls.length} / ${game.total} called · ${game.total-game.balls.length} remaining'),
        const SizedBox(height:8),LinearProgressIndicator(value:game.balls.length/game.total),
        const SizedBox(height:24),const Align(alignment:Alignment.centerLeft,child:Text('Previous balls',style:TextStyle(fontSize:18,fontWeight:FontWeight.bold))),
        const SizedBox(height:8),Align(alignment:Alignment.centerLeft,child:Wrap(spacing:6,runSpacing:6,children:game.balls.reversed.skip(1).map((n)=>Chip(label:Text(game.label(n)))).toList())),
        const SizedBox(height:20),const Align(alignment:Alignment.centerLeft,child:Text('Number board',style:TextStyle(fontSize:18,fontWeight:FontWeight.bold))),
        const SizedBox(height:8),GridView.builder(shrinkWrap:true,physics:const NeverScrollableScrollPhysics(),itemCount:game.total,gridDelegate:SliverGridDelegateWithFixedCrossAxisCount(crossAxisCount:constraints.maxWidth<600?10:15,crossAxisSpacing:4,mainAxisSpacing:4),itemBuilder:(c,i){final n=i+1,called=game.balls.contains(n);return Container(alignment:Alignment.center,decoration:BoxDecoration(color:called?const Color(0xff34d399):const Color(0xff1e293b),borderRadius:BorderRadius.circular(6),border:n==current?Border.all(color:Colors.amber,width:2):null),child:Text('$n',style:TextStyle(color:called?const Color(0xff052e25):Colors.white70,fontWeight:called?FontWeight.bold:FontWeight.normal)));}),
        const SizedBox(height:20),const Text('Bingo 2.0 · Development preview')
      ])))))));
  }
}
