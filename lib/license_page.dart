import 'package:flutter/material.dart' hide LicensePage;
import 'package:flutter/services.dart';

/// The app's own license: the README's summary, then the full text.
class AppLicensePage extends StatefulWidget {
  const AppLicensePage({super.key});

  @override
  State<AppLicensePage> createState() => _AppLicensePageState();
}

class _AppLicensePageState extends State<AppLicensePage> {
  final _license = rootBundle.loadString('LICENSE.md');

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Scaffold(
      appBar: AppBar(
        title: const Text('License'),
        backgroundColor: Colors.transparent,
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(24, 8, 24, 32),
          children: [
            // Keep in step with the License section of the README.
            Text(
              'Free for personal and other noncommercial use, under the '
              'PolyForm Noncommercial License. Commercial use isn\'t allowed.',
              style: text.bodyLarge,
            ),
            const SizedBox(height: 12),
            Text(
              'The Bluetooth library, flutter_blue_plus, has its own license, '
              'which also needs a paid license for commercial use.',
              style: text.bodyLarge,
            ),
            const SizedBox(height: 16),
            Align(
              alignment: Alignment.centerLeft,
              child: OutlinedButton(
                onPressed: () => showLicensePage(
                  context: context,
                  applicationName: 'Afterglow',
                ),
                child: const Text('Licenses of the software used'),
              ),
            ),
            const Divider(height: 48),
            FutureBuilder(
              future: _license,
              builder: (context, snapshot) => Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  for (final paragraph in licenseParagraphs(
                    snapshot.data ?? '',
                  ))
                    Padding(
                      padding: const EdgeInsets.only(bottom: 12),
                      child: Text(
                        paragraph.text,
                        style: paragraph.heading
                            ? text.titleMedium
                            : text.bodyMedium?.copyWith(color: Colors.white70),
                      ),
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Splits the license's Markdown into paragraphs, without the markup.
Iterable<({bool heading, String text})> licenseParagraphs(String markdown) =>
    markdown
        .split('\n\n')
        .map((p) => p.trim())
        .where((p) => p.isNotEmpty)
        .map(
          (p) => (
            heading: p.startsWith('#'),
            text: p
                .replaceFirst(RegExp(r'^(#+|>) '), '')
                .replaceAll('*', '')
                .replaceAll('`', '')
                .replaceAll(RegExp(r'[<>]'), '')
                .replaceAllMapped(
                  RegExp(r'\[([^\]]+)\]\([^)]*\)'),
                  (link) => link[1]!,
                ),
          ),
        );
