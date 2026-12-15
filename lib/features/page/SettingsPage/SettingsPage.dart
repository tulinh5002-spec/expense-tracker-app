import 'pages/RecurringRemindersScreen.dart';
import '../HomePage/bloc/transaction_bloc/transaction_event.dart';
import '../HomePage/bloc/wallet_bloc/wallet_event.dart';
import '../../auth/session_method.dart';
import '../../auth/device_lock.dart';
import 'pages/activity_page.dart';
import 'settings_text.dart';
import 'monthly_report.dart';
import 'pages/account_form.dart';
import 'pages/display_options.dart';
import 'pages/help_session.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'dart:async';
import 'package:flutter/foundation.dart';
import '../HomePage/bloc/transaction_bloc/transaction_bloc.dart';
import '../HomePage/bloc/transaction_bloc/transaction_state.dart';
import 'preferences.dart';
import 'package:expense_tracker/data/repositories/prefs/UserPrefsService.dart';
import 'package:expense_tracker/features/page/HomePage/bloc/wallet_bloc/wallet_bloc.dart';
import 'package:expense_tracker/features/page/HomePage/bloc/wallet_bloc/wallet_state.dart';
import 'package:expense_tracker/features/page/SettingsPage/pages/ManageWalletsScreen.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';

import '../../../data/model/UserModel.dart';
import '../../../data/model/CategoryModel.dart';
import '../../auth/screens/LoginScreen.dart';
import 'constants/settings_colors.dart';
import 'models/setting_item.dart';
import 'widgets/danger_buttons.dart';
import 'widgets/profile_card.dart';
import 'widgets/settings_section.dart';
import 'widgets/settings_toggle.dart';
import '../add_transaction/models/sample_data.dart';
import 'pages/BudgetScreen.dart';
import 'pages/DataExportScreen.dart';
import 'pages/AppRatingDialog.dart';
import 'pages/CategoryManagementScreen.dart';

class SettingsPage extends StatefulWidget {
  final SettingsPrefs prefs;
  final ValueChanged<UserModel> onProfileChanged;
  final VoidCallback onPreferencesChanged;
  final UserModel user;
  final List<CategoryModel> categories;
  final VoidCallback onCategoriesChanged;

  const SettingsPage({
    super.key,
    required this.user,
    required this.prefs,
    required this.onProfileChanged,
    required this.onPreferencesChanged,
    this.categories = const [],
    required this.onCategoriesChanged,
  });

  @override
  State<SettingsPage> createState() => _SettingsPageState();
}

class _SettingsPageState extends State<SettingsPage>
    with SingleTickerProviderStateMixin, WidgetsBindingObserver {
  late final AnimationController _fadeCtrl;
  late final Animation<double> _fadeAnim;

  bool _notifTransaction = true;
  bool _notifBudget = true;
  bool _notifReport = false;

  bool _hideBalance = false;

  late UserModel _currentUser;

  @override
  void initState() {
    _currentUser = widget.user;
    super.initState();
    SystemChrome.setSystemUIOverlayStyle(
      const SystemUiOverlayStyle(
        statusBarColor: Colors.transparent,
        statusBarIconBrightness: Brightness.light,
      ),
    );
    _fadeCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 700),
    );
    _fadeAnim = CurvedAnimation(parent: _fadeCtrl, curve: Curves.easeOut);
    _fadeCtrl.forward();
    _loadSettings();
    _loadAvatar();
    SessionMethod.passwordUid.addListener(_methodChanged);
    WidgetsBinding.instance.addObserver(this);
    _schedule();
    final bloc = context.read<TransactionBloc>();
    _subscription = bloc.stream.listen(_check);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _check(bloc.state);
    });
  }

  Uint8List? _photo;
  Future<void> _loadAvatar() async {
    try {
      final doc = await FirebaseFirestore.instance
          .collection('Users')
          .doc(widget.user.id)
          .get();
      if (mounted)
        setState(() => _photo = (doc.data()?['avatarJpeg'] as Blob?)?.bytes);
    } catch (_) {
      /* Keep initials or the local icon available offline. */
    }
  }

  int _section = 0;
  bool _deleting = false;
  Set<String>? _seen;
  final _overLimit = <String>{};
  late final StreamSubscription<TransactionState> _subscription;

  void _loadSettings() {
    _notifTransaction = widget.prefs.enabled('notif_transaction');
    _notifBudget = widget.prefs.enabled('notif_budget');
    _notifReport = widget.prefs.enabled('notif_report');
    _hideBalance = widget.prefs.enabled('hide_balance');
  }

  Future<void> _saveSetting(String key, bool value) async {
    try {
      if (!await widget.prefs.setFlag(key, value)) throw StateError(key);
      if (!mounted) return;
      if (key == 'hide_balance') widget.onPreferencesChanged();
      if (value && (key == 'notif_budget' || key == 'notif_report'))
        _check(context.read<TransactionBloc>().state);
    } catch (_) {
      if (!mounted) return;
      setState(_loadSettings);
      _showSnack(tr('Không thể lưu cài đặt'), color: SettingsColors.red);
    }
  }

  Future<void> _check(TransactionState state) async {
    if (!mounted || state is! TransactionLoaded || _deleting) return;
    final ids = state.transactions.map((t) => t.id).toSet();
    final previous = _seen;
    _seen = ids;
    if (previous != null &&
        _notifTransaction &&
        ids.difference(previous).isNotEmpty) {
      _showSnack(tr('Có giao dịch mới trong sổ thu chi.'));
    }
    _deliver();
    if (!mounted || !_notifBudget) return;
    try {
      final budgets = await FirebaseFirestore.instance
          .collection('Budgets')
          .where('userId', isEqualTo: widget.user.id)
          .get();
      if (!mounted || !_notifBudget || _deleting || _seen != ids) return;
      final exceeded = <String>{};
      for (final b in budgets.docs) {
        final data = b.data();
        final limit = data['limitAmount'] as num? ?? 0;
        if (limit > 0 &&
            (state.expenseByCategory[data['categoryId']] ?? 0) > limit)
          exceeded.add(b.id);
      }
      if (exceeded.difference(_overLimit).isNotEmpty)
        _showSnack(
          trf("Bạn có {0} ngân sách vượt hạn mức tháng này.", [
            exceeded.length,
          ]),
          color: SettingsColors.red,
        );
      _overLimit
        ..clear()
        ..addAll(exceeded);
    } catch (_) {
      if (mounted && !_deleting)
        _showSnack(
          tr('Chưa kiểm tra được hạn mức ngân sách.'),
          color: SettingsColors.red,
        );
    }
  }

  SettingsText get t => widget.prefs.text;
  Timer? _timer;
  bool _reportBusy = false;

  void _schedule() {
    _timer?.cancel();
    final now = DateTime.now();
    final next = DateTime(now.year, now.month + 1);
    final remaining = next.difference(now);
    _timer = Timer(
      remaining.inHours >= 24
          ? const Duration(hours: 24)
          : remaining + const Duration(seconds: 1),
      () {
        if (!mounted) return;
        _schedule();
        _deliver();
      },
    );
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _schedule();
      _deliver();
    }
  }

  Future<void> _deliver() async {
    if (!mounted ||
        _deleting ||
        !_notifReport ||
        _reportBusy ||
        WidgetsBinding.instance.lifecycleState == AppLifecycleState.paused ||
        WidgetsBinding.instance.lifecycleState == AppLifecycleState.hidden)
      return;
    final now = DateTime.now();
    final key = widget.prefs.reportKey(now);
    final store = widget.prefs.store;
    if (!widget.prefs.reportDue(now)) return;
    final state = context.read<TransactionBloc>().state;
    if (state is! TransactionLoaded) return;
    _reportBusy = true;
    try {
      final data = MonthlyReport.previous(now, state.transactions);
      final messenger = ScaffoldMessenger.of(context);
      messenger.showSnackBar(
        SnackBar(
          duration: const Duration(seconds: 10),
          content: Text('${t("Báo cáo tháng")} · ${data.period}'),
          action: SnackBarAction(
            label: t('Xem báo cáo'),
            onPressed: () {
              if (mounted &&
                  !_deleting &&
                  FirebaseAuth.instance.currentUser?.uid == widget.user.id)
                showReport(context, t, report: data);
            },
          ),
        ),
      );
      await store.setBool(key, true);
    } finally {
      _reportBusy = false;
    }
  }

  Future<void> _toggleReport(bool value) async {
    if (_reportBusy) return;
    _reportBusy = true;
    try {
      if (!await widget.prefs.setReports(value, DateTime.now()))
        throw StateError('prefs');
      if (!mounted) return;
      setState(() => _notifReport = value);
      if (value) {
        final state = context.read<TransactionBloc>().state;
        await showReport(
          context,
          t,
          preview: true,
          report: state is TransactionLoaded
              ? MonthlyReport.previous(DateTime.now(), state.transactions)
              : null,
        );
      }
    } catch (_) {
      if (mounted) _showSnack(t('Không thể lưu. Kiểm tra kết nối và thử lại.'));
    } finally {
      _reportBusy = false;
    }
  }

  Future<R?> _page<R>(Widget page) {
    final theme = ThemeData(
      brightness: Brightness.dark,
      scaffoldBackgroundColor: SettingsColors.bg,
      colorScheme: ColorScheme.fromSeed(
        seedColor: SettingsColors.gold,
        brightness: Brightness.dark,
        primary: SettingsColors.goldLight,
        surface: SettingsColors.card,
      ),
      appBarTheme: const AppBarTheme(
        backgroundColor: SettingsColors.bg,
        centerTitle: true,
        titleTextStyle: TextStyle(
          fontSize: 19,
          fontWeight: FontWeight.w700,
          color: Colors.white,
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: SettingsColors.surface,
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(14)),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          minimumSize: const Size(0, 52),
          foregroundColor: Colors.black,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
          ),
        ),
      ),
    );
    return Navigator.push<R>(
      context,
      MaterialPageRoute(
        builder: (_) => Theme(data: theme, child: page),
      ),
    );
  }

  Future<void> _options(bool language) async {
    if (await _page<bool>(
              DisplayOptions(prefs: widget.prefs, language: language),
            ) ==
            true &&
        mounted) {
      setState(() {});
      widget.onPreferencesChanged();
      _showSnack(t('Đã lưu thay đổi'));
    }
  }

  Future<void> _session() async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) {
      _showSnack(t('Kiểm tra lại thông tin'));
      return;
    }
    if (await _page<bool>(SessionPage(user: user, t: t)) == true && mounted)
      await _logout();
  }

  Future<void> _changePassword() async {
    if (await _page<bool>(
              AccountForm(user: _currentUser, text: t, password: true),
            ) ==
            true &&
        mounted)
      _showSnack(t('Đã lưu thay đổi'));
  }

  Future<void> _editProfile() async {
    final user = await _page<UserModel>(
      AccountForm(user: _currentUser, text: t),
    );
    if (!mounted || user == null) return;
    setState(() => _currentUser = user);
    widget.onProfileChanged(user);
    _loadAvatar();
    _showSnack(t('Đã lưu thay đổi'));
  }

  Future<bool> _verifyDeletion(User user) async {
    if (user.providerData.any((p) => p.providerId == 'password') &&
        user.email != null) {
      var password = '';
      final ok = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: Text(tr('Xác minh trước khi xoá')),
          content: TextField(
            autofocus: true,
            obscureText: true,
            onChanged: (v) => password = v,
            decoration: InputDecoration(
              labelStyle: TextStyle(color: SettingsColors.textSecondary),
              labelText: tr('Mật khẩu hiện tại'),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: Text(tr('Huỷ')),
            ),
            TextButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: Text(tr('Xác minh và xoá')),
            ),
          ],
        ),
      );
      if (ok != true || password.isEmpty) return false;
      await user.reauthenticateWithCredential(
        EmailAuthProvider.credential(email: user.email!, password: password),
      );
    } else if (user.providerData.any((p) => p.providerId == 'google.com')) {
      if (kIsWeb) {
        await user.reauthenticateWithPopup(GoogleAuthProvider());
      } else {
        await user.reauthenticateWithProvider(GoogleAuthProvider());
      }
    } else {
      return false;
    }
    return mounted && FirebaseAuth.instance.currentUser?.uid == user.uid;
  }

  void _methodChanged() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    SessionMethod.passwordUid.removeListener(_methodChanged);
    WidgetsBinding.instance.removeObserver(this);
    _timer?.cancel();
    _subscription.cancel();
    _fadeCtrl.dispose();
    super.dispose();
  }

  // ── Actions ──────────────────────────────────────────────────────
  Future<void> _logout() async {
    final confirmed = await _showConfirmDialog(
      title: t('Đăng xuất'),
      message: tr('Bạn có chắc muốn đăng xuất khỏi tài khoản không?'),
      confirmText: t('Đăng xuất'),
      confirmColor: SettingsColors.red,
    );
    if (!confirmed) return;
    await FirebaseAuth.instance.signOut();
    await UserPrefsService.clearUser();
    if (!mounted) return;

    Navigator.pushAndRemoveUntil(
      context,
      MaterialPageRoute(builder: (_) => const LoginScreen()),
      (_) => false,
    );
  }

  Future<void> _deleteAccount() async {
    final confirmed = await _showConfirmDialog(
      title: t('Xoá tài khoản'),
      message: tr(
        'Hành động này không thể hoàn tác. Tất cả dữ liệu sẽ bị xoá vĩnh viễn.',
      ),
      confirmText: t('Xoá tài khoản'),
      confirmColor: SettingsColors.red,
    );
    if (!confirmed) return;

    if (!mounted || _deleting) return;
    setState(() => _deleting = true);
    try {
      final user = FirebaseAuth.instance.currentUser;
      if (user == null) throw Exception(tr('Phiên đăng nhập đã hết hạn'));

      if (!await _verifyDeletion(user)) return;
      final firestore = FirebaseFirestore.instance;
      final batch = firestore.batch();
      for (final collectionName in [
        'Transactions',
        'Wallets',
        'Budgets',
        'Categories',
        'Plans',
        'PlanEntries',
        'RecurringReminders',
      ]) {
        final snapshot = await firestore
            .collection(collectionName)
            .where('userId', isEqualTo: user.uid)
            .get(const GetOptions(source: Source.server));
        for (final doc in snapshot.docs) {
          batch.delete(doc.reference);
        }
      }
      batch.delete(firestore.collection('Users').doc(user.uid));
      await batch.commit();
      await user.delete();
      final store = widget.prefs.store;
      for (final key in store.getKeys().where(
        (key) =>
            key.startsWith(widget.prefs.key('')) ||
            key == 'rating.${user.uid}' ||
            key == 'feedback.${user.uid}',
      )) {
        await store.remove(key);
      }
      await UserPrefsService.clearUser();

      if (!mounted) return;
      Navigator.pushAndRemoveUntil(
        context,
        MaterialPageRoute(builder: (_) => const LoginScreen()),
        (_) => false,
      );
    } on FirebaseAuthException catch (e) {
      if (!mounted) return;
      _showSnack(
        e.code == 'requires-recent-login'
            ? tr('Vui lòng đăng nhập lại trước khi xoá tài khoản')
            : trf("Không thể xoá tài khoản: {0}", [e.message]),
        color: SettingsColors.red,
      );
    } catch (e) {
      if (!mounted) return;
      _showSnack(
        trf("Không thể xoá tài khoản: {0}", [e]),
        color: SettingsColors.red,
      );
    } finally {
      if (mounted) setState(() => _deleting = false);
    }
  }

  Future<void> _avatar() async {
    final value = await showModalBottomSheet<String>(
      context: context,
      backgroundColor: SettingsColors.card,
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                t('Ảnh đại diện'),
                style: TextStyle(color: Colors.white, fontSize: 18),
              ),
              TextButton.icon(
                onPressed: () => Navigator.pop(ctx, 'upload'),
                icon: const Icon(Icons.add_a_photo_outlined),
                label: Text(
                  t('Tải ảnh lên'),
                  style: const TextStyle(color: SettingsColors.gold),
                ),
              ),
              if (_photo == null)
                Wrap(
                  children: [
                    for (final emoji in [
                      '🐷',
                      '🐯',
                      '🐼',
                      '🐸',
                      '🦊',
                      '🐱',
                      '🌻',
                      '🌙',
                      '🚀',
                      '💎',
                    ])
                      TextButton(
                        onPressed: () => Navigator.pop(ctx, emoji),
                        child: Text(
                          emoji,
                          style: const TextStyle(fontSize: 30),
                        ),
                      ),
                  ],
                ),
              TextButton(
                onPressed: () => Navigator.pop(ctx, ''),
                child: Text(
                  t(_photo == null ? 'Dùng chữ cái đầu' : 'Xoá ảnh'),
                  style: TextStyle(color: SettingsColors.gold),
                ),
              ),
            ],
          ),
        ),
      ),
    );
    if (value == null) return;
    if (!mounted) return;
    if (value == 'upload') {
      await _editProfile();
      return;
    }
    if (_photo != null) {
      try {
        await FirebaseFirestore.instance
            .collection('Users')
            .doc(widget.user.id)
            .update({'avatarJpeg': FieldValue.delete()});
        if (!mounted) return;
        _photo = null;
      } catch (_) {
        if (mounted)
          _showSnack(t('Không thể lưu. Kiểm tra kết nối và thử lại.'));
        return;
      }
    }
    final key = widget.prefs.key('avatar');
    if (value.isEmpty) {
      await widget.prefs.store.remove(key);
    } else {
      await widget.prefs.store.setString(key, value);
    }
    if (mounted) setState(() {});
  }

  Future<bool> _showConfirmDialog({
    required String title,
    required String message,
    required String confirmText,
    required Color confirmColor,
  }) async {
    return await showDialog<bool>(
          context: context,
          builder: (_) => Dialog(
            backgroundColor: SettingsColors.card,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(24.r),
            ),
            child: Padding(
              padding: EdgeInsets.all(24.w),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: 56.w,
                    height: 56.w,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: confirmColor.withValues(alpha: 0.12),
                    ),
                    child: Icon(
                      Icons.warning_amber_rounded,
                      color: confirmColor,
                      size: 28.sp,
                    ),
                  ),
                  SizedBox(height: 16.h),
                  Text(
                    title,
                    style: TextStyle(
                      fontSize: 18.sp,
                      fontWeight: FontWeight.w700,
                      color: SettingsColors.textPrimary,
                    ),
                  ),
                  SizedBox(height: 8.h),
                  Text(
                    message,
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 13.sp,
                      color: SettingsColors.textSecondary,
                      height: 1.5,
                    ),
                  ),
                  SizedBox(height: 24.h),
                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton(
                          onPressed: () => Navigator.pop(context, false),
                          style: OutlinedButton.styleFrom(
                            foregroundColor: SettingsColors.textSecondary,
                            side: BorderSide(
                              color: SettingsColors.border,
                              width: 1.w,
                            ),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12.r),
                            ),
                            padding: EdgeInsets.symmetric(vertical: 13.h),
                          ),
                          child: Text(
                            tr('Huỷ'),
                            style: TextStyle(fontSize: 14.sp),
                          ),
                        ),
                      ),
                      SizedBox(width: 12.w),
                      Expanded(
                        child: ElevatedButton(
                          onPressed: () => Navigator.pop(context, true),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: confirmColor,
                            foregroundColor: Colors.white,
                            elevation: 0,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12.r),
                            ),
                            padding: EdgeInsets.symmetric(vertical: 13.h),
                          ),
                          child: Text(
                            confirmText,
                            style: TextStyle(
                              fontSize: 14.sp,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ) ??
        false;
  }

  void _showSnack(String msg, {Color color = SettingsColors.green}) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          msg,
          style: TextStyle(color: SettingsColors.textPrimary, fontSize: 13.sp),
        ),
        backgroundColor: color,
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12.r),
        ),
        margin: EdgeInsets.symmetric(horizontal: 20.w, vertical: 12.h),
      ),
    );
  }

  // ── Build ────────────────────────────────────────────────────────
  @override
  Widget build(BuildContext context) {
    return AbsorbPointer(
      absorbing: _deleting,
      child: Scaffold(
        backgroundColor: SettingsColors.bg,
        body: FadeTransition(
          opacity: _fadeAnim,
          child: SafeArea(
            child: CustomScrollView(
              physics: const BouncingScrollPhysics(),
              slivers: [
                SliverToBoxAdapter(child: _buildHeader()),
                SliverToBoxAdapter(child: SizedBox(height: 20.h)),
                SliverToBoxAdapter(
                  child: GestureDetector(
                    onTap: _editProfile,
                    child: ProfileCard(
                      user: _currentUser,
                      photo: _photo,
                      avatar: widget.prefs.store.getString(
                        widget.prefs.key('avatar'),
                      ),
                      onEditAvatar: _avatar,
                      onEditProfile: _editProfile,
                      memberLabel: t.pick(
                        'Thành viên từ',
                        'Member since',
                        '登録',
                        '가입일',
                        "加入日期",
                      ),
                    ),
                  ),
                ),
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 14),
                    child: SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      padding: const EdgeInsets.symmetric(horizontal: 18),
                      child: Row(
                        children: [
                          for (final entry in [
                            'Tất cả',
                            'Ví & ngân sách',
                            'Thông báo',
                            'Bảo mật',
                            'Ứng dụng',
                            'Hỗ trợ',
                          ].asMap().entries)
                            Padding(
                              padding: const EdgeInsets.only(right: 8),
                              child: ChoiceChip(
                                showCheckmark: false,
                                selected: _section == entry.key,
                                selectedColor: SettingsColors.gold,
                                backgroundColor: SettingsColors.card,
                                side: const BorderSide(
                                  color: SettingsColors.border,
                                ),
                                label: Text(
                                  t(entry.value),
                                  style: TextStyle(
                                    color: _section == entry.key
                                        ? Colors.black
                                        : Colors.white,
                                  ),
                                ),
                                onSelected: (_) =>
                                    setState(() => _section = entry.key),
                              ),
                            ),
                        ],
                      ),
                    ),
                  ),
                ),
                if (_deleting)
                  const SliverToBoxAdapter(child: LinearProgressIndicator()),
                if (_section == 0 || _section == 1)
                  SliverToBoxAdapter(
                    child: SettingsSection(
                      title: t('💳  Tài khoản & Ví'),
                      items: [
                        SettingItem(
                          icon: Icons.account_balance_wallet_rounded,
                          color: SettingsColors.gold,
                          label: t('Quản lý ví'),
                          subtitle:
                              context.watch<WalletBloc>().state is WalletLoaded
                              ? '${(context.watch<WalletBloc>().state as WalletLoaded).wallets.length} ' +
                                    t('ví đang hoạt động')
                              : '...',
                          onTap: () {
                            final walletBloc = context.read<WalletBloc>();
                            Navigator.push(
                              context,
                              MaterialPageRoute(
                                builder: (_) => BlocProvider.value(
                                  value: walletBloc,
                                  child: ManageWalletsScreen(
                                    userId: widget.user.id,
                                    walletBloc: walletBloc,
                                  ),
                                ),
                              ),
                            );
                          },
                        ),
                        SettingItem(
                          icon: Icons.category_rounded,
                          color: SettingsColors.purple,
                          label: t('Danh mục thu chi'),
                          subtitle: t('Quản lý cả khoản thu và khoản chi'),
                          onTap: () {
                            Navigator.push(
                              context,
                              MaterialPageRoute(
                                builder: (_) => CategoryManagementScreen(
                                  userId: widget.user.id,
                                  categories: widget.categories.isNotEmpty
                                      ? widget.categories
                                      : SampleData.categories,
                                  onChanged: widget.onCategoriesChanged,
                                ),
                              ),
                            );
                          },
                        ),
                        SettingItem(
                          icon: Icons.savings_rounded,
                          color: SettingsColors.green,
                          label: t('Ngân sách'),
                          subtitle: t('Thiết lập hạn mức chi tiêu'),
                          onTap: () {
                            Navigator.push(
                              context,
                              MaterialPageRoute(
                                builder: (_) => BudgetScreen(
                                  userId: widget.user.id,
                                  categories: widget.categories.isNotEmpty
                                      ? widget.categories
                                      : SampleData.categories,
                                ),
                              ),
                            );
                          },
                        ),
                      ],
                    ),
                  ),
                SliverToBoxAdapter(child: SizedBox(height: 16.h)),
                if (_section == 0 || _section == 2)
                  SliverToBoxAdapter(
                    child: SettingsSection(
                      title: t('🔔  Thông báo'),
                      items: [
                        SettingItem(
                          icon: Icons.receipt_long_rounded,
                          color: SettingsColors.blue,
                          label: t('Giao dịch mới'),
                          subtitle: t(
                            'Hiện trong ứng dụng khi có giao dịch mới',
                          ),
                          trailing: SettingsToggle(
                            value: _notifTransaction,
                            onChanged: (v) {
                              setState(() => _notifTransaction = v);
                              _saveSetting('notif_transaction', v);
                            },
                          ),
                        ),
                        SettingItem(
                          icon: Icons.pie_chart_rounded,
                          color: SettingsColors.red,
                          label: t('Cảnh báo ngân sách'),
                          subtitle: t(
                            'Kiểm tra khi tải giao dịch trong ứng dụng',
                          ),
                          trailing: SettingsToggle(
                            value: _notifBudget,
                            onChanged: (v) {
                              setState(() => _notifBudget = v);
                              _saveSetting('notif_budget', v);
                            },
                          ),
                        ),
                        SettingItem(
                          icon: Icons.bar_chart_rounded,
                          color: SettingsColors.gold,
                          label: t('Báo cáo tháng'),
                          subtitle: t('Ngày 1 hoặc lần mở ứng dụng tiếp theo'),
                          trailing: SettingsToggle(
                            value: _notifReport,
                            onChanged: _toggleReport,
                          ),
                        ),
                        SettingItem(
                          icon: Icons.insights_outlined,
                          color: SettingsColors.green,
                          label: t('Xem báo cáo'),
                          subtitle: t('Báo cáo tháng mẫu'),
                          onTap: () {
                            final state = context.read<TransactionBloc>().state;
                            if (state is TransactionLoaded) {
                              showReport(
                                context,
                                t,
                                report: MonthlyReport.previous(
                                  DateTime.now(),
                                  state.transactions,
                                ),
                              );
                            } else {
                              showReport(context, t);
                            }
                          },
                        ),
                        SettingItem(
                          icon: Icons.alarm_add_outlined,
                          color: SettingsColors.gold,
                          label: tr('Nhắc nhở định kỳ'),
                          subtitle: tr(
                            'Tiền nhà, hóa đơn và các khoản cần trả',
                          ),
                          onTap: () async {
                            await _page<void>(
                              RecurringRemindersScreen(
                                userId: widget.user.id,
                                categories: widget.categories,
                              ),
                            );
                            if (!mounted) return;
                            context.read<WalletBloc>().add(
                              RefreshWallets(widget.user.id),
                            );
                            context.read<TransactionBloc>().add(
                              RefreshTransactions(widget.user.id),
                            );
                          },
                        ),
                        SettingItem(
                          icon: Icons.notifications_active_outlined,
                          color: SettingsColors.gold,
                          label: t('Xem thông báo'),
                          subtitle: [
                            t('Ví mới'),
                            t('Chi tiêu'),
                            t('Thu nhập'),
                          ].join(' · '),
                          onTap: () => _page<void>(
                            ActivityPage(
                              uid: widget.user.id,
                              t: t,
                              categories: {
                                for (final c
                                    in widget.categories.isEmpty
                                        ? SampleData.categories
                                        : widget.categories)
                                  c.id: c.displayName,
                              },
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                SliverToBoxAdapter(child: SizedBox(height: 16.h)),
                if (_section == 0 || _section == 3)
                  SliverToBoxAdapter(
                    child: SettingsSection(
                      title: t('🔒  Bảo mật & Quyền riêng tư'),
                      items: [
                        if (SessionMethod.allows(widget.user.id))
                          SettingItem(
                            icon: Icons.face,
                            color: SettingsColors.green,
                            label: t('Xác thực sinh trắc học'),
                            subtitle: t(
                              DeviceLock.enabled(widget.user.id)
                                  ? 'Đã bật trên trình duyệt này'
                                  : 'Chưa bật trên trình duyệt này',
                            ),
                            onTap: () async {
                              await _page<void>(
                                DeviceLockSettings(uid: widget.user.id, t: t),
                              );
                              if (mounted) setState(() {});
                            },
                          ),
                        SettingItem(
                          icon: Icons.visibility_off_rounded,
                          color: SettingsColors.textSecondary,
                          label: t('Ẩn số dư khi mở app'),
                          subtitle: t('Che số tiền tại trang chủ'),
                          trailing: SettingsToggle(
                            value: _hideBalance,
                            onChanged: (v) {
                              setState(() => _hideBalance = v);
                              _saveSetting('hide_balance', v);
                            },
                          ),
                        ),
                        SettingItem(
                          icon: Icons.lock_reset_rounded,
                          color: SettingsColors.blue,
                          label: t('Đổi mật khẩu'),
                          onTap: _changePassword,
                        ),
                        SettingItem(
                          icon: Icons.shield_rounded,
                          color: SettingsColors.purple,
                          label: t('Phiên đăng nhập'),
                          subtitle: t('Thông tin phiên hiện tại'),
                          onTap: _session,
                        ),
                      ],
                    ),
                  ),
                SliverToBoxAdapter(child: SizedBox(height: 16.h)),
                if (_section == 0 || _section == 4)
                  SliverToBoxAdapter(
                    child: SettingsSection(
                      title: t('⚙️  Ứng dụng'),
                      items: [
                        SettingItem(
                          icon: Icons.language_rounded,
                          color: SettingsColors.blue,
                          label: t('Ngôn ngữ'),
                          subtitle: languages[t.language],
                          onTap: () => _options(true),
                        ),
                        SettingItem(
                          icon: Icons.attach_money_rounded,
                          color: SettingsColors.gold,
                          label: t('Đơn vị tiền tệ'),
                          subtitle:
                              t('Trang chủ') +
                              ' · ' +
                              (currencies[widget.prefs.unit] ?? 'VND'),
                          onTap: () => _options(false),
                        ),
                        SettingItem(
                          icon: Icons.cloud_download_outlined,
                          color: SettingsColors.green,
                          label: t('Sao lưu dữ liệu'),
                          subtitle: t(
                            'Ví, danh mục, ngân sách và giao dịch · JSON',
                          ),
                          onTap: () => Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (_) => DataExportScreen(
                                userId: widget.user.id,
                                backup: true,
                              ),
                            ),
                          ),
                        ),
                        SettingItem(
                          icon: Icons.download_rounded,
                          color: SettingsColors.purple,
                          label: t('Xuất dữ liệu'),
                          subtitle: t('Giao dịch theo khoảng ngày · CSV'),
                          onTap: () {
                            Navigator.push(
                              context,
                              MaterialPageRoute(
                                builder: (_) =>
                                    DataExportScreen(userId: widget.user.id),
                              ),
                            );
                          },
                        ),
                      ],
                    ),
                  ),
                SliverToBoxAdapter(child: SizedBox(height: 16.h)),
                if (_section == 0 || _section == 5)
                  SliverToBoxAdapter(
                    child: SettingsSection(
                      title: t('❓  Hỗ trợ'),
                      items: [
                        SettingItem(
                          icon: Icons.help_outline_rounded,
                          color: SettingsColors.blue,
                          label: t('Trung tâm hỗ trợ'),
                          onTap: () => _page<void>(HelpPage(t: t)),
                        ),
                        SettingItem(
                          icon: Icons.star_rounded,
                          color: SettingsColors.gold,
                          label: t('Đánh giá ứng dụng'),
                          subtitle: t('Gửi đánh giá và góp ý'),
                          onTap: () =>
                              showAppRatingDialog(context, widget.user.id),
                        ),
                        SettingItem(
                          icon: Icons.info_outline_rounded,
                          color: SettingsColors.textSecondary,
                          label: t('Về ứng dụng'),
                          subtitle: 'DoctorĐồng v1.0.0',
                          onTap: () => showAboutDialog(
                            context: context,
                            applicationName: 'DoctorĐồng',
                            applicationVersion: '1.0.0',
                            children: [
                              Text(
                                tr(
                                  'Quản lý tài chính cá nhân · Flutter và Firebase',
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                SliverToBoxAdapter(child: SizedBox(height: 20.h)),
                SliverToBoxAdapter(
                  child: LogoutButton(label: t('Đăng xuất'), onTap: _logout),
                ),
                SliverToBoxAdapter(child: SizedBox(height: 12.h)),
                SliverToBoxAdapter(
                  child: DeleteAccountButton(
                    label: t('Xoá tài khoản'),
                    onTap: _deleteAccount,
                  ),
                ),
                SliverToBoxAdapter(child: SizedBox(height: 32.h)),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildHeader() {
    return Padding(
      padding: EdgeInsets.fromLTRB(20.w, 16.h, 20.w, 0),
      child: Row(
        children: [
          Text(
            t('Cài đặt'),
            style: TextStyle(
              fontSize: 24.sp,
              fontWeight: FontWeight.w800,
              color: SettingsColors.textPrimary,
              letterSpacing: -0.5,
            ),
          ),
          const Spacer(),
          Container(
            padding: EdgeInsets.symmetric(horizontal: 10.w, vertical: 5.h),
            decoration: BoxDecoration(
              color: SettingsColors.gold.withValues(alpha: 0.1),
              borderRadius: BorderRadius.circular(20.r),
              border: Border.all(
                color: SettingsColors.gold.withValues(alpha: 0.3),
                width: 1.w,
              ),
            ),
            child: Text(
              'v1.0.0',
              style: TextStyle(
                fontSize: 11.sp,
                color: SettingsColors.gold,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
