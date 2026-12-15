import '../model/TransactionModel.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import '../model/RecurringReminderModel.dart';

class RecurringReminderStorage {
  final CollectionReference<Map<String, dynamic>> _items = FirebaseFirestore
      .instance
      .collection('RecurringReminders');

  Future<List<RecurringReminder>> getReminders(String userId) async {
    final result = await _items.where('userId', isEqualTo: userId).get();
    final items = result.docs
        .map((doc) => RecurringReminder.fromJson(doc.data(), doc.id))
        .toList();
    items.sort((a, b) => a.dueDay.compareTo(b.dueDay));
    return items;
  }

  Stream<List<RecurringReminder>> watchReminders(String userId) => _items
      .where('userId', isEqualTo: userId)
      .snapshots()
      .map(
        (snapshot) => snapshot.docs
            .map((doc) => RecurringReminder.fromJson(doc.data(), doc.id))
            .toList(),
      );

  Future<RecurringReminder> save(RecurringReminder reminder) async {
    final ref = reminder.id.isEmpty ? _items.doc() : _items.doc(reminder.id);
    final saved = RecurringReminder(
      id: ref.id,
      userId: reminder.userId,
      categoryId: reminder.categoryId,
      name: reminder.name,
      amount: reminder.amount,
      walletId: reminder.walletId,
      repeat: reminder.repeat,
      dueDay: reminder.dueDay,
      dueMonth: reminder.dueMonth,
      remindDaysBefore: reminder.remindDaysBefore,
      autoRecordExpense: reminder.autoRecordExpense,
      isPaid: reminder.isPaid,
      paidAt: reminder.paidAt,
      createdAt: reminder.createdAt,
    );
    if (reminder.id.isEmpty) {
      await ref.set(saved.toJson());
    } else {
      await ref.update(
        saved.toJson()
          ..remove('paidAt')
          ..remove('isPaid')
          ..remove('createdAt'),
      );
    }
    return saved;
  }

  Future<void> pay(
    RecurringReminder shown, {
    required bool recordExpense,
  }) async {
    final db = FirebaseFirestore.instance;
    final ref = _items.doc(shown.id);
    final expense = db.collection('Transactions').doc();
    final failure = await db.runTransaction<String?>((tx) async {
      final data = (await tx.get(ref)).data();
      if (data == null) return 'Nhắc nhở đã bị xóa.';
      final item = RecurringReminder.fromJson(data, ref.id);
      final now = DateTime.now();
      if (item.paidIn(now)) return null;
      if (item.userId != shown.userId ||
          item.amount != shown.amount ||
          item.walletId != shown.walletId ||
          item.categoryId != shown.categoryId ||
          item.autoRecordExpense != shown.autoRecordExpense ||
          item.name != shown.name ||
          item.repeat != shown.repeat ||
          item.dueIn(now) != shown.dueIn(now))
        return 'Thông tin đã thay đổi. Hãy tải lại.';
      if (recordExpense && item.autoRecordExpense) {
        if (item.walletId.trim().isEmpty) return 'Hãy chọn lại ví.';
        final wallet = db.collection('Wallets').doc(item.walletId);
        final w = (await tx.get(wallet)).data();
        if (w == null || w['userId'] != item.userId) return 'Hãy chọn lại ví.';
        final balance = (w['balance'] as num) - item.amount;
        if (balance < 0) return 'Ví không đủ số dư.';
        tx.update(wallet, {'balance': balance});
        tx.set(
          expense,
          TransactionModel(
            id: expense.id,
            userId: item.userId,
            categoryId: item.categoryId,
            walletId: item.walletId,
            amount: item.amount,
            type: TransactionType.expense,
            note: 'Nhắc nhở: ' + item.name,
            date: now,
            createdAt: now,
            updatedAt: now,
          ).toJson(),
        );
      }
      // Normalize defaults on reminders created before the current rules.
      tx.update(ref, {
        ...item.toJson(),
        'isPaid': true,
        'paidAt': FieldValue.serverTimestamp(),
      });
      return null;
    });
    // Throw outside the callback so Flutter Web preserves the Dart error.
    if (failure != null) throw StateError(failure);
  }

  Future<void> delete(String id) => _items.doc(id).delete();
}
