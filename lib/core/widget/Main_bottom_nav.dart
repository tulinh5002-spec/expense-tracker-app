import '../../data/repositories/services/CategoryService.dart';
import '../../features/page/SettingsPage/settings_text.dart';
import 'dart:async';
import '../../features/page/SettingsPage/exchange_rates.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../features/page/SettingsPage/preferences.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';

import '../../data/firebase/CategoryStorage.dart';
import '../../data/model/CategoryModel.dart';
import '../../data/model/UserModel.dart';
import '../../features/page/AIPage/AIPage.dart';
import '../../features/page/AnalyticsPage/AnalyticsPage.dart';
import '../../features/page/HomePage/HomePage.dart';
import '../../features/page/HomePage/bloc/transaction_bloc/transaction_bloc.dart';
import '../../features/page/HomePage/bloc/transaction_bloc/transaction_event.dart';
import '../../features/page/HomePage/bloc/wallet_bloc/wallet_bloc.dart';
import '../../features/page/HomePage/bloc/wallet_bloc/wallet_event.dart';
import '../../features/page/SettingsPage/SettingsPage.dart';
import '../../features/page/add_transaction/AddPage.dart';
import '../../features/page/add_transaction/models/sample_data.dart';

class MainNavigationScreen extends StatefulWidget {
  final int initialIndex;
  final UserModel user;

  const MainNavigationScreen({
    super.key,
    required this.user,
    this.initialIndex = 0,
  });

  @override
  State<MainNavigationScreen> createState() => _MainNavigationScreenState();
}

class _MainNavigationScreenState extends State<MainNavigationScreen> {
  late SettingsPrefs _prefs;
  late UserModel _profile;
  final _visited = <int>{4}; // Settings listens for alerts even when hidden.
  int _selectedIndex = 0;
  List<Widget> _pages = [];
  late WalletBloc _walletBloc;
  late TransactionBloc _transactionBloc;
  List<CategoryModel> _categories = List<CategoryModel>.from(
    SampleData.categories,
  );

  // ── Design tokens (khớp Login / Register) ─────────────────────
  static const _bg = Color(0xFF0A0A0F);
  static const _surface = Color(0xFF13131A);
  static const _gold = Color(0xFFD4A843);
  static const _border = Color(0xFF2A2A38);

  // ── Nav items ──────────────────────────────────────────────────
  static const _navItems = [
    _NavMeta(iconPath: 'assets/icons/homepage.png', label: 'Trang chủ'),
    _NavMeta(iconPath: 'assets/icons/AnalyticsPage.png', label: 'Thống kê'),
    _NavMeta(iconPath: 'assets/icons/addpage.png', label: 'Thêm'),
    _NavMeta(iconPath: 'assets/icons/AIPage.png', label: 'AI'),
    _NavMeta(iconPath: 'assets/icons/settingpage.png', label: 'Cài đặt'),
  ];

  @override
  void initState() {
    super.initState();
    _profile = widget.user;
    _selectedIndex = widget.initialIndex;
    _visited.add(_selectedIndex);
    _walletBloc = WalletBloc()..add(LoadWallets(widget.user.id));
    _transactionBloc = TransactionBloc()
      ..add(LoadRecentTransactions(widget.user.id));
    _initialize();
  }

  Timer? _rateTimer;
  Future<void> _refreshRates() async {
    if (!ExchangeRates.codes.contains(_prefs.selectedUnit)) return;
    final old = _prefs.rate;
    final oldUnit = _prefs.unit;
    await ExchangeRates.refresh(_prefs.store);
    if (mounted && (old != _prefs.rate || oldUnit != _prefs.unit)) _loadPages();
  }

  Future<void> _initialize() async {
    _prefs = SettingsPrefs(
      await SharedPreferences.getInstance(),
      widget.user.id,
    );
    if (!mounted) return;
    appLanguage.value = _prefs.text.language;
    unawaited(_prefs.store.setString("ui.language", appLanguage.value));
    _loadPages();
    unawaited(_loadCategories());
    _refreshRates();
    _rateTimer = Timer.periodic(
      const Duration(hours: 1),
      (_) => _refreshRates(),
    );
  }

  Future<void> _loadCategories() async {
    try {
      final customs = await CategoryStorage().getCategories(widget.user.id);
      await CategoryService.ready;
      if (!mounted) return;
      setState(() {
        _categories = [...SampleData.categories, ...customs];
      });
      _loadPages();
    } catch (_) {
      if (mounted) _loadPages();
    }
  }

  void _loadPages() {
    setState(() {
      _pages = [
        MultiBlocProvider(
          providers: [
            BlocProvider.value(value: _walletBloc),
            BlocProvider.value(value: _transactionBloc),
          ],
          child: HomePage(
            initialHidden: _prefs.enabled('hide_balance'),
            unit: _prefs.unit,
            rate: _prefs.rate,
            user: _profile,
            categories: _categories,
          ),
        ),
        BlocProvider.value(
          value: _transactionBloc,
          child: AnalyticsPage(categories: _categories),
        ),
        MultiBlocProvider(
          providers: [
            BlocProvider.value(value: _walletBloc),
            BlocProvider.value(value: _transactionBloc),
          ],
          child: AddPage(userId: widget.user.id, categories: _categories),
        ),
        MultiBlocProvider(
          providers: [
            BlocProvider.value(value: _walletBloc),
            BlocProvider.value(value: _transactionBloc),
          ],
          child: AIPage(user: _profile),
        ),
        MultiBlocProvider(
          providers: [
            BlocProvider.value(value: _walletBloc),
            BlocProvider.value(value: _transactionBloc),
          ],
          child: SettingsPage(
            prefs: _prefs,
            onPreferencesChanged: _loadPages,
            onProfileChanged: (user) {
              _profile = user;
              _loadPages();
            },
            user: _profile,
            categories: _categories,
            onCategoriesChanged: _loadCategories,
          ),
        ),
      ];
    });
  }

  @override
  void dispose() {
    _rateTimer?.cancel();
    _walletBloc.close();
    _transactionBloc.close();
    super.dispose();
  }

  void _onTap(int index) {
    if (_selectedIndex == index) return;
    _visited.add(index);
    setState(() => _selectedIndex = index);
  }

  @override
  Widget build(BuildContext context) {
    SystemChrome.setSystemUIOverlayStyle(
      const SystemUiOverlayStyle(
        statusBarColor: Colors.transparent,
        statusBarIconBrightness: Brightness.light,
      ),
    );

    if (_pages.isEmpty) {
      return const Scaffold(
        backgroundColor: _bg,
        body: Center(child: CircularProgressIndicator(color: _gold)),
      );
    }

    return Scaffold(
      backgroundColor: _bg,
      body: IndexedStack(
        index: _selectedIndex,
        children: [
          for (var i = 0; i < _pages.length; i++)
            TickerMode(
              enabled: i == _selectedIndex,
              child: _visited.contains(i) ? _pages[i] : const SizedBox.shrink(),
            ),
        ],
      ),
      bottomNavigationBar: _buildBottomNav(),
    );
  }

  // ── Bottom nav bar ─────────────────────────────────────────────
  Widget _buildBottomNav() {
    return Container(
      decoration: BoxDecoration(
        color: _surface,
        border: Border(
          top: BorderSide(color: _border, width: 1.h),
        ),
      ),
      child: SafeArea(
        top: false,
        child: SizedBox(
          height: 82.h,
          child: Row(
            children: List.generate(
              _navItems.length,
              (i) => Expanded(
                child: _NavItem(
                  meta: _NavMeta(
                    iconPath: _navItems[i].iconPath,
                    label: _prefs.text(_navItems[i].label),
                  ),
                  isSelected: _selectedIndex == i,
                  onTap: () => _onTap(i),
                  // Tab "Thêm" (index 2) có kiểu đặc biệt
                  isSpecial: i == 2,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

// ── Single nav item ────────────────────────────────────────────────
class _NavItem extends StatelessWidget {
  final _NavMeta meta;
  final bool isSelected;
  final bool isSpecial;
  final VoidCallback onTap;

  static const _gold = Color(0xFFD4A843);
  static const _inactive = Color(0xFF4A4A5A);

  const _NavItem({
    required this.meta,
    required this.isSelected,
    required this.onTap,
    this.isSpecial = false,
  });

  @override
  Widget build(BuildContext context) {
    if (isSpecial) {
      return GestureDetector(
        onTap: onTap,
        behavior: HitTestBehavior.opaque,
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            AnimatedContainer(
              duration: const Duration(milliseconds: 200),
              curve: Curves.easeOut,
              width: 44.w,
              height: 44.w,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: isSelected ? _gold : _gold.withValues(alpha: 0.15),
                border: Border.all(color: _gold, width: isSelected ? 0 : 1.5.w),
              ),
              child: Center(
                child: Image.asset(
                  meta.iconPath,
                  width: 22.w,
                  height: 22.w,
                  color: isSelected ? const Color(0xFF1A1200) : _gold,
                ),
              ),
            ),
          ],
        ),
      );
    }

    // Tab thường
    return GestureDetector(
      onTap: onTap,
      behavior: HitTestBehavior.opaque,
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          // Icon với pill background khi active
          AnimatedContainer(
            duration: const Duration(milliseconds: 200),
            curve: Curves.easeOut,
            padding: EdgeInsets.symmetric(horizontal: 14.w, vertical: 5.h),
            decoration: BoxDecoration(
              color: isSelected
                  ? _gold.withValues(alpha: 0.12)
                  : Colors.transparent,
              borderRadius: BorderRadius.circular(20.r),
            ),
            child: AnimatedScale(
              scale: isSelected ? 1.08 : 1.0,
              duration: const Duration(milliseconds: 200),
              child: Image.asset(
                meta.iconPath,
                width: 22.w,
                height: 22.w,
                color: isSelected ? _gold : _inactive,
              ),
            ),
          ),
          SizedBox(height: 3.h),
          // Label
          AnimatedDefaultTextStyle(
            duration: const Duration(milliseconds: 200),
            style: TextStyle(
              fontSize: 10.sp,
              fontWeight: isSelected ? FontWeight.w600 : FontWeight.w400,
              color: isSelected ? _gold : _inactive,
              letterSpacing: 0.2,
            ),
            child: Text(meta.label),
          ),
        ],
      ),
    );
  }
}

// ── Data model ─────────────────────────────────────────────────────
class _NavMeta {
  final String iconPath;
  final String label;
  const _NavMeta({required this.iconPath, required this.label});
}
