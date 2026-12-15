import 'package:expense_tracker/features/page/SettingsPage/settings_text.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';

import '../../../../data/model/WalletModel.dart';
import '../../../page/HomePage/bloc/wallet_bloc/wallet_bloc.dart';
import '../../../page/HomePage/bloc/wallet_bloc/wallet_event.dart';
import '../../../page/HomePage/bloc/wallet_bloc/wallet_state.dart';
import '../../../page/HomePage/screens/AddWalletScreen.dart';

class ManageWalletsScreen extends StatefulWidget {
  final String userId;
  final WalletBloc walletBloc;

  const ManageWalletsScreen({
    super.key,
    required this.userId,
    required this.walletBloc,
  });

  @override
  State<ManageWalletsScreen> createState() => _ManageWalletsScreenState();
}

class _ManageWalletsScreenState extends State<ManageWalletsScreen> {
  // ── Luxury Design Tokens ────────────────────────────────────────
  static const _bg = Color(0xFF0A0A0F);
  static const _card = Color(0xFF1C1C26);
  static const _gold = Color(0xFFD4A843);
  static const _textPrimary = Color(0xFFF2F0E8);
  static const _textSecondary = Color(0xFF7A7A8C);
  static const _border = Color(0xFF2A2A38);

  // ── Dữ liệu ví từ Firebase ──────────────────────────────────────
  Color _colorFromHex(String hex) {
    try {
      final value = int.parse(hex.replaceAll('#', ''), radix: 16);
      return Color(value | 0xFF000000);
    } catch (_) {
      return _gold;
    }
  }

  String _fmt(double amount) {
    return amount
        .toStringAsFixed(0)
        .replaceAllMapped(
          RegExp(r'(\d)(?=(\d{3})+$)'),
          (match) => '${match[1]}.',
        );
  }

  @override
  Widget build(BuildContext context) {
    return BlocProvider.value(
      value: widget.walletBloc,
      child: Scaffold(
        backgroundColor: _bg,
        body: Stack(
          children: [
            // 1. CHỨA DANH SÁCH
            CustomScrollView(
              physics: const BouncingScrollPhysics(),
              slivers: [
                _buildAppBar(),
                _buildTotalAsset(),
                SliverToBoxAdapter(child: SizedBox(height: 24.h)),
                _buildWalletListHeader(),
                _buildWalletList(),
                SliverToBoxAdapter(
                  child: SizedBox(height: 120.h),
                ), // Chừa chỗ cho nút fixed
              ],
            ),

            // 2. NÚT ADD CỐ ĐỊNH (FIXED BUTTON)
            _buildAddButtonFixed(),
          ],
        ),
      ),
    );
  }

  // --- AppBar Luxury ---
  Widget _buildAppBar() {
    return SliverAppBar(
      backgroundColor: _bg,
      pinned: true,
      elevation: 0,
      leading: IconButton(
        icon: Icon(
          Icons.arrow_back_ios_new_rounded,
          color: _textSecondary,
          size: 18.sp,
        ),
        onPressed: () => Navigator.pop(context),
      ),
      centerTitle: true,
      title: Text(
        tr('VÍ CỦA TÔI'),
        style: TextStyle(
          fontSize: 14.sp,
          fontWeight: FontWeight.w800,
          color: _textPrimary,
          letterSpacing: 1.5,
        ),
      ),
    );
  }

  // --- Tổng tài sản (Luxury Style) ---
  Widget _buildTotalAsset() {
    return SliverToBoxAdapter(
      child: Padding(
        padding: EdgeInsets.symmetric(horizontal: 24.w, vertical: 20.h),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              tr('TỔNG TÀI SẢN HIỆN CÓ'),
              style: TextStyle(
                fontSize: 11.sp,
                color: _textSecondary,
                letterSpacing: 1,
              ),
            ),
            SizedBox(height: 8.h),
            Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                BlocBuilder<WalletBloc, WalletState>(
                  builder: (context, state) {
                    final total = state is WalletLoaded
                        ? state.wallets.fold<double>(
                            0,
                            (sum, wallet) => sum + wallet.balance,
                          )
                        : 0.0;
                    return Text(
                      _fmt(total),
                      style: TextStyle(
                        fontSize: 32.sp,
                        fontWeight: FontWeight.w900,
                        color: _textPrimary,
                      ),
                    );
                  },
                ),
                Padding(
                  padding: EdgeInsets.only(bottom: 6.h, left: 6.w),
                  child: Text(
                    '₫',
                    style: TextStyle(
                      fontSize: 18.sp,
                      color: _gold,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  // --- Header Danh sách ---
  Widget _buildWalletListHeader() {
    return SliverToBoxAdapter(
      child: Padding(
        padding: EdgeInsets.symmetric(horizontal: 24.w, vertical: 10.h),
        child: Row(
          children: [
            Text(
              tr('DANH SÁCH CHI TIẾT'),
              style: TextStyle(
                fontSize: 12.sp,
                fontWeight: FontWeight.w700,
                color: _textSecondary,
              ),
            ),
            const Spacer(),
            Icon(Icons.tune_rounded, color: _gold, size: 18.sp),
          ],
        ),
      ),
    );
  }

  // --- Danh sách ví ---
  Widget _buildWalletList() {
    return BlocBuilder<WalletBloc, WalletState>(
      builder: (context, state) {
        if (state is WalletLoading) {
          return const SliverToBoxAdapter(
            child: Center(child: CircularProgressIndicator(color: _gold)),
          );
        }
        if (state is WalletError) {
          return SliverToBoxAdapter(
            child: Center(
              child: Text(
                state.message,
                style: const TextStyle(color: _textSecondary),
              ),
            ),
          );
        }
        final wallets = state is WalletLoaded ? state.wallets : <WalletModel>[];
        if (wallets.isEmpty) {
          return SliverToBoxAdapter(
            child: Center(
              child: Text(
                tr('Chưa có ví nào'),
                style: TextStyle(color: _textSecondary),
              ),
            ),
          );
        }
        return SliverPadding(
          padding: EdgeInsets.symmetric(horizontal: 24.w),
          sliver: SliverList(
            delegate: SliverChildBuilderDelegate(
              (context, index) => _buildWalletItem(wallets[index]),
              childCount: wallets.length,
            ),
          ),
        );
      },
    );
  }

  // --- Item Ví (Card Design) ---
  Future<void> _rename(WalletModel wallet) async {
    var name = wallet.name;
    final result = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(tr('Đổi tên ví')),
        content: TextFormField(
          initialValue: name,
          autofocus: true,
          maxLength: 40,
          onChanged: (v) => name = v,
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: Text(tr('Huỷ')),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, name.trim()),
            child: Text(tr('Lưu')),
          ),
        ],
      ),
    );
    if (!mounted || result == null || result == wallet.name) return;
    try {
      if (result.isEmpty) throw FormatException();
      await FirebaseFirestore.instance
          .collection('Wallets')
          .doc(wallet.id)
          .update({'name': result});
      if (mounted) widget.walletBloc.add(RefreshWallets(widget.userId));
    } catch (_) {
      if (mounted)
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              result.isEmpty
                  ? tr('Tên ví không được để trống')
                  : tr('Không thể cập nhật ví'),
            ),
          ),
        );
    }
  }

  Widget _buildWalletItem(WalletModel wallet) {
    final accent = _colorFromHex(wallet.colorHex);
    final isCash = wallet.type == WalletType.cash;
    return Container(
      height: 110.h,
      margin: EdgeInsets.only(bottom: 16.h),
      padding: EdgeInsets.all(18.w),
      decoration: BoxDecoration(
        color: _card,
        borderRadius: BorderRadius.circular(24.r),
        border: Border.all(color: _border, width: 1.2.w),
      ),
      child: Row(
        children: [
          // Icon ví
          Container(
            width: 50.w,
            height: 50.w,
            decoration: BoxDecoration(
              color: accent.withValues(alpha: 0.1),
              borderRadius: BorderRadius.circular(16.r),
            ),
            child: Icon(
              isCash ? Icons.payments_rounded : Icons.credit_card_rounded,
              color: accent,
              size: 24.sp,
            ),
          ),
          SizedBox(width: 16.w),

          // Thông tin ví
          Expanded(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  wallet.walletLabel,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 15.sp,
                    fontWeight: FontWeight.w700,
                    color: _textPrimary,
                  ),
                ),
                if (!isCash && wallet.cardNumber != null)
                  Text(
                    '**** ${wallet.cardNumber!.length > 4 ? wallet.cardNumber!.substring(wallet.cardNumber!.length - 4) : wallet.cardNumber}',
                    style: TextStyle(fontSize: 11.sp, color: _textSecondary),
                  ),
              ],
            ),
          ),

          // Số dư
          Column(
            mainAxisAlignment: MainAxisAlignment.center,
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text(
                _fmt(wallet.balance),
                style: TextStyle(
                  fontSize: 16.sp,
                  fontWeight: FontWeight.w800,
                  color: _gold,
                ),
              ),
              Text(
                'VNĐ',
                style: TextStyle(fontSize: 10.sp, color: _textSecondary),
              ),
            ],
          ),
          IconButton(
            tooltip: tr('Đổi tên ví'),
            icon: const Icon(Icons.edit_outlined, color: _gold),
            onPressed: () => _rename(wallet),
          ),
        ],
      ),
    );
  }

  // --- Nút thêm ví (Floating Bottom) ---
  Widget _buildAddButtonFixed() {
    return Positioned(
      bottom: 0,
      left: 0,
      right: 0,
      child: Container(
        padding: EdgeInsets.fromLTRB(24.w, 20.h, 24.w, 34.h),
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [_bg.withValues(alpha: 0), _bg.withValues(alpha: 0.9), _bg],
          ),
        ),
        child: Container(
          height: 56.h,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(18.r),
            boxShadow: [
              BoxShadow(
                color: _gold.withValues(alpha: 0.3),
                blurRadius: 20,
                offset: const Offset(0, 8),
              ),
            ],
          ),
          child: ElevatedButton(
            onPressed: () async {
              await Navigator.push<WalletModel>(
                context,
                MaterialPageRoute(
                  builder: (_) => AddWalletScreen(userId: widget.userId),
                ),
              );
              if (mounted) {
                context.read<WalletBloc>().add(RefreshWallets(widget.userId));
              }
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: _gold,
              foregroundColor: const Color(0xFF1A1200),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(18.r),
              ),
              elevation: 0,
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(Icons.add_circle_outline_rounded, size: 20.sp),
                SizedBox(width: 10.w),
                Text(
                  tr('THÊM VÍ MỚI'),
                  style: TextStyle(
                    fontSize: 14.sp,
                    fontWeight: FontWeight.w900,
                    letterSpacing: 1,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
