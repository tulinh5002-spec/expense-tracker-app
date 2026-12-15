import 'package:shared_preferences/shared_preferences.dart';
import 'package:expense_tracker/features/page/SettingsPage/preferences.dart';
import 'package:expense_tracker/features/page/SettingsPage/pages/display_options.dart';
import 'package:expense_tracker/features/page/SettingsPage/settings_text.dart';
import 'package:expense_tracker/features/page/SettingsPage/app_labels.dart';
import 'package:expense_tracker/features/page/SettingsPage/pages/RecurringRemindersScreen.dart';
import 'package:expense_tracker/features/page/planning/plan_form.dart';
import 'package:expense_tracker/features/page/planning/plan_store.dart';
import 'package:expense_tracker/data/model/RecurringReminderModel.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets(
    'Saving language propagates outside settings and persists per account',
    (t) async {
      SharedPreferences.setMockInitialValues({});
      final prefs = SettingsPrefs(
        await SharedPreferences.getInstance(),
        'alice',
      );
      await t.pumpWidget(
        MaterialApp(
          home: Builder(
            builder: (c) => Scaffold(
              body: TextButton(
                onPressed: () => Navigator.push(
                  c,
                  MaterialPageRoute(
                    builder: (_) =>
                        DisplayOptions(prefs: prefs, language: true),
                  ),
                ),
                child: ValueListenableBuilder<String>(
                  valueListenable: appLanguage,
                  builder: (_, lang, child) => Text(tr('Ví của tôi')),
                ),
              ),
            ),
          ),
        ),
      );
      await t.tap(find.text('Ví của tôi'));
      await t.pumpAndSettle();
      await t.tap(find.text('English'));
      await t.pumpAndSettle();
      await t.ensureVisible(find.text('Save changes'));
      await t.pumpAndSettle();
      await t.tap(find.text('Save changes'));
      await t.pumpAndSettle();
      expect(find.text('My wallets'), findsOneWidget);
      expect(prefs.text.language, 'en');
      expect(SettingsPrefs(prefs.store, 'bob').text.language, 'vi');
    },
  );
  tearDown(() => appLanguage.value = 'vi');
  test('All app translations preserve template parameters', () {
    for (final entry in appLabels.entries) {
      expect(entry.value.length, 4, reason: entry.key);
      Set<String> params(String s) =>
          RegExp(r'\{\d+\}').allMatches(s).map((m) => m[0]!).toSet();
      for (final v in entry.value) {
        expect(params(v), params(entry.key), reason: entry.key);
      }
    }
  });
  testWidgets('Saving goal form updates in five languages', (t) async {
    await t.pumpWidget(
      MaterialApp(
        home: ValueListenableBuilder<String>(
          valueListenable: appLanguage,
          builder: (_, lang, child) => PlanForm(kind: PlanKind.goal),
        ),
      ),
    );
    for (final lang in languages.keys) {
      appLanguage.value = lang;
      await t.pumpAndSettle();
      expect(find.text(tr('Mục tiêu tiết kiệm')), findsOneWidget);
      expect(find.text(tr('Tạo mới')), findsOneWidget);
      if (lang != 'vi') expect(find.text('Tên mục tiêu'), findsNothing);
    }
  });
  for (final auto in [true, false]) {
    testWidgets('Cancel and mark without deduction (auto=$auto)', (t) async {
      final item = RecurringReminder.fromJson({
        'name': 'Home',
        'autoRecordExpense': auto,
        'amount': 50000,
      }, 'a');
      bool? choice;
      await t.pumpWidget(
        MaterialApp(
          home: Builder(
            builder: (c) => Scaffold(
              body: TextButton(
                onPressed: () async {
                  choice = await paymentChoice(c, item);
                },
                child: const Text('open'),
              ),
            ),
          ),
        ),
      );
      Future<void> tap(String label) async {
        await t.tap(find.text(label));
        await t.pumpAndSettle();
      }

      await tap('open');
      await tap('Hủy');
      expect(choice, isNull);
      await tap('open');
      if (auto) {
        await tap('Xác nhận');
        expect(choice, isTrue);
        await tap('open');
        await tap('Ghi chi từ ví đã chọn');
      }
      await tap('Xác nhận');
      expect(choice, isFalse);
    });
  }
}
