import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../app_state.dart';
import '../theme/app_theme.dart';

class CreditEntry {
  const CreditEntry({
    required this.title,
    required this.licence,
    required this.detail,
  });

  final String title;
  final String licence;
  final String detail;
}

/// Every third-party source shipped with the campaign word banks and the app.
const List<CreditEntry> campaignCredits = [
  CreditEntry(
    title: 'Íslensk nútímamálsorðabók, December 2023',
    licence: 'CC BY-SA 4.0',
    detail:
        'Entries from The Dictionary of Contemporary Icelandic (2023), published by The Árni Magnússon Institute for Icelandic Studies. Halldóra Jónsdóttir and Þórdís Úlfarsdóttir are the authors and editors. Modified: definitions shortened into clues. https://repository.clarin.is/repository/xmlui/handle/20.500.12537/318',
  ),
  CreditEntry(
    title: 'Frequency lists for Icelandic 23.06',
    licence: 'CC BY 4.0',
    detail:
        'Þórunn Arnardóttir and Anton Karl Ingason. https://hdl.handle.net/20.500.12537/314',
  ),
  CreditEntry(
    title: 'Vocabulary lists for Icelandic CEFR levels',
    licence: 'CC BY 4.0',
    detail:
        'Isidora Glišić and the Department of Icelandic as a Second Language, University of Iceland / The Árni Magnússon Institute for Icelandic Studies. https://repository.clarin.is/repository/xmlui/handle/20.500.12537/391',
  ),
  CreditEntry(
    title: 'Íslenskt orðanet / Icelandic Wordweb 21.06',
    licence: 'CC BY 4.0',
    detail:
        'Stofnun Árna Magnússonar í íslenskum fræðum. https://hdl.handle.net/20.500.12537/117',
  ),
  CreditEntry(
    title: 'IceWordNet',
    licence: 'CC BY 3.0',
    detail: 'Eiríkur Rögnvaldsson. https://hdl.handle.net/20.500.12537/207',
  ),
  CreditEntry(
    title: 'English-Icelandic / Icelandic-English glossary 21.09',
    licence: 'CC BY 4.0',
    detail:
        'Steinþór Steingrímsson and colleagues. Used only while the source dataset chose picture hints. https://hdl.handle.net/20.500.12537/144',
  ),
  CreditEntry(
    title: 'Open English WordNet 2025',
    licence: 'CC BY 4.0',
    detail:
        'https://en-word.net. This work is based on Princeton WordNet. WordNet 3.1 Copyright 2011 by Princeton University. All rights reserved. Princeton is not used in advertising.',
  ),
  CreditEntry(
    title: 'Wikidata English lexemes',
    licence: 'CC0 1.0',
    detail: 'https://www.wikidata.org. Credited as a courtesy.',
  ),
  CreditEntry(
    title: 'ESDB / SCOWL English word list',
    licence: 'MIT-like permission notice',
    detail:
        'Copyright 2000-2026 by Kevin Atkinson. Used as a valid-word filter.',
  ),
  CreditEntry(
    title: 'Google Books Ngram Corpus, English 1-grams, version 20200217',
    licence: 'CC BY 3.0',
    detail: 'Google. https://books.google.com/ngrams',
  ),
  CreditEntry(
    title: 'Noto Sans',
    licence: 'SIL Open Font License 1.1',
    detail: 'Copyright 2018 The Noto Project Authors.',
  ),
  CreditEntry(
    title: 'Flutter SDK',
    licence: 'BSD-3-Clause',
    detail: 'Flutter and Dart packages keep their own licences.',
  ),
];

class CreditsScreen extends StatelessWidget {
  const CreditsScreen({super.key, required this.app});

  final AppState app;

  @override
  Widget build(BuildContext context) {
    final s = app.s;
    final c = colorsFor(app.profile.theme);
    return Scaffold(
      backgroundColor: c.background,
      appBar: AppBar(title: Text(s('creditsTitle'))),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Text(s('creditsIntro'), style: TextStyle(color: c.ink)),
          const SizedBox(height: 12),
          Text(
            s('creditsShareAlike'),
            style: TextStyle(color: c.ink, fontWeight: FontWeight.w600),
          ),
          const SizedBox(height: 16),
          Text(
            s('creditsSources'),
            style: TextStyle(
              color: c.ink,
              fontSize: 18,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 8),
          for (final entry in campaignCredits) ...[
            Text(entry.title, style: TextStyle(color: c.ink, fontWeight: FontWeight.w700)),
            Text('${s('creditsLicence')}: ${entry.licence}', style: TextStyle(color: c.muted)),
            Text(entry.detail, style: TextStyle(color: c.ink)),
            const SizedBox(height: 12),
          ],
          TextButton(
            onPressed: () async {
              final text = await rootBundle.loadString('assets/licenses/CC-BY-SA-4.0.txt');
              if (!context.mounted) return;
              await showDialog<void>(
                context: context,
                builder: (context) => AlertDialog(
                  title: const Text('CC BY-SA 4.0'),
                  content: SingleChildScrollView(child: Text(text)),
                  actions: [
                    TextButton(
                      onPressed: () => Navigator.pop(context),
                      child: Text(s('close')),
                    ),
                  ],
                ),
              );
            },
            child: const Text('CC BY-SA 4.0'),
          ),
        ],
      ),
    );
  }
}
