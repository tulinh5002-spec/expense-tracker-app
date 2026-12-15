import 'package:expense_tracker/features/page/HomePage/bloc/wallet_bloc/wallet_event.dart';
import 'package:expense_tracker/features/page/HomePage/bloc/wallet_bloc/wallet_state.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../../data/firebase/WalletStorage.dart';

class WalletBloc extends Bloc<WalletEvent, WalletState> {
  final WalletStorage _walletStorage;

  WalletBloc({WalletStorage? walletStorage})
    : _walletStorage = walletStorage ?? WalletStorage(),
      super(WalletInitial()) {
    on<LoadWallets>((event, emit) => _watch(event.userId, emit));
    on<RefreshWallets>((event, emit) => _watch(event.userId, emit));
    on<AddWallet>(_onAddWallet);
    on<DeleteWallet>(_onDeleteWallet);
  }

  bool _watching = false;
  Future<void> _watch(String uid, Emitter<WalletState> emit) async {
    if (_watching) return;
    _watching = true;
    emit(WalletLoading());
    try {
      await emit.forEach(
        _walletStorage.watchWallets(uid),
        onData: WalletLoaded.new,
      );
    } catch (e) {
      if (!emit.isDone) emit(WalletError('Không thể tải ví: $e'));
    } finally {
      _watching = false;
    }
  }

  // Thêm ví mới vào list hiện tại
  Future<void> _onAddWallet(AddWallet event, Emitter<WalletState> emit) async {
    if (state is WalletLoaded) {
      final current = (state as WalletLoaded).wallets;
      if (current.any((w) => w.id == event.wallet.id)) return;
      emit(WalletLoaded([...current, event.wallet]));
    }
  }

  // Xóa ví khỏi list
  Future<void> _onDeleteWallet(
    DeleteWallet event,
    Emitter<WalletState> emit,
  ) async {
    if (state is WalletLoaded) {
      final success = await _walletStorage.deleteWallet(event.walletId);
      if (!success) return;
      final current = (state as WalletLoaded).wallets;
      emit(WalletLoaded(current.where((w) => w.id != event.walletId).toList()));
    }
  }
}
