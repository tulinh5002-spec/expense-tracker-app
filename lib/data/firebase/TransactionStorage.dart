import 'package:cloud_firestore/cloud_firestore.dart';
import '../model/TransactionModel.dart';

class TransactionStorage {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  Future<void> saveTransaction({
    required String userId,
    required String categoryId,
    required String walletId,
    required double amount,
    required TransactionType type,
    String? note,
    required DateTime date,
    String? toWalletId, // Dùng riêng cho trường hợp Chuyển khoản
  }) async {
    if (!amount.isFinite || amount <= 0) throw ArgumentError.value(amount);
    final wallets = _firestore.collection('Wallets');
    final batch = _firestore.batch();
    // update requires existing wallets. The server applies all increments and
    // the history entry atomically, including concurrent deposits.
    batch.update(wallets.doc(walletId), {
      'balance': FieldValue.increment(
        type == TransactionType.income ? amount : -amount,
      ),
    });
    if (type == TransactionType.transfer) {
      if (toWalletId == null || toWalletId.isEmpty || toWalletId == walletId) {
        throw ArgumentError('Vui lòng chọn hai ví khác nhau');
      }
      batch.update(wallets.doc(toWalletId), {
        'balance': FieldValue.increment(amount),
      });
    }
    final docRef = _firestore.collection('Transactions').doc();
    final transactionModel = TransactionModel(
      id: docRef.id,
      userId: userId,
      categoryId: categoryId,
      walletId: walletId,
      toWalletId: type == TransactionType.transfer ? toWalletId : null,
      amount: amount,
      type: type,
      note: note,
      date: date,
      createdAt: DateTime.now(),
      updatedAt: DateTime.now(),
    );

    batch.set(docRef, transactionModel.toJson());
    await batch.commit();
  }
}
