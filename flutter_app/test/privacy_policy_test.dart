import 'package:bingo_caller/main.dart';
import 'package:bingo_caller/privacy_policy.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:url_launcher/url_launcher.dart';

void main() {
  testWidgets('Settings opens the bundled policy and returns to Bingo', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(320, 700);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    SharedPreferences.setMockInitialValues({'voice': false, 'sound': false});
    final prefs = await SharedPreferences.getInstance();
    await tester.pumpWidget(BingoApp(prefs: prefs));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Settings'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Privacy policy'));
    await tester.pumpAndSettle();
    expect(find.text('What stays on your device'), findsOneWidget);
    expect(find.textContaining('doesn’t require an account'), findsOneWidget);
    expect(tester.takeException(), isNull);
    await tester.pageBack();
    await tester.pumpAndSettle();
    await tester.tap(find.text('Done'));
    await tester.pumpAndSettle();
    expect(find.text('CURRENT BALL'), findsOneWidget);
  });

  testWidgets('external links open only when tapped, in the system browser', (
    tester,
  ) async {
    final urls = <Uri>[];
    final modes = <LaunchMode>[];
    await tester.pumpWidget(
      MaterialApp(
        home: BingoPrivacyPolicy(
          launchLink: (url, mode) async {
            urls.add(url);
            modes.add(mode);
            return true;
          },
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(urls, isEmpty);
    final online = find.text('View online privacy policy');
    await tester.ensureVisible(online);
    await tester.tap(online);
    await tester.pumpAndSettle();
    final contact = find.text('Contact Lucid Solutions');
    await tester.ensureVisible(contact);
    await tester.tap(contact);
    await tester.pumpAndSettle();
    expect(urls.map((url) => url.toString()), [
      'https://bingo.lancensolomon.com.au/privacy/',
      'https://getlucid.solutions/',
    ]);
    expect(modes, everyElement(LaunchMode.externalApplication));
  });

  testWidgets('failed browser launch leaves the offline policy readable', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
          home: BingoPrivacyPolicy(launchLink: (url, mode) async => false)),
    );
    await tester.pumpAndSettle();
    final online = find.text('View online privacy policy');
    await tester.ensureVisible(online);
    await tester.tap(online);
    await tester.pumpAndSettle();
    expect(find.text('Could not open the browser.'), findsOneWidget);
    expect(find.byType(BingoPrivacyPolicy), findsOneWidget);
  });
}
