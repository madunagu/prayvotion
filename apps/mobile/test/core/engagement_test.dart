import 'package:flutter_test/flutter_test.dart';
import 'package:prayvotion/core/widgets/engagement_bar.dart';
import 'package:prayvotion/features/comments/domain/comment.dart';

void main() {
  test('formatEngagementCount compacts large counts', () {
    expect(formatEngagementCount(0), '0');
    expect(formatEngagementCount(999), '999');
    expect(formatEngagementCount(1000), '1k');
    expect(formatEngagementCount(1500), '1.5k');
    expect(formatEngagementCount(12345), '12.3k');
  });

  test('comment parses reaction counts and my reaction', () {
    final comment = Comment.fromJson({
      'id': 'c1',
      'body': 'Amen',
      'reactions': {
        'counts': {'like': 3, 'amen': 12},
        'my_reaction': 'amen',
      },
    });
    expect(comment.reactionCounts, {'like': 3, 'amen': 12});
    expect(comment.myReaction, 'amen');
  });
}
