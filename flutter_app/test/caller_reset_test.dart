import 'dart:convert';
import 'dart:math';

import 'package:bingo_caller/main.dart';
import 'package:bingo_caller/player_card.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  testWidgets('new game refreshes caller card and preserves independent card', (tester) async {
    final oldCard = jsonEncode(generateCard(90, Random(1)));
    final playerCard = jsonEncode(generateCard(90, Random(2)));
    SharedPreferences.setMockInitialValues({
      'total': 90, 'balls': ['4', '5'], 'sound': false, 'voice': false,
      'callerCardTotal': 90, 'callerCardCard': oldCard, 'callerCardMarked': ['4'],
      'playerTotal': 90, 'playerCard': playerCard, 'playerMarked': ['9'],
    });
    final prefs = await SharedPreferences.getInstance();
    await tester.pumpWidget(MaterialApp(home: Caller(prefs: prefs)));
    await tester.pumpAndSettle();
    await tester.tap(find.text('My card'));
    await tester.pumpAndSettle();
    expect(find.text('New card'), findsNothing);
    await tester.tap(find.text('New game').first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
    expect(prefs.getString('callerCardCard'), oldCard);
    await tester.tap(find.text('New game').first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('New game').last);
    await tester.pumpAndSettle();
    expect(prefs.getString('callerCardCard'), isNot(oldCard));
    expect(prefs.getStringList('callerCardMarked'), isEmpty);
    expect(prefs.getStringList('balls'), isEmpty);
    expect(prefs.getString('playerCard'), playerCard);
    expect(prefs.getStringList('playerMarked'), ['9']);
  });

  testWidgets('new game refreshes a card that has not been opened', (tester) async {
    final oldCard = jsonEncode(generateCard(90, Random(3)));
    SharedPreferences.setMockInitialValues({
      'callerCardTotal': 90, 'callerCardCard': oldCard, 'callerCardMarked': ['3'],
      'sound': false, 'voice': false,
    });
    final prefs = await SharedPreferences.getInstance();
    await tester.pumpWidget(MaterialApp(home: Caller(prefs: prefs)));
    await tester.pumpAndSettle();
    await tester.tap(find.text('New game').first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('New game').last);
    await tester.pumpAndSettle();
    expect(prefs.getString('callerCardCard'), isNot(oldCard));
    expect(prefs.getStringList('callerCardMarked'), isEmpty);
  });
  testWidgets('caller layout fits a narrow phone and shows five recent balls', (tester) async {
    tester.view.physicalSize = const Size(320, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    SharedPreferences.setMockInitialValues({
      'balls': ['1', '2', '3', '4', '5', '6', '7'],
      'sound': false, 'voice': false,
    });
    final prefs = await SharedPreferences.getInstance();
    await tester.pumpWidget(MaterialApp(home: Caller(prefs: prefs)));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(find.text('BINGO'), findsOneWidget);
    expect(find.text('Call & Dab'), findsOneWidget);
    expect(find.text('RECENT'), findsOneWidget);
    for (final number in ['2', '3', '4', '5', '6']) {
      expect(find.text(number), findsWidgets);
    }
  });

  testWidgets('auto draw interval can be changed from caller screen', (tester) async {
    SharedPreferences.setMockInitialValues({'sound': false, 'voice': false});
    final prefs = await SharedPreferences.getInstance();
    await tester.pumpWidget(MaterialApp(home: Caller(prefs: prefs)));
    await tester.pumpAndSettle();
    expect(find.text('Repeat'), findsOneWidget);
    final repeatButton = find.ancestor(of: find.text('Repeat'), matching: find.byType(OutlinedButton));
    final autoButton = find.ancestor(of: find.text('Auto draw: Off'), matching: find.byType(PopupMenuButton<int>));
    expect(tester.getCenter(repeatButton).dy, tester.getCenter(autoButton).dy);
    await tester.tap(find.text('Auto draw: Off'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('3 seconds'));
    await tester.pumpAndSettle();
    expect(find.text('Auto draw: 3s'), findsOneWidget);
    expect(find.text('Start'), findsOneWidget);
    expect(prefs.getInt('autoSeconds'), 3);
    await tester.tap(find.text('Start'));
    await tester.pump();
    expect(find.text('Pause'), findsOneWidget);
    await tester.tap(find.text('Pause'));
    await tester.pump();
    expect(find.text('Resume'), findsOneWidget);
  });

}
