import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:prayvotion/features/home/domain/timeline_item.dart';
import 'package:prayvotion/features/home/presentation/widgets/curved_timeline_cards.dart';

void main() {
  testWidgets('video card shows duration, play button and byline', (
    tester,
  ) async {
    final item = TimelineItem(
      type: 'media',
      id: 'v1',
      title: 'Live Worship Night',
      publishedAt: DateTime(2026, 12, 12),
      score: 1,
      reasons: const [],
      payload: const {
        'media_type': 'video',
        'duration_ms': 480000,
        'artists': ['Grace', 'Samuel', 'Faith'],
      },
    );

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SizedBox(
            width: 400,
            child: CurvedVideoCard(
              item: item,
              color: const Color(0xFF6C5CE7),
              onTap: () {},
              isFirst: true,
            ),
          ),
        ),
      ),
    );

    expect(find.text('Live Worship Night'), findsOneWidget);
    expect(find.text('8:00'), findsOneWidget);
    expect(find.byIcon(Icons.play_arrow), findsOneWidget);
    expect(find.text('By Grace, Samuel and others'), findsOneWidget);
  });
}
