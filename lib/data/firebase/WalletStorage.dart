import 'package:cloud_firestore/cloud_firestore.dart';

import '../model/WalletModel.dart';

class WalletStorage {
  Future<WalletModel> addWallet(
    String userId,
    String name,
    String icon,
    String colorHex,
    double balance,
    WalletType type,
    String? cardNumber,
  ) async {
    final docRef = FirebaseFirestore.instance.collection('Wallets').doc();
    final wallet = WalletModel(
      id: docRef.id,
      userId: userId,
      name: name,
      icon: icon,
      colorHex: colorHex,
      balance: balance,
      type: type,
      cardNumber: cardNumber,
    );
    await docRef.set({
      ...wallet.toJson(),
      'createdAt': FieldValue.serverTimestamp(),
      'openingBalance': balance,
    });
    return wallet;
  }

  Stream<List<WalletModel>> watchWallets(String uid) => FirebaseFirestore
      .instance
      .collection('Wallets')
      .where('userId', isEqualTo: uid)
      .snapshots(includeMetadataChanges: true)
      .where(
        (snap) => !snap.metadata.hasPendingWrites && !snap.metadata.isFromCache,
      )
      .map(
        (snap) => snap.docs
            .map((doc) => WalletModel.fromJson({...doc.data(), 'id': doc.id}))
            .toList(),
      );

  Future<List<WalletModel>> getWallets(String userId) async {
    final snapshot = await FirebaseFirestore.instance
        .collection('Wallets')
        .where('userId', isEqualTo: userId)
        .get();

    return snapshot.docs
        .map((doc) => WalletModel.fromJson({...doc.data(), 'id': doc.id}))
        .toList();
  }

  Future<bool> deleteWallet(String walletId) async {
    try {
      await FirebaseFirestore.instance
          .collection('Wallets')
          .doc(walletId)
          .delete();
      return true;
    } catch (_) {
      return false;
    }
  }
}
