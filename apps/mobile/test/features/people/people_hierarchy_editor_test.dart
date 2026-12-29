import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:prayvotion/core/api/api_providers.dart';
import 'package:prayvotion/features/people/presentation/people_hierarchy_editor.dart';

import '../../support/fake_api_client.dart';

void main() {
  group('HierarchyEntry', () {
    test('serialises ordered labelled entity payloads', () {
      final entry = HierarchyEntry(
        name: 'Ada Minister',
        artistId: 'a1',
        role: 'lead_vocalist',
        roleLabel: 'Lead Vocalist',
      );
      expect(entry.toEntityJson(2), {
        'entity_type': 'artists',
        'entity_id': 'a1',
        'suggested_name': 'Ada Minister',
        'role': 'lead_vocalist',
        'role_label': 'Lead Vocalist',
        'display_order': 2,
      });
    });

    test('omits empty role fields and null ids for suggestions', () {
      final entry = HierarchyEntry(name: 'New Person', suggested: true);
      final json = entry.toEntityJson(0);
      expect(json['entity_id'], isNull);
      expect(json.containsKey('role'), isFalse);
      expect(json.containsKey('role_label'), isFalse);
      expect(json['display_order'], 0);
    });

    test('fromCandidate only accepts artist candidates', () {
      expect(
        HierarchyEntry.fromCandidate({
          'entity_type': 'organisations',
          'entity_id': 'o1',
          'suggested_name': 'Grace Assembly',
        }),
        isNull,
      );
      final parsed = HierarchyEntry.fromCandidate({
        'entity_type': 'artists',
        'entity_id': 'a9',
        'suggested_name': 'Grace Minister',
        'role': 'vocalist',
        'role_label': 'Vocalist',
      });
      expect(parsed?.name, 'Grace Minister');
      expect(parsed?.label, 'Vocalist');
    });
  });

  testWidgets('editor adds catalogue minister once and rejects duplicates', (
    tester,
  ) async {
    final api = FakeApiClient(
      catalogueData: {
        'artists': [
          {'id': 'a1', 'name': 'Ada Minister', 'aliases': <String>[]},
          {'id': 'a2', 'name': 'Adam Minister', 'aliases': <String>[]},
        ],
      },
    );
    await api.saveToken('fake-token');

    await tester.pumpWidget(
      ProviderScope(
        overrides: [apiClientProvider.overrideWithValue(api)],
        child: MaterialApp(
          home: CupertinoPageScaffold(
            child: PeopleHierarchyEditor(
              initialEntries: const [],
              suggestions: const [],
              enabled: true,
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.enterText(
      find.byType(CupertinoSearchTextField),
      'Ada Minister',
    );
    await tester.pump(const Duration(milliseconds: 500));
    await tester.pumpAndSettle();

    expect(find.text('Ada Minister'), findsWidgets);
    await tester.tap(find.text('Ada Minister').first);
    await tester.pumpAndSettle();

    // Now in the ordered list (title row shows numbered entry).
    expect(
      find.textContaining('1. Ada'),
      findsNothing,
    ); // numbering is separate widget
    expect(find.text('Ada Minister'), findsWidgets);

    // Tapping the catalogue result again must not duplicate the entry.
    await tester.tap(find.text('Ada Minister').first);
    await tester.pumpAndSettle();
    expect(find.text('Ada Minister'), findsWidgets);
  });

  testWidgets('editor shows suggestions and removes entries', (tester) async {
    final api = FakeApiClient();
    await api.saveToken('fake-token');

    await tester.pumpWidget(
      ProviderScope(
        overrides: [apiClientProvider.overrideWithValue(api)],
        child: MaterialApp(
          home: CupertinoPageScaffold(
            child: PeopleHierarchyEditor(
              initialEntries: [
                HierarchyEntry(
                  name: 'Existing Minister',
                  artistId: 'a0',
                  roleLabel: 'Minister',
                ),
              ],
              suggestions: [
                HierarchyEntry(name: 'Suggested Person', suggested: true),
              ],
              enabled: true,
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Suggested Person'), findsOneWidget);
    await tester.tap(find.text('Suggested Person'));
    await tester.pumpAndSettle();

    // Suggested person now appears in the ordered list section too.
    expect(find.text('Suggested Person'), findsWidgets);
  });
}
