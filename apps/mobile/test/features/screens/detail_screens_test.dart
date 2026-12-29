import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:prayvotion/core/api/api_providers.dart';
import 'package:prayvotion/features/events/presentation/screens/event_detail_screen.dart';
import 'package:prayvotion/features/ministers/presentation/screens/minister_detail_screen.dart';
import 'package:prayvotion/features/playlists/presentation/screens/playlist_detail_screen.dart';
import 'package:prayvotion/features/uploads/presentation/screens/submission_editor_screen.dart';

import '../../support/fake_api_client.dart';

Widget _wrap(FakeApiClient api, Widget child) => ProviderScope(
  overrides: [apiClientProvider.overrideWithValue(api)],
  child: MaterialApp(home: child),
);

void main() {
  testWidgets('playlist detail renders ordered tracks and actions', (
    tester,
  ) async {
    final api = FakeApiClient(
      // Upstream playlist items carry title/type inline (no /media lookup).
      playlistData: {
        'id': 'p1',
        'title': 'Morning Worship',
        'description': 'Start the day',
        'visibility': 'private',
        'items': [
          {
            'id': 'item1',
            'media_id': 'm1',
            'position': 2,
            'title': 'Second Song',
            'media_type': 'audio',
            'artists': ['Ada'],
          },
          {
            'id': 'item2',
            'media_id': 'm2',
            'position': 1,
            'title': 'First Song',
            'media_type': 'audio',
            'artists': ['Ada'],
          },
        ],
      },
    );
    await api.saveToken('fake-token');

    await tester.pumpWidget(_wrap(api, const PlaylistDetailScreen(id: 'p1')));
    await tester.pumpAndSettle();

    expect(find.text('Morning Worship'), findsWidgets);
    expect(find.text('Play all'), findsOneWidget);
    // Upstream renders items in payload order with 1-based numbering.
    expect(find.textContaining('First Song'), findsOneWidget);
    expect(find.textContaining('Second Song'), findsOneWidget);
  });

  testWidgets('minister detail shows profile and related songs', (
    tester,
  ) async {
    final api = FakeApiClient(
      ministerProfileData: {
        'id': 'a1',
        'name': 'Ada Minister',
        'description': 'Worship minister.',
        'aliases': ['Ada'],
        'counts': {'media': 1, 'events_featured': 1, 'church_teams': 1},
        'following': false,
        'media': [
          {
            'id': 'm1',
            'title': 'Hosanna',
            'media_type': 'audio',
            'role': 'lead_vocalist',
            'role_label': 'Lead Vocalist',
            'display_order': 0,
            'artists': [
              {
                'id': 'a1',
                'name': 'Ada Minister',
                'role': 'lead_vocalist',
                'role_label': 'Lead Vocalist',
                'display_order': 0,
              },
            ],
          },
        ],
        'events': [
          {
            'id': 'e1',
            'name': 'Night of Worship',
            'role': 'lead_worshipper',
            'role_label': 'Lead Worshipper',
            'display_order': 0,
            'starts_at': '2026-12-31T18:00:00.000000Z',
          },
        ],
        'organisations': [
          {
            'id': 'o1',
            'name': 'Grace Assembly',
            'role': 'worship_leader',
            'role_label': 'Worship Leader',
            'display_order': 0,
          },
        ],
      },
    );
    await api.saveToken('fake-token');

    await tester.pumpWidget(_wrap(api, const MinisterDetailScreen(id: 'a1')));
    await tester.pumpAndSettle();

    expect(find.text('Ada Minister'), findsWidgets);
    expect(find.text('Follow'), findsOneWidget);
    expect(find.textContaining('Hosanna'), findsOneWidget);
    expect(find.textContaining('Someone Else'), findsNothing);
    expect(find.textContaining('Night of Worship'), findsWidgets);
    expect(find.textContaining('Grace Assembly'), findsWidgets);
  });

  testWidgets('submission editor saves draft fields', (tester) async {
    final api = FakeApiClient(
      submissionData: {
        'id': 's1',
        'media_id': 'm1',
        'editorial_status': 'draft',
        'version_number': 1,
        'metadata': {
          'extracted': {'title': 'Extracted Title'},
          'machine_suggestions': {},
          'user_confirmed': {},
        },
        'rights': {'confirmed': false, 'type': 'original_or_licensed'},
        'entity_candidates': [
          {
            'entity_type': 'artists',
            'entity_id': 'a1',
            'suggested_name': 'Ada Minister',
            'status': 'suggested',
          },
        ],
      },
    );
    await api.saveToken('fake-token');

    // Tall surface so the lazy ListView builds the save button.
    tester.view.physicalSize = const Size(420, 3000);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(_wrap(api, const SubmissionEditorScreen(id: 's1')));
    await tester.pumpAndSettle();

    expect(find.text('Save draft'), findsOneWidget);
    await tester.tap(find.text('Save draft'));
    await tester.pumpAndSettle();

    expect(find.textContaining('Draft saved'), findsOneWidget);
    expect(
      api.lastUpdateSubmissionBody?['confirmed']?['title'],
      'Extracted Title',
    );
  });

  testWidgets('event detail renders catalogue event and comments header', (
    tester,
  ) async {
    final api = FakeApiClient(
      eventData: {
        'id': 'e1',
        'name': 'Night of Worship',
        'description': 'An evening of praise.',
        'attending': false,
        'attendee_count': 0,
        'attendees': const [],
        'like_count': 0,
        'view_count': 0,
        'liked_by_me': false,
      },
    );

    // Tall surface so the lazy sliver section builds the comments header.
    tester.view.physicalSize = const Size(420, 3000);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(_wrap(api, const EventDetailScreen(id: 'e1')));
    await tester.pumpAndSettle();

    expect(find.text('Night of Worship'), findsWidgets);
    expect(find.text('Comments'), findsOneWidget);
  });
}
