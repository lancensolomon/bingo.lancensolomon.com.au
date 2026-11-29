import 'dart:convert';
import 'dart:math';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

List<List<int?>> generateCard(int total, Random random) {
  if (total == 75) {
    final grid = List.generate(5, (_) => List<int?>.filled(5, null));
    for (var col = 0; col < 5; col++) {
      final values = List.generate(15, (i) => col * 15 + i + 1)..shuffle(random);
      for (var row = 0; row < 5; row++) { grid[row][col] = values[row]; }
    }
    grid[2][2] = null;
    return grid;
  }
  if (total != 90) throw ArgumentError.value(total);
  final rows = List.generate(3, (_) => List<int?>.filled(9, null));
  late List<List<int>> selected;
  do {
    selected = List.generate(3, (_) { final columns = List.generate(9, (i) => i)..shuffle(random); return columns.take(5).toList(); });
  } while (List.generate(9, (c) => selected.where((r) => r.contains(c)).length).contains(0));
  for (var col = 0; col < 9; col++) {
    final start = col == 0 ? 1 : col * 10;
    final end = col == 8 ? 90 : col * 10 + 9;
    final values = List.generate(end - start + 1, (i) => start + i)..shuffle(random);
    final chosen = values.take(selected.where((r) => r.contains(col)).length).toList()..sort();
    var index = 0;
    for (var row = 0; row < 3; row++) { if (selected[row].contains(col)) rows[row][col] = chosen[index++]; }
  }
  return rows;
}

class PlayerCard extends StatefulWidget {
  const PlayerCard({super.key, required this.prefs, this.embedded = false, this.requiredTotal});
  final SharedPreferences prefs;
  final bool embedded;
  final int? requiredTotal;
  @override
  State<PlayerCard> createState() => _PlayerCardState();
}

class _PlayerCardState extends State<PlayerCard> {
  int total = 90;
  late List<List<int?>> card;
  Set<int> marked = {};
  Future<void> pendingSave = Future.value();
  String get prefix => widget.embedded ? 'callerCard' : 'player';
  @override
  void initState() {
    super.initState();
    total = widget.prefs.getInt('${prefix}Total') == 75 ? 75 : (widget.prefs.getInt('${prefix}Total') == 90 ? 90 : (widget.requiredTotal ?? 90));
    try {
      final data = jsonDecode(widget.prefs.getString('${prefix}Card') ?? '');
      final rows = (data as List).map((r) => (r as List).map((n) => n as int?).toList()).toList();
      if (rows.length != (total == 75 ? 5 : 3) || rows.any((r) => r.length != (total == 75 ? 5 : 9))) throw const FormatException();
      card = rows;
      marked = (widget.prefs.getStringList('${prefix}Marked') ?? []).map(int.tryParse).whereType<int>().toSet();
    } catch (_) { card = generateCard(total, Random.secure()); save(); }
  }
  Future<void> save() {
    final savedTotal = total;
    final savedCard = jsonEncode(card);
    final savedMarks = marked.map((n) => '$n').toList();
    pendingSave = pendingSave.catchError((Object _) {}).then((_) async {
      await widget.prefs.setInt('${prefix}Total', savedTotal);
      await widget.prefs.setString('${prefix}Card', savedCard);
      await widget.prefs.setStringList('${prefix}Marked', savedMarks);
    });
    return pendingSave;
  }
  Future<void> newCard([int? nextTotal]) async {
    final confirmed = await showDialog<bool>(context: context, builder: (context) => AlertDialog(title: const Text('Generate a new card?'), content: const Text('Your current card and dabs will be replaced.'), actions: [TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancel')), FilledButton(onPressed: () => Navigator.pop(context, true), child: const Text('New card'))]));
    if (!mounted || confirmed != true) return;
    setState(() { total = nextTotal ?? total; card = generateCard(total, Random.secure()); marked = {}; });
    await save();
  }
  @override
  Widget build(BuildContext context) {
    final contents = Column(children: [
      Text(widget.embedded ? 'Tap your numbers to dab them.' : 'Listen to the caller and tap a number to dab it.', textAlign: TextAlign.center),
      const SizedBox(height: 16),
      if (!widget.embedded) SegmentedButton<int>(segments: const [ButtonSegment(value: 75, label: Text('75 balls')), ButtonSegment(value: 90, label: Text('90 balls'))], selected: {total}, onSelectionChanged: (v) { if (v.first != total) newCard(v.first); }),
      if (widget.embedded && widget.requiredTotal != total) ...[
        Text('This is a $total-ball card. The caller is using ${widget.requiredTotal} balls.'),
        TextButton(onPressed: () => newCard(widget.requiredTotal), child: Text('Create a ${widget.requiredTotal}-ball card')),
      ],
      if (widget.embedded) TextButton.icon(onPressed: () => newCard(widget.requiredTotal), icon: const Icon(Icons.refresh), label: const Text('New card')),
      const SizedBox(height: 24),
      if (total == 75) Row(children: [for (final letter in 'BINGO'.split('')) Expanded(child: Center(child: Text(letter, style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold))))]),
      const SizedBox(height: 8),
      Container(
        decoration: BoxDecoration(color: const Color(0xff475569), border: Border.all(color: const Color(0xff94a3b8), width: 2), borderRadius: BorderRadius.circular(8)),
        clipBehavior: Clip.antiAlias,
        child: Column(children: [
          for (var row = 0; row < card.length; row++) Row(children: [
            for (var col = 0; col < card[row].length; col++) Expanded(child: AspectRatio(aspectRatio: 1, child: Builder(builder: (context) {
              final n = card[row][col];
              final free = total == 75 && row == 2 && col == 2;
              final isMarked = free || marked.contains(n);
              return Container(
                margin: const EdgeInsets.all(0.5),
                color: n == null && !free ? const Color(0xffcbd5e1) : const Color(0xfff8fafc),
                child: n == null && !free ? const SizedBox.expand() : Semantics(
                  button: !free,
                  label: free ? 'Free space' : '$n, ${isMarked ? 'dabbed' : 'not dabbed'}',
                  child: InkWell(
                    onTap: free ? null : () { setState(() { if (!marked.add(n!)) marked.remove(n); }); save(); },
                    child: Center(child: FractionallySizedBox(widthFactor: 0.82, heightFactor: 0.82,
                      child: DecoratedBox(decoration: BoxDecoration(color: isMarked ? const Color(0xff34d399) : Colors.transparent, shape: BoxShape.circle),
                        child: Center(child: FittedBox(fit: BoxFit.scaleDown, child: Padding(padding: const EdgeInsets.all(2),
                          child: Text(free ? 'FREE' : '$n', style: TextStyle(color: const Color(0xff101827), fontWeight: FontWeight.bold, fontSize: free ? 12 : 22)),
                        ))),
                      ),
                    )),
                  ),
                ),
              );
            }))),
          ]),
        ]),
      ),
      const SizedBox(height: 20), const Text('Your card and dabs are saved on this device.'),
    ]);
    if (widget.embedded) return contents;
    return Scaffold(
      appBar: AppBar(title: const Text('My bingo card'), actions: [IconButton(onPressed: () => newCard(), tooltip: 'New card', icon: const Icon(Icons.refresh))]),
      body: SafeArea(child: Center(child: SingleChildScrollView(padding: const EdgeInsets.all(16), child: ConstrainedBox(constraints: const BoxConstraints(maxWidth: 650), child: contents)))),
    );
  }
}
