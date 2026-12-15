import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:expense_tracker/features/page/planning/plan_store.dart';
import 'package:expense_tracker/features/page/planning/plan_form.dart';
import 'package:expense_tracker/features/page/planning/calendar_page.dart';
import 'package:expense_tracker/features/page/planning/voice_entry.dart';
import 'package:expense_tracker/data/model/TransactionModel.dart';

void main() {
  final today = DateTime(2026, 12, 14);
  Plan sample(String kind) => Plan('id', {
    'kind': kind,
    'revision': 2,
    'paid': 300,
    'amount': 1000,
    'due': today.toIso8601String(),
  });
  test('Only goals and loans remain visible with legacy data', () {
    expect(
      [
        'goal',
        'recurring',
        'loan',
      ].map(sample).where((p) => isActivePlan(p.data)).map((p) => p.kind),
      [PlanKind.goal, PlanKind.loan],
    );
  });
  test('Goal deposits and withdrawals respect both bounds', () {
    final p = sample('goal');
    expect(advance(p, 700)['paid'], 1000);
    expect(advance(p, -300)['paid'], 0);
    for (final bad in [-301, 701, 0]) {
      expect(() => advance(p, bad), throwsStateError);
    }
    expect(dailySaving(1000, DateTime(2026, 12, 16), today), 334);
  });
  test('Loans allow partial repayments and reject overpayment', () {
    final p = sample('loan');
    expect(advance(p, 100)['paid'], 400);
    expect(() => advance(p, 701), throwsStateError);
    expect(() => advance(p, -100), throwsStateError);
  });
  test(
    'Voice input checks ambiguous amounts and identifies income and expense',
    () {
      expect(VoiceDraft.parse('Ăn sáng 35 nghìn')!.amount, 35000);
      expect(VoiceDraft.parse('Ăn sáng 35 nghìn')!.category, '1');
      expect(VoiceDraft.parse('lương 12,5 triệu')!.amount, 12500000);
      expect(
        VoiceDraft.parse('lương 12,5 triệu')!.type,
        TransactionType.income,
      );
      expect(VoiceDraft.parse('đổ xăng 100.000 đồng')!.category, '3');
      expect(VoiceDraft.parse('ăn 20k, uống 15k'), isNull);
      expect(VoiceDraft.parse('Ăn sáng ba mươi lăm nghìn đồng')!.amount, 35000);
      expect(
        VoiceDraft.parse('Nhận lương mười hai triệu rưỡi')!.amount,
        12500000,
      );
      expect(VoiceDraft.parse('mua áo một trăm linh năm ngàn')!.amount, 105000);
      expect(VoiceDraft.parse('ăn hai mươi nghìn, uống 15k'), isNull);
      expect(VoiceDraft.parse('không có tiền'), isNull);
    },
  );
  testWidgets('Calendar displays day entries and changes month', (
    tester,
  ) async {
    final now = DateTime.now();
    final item = TransactionModel(
      id: 'tx',
      userId: 'u',
      categoryId: '1',
      walletId: 'w',
      amount: 35000,
      type: TransactionType.expense,
      note: 'Phở bò',
      date: now,
      createdAt: now,
      updatedAt: now,
    );
    await tester.pumpWidget(
      MaterialApp(
        home: CalendarPage(transactions: [item], names: const {'1': 'Ăn uống'}),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.textContaining('Phở bò'), findsOneWidget);
    await tester.tap(find.byTooltip('Tháng trước'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Phở bò'), findsNothing);
    await tester.tap(find.text('Hôm nay'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Phở bò'), findsOneWidget);
  });
  for (final kind in PlanKind.values) {
    testWidgets('Form ${kind.name} validates on small screen', (tester) async {
      tester.view.physicalSize = const Size(360, 740);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      await tester.pumpWidget(MaterialApp(home: PlanForm(kind: kind)));
      await tester.pumpAndSettle();
      await tester.scrollUntilVisible(
        find.text('Tạo mới'),
        120,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.tap(find.text('Tạo mới'));
      await tester.pumpAndSettle();
      expect(find.text('Vui lòng nhập tên'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }
}
