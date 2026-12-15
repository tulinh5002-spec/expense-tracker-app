import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:expense_tracker/features/page/planning/voice_entry.dart';

void main() {
  for (final action in ['cancel twice', 'back then cancel', 'cancel']) {
    testWidgets('Voice entry preserves underlying route on $action', (
      tester,
    ) async {
      final nav = GlobalKey<NavigatorState>();
      await tester.pumpWidget(
        MaterialApp(navigatorKey: nav, home: const Text('Login')),
      );
      nav.currentState!.push(
        MaterialPageRoute<void>(
          builder: (_) => const Scaffold(body: Text('Wallet 32000')),
        ),
      );
      await tester.pumpAndSettle();
      final result = showDialog<VoiceDraft>(
        context: tester.element(find.text('Wallet 32000')),
        builder: (_) => const VoiceEntry(),
      );
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField), 'ăn sáng 35 nghìn');
      await tester.pump();
      final cancel = tester
          .widget<TextButton>(find.widgetWithText(TextButton, 'Hủy'))
          .onPressed!;
      if (action == 'back then cancel') {
        nav.currentState!.pop();
      } else {
        cancel();
      }
      if (action != 'cancel') cancel();
      await tester.pumpAndSettle();
      expect(await result, isNull);
      expect(find.text('Wallet 32000'), findsOneWidget);
      expect(find.text('Login'), findsNothing);
      expect(tester.takeException(), isNull);
    });
  }
}
