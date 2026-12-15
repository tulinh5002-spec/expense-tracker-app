import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

import '../../../../../data/model/TransactionModel.dart';
import 'transaction_event.dart';
import 'transaction_state.dart';

class TransactionBloc extends Bloc<TransactionEvent, TransactionState> {
  TransactionBloc() : super(TransactionInitial()) {
    on<LoadRecentTransactions>((event, emit) => _watch(event.userId, emit));
    on<AddTransaction>(_onAdd);
    on<DeleteTransaction>(_onDelete);
    on<RefreshTransactions>((event, emit) => _watch(event.userId, emit));
  }

  // One listener per navigation session. Bloc cancels it on close.
  bool _watching = false;
  Future<void> _watch(String uid, Emitter<TransactionState> emit) async {
    if (_watching) return;
    _watching = true;
    emit(TransactionLoading());
    try {
      final changes = FirebaseFirestore.instance
          .collection('Transactions')
          .where('userId', isEqualTo: uid)
          .snapshots(includeMetadataChanges: true)
          .where(
            (snap) =>
                !snap.metadata.hasPendingWrites && !snap.metadata.isFromCache,
          );
      await emit.forEach(
        changes,
        onData: (snapshot) {
          final all = <TransactionModel>[];
          for (final doc in snapshot.docs) {
            try {
              final data = doc.data();
              all.add(
                TransactionModel.fromJson({
                  ...data,
                  // Ưu tiên id từ document nếu field id bị thiếu/sai.
                  'id': data['id'] ?? doc.id,
                }),
              );
            } catch (_) {
              // Bỏ qua record lỗi để không làm hỏng toàn bộ danh sách.
            }
          }

          all.sort((a, b) => b.date.compareTo(a.date));

          return TransactionLoaded(
            transactions: all,
            recent: all.take(5).toList(),
          );
        },
      );
    } catch (e) {
      if (!emit.isDone) emit(TransactionError('Không thể tải giao dịch: $e'));
    } finally {
      _watching = false;
    }
  }

  // ── Thêm mới (optimistic update — không cần gọi lại Firestore) ──
  Future<void> _onAdd(
    AddTransaction event,
    Emitter<TransactionState> emit,
  ) async {
    if (state is! TransactionLoaded) return;
    final current = state as TransactionLoaded;

    // Thêm vào đầu danh sách (mới nhất)
    if (current.transactions.any((item) => item.id == event.transaction.id))
      return;
    final updated = [event.transaction, ...current.transactions];
    final sorted = [...updated]..sort((a, b) => b.date.compareTo(a.date));

    emit(
      TransactionLoaded(transactions: updated, recent: sorted.take(5).toList()),
    );
  }

  // ── Xoá (optimistic update) ─────────────────────────────────────
  Future<void> _onDelete(
    DeleteTransaction event,
    Emitter<TransactionState> emit,
  ) async {
    if (state is! TransactionLoaded) return;
    final current = state as TransactionLoaded;

    final updated = current.transactions
        .where((t) => t.id != event.transactionId)
        .toList();
    final sorted = [...updated]..sort((a, b) => b.date.compareTo(a.date));

    emit(
      TransactionLoaded(transactions: updated, recent: sorted.take(5).toList()),
    );

    // Xoá khỏi Firestore ở nền
    try {
      await FirebaseFirestore.instance
          .collection('Transactions')
          .doc(event.transactionId)
          .delete();
    } catch (_) {
      // TODO: rollback nếu cần
    }
  }
}
