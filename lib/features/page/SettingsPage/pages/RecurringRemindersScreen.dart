import 'package:expense_tracker/features/page/SettingsPage/settings_text.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';

import '../../../../data/firebase/RecurringReminderStorage.dart';

import '../../../../data/firebase/WalletStorage.dart';
import '../../../../data/model/CategoryModel.dart';
import '../../../../data/model/RecurringReminderModel.dart';

import '../../../../data/model/WalletModel.dart';
import '../../../../data/repositories/services/notification.dart';
import '../../../page/add_transaction/models/sample_data.dart';
import '../constants/settings_colors.dart';

class RecurringRemindersScreen extends StatefulWidget {
  final String userId;
  final List<CategoryModel> categories;
  final String? initialEditReminderId;
  const RecurringRemindersScreen({
    super.key,
    required this.userId,
    required this.categories,
    this.initialEditReminderId,
  });

  @override
  State<RecurringRemindersScreen> createState() =>
      _RecurringRemindersScreenState();
}

class _RecurringRemindersScreenState extends State<RecurringRemindersScreen> {
  final _storage = RecurringReminderStorage();
  List<RecurringReminder> _reminders = [];
  List<WalletModel> _wallets = [];
  RecurringReminder? _recentlySaved;
  bool _loading = true;
  String? _loadError;
  List<CategoryModel> get _categories =>
      widget.categories.isEmpty ? SampleData.categories : widget.categories;

  @override
  void initState() {
    super.initState();
    _load().then((_) {
      final id = widget.initialEditReminderId;
      if (!mounted || id == null) return;
      final matches = _reminders.where((item) => item.id == id);
      if (matches.isEmpty) return;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _edit(matches.first);
      });
    });
  }

  Future<void> _load() async {
    try {
      final results = await Future.wait([
        _storage.getReminders(widget.userId),
        WalletStorage().getWallets(widget.userId),
      ]);
      if (!mounted) return;
      setState(() {
        _reminders = results[0] as List<RecurringReminder>;
        _wallets = results[1] as List<WalletModel>;
        _loading = false;
        _loadError = null;
      });
    } catch (error) {
      if (mounted)
        setState(() {
          _loading = false;
          _loadError = error.toString();
        });
    }
  }

  CategoryModel _category(String id) => _categories.firstWhere(
    (item) => item.id == id,
    orElse: () => _categories.first,
  );
  String _money(double n) => n
      .toStringAsFixed(0)
      .replaceAllMapped(RegExp(r'(\d)(?=(\d{3})+$)'), (m) => '${m[1]}.');
  String _repeat(ReminderRepeat r) => switch (r) {
    ReminderRepeat.weekly => tr('Hàng tuần'),
    ReminderRepeat.monthly => tr('Hàng tháng'),
    ReminderRepeat.yearly => tr('Hàng năm'),
  };

  DateTime _nextDue(RecurringReminder item) => item.dueIn(DateTime.now());
  Future<void> _edit([RecurringReminder? item]) async {
    final isNew = item == null;
    final expenseCategories = _categories
        .where((c) => c.type == CategoryType.expense)
        .toList();
    if (expenseCategories.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(tr('Cần có ít nhất một danh mục chi tiêu.'))),
      );
      return;
    }
    final saved = await Navigator.push<RecurringReminder>(
      context,
      MaterialPageRoute(
        builder: (_) => _ReminderForm(
          userId: widget.userId,
          categories: expenseCategories,
          wallets: _wallets,
          existing: item,
        ),
      ),
    );
    if (saved != null) {
      try {
        final stored = await _storage.save(saved);
        if (!mounted) return;
        setState(() {
          _recentlySaved = stored;
          _reminders = [
            stored,
            ..._reminders.where((entry) => entry.id != stored.id),
          ];
        });
        try {
          await NotificationService().scheduleRecurringReminder(stored);
        } catch (error) {
          debugPrint('Could not schedule reminder notification: $error');
        }
        await _load();
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(
                isNew ? tr('Đã tạo nhắc nhở.') : tr('Đã cập nhật nhắc nhở.'),
              ),
              backgroundColor: SettingsColors.green,
            ),
          );
        }
      } on FirebaseException catch (error) {
        if (!mounted) return;
        final message = error.code == 'permission-denied'
            ? tr(
                'Firebase từ chối lưu nhắc nhở. Hãy triển khai firestore.rules mới rồi thử lại.',
              )
            : trf("Không lưu được nhắc nhở ({0}).", [error.code]);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(message), backgroundColor: SettingsColors.red),
        );
      } catch (error) {
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(trf("Không lưu được nhắc nhở: {0}", [error])),
            backgroundColor: SettingsColors.red,
          ),
        );
      }
    }
  }

  final _paying = <String>{};
  Future<void> _paid(RecurringReminder item) async {
    if (!_paying.add(item.id)) return;
    setState(() {});
    try {
      if (!await confirmReminderPayment(context, item) || !mounted) return;
      setState(() => _recentlySaved = null);
      await _load();
    } finally {
      if (mounted) setState(() => _paying.remove(item.id));
    }
  }

  Future<void> _delete(RecurringReminder item) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: SettingsColors.card,
        title: Text(
          tr('Xóa nhắc nhở?'),
          style: TextStyle(color: SettingsColors.textPrimary),
        ),
        content: Text(
          trf("Bạn muốn xóa “{0}”?", [item.name]),
          style: const TextStyle(color: SettingsColors.textSecondary),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: Text(tr('Hủy')),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: Text(tr('Xóa')),
          ),
        ],
      ),
    );
    if (ok != true) return;
    try {
      await _storage.delete(item.id);
      await NotificationService().cancelReminder(item.id);
      await _load();
    } catch (_) {
      if (mounted)
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(tr('Không thể xóa hoặc hủy lịch nhắc.'))),
        );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: SettingsColors.bg,
      appBar: AppBar(
        backgroundColor: SettingsColors.bg,
        foregroundColor: SettingsColors.textPrimary,
        elevation: 0,
        title: Text(
          tr('Nhắc nhở định kì'),
          style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
        ),
        actions: [
          if (_reminders.any((v) => !v.isPaidThisPeriod))
            Center(
              child: Text(
                trf("{0} sắp tới", [
                  _reminders.where((v) => !v.isPaidThisPeriod).length,
                ]),
                style: TextStyle(color: SettingsColors.gold, fontSize: 11.sp),
              ),
            ),
          SizedBox(width: 8.w),
          TextButton.icon(
            onPressed: () => _edit(),
            icon: const Icon(Icons.add, size: 17),
            label: Text(tr('Thêm')),
            style: TextButton.styleFrom(foregroundColor: SettingsColors.gold),
          ),
          SizedBox(width: 8.w),
        ],
      ),
      floatingActionButton: _reminders.isEmpty || _loading
          ? null
          : FloatingActionButton.extended(
              onPressed: () => _edit(),
              backgroundColor: SettingsColors.gold,
              foregroundColor: const Color(0xFF1A1200),
              icon: const Icon(Icons.add),
              label: Text(tr('Thêm nhắc nhở')),
            ),
      body: _loading
          ? const Center(
              child: CircularProgressIndicator(color: SettingsColors.gold),
            )
          : _loadError != null && _recentlySaved == null
          ? Center(
              child: Padding(
                padding: EdgeInsets.all(24.w),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      Icons.cloud_off_rounded,
                      color: SettingsColors.red,
                      size: 42.sp,
                    ),
                    SizedBox(height: 12.h),
                    Text(
                      tr('Không tải được nhắc nhở'),
                      style: TextStyle(
                        color: SettingsColors.textPrimary,
                        fontSize: 15.sp,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    SizedBox(height: 8.h),
                    Text(
                      _loadError!,
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        color: SettingsColors.textSecondary,
                        fontSize: 11.sp,
                      ),
                    ),
                    SizedBox(height: 12.h),
                    TextButton.icon(
                      onPressed: _load,
                      icon: const Icon(Icons.refresh),
                      label: Text(tr('Thử lại')),
                    ),
                  ],
                ),
              ),
            )
          : _reminders.isEmpty && _recentlySaved == null
          ? Center(
              child: Padding(
                padding: EdgeInsets.all(30.w),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      Icons.event_repeat_rounded,
                      size: 54.sp,
                      color: SettingsColors.gold,
                    ),
                    SizedBox(height: 14.h),
                    Text(
                      tr('Chưa có nhắc nhở nào'),
                      style: TextStyle(
                        color: SettingsColors.textPrimary,
                        fontSize: 17.sp,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    SizedBox(height: 7.h),
                    Text(
                      tr(
                        'Tạo lịch nhắc tiền trọ, hóa đơn và các khoản định kì.',
                      ),
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        color: SettingsColors.textSecondary,
                        fontSize: 12.sp,
                      ),
                    ),
                    SizedBox(height: 18.h),
                    ElevatedButton.icon(
                      onPressed: () => _edit(),
                      icon: const Icon(Icons.add),
                      label: Text(tr('Tạo nhắc nhở')),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: SettingsColors.gold,
                        foregroundColor: const Color(0xFF1A1200),
                      ),
                    ),
                  ],
                ),
              ),
            )
          : RefreshIndicator(
              color: SettingsColors.gold,
              onRefresh: _load,
              child: ListView.separated(
                padding: EdgeInsets.fromLTRB(14.w, 12.h, 14.w, 100.h),
                itemCount: _reminders.length + (_recentlySaved == null ? 0 : 1),
                separatorBuilder: (_, __) => SizedBox(height: 10.h),
                itemBuilder: (context, i) {
                  if (_recentlySaved != null && i == 0)
                    return _savedCard(_recentlySaved!);
                  final reminderIndex = i - (_recentlySaved == null ? 0 : 1);
                  return _card(_reminders[reminderIndex]);
                },
              ),
            ),
    );
  }

  Widget _savedCard(RecurringReminder item) {
    final category = _category(item.categoryId);
    final walletMatches = _wallets.where(
      (wallet) => wallet.id == item.walletId,
    );
    final wallet = walletMatches.isEmpty ? null : walletMatches.first;
    final nextDue = _nextDue(item);
    final date =
        '${nextDue.day.toString().padLeft(2, '0')}/${nextDue.month.toString().padLeft(2, '0')}/${nextDue.year}';
    return Container(
      padding: EdgeInsets.all(13.w),
      decoration: BoxDecoration(
        color: SettingsColors.green.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(16.r),
        border: Border.all(color: SettingsColors.green.withValues(alpha: 0.45)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                Icons.check_circle_rounded,
                color: SettingsColors.green,
                size: 17.sp,
              ),
              SizedBox(width: 7.w),
              Expanded(
                child: Text(
                  tr('Đã lưu nhắc nhở'),
                  style: TextStyle(
                    color: SettingsColors.green,
                    fontSize: 12.sp,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
              IconButton(
                visualDensity: VisualDensity.compact,
                constraints: const BoxConstraints(),
                padding: EdgeInsets.zero,
                onPressed: () => setState(() => _recentlySaved = null),
                icon: Icon(
                  Icons.close,
                  color: SettingsColors.textSecondary,
                  size: 17.sp,
                ),
              ),
            ],
          ),
          SizedBox(height: 8.h),
          Row(
            children: [
              Container(
                width: 34.w,
                height: 34.w,
                decoration: BoxDecoration(
                  color: SettingsColors.gold.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(10.r),
                ),
                child: Center(
                  child: Text(category.icon, style: TextStyle(fontSize: 17.sp)),
                ),
              ),
              SizedBox(width: 9.w),
              Expanded(
                child: Text(
                  item.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: SettingsColors.textPrimary,
                    fontSize: 13.sp,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              Text(
                '${_money(item.amount)} đ',
                style: TextStyle(
                  color: SettingsColors.gold,
                  fontSize: 12.sp,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ],
          ),
          SizedBox(height: 7.h),
          Text(
            trf("{0} · {1} · Đến hạn {2}", [
              category.displayName,
              _repeat(item.repeat),
              date,
            ]),
            style: TextStyle(
              color: SettingsColors.textSecondary,
              fontSize: 10.sp,
            ),
          ),
          Text(
            '${wallet?.walletLabel ?? tr('Chưa chọn ví')} · ${item.remindDaysBefore == 0 ? tr('Nhắc đúng ngày') : trf("Nhắc trước {0} ngày", [item.remindDaysBefore])}',
            style: TextStyle(
              color: SettingsColors.textSecondary,
              fontSize: 10.sp,
            ),
          ),
        ],
      ),
    );
  }

  Widget _card(RecurringReminder item) {
    final category = _category(item.categoryId);
    final matchingWallets = _wallets.where((w) => w.id == item.walletId);
    final wallet = matchingWallets.isEmpty ? null : matchingWallets.first;
    final paid = item.isPaidThisPeriod;
    final paidLabel = switch (item.repeat) {
      ReminderRepeat.weekly => tr('Đã thanh toán tuần này'),
      ReminderRepeat.monthly => trf("Đã thanh toán tháng {0}", [
        DateTime.now().month,
      ]),
      ReminderRepeat.yearly => tr('Đã thanh toán năm nay'),
    };

    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: () => _edit(item),
        onLongPress: () => _delete(item),
        borderRadius: BorderRadius.circular(16.r),
        child: Container(
          padding: EdgeInsets.all(13.w),
          decoration: BoxDecoration(
            color: SettingsColors.card,
            borderRadius: BorderRadius.circular(16.r),
            border: Border.all(color: SettingsColors.border),
          ),
          child: Column(
            children: [
              Row(
                children: [
                  Container(
                    width: 34.w,
                    height: 34.w,
                    decoration: BoxDecoration(
                      color: SettingsColors.gold.withValues(alpha: .14),
                      borderRadius: BorderRadius.circular(10.r),
                    ),
                    child: Center(
                      child: Text(
                        category.icon,
                        style: TextStyle(fontSize: 17.sp),
                      ),
                    ),
                  ),
                  SizedBox(width: 10.w),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          item.name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: SettingsColors.textPrimary,
                            fontSize: 13.sp,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        SizedBox(height: 3.h),
                        Text(
                          trf("{0} · Ngày {1}{2}", [
                            _repeat(item.repeat),
                            item.dueDay,
                            item.repeat == ReminderRepeat.yearly
                                ? '/${item.dueMonth}'
                                : '',
                          ]),
                          style: TextStyle(
                            color: SettingsColors.textSecondary,
                            fontSize: 10.sp,
                          ),
                        ),
                      ],
                    ),
                  ),
                  Text(
                    '${_money(item.amount)} đ',
                    style: TextStyle(
                      color: SettingsColors.gold,
                      fontSize: 12.sp,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  PopupMenuButton<String>(
                    icon: Icon(
                      Icons.more_vert,
                      color: SettingsColors.textSecondary,
                      size: 18.sp,
                    ),
                    color: SettingsColors.card,
                    surfaceTintColor: Colors.transparent,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12.r),
                      side: BorderSide(color: SettingsColors.border),
                    ),
                    onSelected: (value) {
                      if (value == 'edit') _edit(item);
                      if (value == 'delete') _delete(item);
                    },
                    itemBuilder: (_) => [
                      PopupMenuItem(
                        value: 'edit',
                        child: Text(
                          tr('Sửa'),
                          style: TextStyle(
                            color: SettingsColors.textPrimary,
                            fontSize: 13.sp,
                          ),
                        ),
                      ),
                      PopupMenuItem(
                        value: 'delete',
                        child: Text(
                          tr('Xóa'),
                          style: TextStyle(
                            color: SettingsColors.red,
                            fontSize: 13.sp,
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
              SizedBox(height: 9.h),
              Row(
                children: [
                  Icon(
                    Icons.account_balance_wallet_outlined,
                    size: 13.sp,
                    color: SettingsColors.textSecondary,
                  ),
                  SizedBox(width: 5.w),
                  Expanded(
                    child: Text(
                      '${wallet?.walletLabel ?? tr('Chưa chọn ví')} · ${item.remindDaysBefore == 0 ? tr('Nhắc đúng ngày') : trf("Nhắc trước {0} ngày", [item.remindDaysBefore])}',
                      style: TextStyle(
                        color: SettingsColors.textSecondary,
                        fontSize: 10.sp,
                      ),
                    ),
                  ),
                  GestureDetector(
                    onTap: paid || _paying.contains(item.id)
                        ? null
                        : () => _paid(item),
                    child: Container(
                      padding: EdgeInsets.symmetric(
                        horizontal: 10.w,
                        vertical: 5.h,
                      ),
                      decoration: BoxDecoration(
                        color: paid
                            ? SettingsColors.green.withValues(alpha: .16)
                            : SettingsColors.gold.withValues(alpha: .16),
                        borderRadius: BorderRadius.circular(12.r),
                      ),
                      child: Text(
                        paid
                            ? paidLabel
                            : _paying.contains(item.id)
                            ? tr('Đang lưu…')
                            : tr('Đánh dấu đã trả'),
                        style: TextStyle(
                          color: paid
                              ? SettingsColors.green
                              : SettingsColors.gold,
                          fontSize: 10.sp,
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
    );
  }
}

class _ReminderForm extends StatefulWidget {
  final String userId;
  final List<CategoryModel> categories;
  final List<WalletModel> wallets;
  final RecurringReminder? existing;
  const _ReminderForm({
    required this.userId,
    required this.categories,
    required this.wallets,
    this.existing,
  });
  @override
  State<_ReminderForm> createState() => _ReminderFormState();
}

class _ReminderFormState extends State<_ReminderForm> {
  final _form = GlobalKey<FormState>();
  late final TextEditingController _name, _amount;
  late String _category;
  String? _wallet;
  late ReminderRepeat _repeat;
  late int _day, _month, _advance;
  late bool _auto;
  @override
  void initState() {
    super.initState();
    final e = widget.existing;
    _name = TextEditingController(text: e?.name ?? '');
    _amount = TextEditingController(
      text: e == null ? '' : e.amount.toStringAsFixed(0),
    );
    _category = widget.categories.any((c) => c.id == e?.categoryId)
        ? e!.categoryId
        : widget.categories.first.id;
    _wallet =
        e?.walletId.isNotEmpty == true &&
            widget.wallets.any((w) => w.id == e!.walletId)
        ? e!.walletId
        : null;
    _repeat = e?.repeat ?? ReminderRepeat.monthly;
    _day = e?.dueDay ?? 5;
    _month = e?.dueMonth ?? DateTime.now().month;
    _advance = e?.remindDaysBefore ?? 3;
    _auto = _wallet != null && (e?.autoRecordExpense ?? false);
  }

  @override
  void dispose() {
    _name.dispose();
    _amount.dispose();
    super.dispose();
  }

  String _money(double n) => n
      .toStringAsFixed(0)
      .replaceAllMapped(RegExp(r'(\d)(?=(\d{3})+$)'), (m) => '${m[1]}.');
  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: SettingsColors.bg,
    appBar: AppBar(
      backgroundColor: SettingsColors.bg,
      foregroundColor: SettingsColors.textPrimary,
      title: Text(
        widget.existing == null
            ? tr('Tạo nhắc nhở định kì')
            : tr('Sửa nhắc nhở'),
        style: TextStyle(fontSize: 15.sp, fontWeight: FontWeight.w800),
      ),
    ),
    body: Form(
      key: _form,
      child: ListView(
        padding: EdgeInsets.fromLTRB(16.w, 4.h, 16.w, 24.h),
        children: [
          Text(
            tr('Chọn nhanh danh mục'),
            style: TextStyle(
              color: SettingsColors.textSecondary,
              fontSize: 11.sp,
            ),
          ),
          SizedBox(height: 8.h),
          SizedBox(
            height: 42.h,
            child: ListView(
              scrollDirection: Axis.horizontal,
              children: widget.categories
                  .map(
                    (c) => Padding(
                      padding: EdgeInsets.only(right: 7.w),
                      child: ChoiceChip(
                        selected: c.id == _category,
                        onSelected: (_) => setState(() => _category = c.id),
                        avatar: Text(c.icon, style: TextStyle(fontSize: 12.sp)),
                        label: Text(
                          c.displayName,
                          style: TextStyle(fontSize: 10.sp),
                        ),
                        selectedColor: SettingsColors.gold,
                        backgroundColor: SettingsColors.card,
                        labelStyle: TextStyle(
                          color: c.id == _category
                              ? const Color(0xFF1A1200)
                              : SettingsColors.textPrimary,
                        ),
                        side: BorderSide(color: SettingsColors.border),
                      ),
                    ),
                  )
                  .toList(),
            ),
          ),
          SizedBox(height: 14.h),
          _panel(
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _label(tr('Tên khoản chi định kì')),
                _input(
                  _name,
                  hint: tr('Ví dụ: Tiền trọ hàng tháng'),
                  validator: (v) => (v ?? '').trim().isEmpty
                      ? tr('Nhập tên khoản chi')
                      : null,
                ),
                SizedBox(height: 12.h),
                _label(tr('Số tiền dự kiến (đ)')),
                _input(
                  _amount,
                  hint: '0',
                  number: true,
                  validator: (v) =>
                      RegExp(
                            r'^[0-9]{1,15}$',
                          ).hasMatch((v ?? '').trim().replaceAll('.', '')) &&
                          double.parse(v!.trim().replaceAll('.', '')) > 0
                      ? null
                      : tr('Nhập số tiền hợp lệ'),
                ),
                SizedBox(height: 12.h),
                _label(tr('Ví thanh toán mặc định (không bắt buộc)')),
                _dropdown<String>(
                  _wallet ?? '__no_wallet__',
                  [
                    DropdownMenuItem(
                      value: '__no_wallet__',
                      child: Text(
                        tr('Không chọn ví'),
                        style: TextStyle(color: SettingsColors.textSecondary),
                      ),
                    ),
                    ...widget.wallets.map(
                      (w) => DropdownMenuItem(
                        value: w.id,
                        child: Text(
                          '${w.walletLabel} (${_money(w.balance)} đ)',
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: SettingsColors.textPrimary,
                            fontSize: 11.sp,
                          ),
                        ),
                      ),
                    ),
                  ],
                  (v) => setState(() {
                    _wallet = v == '__no_wallet__' ? null : v;
                    if (_wallet == null) _auto = false;
                  }),
                ),
              ],
            ),
          ),
          SizedBox(height: 12.h),
          _panel(
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _label(tr('Chu kì lặp lại')),
                SizedBox(height: 7.h),
                Row(
                  children: ReminderRepeat.values
                      .map(
                        (r) => Expanded(
                          child: Padding(
                            padding: EdgeInsets.only(right: 5.w),
                            child: ChoiceChip(
                              label: Center(
                                child: Text(switch (r) {
                                  ReminderRepeat.weekly => tr('Hàng tuần'),
                                  ReminderRepeat.monthly => tr('Hàng tháng'),
                                  ReminderRepeat.yearly => tr('Hàng năm'),
                                }, style: TextStyle(fontSize: 9.sp)),
                              ),
                              selected: _repeat == r,
                              onSelected: (_) => setState(() {
                                _repeat = r;
                                if (_repeat == ReminderRepeat.weekly &&
                                    _day > 7)
                                  _day = 1;
                              }),
                              selectedColor: SettingsColors.gold,
                              backgroundColor: SettingsColors.surface,
                              side: BorderSide.none,
                              labelStyle: TextStyle(
                                color: _repeat == r
                                    ? const Color(0xFF1A1200)
                                    : SettingsColors.textSecondary,
                              ),
                            ),
                          ),
                        ),
                      )
                      .toList(),
                ),
                SizedBox(height: 8.h),
                Row(
                  children: [
                    Expanded(
                      child: _choiceField(
                        _repeat == ReminderRepeat.weekly
                            ? tr('Ngày trong tuần (1=Thứ 2)')
                            : tr('Ngày đến hạn'),
                        _day,
                        List.generate(
                          _repeat == ReminderRepeat.weekly ? 7 : 31,
                          (i) => i + 1,
                        ),
                        (v) => setState(() => _day = v),
                      ),
                    ),
                    if (_repeat == ReminderRepeat.yearly) SizedBox(width: 10.w),
                    if (_repeat == ReminderRepeat.yearly)
                      Expanded(
                        child: _choiceField(
                          tr('Tháng'),
                          _month,
                          List.generate(12, (i) => i + 1),
                          (v) => setState(() => _month = v),
                        ),
                      ),
                  ],
                ),
                SizedBox(height: 10.h),
                _label(tr('Nhắc trước')),
                _dropdown<int>(
                  _advance,
                  [0, 1, 3, 5, 7]
                      .map(
                        (d) => DropdownMenuItem(
                          value: d,
                          child: Text(
                            d == 0
                                ? tr('Đúng ngày đến hạn')
                                : trf("Trước {0} ngày", [d]),
                            style: TextStyle(
                              color: SettingsColors.textPrimary,
                              fontSize: 11.sp,
                            ),
                          ),
                        ),
                      )
                      .toList(),
                  (v) => setState(() => _advance = v!),
                ),
                SwitchListTile.adaptive(
                  contentPadding: EdgeInsets.zero,
                  activeColor: SettingsColors.gold,
                  title: Text(
                    tr('Tự động ghi chi tiêu'),
                    style: TextStyle(
                      color: SettingsColors.textPrimary,
                      fontSize: 12.sp,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  subtitle: Text(
                    _wallet == null
                        ? tr('Chọn ví để tự thêm giao dịch khi bấm “Đã trả”')
                        : tr('Thêm giao dịch khi bấm “Đã trả”'),
                    style: TextStyle(
                      color: SettingsColors.textSecondary,
                      fontSize: 10.sp,
                    ),
                  ),
                  value: _auto,
                  onChanged: _wallet == null
                      ? null
                      : (v) => setState(() => _auto = v),
                ),
              ],
            ),
          ),
          SizedBox(height: 14.h),
          SizedBox(
            height: 48.h,
            child: ElevatedButton(
              onPressed: _save,
              style: ElevatedButton.styleFrom(
                backgroundColor: SettingsColors.gold,
                foregroundColor: const Color(0xFF1A1200),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(15.r),
                ),
              ),
              child: Text(
                widget.existing == null
                    ? tr('Lưu nhắc nhở định kì')
                    : tr('Lưu thay đổi'),
                style: TextStyle(fontSize: 13.sp, fontWeight: FontWeight.w800),
              ),
            ),
          ),
        ],
      ),
    ),
  );
  Widget _panel(Widget child) => Container(
    padding: EdgeInsets.all(13.w),
    decoration: BoxDecoration(
      color: SettingsColors.card,
      borderRadius: BorderRadius.circular(16.r),
      border: Border.all(color: SettingsColors.border),
    ),
    child: child,
  );
  Widget _label(String text) => Padding(
    padding: EdgeInsets.only(bottom: 6.h),
    child: Text(
      text,
      style: TextStyle(
        color: SettingsColors.textSecondary,
        fontSize: 10.sp,
        fontWeight: FontWeight.w700,
      ),
    ),
  );
  Widget _input(
    TextEditingController c, {
    required String hint,
    bool number = false,
    String? Function(String?)? validator,
  }) => TextFormField(
    controller: c,
    validator: validator,
    keyboardType: number ? TextInputType.number : TextInputType.text,
    style: TextStyle(color: SettingsColors.textPrimary, fontSize: 12.sp),
    decoration: InputDecoration(
      hintText: hint,
      hintStyle: TextStyle(
        color: SettingsColors.textSecondary,
        fontSize: 11.sp,
      ),
      filled: true,
      fillColor: SettingsColors.surface,
      contentPadding: EdgeInsets.symmetric(horizontal: 11.w, vertical: 11.h),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(10.r),
        borderSide: BorderSide.none,
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(10.r),
        borderSide: BorderSide.none,
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(10.r),
        borderSide: const BorderSide(color: SettingsColors.gold),
      ),
    ),
  );
  Widget _dropdown<T>(
    T? value,
    List<DropdownMenuItem<T>> items,
    ValueChanged<T?> change,
  ) => Container(
    padding: EdgeInsets.symmetric(horizontal: 10.w),
    decoration: BoxDecoration(
      color: SettingsColors.surface,
      borderRadius: BorderRadius.circular(10.r),
    ),
    child: DropdownButton<T>(
      value: value,
      items: items,
      onChanged: change,
      isExpanded: true,
      underline: const SizedBox(),
      dropdownColor: SettingsColors.card,
      iconEnabledColor: SettingsColors.textSecondary,
    ),
  );
  Widget _choiceField(
    String label,
    int value,
    List<int> values,
    ValueChanged<int> change,
  ) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      _label(label),
      _dropdown<int>(
        value,
        values
            .map(
              (v) => DropdownMenuItem(
                value: v,
                child: Text(
                  '$v',
                  style: TextStyle(
                    color: SettingsColors.textPrimary,
                    fontSize: 11.sp,
                  ),
                ),
              ),
            )
            .toList(),
        (v) => change(v!),
      ),
    ],
  );
  void _save() {
    if (!_form.currentState!.validate()) return;
    final parsed = double.parse(_amount.text.trim().replaceAll('.', ''));
    final e = widget.existing;
    Navigator.pop(
      context,
      RecurringReminder(
        id: e?.id ?? '',
        userId: widget.userId,
        categoryId: _category,
        name: _name.text.trim(),
        amount: parsed,
        walletId: _wallet ?? '',
        repeat: _repeat,
        dueDay: _day,
        dueMonth: _month,
        remindDaysBefore: _advance,
        autoRecordExpense: _auto && _wallet != null,
        isPaid: e?.isPaid ?? false,
        paidAt: e?.paidAt,
        createdAt: e?.createdAt ?? DateTime.now(),
      ),
    );
  }
}

Future<bool> confirmReminderPayment(
  BuildContext context,
  RecurringReminder item,
) async {
  if (item.isPaidThisPeriod) return false;
  final recordExpense = await paymentChoice(context, item);
  if (recordExpense == null || !context.mounted) return false;
  try {
    await RecurringReminderStorage().pay(item, recordExpense: recordExpense);
  } catch (e) {
    if (context.mounted) {
      final message = e is StateError
          ? tr(e.message)
          : e is FirebaseException && e.code == 'permission-denied'
          ? tr('Bạn không có quyền cập nhật nhắc nhở này.')
          : tr('Không thể lưu. Kiểm tra kết nối và thử lại.');
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(message)));
    }
    return false;
  }
  if (context.mounted)
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(tr('Đã đánh dấu đã trả.'))));
  try {
    await NotificationService().scheduleRecurringReminder(item, justPaid: true);
  } catch (_) {
    if (context.mounted)
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            tr('Đã ghi nhận thanh toán. Không thể đặt lại lịch trên thiết bị.'),
          ),
        ),
      );
  }
  return true;
}

Future<bool?> paymentChoice(BuildContext context, RecurringReminder item) {
  bool record = item.autoRecordExpense;
  return showDialog<bool>(
    context: context,
    builder: (c) => StatefulBuilder(
      builder: (context, refresh) => AlertDialog(
        title: Text(item.name),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(item.amount.toStringAsFixed(0) + ' ₫'),
              if (item.autoRecordExpense)
                CheckboxListTile(
                  contentPadding: EdgeInsets.zero,
                  title: Text(tr('Ghi chi từ ví đã chọn')),
                  value: record,
                  onChanged: (v) => refresh(() => record = v ?? false),
                ),
              Text(
                record
                    ? tr('Ghi khoản chi và trừ số dư ví đã chọn.')
                    : tr('Chỉ đánh dấu kỳ này, giữ nguyên số dư ví.'),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c), child: Text(tr('Hủy'))),
          FilledButton(
            onPressed: () => Navigator.pop(c, record),
            child: Text(tr('Xác nhận')),
          ),
        ],
      ),
    ),
  );
}
