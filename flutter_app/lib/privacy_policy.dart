import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

typedef PrivacyLinkLauncher = Future<bool> Function(Uri url, LaunchMode mode);

class BingoPrivacyPolicy extends StatelessWidget {
  const BingoPrivacyPolicy({super.key, this.launchLink});

  final PrivacyLinkLauncher? launchLink;

  static final policyUrl = Uri.https('bingo.lancensolomon.com.au', '/privacy/');
  static final contactUrl = Uri.https('getlucid.solutions', '/');

  Future<void> _open(BuildContext context, Uri uri) async {
    try {
      const mode = LaunchMode.externalApplication;
      final opened =
          await (launchLink?.call(uri, mode) ?? launchUrl(uri, mode: mode));
      if (opened) return;
    } catch (_) {
      // Keep the offline policy accessible even if a browser cannot open.
    }
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Could not open the browser.')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final heading = Theme.of(context).textTheme.titleMedium;
    return Scaffold(
      appBar: AppBar(title: const Text('Privacy policy')),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 28),
          children: [
            Text(
              'Bingo Dab and Call',
              style: Theme.of(context).textTheme.headlineSmall,
            ),
            const Text('Lucid Solutions · Effective 16 December 2026'),
            const SizedBox(height: 20),
            Text('What stays on your device', style: heading),
            const SizedBox(height: 8),
            const Text(
              'The iOS app doesn’t require an account. Your bingo cards, '
              'marked numbers, call history and preferences are saved on '
              'your device so you can resume a game. The app doesn’t send '
              'this information to Lucid Solutions. Voice calls are included '
              'with the app. The iOS app does not include advertising, '
              'tracking or analytics.',
            ),
            const SizedBox(height: 12),
            const Text(
              'To clear the app’s locally stored data on iOS, delete the app.',
            ),
            const SizedBox(height: 20),
            Text('Contact', style: heading),
            const SizedBox(height: 8),
            const Text(
              'If you contact us, we use the details you provide to respond '
              'and handle your enquiry. External links open in your browser '
              'and require an internet connection.',
            ),
            const SizedBox(height: 12),
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: TextButton.icon(
                onPressed: () => _open(context, policyUrl),
                icon: const Icon(Icons.open_in_new),
                label: const Text('View online privacy policy'),
              ),
            ),
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: TextButton.icon(
                onPressed: () => _open(context, contactUrl),
                icon: const Icon(Icons.open_in_new),
                label: const Text('Contact Lucid Solutions'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
