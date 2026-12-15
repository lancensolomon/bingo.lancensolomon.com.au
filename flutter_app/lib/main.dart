import 'dart:async';
import 'dart:convert';
import 'dart:math';
import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:url_launcher/link.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:audioplayers/audioplayers.dart';
import 'package:wakelock_plus/wakelock_plus.dart';
import 'game.dart';
import 'audio_catalog.dart';
import 'player_card.dart';
import 'privacy_policy.dart';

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
    title: 'Bingo - Call & Dab',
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
class _CallerState extends State<Caller> with WidgetsBindingObserver {
  late BingoGame game;
  late bool sound;
  late bool voice;
  List<String> times=[];
  late String caller;
  late bool alternativeCalls;
  String? currentRecording;
  int audioGeneration = 0;
  final voicePlayer = AudioPlayer();
  String chooseRecording(int number) => recordingFor(number, caller, alternativeCalls, Random());
  Future<void> announce(String recording, int generation) async {
    if (!voice || generation != audioGeneration) return;
    try {
      await voicePlayer.stop().timeout(const Duration(seconds: 2));
      if (generation != audioGeneration || !voice) return;
      // Subscribe before playback starts so short recordings cannot finish first.
      final completion = Completer<void>();
      final subscription = voicePlayer.onPlayerComplete.listen((_) {
        if (!completion.isCompleted) completion.complete();
      });
      try {
        await voicePlayer.play(AssetSource(recording)).timeout(const Duration(seconds: 2));
        await completion.future.timeout(const Duration(seconds: 15));
      } finally {
        await subscription.cancel();
      }
    } catch (_) {}
  }
  Future<void> repeatCall() async {
    pause();
    if (game.current == null) return;
    final recording = currentRecording ?? chooseRecording(game.current!);
    currentRecording = recording;
    final generation = ++audioGeneration;
    unawaited(announce(recording, generation));
  }
  final player = AudioPlayer();
  bool busy = false;
  int autoSeconds = 0;
  bool running = false;
  final callerCardKey = GlobalKey<PlayerCardState>();
  Timer? timer;
  int autoGeneration = 0;
  void pause() {
    autoGeneration++;
    timer?.cancel();
    timer = null;
    if (mounted) setState(() => running = false);
  }
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed) pause();
  }
  Future<void> tapBall() async {
    if (running) { pause(); return; }
    if (autoSeconds == 0) { unawaited(draw()); return; }
    setState(() => running = true);
    final run = ++autoGeneration;
    await autoDraw(run);
  }
  Future<void> autoDraw(int run) async {
    await draw();
    if (!mounted || !running || run != autoGeneration) return;
    if (game.balls.length == game.total) { pause(); return; }
    timer = Timer(Duration(seconds: autoSeconds), () {
      if (mounted && running && run == autoGeneration) unawaited(autoDraw(run));
    });
  }
  Future<void> settings() async {
    pause();
    await showDialog<void>(context: context, builder: (context) => StatefulBuilder(
      builder: (context, refresh) => AlertDialog(
        title: const Text('Settings'),
        content: SingleChildScrollView(child: Column(mainAxisSize: MainAxisSize.min, children: [
          SwitchListTile(title: const Text('Ball sound'), value: sound, onChanged: (v) { setState(() => sound = v); refresh(() {}); unawaited(save()); }),
          SwitchListTile(title: const Text('Spoken numbers'), value: voice, onChanged: (v) { setState(() => voice = v); if (!v) { audioGeneration++; unawaited(voicePlayer.stop().catchError((Object e) {})); } refresh(() {}); unawaited(save()); }),
          DropdownButtonFormField<String>(initialValue: caller, isExpanded: true, decoration: const InputDecoration(labelText: 'Caller'), items: callers.entries.map((e) => DropdownMenuItem(value: e.key, child: Text(e.value))).toList(), onChanged: (v) { if (v == null) return; setState(() => caller = v); refresh(() {}); unawaited(save()); }),
          SwitchListTile(title: const Text('Random alternative calls'), subtitle: const Text('Traditional caller only'), value: alternativeCalls, onChanged: caller.startsWith('traditional/') ? (v) { setState(() => alternativeCalls = v); refresh(() {}); unawaited(save()); } : null),
          DropdownButtonFormField<int>(initialValue: autoSeconds, isExpanded: true, decoration: const InputDecoration(labelText: 'Auto draw'), items: const [DropdownMenuItem(value: 0, child: Text('Off')), DropdownMenuItem(value: 3, child: Text('3 seconds')), DropdownMenuItem(value: 5, child: Text('5 seconds'))], onChanged: (v) { if (v == null) return; setState(() => autoSeconds = v); refresh(() {}); unawaited(save()); }),
        ])),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).push<void>(
              MaterialPageRoute(builder: (_) => const BingoPrivacyPolicy()),
            ),
            child: const Text('Privacy policy'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Done'),
          ),
        ],
      ),
    ));
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    final interval=widget.prefs.getInt("autoSeconds")??0;
    autoSeconds=[0,3,5].contains(interval)?interval:0;
    final total = widget.prefs.getInt('total') == 75 ? 75 : 90;
    final balls = (widget.prefs.getStringList('balls') ?? []).map(int.tryParse).whereType<int>().where((n)=>n>=1 && n<=total).toSet().toList();
    game = BingoGame(total: total, balls: balls);
    sound = widget.prefs.getBool('sound') ?? true;
    voice = widget.prefs.getBool('voice') ?? true;
    final storedCaller = widget.prefs.getString('caller');
    caller = callers.containsKey(storedCaller) ? storedCaller! : callers.keys.first;
    alternativeCalls = widget.prefs.getBool('alternativeCalls') ?? false;
    currentRecording = widget.prefs.getString('currentRecording');
    final stored=widget.prefs.getStringList('times')??[];
    times=List.generate(balls.length,(i)=>i<stored.length?stored[i]:'');
    unawaited(WakelockPlus.enable().catchError((Object e) {}));
  }
  Future<void> save() async {
    await widget.prefs.setInt('total', game.total);
    await widget.prefs.setStringList('balls', game.balls.map((n)=>'$n').toList());
    await widget.prefs.setBool('sound', sound);
    await widget.prefs.setBool('voice', voice);
    await widget.prefs.setStringList('times',times);
    await widget.prefs.setInt('autoSeconds',autoSeconds);
    await widget.prefs.setString('caller', caller);
    await widget.prefs.setBool('alternativeCalls', alternativeCalls);
    if (currentRecording == null) { await widget.prefs.remove('currentRecording'); } else { await widget.prefs.setString('currentRecording', currentRecording!); }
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
    if (game.balls.length == game.total) return;
    late final int number;
    setState(() {
      number = game.draw()!;
      times.add(DateTime.now().toIso8601String());
      currentRecording = chooseRecording(number);
    });
    unawaited(HapticFeedback.mediumImpact().catchError((Object e) {}));
    unawaited(save().catchError((Object e) {}));
    final generation = ++audioGeneration;
    await playCall(currentRecording!, generation);
  }
  Future<void> playCall(String recording, int generation) async {
    if (sound) {
      try {
        await player.stop().timeout(const Duration(seconds: 2));
        await player.play(BytesSource(ding(), mimeType: 'audio/wav')).timeout(const Duration(seconds: 2));
      } catch (_) {}
    }
    if (mounted && generation == audioGeneration && WidgetsBinding.instance.lifecycleState == AppLifecycleState.resumed) {
      await announce(recording, generation);
    }
  }
  Future<void> reset([int? total]) async {
    pause();
    if(busy)return;
    final ok=await showDialog<bool>(context:context,builder:(c)=>AlertDialog(title:const Text('Start a new game?'),content:const Text('Called balls will be cleared and your caller card will be refreshed.'),actions:[TextButton(onPressed:()=>Navigator.pop(c,false),child:const Text('Cancel')),FilledButton(onPressed:()=>Navigator.pop(c,true),child:const Text('New game'))]))==true;
    if(!mounted||!ok)return;
    audioGeneration++; unawaited(voicePlayer.stop().catchError((Object e) {}));
    final nextTotal = total ?? game.total;
    final cardState = callerCardKey.currentState;
    if (cardState != null) {
      await cardState.refreshForGame(nextTotal);
    } else {
      await widget.prefs.setInt('callerCardTotal', nextTotal);
      await widget.prefs.setString('callerCardCard', jsonEncode(generateCard(nextTotal, Random.secure())));
      await widget.prefs.setStringList('callerCardMarked', []);
    }
    if (!mounted) return;
    setState((){game=BingoGame(total:nextTotal);times=[];currentRecording=null;});await save();
  }
  @override
  void dispose(){audioGeneration++;unawaited(voicePlayer.dispose());timer?.cancel();WidgetsBinding.instance.removeObserver(this);unawaited(player.dispose());unawaited(WakelockPlus.disable().catchError((Object e) {}));super.dispose();}
  @override
  Widget build(BuildContext context){
    final current=game.current;
    return Scaffold(appBar: AppBar(
      titleSpacing: 12,
      title: FittedBox(fit: BoxFit.scaleDown, alignment: Alignment.centerLeft, child: Row(mainAxisSize: MainAxisSize.min, children: [
      const SizedBox(width: 65, child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        FittedBox(fit: BoxFit.fill, child: Text('BINGO', style: TextStyle(fontSize: 22, fontWeight: FontWeight.bold, height: 1))),
        FittedBox(fit: BoxFit.fill, child: Text('Call & Dab', style: TextStyle(fontSize: 10, height: 1.2))),
      ])),
        const SizedBox(width: 12),
        Container(height: 40, padding: const EdgeInsets.symmetric(horizontal: 5), decoration: BoxDecoration(color: const Color(0xff334155), borderRadius: BorderRadius.circular(8)), child: DropdownButtonHideUnderline(child: DropdownButton<int>(value: game.total, style: const TextStyle(color: Colors.white, fontSize: 12), items: [75,90].map((n)=>DropdownMenuItem(value:n,child:Text('$n balls'))).toList(), onChanged:busy?null:(n){if(n!=null&&n!=game.total)reset(n); }))),
        const SizedBox(width: 4),
        SizedBox(height: 40, child: TextButton(onPressed: busy ? null : settings, style: TextButton.styleFrom(backgroundColor: const Color(0xff334155), foregroundColor: Colors.white, padding: const EdgeInsets.symmetric(horizontal: 8), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8))), child: const Text('Settings', style: TextStyle(fontSize: 12)))),
        const SizedBox(width: 4),
        SizedBox(height: 40, child: TextButton(onPressed: busy ? null : () => reset(), style: TextButton.styleFrom(backgroundColor: const Color(0xff334155), foregroundColor: Colors.white, padding: const EdgeInsets.symmetric(horizontal: 8), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8))), child: const Text('New game', style: TextStyle(fontSize: 12)))),
        const SizedBox(width: 8),
      ])),
    ),
      body:SafeArea(child:LayoutBuilder(builder:(context, constraints)=>SingleChildScrollView(padding:const EdgeInsets.all(16),child:Center(child:ConstrainedBox(constraints:const BoxConstraints(maxWidth:1100),child:Column(children:[
        OutlinedButton.icon(onPressed: () { pause(); Navigator.of(context).push(MaterialPageRoute(builder: (_) => PlayerCard(prefs: widget.prefs))); }, icon: const Icon(Icons.grid_on), label: const Text('Play with a bingo card')),
        const SizedBox(height: 16),
        Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Expanded(flex: 3, child: Column(children: [
            const Text('CURRENT BALL', style: TextStyle(letterSpacing: 3)),
            const SizedBox(height: 12),
            Semantics(liveRegion: true, child: Tooltip(message: running ? 'Pause auto draw' : autoSeconds > 0 ? 'Start auto draw' : 'Draw next ball', child: TextButton(
              style: TextButton.styleFrom(padding: EdgeInsets.zero, shape: const CircleBorder()),
              onPressed: busy || game.balls.length == game.total ? null : tapBall,
              child: AnimatedSwitcher(duration: const Duration(milliseconds: 220), child: Container(
                key: ValueKey(current), width: constraints.maxWidth < 600 ? 150 : 220, height: constraints.maxWidth < 600 ? 150 : 220,
                decoration: BoxDecoration(color: Colors.white, shape: BoxShape.circle, border: Border.all(color: const Color(0xff34d399), width: 7)),
                child: Center(child: Column(mainAxisSize: MainAxisSize.min, children: [
                  if (current != null && game.total == 75) Text(game.label(current).split(' ').first, style: const TextStyle(color: Colors.black, fontSize: 21, fontWeight: FontWeight.bold)),
                  Text(current?.toString() ?? '–', style: TextStyle(color: const Color(0xff101827), fontSize: constraints.maxWidth < 600 ? 65 : 84, fontWeight: FontWeight.w900, height: 1)),
                ])),
              )),
            ))),
          ])),
          Expanded(child: Column(children: [
            const Text('RECENT', style: TextStyle(fontSize: 11, letterSpacing: 1)),
            const SizedBox(height: 6),
            for (final n in game.balls.reversed.skip(1).take(5)) Padding(
              padding: const EdgeInsets.only(bottom: 4),
              child: Container(width: 38, height: 38, decoration: BoxDecoration(color: Colors.white, shape: BoxShape.circle, border: Border.all(color: const Color(0xff34d399), width: 2)), child: Center(child: FittedBox(child: Text(game.label(n), style: const TextStyle(color: Color(0xff101827), fontWeight: FontWeight.bold, fontSize: 13))))),
            ),
            for (var i = game.balls.reversed.skip(1).take(5).length; i < 5; i++) const SizedBox(height: 42),
          ])),
        ]),
        const SizedBox(height: 8),
        Text(game.balls.length==game.total?'All balls called':running?'Auto draw · ${autoSeconds}s · Tap to pause':autoSeconds>0?'Tap to start auto draw · ${autoSeconds}s':'Tap ball to draw'),
        const SizedBox(height: 8),
        Wrap(alignment: WrapAlignment.center, crossAxisAlignment: WrapCrossAlignment.center, spacing: 8, runSpacing: 8, children: [
          OutlinedButton.icon(onPressed: busy || current == null || !voice ? null : repeatCall, icon: const Icon(Icons.volume_up), label: const Text('Repeat')),
          PopupMenuButton<int>(
            tooltip: 'Choose auto draw interval',
            initialValue: autoSeconds,
            onSelected: (value) { pause(); setState(() => autoSeconds = value); unawaited(save()); },
            itemBuilder: (_) => const [PopupMenuItem(value: 0, child: Text('Off')), PopupMenuItem(value: 3, child: Text('3 seconds')), PopupMenuItem(value: 5, child: Text('5 seconds'))],
            child: Container(
              height: 40,
              padding: const EdgeInsets.symmetric(horizontal: 12),
              decoration: BoxDecoration(border: Border.all(color: const Color(0xff94a3b8)), borderRadius: BorderRadius.circular(20)),
              child: Row(mainAxisSize: MainAxisSize.min, children: [const Icon(Icons.timer_outlined, size: 18), const SizedBox(width: 8), Text('Auto draw: ${autoSeconds == 0 ? 'Off' : '${autoSeconds}s'}'), const Icon(Icons.arrow_drop_down)]),
            ),
          ),
          if (autoSeconds > 0) OutlinedButton.icon(onPressed: game.balls.length == game.total ? null : running ? pause : busy ? null : tapBall, icon: Icon(running ? Icons.pause : Icons.play_arrow), label: Text(running ? 'Pause' : game.balls.isEmpty ? 'Start' : 'Resume')),
        ]),
        ExpansionTile(title: const Text('My card'), maintainState: true, children: [Padding(padding: const EdgeInsets.only(bottom: 8), child: PlayerCard(key: callerCardKey, prefs: widget.prefs, embedded: true, requiredTotal: game.total))]),
        const SizedBox(height:12),Text('${game.balls.length} / ${game.total} called · ${game.total-game.balls.length} remaining'),
        const SizedBox(height:8),LinearProgressIndicator(value:game.balls.length/game.total),
        const Divider(height: 24),
        ExpansionTile(title:Text('Full call history (${game.balls.length})'),onExpansionChanged:(open){if(open)pause();},children:[for(int i=game.balls.length-1;i>=0;i--) ListTile(dense:true,title:Text('#${i+1} · ${game.label(game.balls[i])}'),trailing:Text(DateTime.tryParse(times[i])==null?'Time unavailable':TimeOfDay.fromDateTime(DateTime.parse(times[i])).format(context))) ]),
        const SizedBox(height:20),const Align(alignment:Alignment.centerLeft,child:Text('Number board',style:TextStyle(fontSize:18,fontWeight:FontWeight.bold))),
        const SizedBox(height:8),GridView.builder(shrinkWrap:true,physics:const NeverScrollableScrollPhysics(),itemCount:game.total,gridDelegate:SliverGridDelegateWithFixedCrossAxisCount(crossAxisCount:constraints.maxWidth<600?10:15,crossAxisSpacing:4,mainAxisSpacing:4),itemBuilder:(c,i){final n=i+1,called=game.balls.contains(n);return Container(alignment:Alignment.center,decoration:BoxDecoration(color:called?const Color(0xff34d399):const Color(0xff1e293b),borderRadius:BorderRadius.circular(6),border:n==current?Border.all(color:Colors.amber,width:2):null),child:Text('$n',style:TextStyle(color:called?const Color(0xff052e25):Colors.white70,fontWeight:called?FontWeight.bold:FontWeight.normal)));}),
        if (kIsWeb) ...[
          const SizedBox(height: 20),
          Link(
            uri: Uri.parse('https://testflight.apple.com/join/8wpajvdM'),
            target: LinkTarget.blank,
            builder: (context, followLink) => TextButton.icon(
              onPressed: followLink,
              icon: const Icon(Icons.open_in_new),
              label: const Text('Join the iOS beta on TestFlight'),
            ),
          ),
          Link(
            uri: Uri.parse('https://apps.apple.com/app/id6840340535'),
            target: LinkTarget.blank,
            builder: (context, followLink) => TextButton.icon(
              onPressed: followLink,
              icon: const Icon(Icons.open_in_new),
              label: const Text('App Store · Coming soon'),
            ),
          ),
        ]
      ])))))));
  }
}
