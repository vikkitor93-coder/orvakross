import 'package:material_ui/material_ui.dart';

import '../app_state.dart';
import '../theme/app_theme.dart';

class GuideTopic {
  const GuideTopic(this.titleKey, this.bodyKey);

  final String titleKey;
  final String bodyKey;
}

const List<GuideTopic> guideTopics = [
  GuideTopic('guideArrows', 'guideArrowsBody'),
  GuideTopic('guideTiles', 'guideTilesBody'),
  GuideTopic('guideSubmit', 'guideSubmitBody'),
  GuideTopic('guideSwap', 'guideSwapBody'),
  GuideTopic('guidePass', 'guidePassBody'),
  GuideTopic('guideHint', 'guideHintBody'),
  GuideTopic('guideScore', 'guideScoreBody'),
];

/// How-to-play list. Each topic opens a short page that fits without scrolling.
class GuideScreen extends StatelessWidget {
  const GuideScreen({super.key, required this.app});

  final AppState app;

  @override
  Widget build(BuildContext context) {
    final s = app.s;
    final c = colorsFor(app.profile.theme);
    return Scaffold(
      key: const ValueKey('guide-screen'),
      backgroundColor: c.background,
      appBar: AppBar(title: Text(s('guide'))),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(12, 8, 12, 12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                s('guideHowTo'),
                textAlign: TextAlign.center,
                style: TextStyle(color: c.ink, fontSize: 20, fontWeight: FontWeight.w800),
              ),
              const SizedBox(height: 8),
              Expanded(
                child: Column(
                  children: [
                    for (final topic in guideTopics)
                      Expanded(
                        child: Padding(
                          padding: const EdgeInsets.symmetric(vertical: 3),
                          child: Material(
                            color: c.surface,
                            borderRadius: BorderRadius.circular(12),
                            child: InkWell(
                              key: ValueKey('guide-topic-${topic.titleKey}'),
                              borderRadius: BorderRadius.circular(12),
                              onTap: () {
                                Navigator.of(context).push(MaterialPageRoute(
                                  builder: (_) => GuideTopicScreen(app: app, topic: topic),
                                ));
                              },
                              child: Padding(
                                padding: const EdgeInsets.symmetric(horizontal: 16),
                                child: Row(
                                  children: [
                                    Expanded(
                                      child: Text(
                                        s(topic.titleKey),
                                        style: TextStyle(
                                          color: c.ink,
                                          fontSize: 18,
                                          fontWeight: FontWeight.w700,
                                        ),
                                      ),
                                    ),
                                    Icon(Icons.chevron_right, color: c.muted),
                                  ],
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class GuideTopicScreen extends StatelessWidget {
  const GuideTopicScreen({super.key, required this.app, required this.topic});

  final AppState app;
  final GuideTopic topic;

  @override
  Widget build(BuildContext context) {
    final s = app.s;
    final c = colorsFor(app.profile.theme);
    return Scaffold(
      key: ValueKey('guide-page-${topic.titleKey}'),
      backgroundColor: c.background,
      appBar: AppBar(title: Text(s(topic.titleKey))),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                s(topic.bodyKey),
                style: TextStyle(color: c.ink, fontSize: 18, height: 1.35),
              ),
              const Spacer(),
              FilledButton(
                onPressed: () => Navigator.of(context).pop(),
                child: Text(s('back')),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

Future<void> openGuide(BuildContext context, AppState app) {
  return Navigator.of(context).push(MaterialPageRoute(
    builder: (_) => GuideScreen(app: app),
  ));
}
