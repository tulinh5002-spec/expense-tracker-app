import 'package:flutter_test/flutter_test.dart';
import 'package:expense_tracker/data/model/TransactionModel.dart';
import 'package:expense_tracker/data/model/WalletModel.dart';
import 'package:expense_tracker/features/page/HomePage/screens/wallet_history.dart';

void main() {
  WalletModel wallet(String id, String name) => WalletModel(
    id: id,
    userId: 'u',
    name: name,
    icon: '',
    colorHex: '',
    balance: 100,
    type: WalletType.cash,
  );
  final a = wallet('a', 'Cash'), b = wallet('b', 'Bank');
  final date = DateTime(2026, 1, 1);
  TransactionModel tx(TransactionType type, {String? to}) =>
      TransactionModel.fromJson(
        TransactionModel(
          id: '1',
          userId: 'u',
          categoryId: '1',
          walletId: 'a',
          toWalletId: to,
          amount: 25,
          type: type,
          date: date,
          createdAt: date,
          updatedAt: date,
        ).toJson(),
      );
  test(
    'Transfers affect both wallets. Old transfers have no inferred destination',
    () {
      final transfer = tx(TransactionType.transfer, to: 'b');
      expect(walletMovements(a, [a, b], [transfer], [], []).single.delta, -25);
      expect(walletMovements(b, [a, b], [transfer], [], []).single.delta, 25);
      expect(
        walletMovements(
          b,
          [a, b],
          [tx(TransactionType.transfer), tx(TransactionType.expense)],
          [],
          [],
        ),
        isEmpty,
      );
      expect(
        walletMovements(
          a,
          [a, b],
          [tx(TransactionType.income)],
          [],
          [],
        ).single.delta,
        25,
      );
      expect(
        walletMovements(
          a,
          [a, b],
          [tx(TransactionType.expense)],
          [],
          [],
        ).single.delta,
        -25,
      );
    },
  );
  test(
    'Withdrawal credits chosen wallet, deposits debit source, ignore ambiguous names',
    () {
      final entry = <String, dynamic>{
        'userId': 'u',
        'kind': 'goal',
        'value': -20,
        'wallet': 'Cash',
        'time': date.toIso8601String(),
      };
      final entries = [
        entry,
        {...entry, 'walletId': 'b', 'value': 45},
        {...entry, 'kind': 'loan'},
        {...entry, 'userId': 'other'},
      ];
      expect(walletMovements(a, [a, b], [], entries, []).single.delta, 20);
      expect(walletMovements(b, [a, b], [], entries, []).single.delta, -45);
      expect(
        walletMovements(a, [a, wallet('b', 'Cash')], [], entries, []),
        isEmpty,
      );
    },
  );
}
