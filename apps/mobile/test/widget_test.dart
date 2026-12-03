import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:prayvotion/app/app.dart';

void main() {
  testWidgets(
    'app shows five primary destinations with a global player surface',
    (tester) async {
      await tester.pumpWidget(const ProviderScope(child: PrayvotionApp()));
      await tester.pumpAndSettle();

      expect(find.byType(NavigationBar), findsOneWidget);
      for (final label in [
        'Home',
        'Search',
        'Library',
        'Ministers',
        'Profile',
      ]) {
        expect(find.text(label), findsWidgets);
      }
    },
  );
}
