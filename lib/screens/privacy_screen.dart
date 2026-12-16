import 'package:flutter/material.dart';

import '../theme/palette.dart';
import '../theme/text_styles.dart';
import '../widgets/paper.dart';
import '../widgets/tickets.dart';

/// GDD §3.13 Privacy Policy: short, plain and standard.
class PrivacyScreen extends StatelessWidget {
  const PrivacyScreen({super.key});

  static const _sections = <(String, List<String>)>[
    (
      'We don\'t collect your data',
      [
        'Trayway does not collect, keep or share any personal information. There is no account '
            'or sign-in, no analytics or tracking, and the game asks for no device permissions. '
            'It works fully offline.',
      ],
    ),
    (
      'What stays on your phone',
      [
        'Only your progress and settings: levels, stars and best scores, beans, shop items, '
            'achievements, your daily streak and your sound, vibration and motion choices. '
            'This stays on your phone and is never sent anywhere.',
      ],
    ),
    (
      'Deleting your data',
      [
        'Use Settings → Reset Progress, clear the app\'s storage in your phone\'s settings, '
            'or uninstall the game.',
      ],
    ),
    (
      'Children',
      [
        'This game is not directed at children under 13 and collects no data from anyone.',
      ],
    ),
    (
      'Support',
      [
        'Need help? Contact us through the developer details on the game\'s Google Play page.',
      ],
    ),
  ];

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: PaperBackground(
        child: SafeArea(
          child: Column(children: [
            const SheetTopBar(title: 'Privacy Policy', backLabel: 'Back to Settings'),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(24, 8, 24, 40),
                children: [
                  for (var i = 0; i < _sections.length; i++) ...[
                    if (i > 0) ...[
                      const SizedBox(height: 20),
                      const DashedRule(color: Palette.inkSoft, thickness: 1),
                      const SizedBox(height: 20),
                    ],
                    Semantics(
                      header: true,
                      child: Text(_sections[i].$1, style: TextStyles.heading.copyWith(fontSize: 19)),
                    ),
                    const SizedBox(height: 8),
                    for (final para in _sections[i].$2)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 8),
                        child: ConstrainedBox(
                          constraints: const BoxConstraints(maxWidth: 520),
                          child: Text(para, style: TextStyles.body),
                        ),
                      ),
                  ],
                ],
              ),
            ),
          ]),
        ),
      ),
    );
  }
}
