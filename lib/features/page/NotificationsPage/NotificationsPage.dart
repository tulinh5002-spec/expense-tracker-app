import 'package:expense_tracker/features/page/SettingsPage/settings_text.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../data/firebase/RecurringReminderStorage.dart';

import '../../../data/model/BudgetModel.dart';
import '../../../data/model/CategoryModel.dart';
import '../../../data/model/RecurringReminderModel.dart';
import '../../../data/model/TransactionModel.dart';
import '../SettingsPage/constants/settings_colors.dart';
import '../SettingsPage/pages/RecurringRemindersScreen.dart';
import '../add_transaction/models/sample_data.dart';

enum _NotificationKind { reminder, transaction, budget, paid }

class _NotificationEntry {
  final String id;
  final _NotificationKind kind;
  final String title;
  final String message;
  final DateTime date;
  final bool unread;
  final RecurringReminder? reminder;

  const _NotificationEntry({
    required this.id,
    required this.kind,
    required this.title,
    required this.message,
    required this.date,
    required this.unread,
    this.reminder,
  });
}

class NotificationsPage extends StatefulWidget {
  final String userId;
  final List<CategoryModel> categories;

  const NotificationsPage({
    super.key,
    required this.userId,
    this.categories = const [],
  });

  @override
  State<NotificationsPage> createState() => _NotificationsPageState();
}

class _NotificationsPageState extends State<NotificationsPage> {
  static const _filters = [
    'Tất cả',
    'Nhắc nhở định kì',
    'Giao dịch',
    'Ngân sách',
  ];
  int _selectedFilter = 0;
  bool _loading = true;
  final Set<String> _busy = {};
  List<_NotificationEntry> _entries = [];
  List<CategoryModel> get _categories =>
      widget.categories.isEmpty ? SampleData.categories : widget.categories;
  String get _readKey => 'read_notifications_${widget.userId}';

  @override
  void initState() {
    super.initState();
    _load();
  }

  DateTime _asDate(dynamic value, {DateTime? fallback}) {
    if (value is Timestamp) return value.toDate();
    if (value is DateTime) return value;
    if (value is String)
      return DateTime.tryParse(value) ?? fallback ?? DateTime.now();
    return fallback ?? DateTime.now();
  }

  DateTime _nextDue(RecurringReminder item) => item.dueIn(DateTime.now());
  Future<void> _load() async {
    if (mounted) setState(() => _loading = true);
    try {
      final db = FirebaseFirestore.instance;
      final (reminders, transactions, budgets, prefs) = await (
        RecurringReminderStorage().getReminders(widget.userId),
        db
            .collection('Transactions')
            .where('userId', isEqualTo: widget.userId)
            .get(),
        db
            .collection('Budgets')
            .where('userId', isEqualTo: widget.userId)
            .get(),
        SharedPreferences.getInstance(),
      ).wait;
      final readIds = prefs.getStringList(_readKey)?.toSet() ?? <String>{};
      final now = DateTime.now();
      final entries = <_NotificationEntry>[];

      for (final item in reminders) {
        if (item.isPaidThisPeriod && item.paidAt != null) {
          entries.add(
            _NotificationEntry(
              id: 'paid_${item.id}_${item.paidAt!.millisecondsSinceEpoch}',
              kind: _NotificationKind.paid,
              title: trf("Đã thanh toán {0} {1}", [
                item.name,
                _paidPeriodLabel(item),
              ]),
              message: trf(
                "Khoản định kì {0} đ đã được thanh toán trong {1}. Nhắc nhở vẫn tiếp tục cho chu kì sau.",
                [_money(item.amount), _paidPeriodLabel(item)],
              ),
              date: item.paidAt!,
              unread: !readIds.contains(
                'paid_${item.id}_${item.paidAt!.millisecondsSinceEpoch}',
              ),
              reminder: item,
            ),
          );
        } else {
          final dueDate = _nextDue(item);
          final remindDate = dueDate.subtract(
            Duration(days: item.remindDaysBefore),
          );
          final today = DateTime(now.year, now.month, now.day);
          if (remindDate.isAfter(today)) continue;
          final notificationDate = remindDate;
          final daysUntilDue = dueDate.difference(today).inDays;
          final notificationId =
              'reminder_${item.id}_${dueDate.year}_${dueDate.month}_${dueDate.day}';
          entries.add(
            _NotificationEntry(
              id: notificationId,
              kind: _NotificationKind.reminder,
              title: daysUntilDue < 0
                  ? tr('Quá hạn: ') + item.name
                  : daysUntilDue == 0
                  ? tr('Đến hạn: ') + item.name
                  : trf("Sắp đến hạn {0}", [item.name]),
              message:
                  '${daysUntilDue < 0
                      ? tr('Quá hạn ') + (-daysUntilDue).toString() + tr(' ngày')
                      : daysUntilDue == 0
                      ? tr('Đến hạn hôm nay')
                      : trf("Còn {0} ngày", [daysUntilDue])} · ${_money(item.amount)} đ',
              date: notificationDate,
              unread: !readIds.contains(notificationId),
              reminder: item,
            ),
          );
        }
      }

      final txDocs = transactions.docs.toList()
        ..sort(
          (a, b) =>
              _asDate(
                b.data()['createdAt'],
                fallback: _asDate(b.data()['date']),
              ).compareTo(
                _asDate(
                  a.data()['createdAt'],
                  fallback: _asDate(a.data()['date']),
                ),
              ),
        );
      for (final doc in txDocs.take(20)) {
        final tx = TransactionModel.fromJson({...doc.data(), 'id': doc.id});
        if (tx.type == TransactionType.transfer) continue;
        final category = _category(tx.categoryId);
        final isExpense = tx.type == TransactionType.expense;
        final prefix = isExpense
            ? tr('Đã ghi nhận giao dịch mới')
            : tr('Giao dịch thu nhập mới');
        final id = 'transaction_${tx.id}';
        entries.add(
          _NotificationEntry(
            id: id,
            kind: _NotificationKind.transaction,
            title: prefix,
            message:
                '${category?.displayName ?? tr('Giao dịch')}${tx.note == null || tx.note!.isEmpty ? '' : ' · ${tx.note}'} · ${isExpense ? '-' : '+'}${_money(tx.amount)} đ',
            date: tx.createdAt,
            unread: !readIds.contains(id),
          ),
        );
      }

      for (final doc in budgets.docs) {
        final data = {...doc.data(), 'id': doc.id};
        final budget = Budget.fromJson(data);
        final start = budget.startDate;
        final end = budget.endDate;
        var spent = 0.0;
        for (final txDoc in transactions.docs) {
          final txData = txDoc.data();
          if (txData['type'] != 'expense' ||
              txData['categoryId'] != budget.categoryId)
            continue;
          final date = _asDate(txData['date']);
          if (!date.isBefore(start) && !date.isAfter(end)) {
            spent += (txData['amount'] as num?)?.toDouble() ?? 0;
          }
        }
        if (budget.limitAmount <= 0 || spent / budget.limitAmount < 0.8)
          continue;
        final percent = (spent / budget.limitAmount * 100).round();
        final category = _category(budget.categoryId);
        final id = 'budget_${budget.id}_${now.year}_${now.month}';
        entries.add(
          _NotificationEntry(
            id: id,
            kind: _NotificationKind.budget,
            title: trf("{0} chiếm {1}% ngân sách", [
              category?.displayName ?? tr('Danh mục'),
              percent,
            ]),
            message: trf(
              "Đã chi {0} đ trên hạn mức {1} đ. Cân nhắc điều chỉnh kế hoạch.",
              [_money(spent), _money(budget.limitAmount)],
            ),
            date: now,
            unread: !readIds.contains(id),
          ),
        );
      }

      entries.sort((a, b) => b.date.compareTo(a.date));
      if (mounted)
        setState(() {
          _entries = entries;
          _loading = false;
        });
    } catch (error) {
      if (mounted) {
        setState(() {
          _entries = [];
          _loading = false;
        });
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(trf("Không tải được thông báo: {0}", [error])),
          ),
        );
      }
    }
  }

  CategoryModel? _category(String id) {
    for (final category in _categories) {
      if (category.id == id) return category;
    }
    return null;
  }

  String _money(double value) => value
      .toStringAsFixed(0)
      .replaceAllMapped(
        RegExp(r'(\d)(?=(\d{3})+$)'),
        (match) => '${match[1]}.',
      );

  String _paidPeriodLabel(RecurringReminder item) {
    final paid = item.paidAt ?? DateTime.now();
    final date = item.repeat == ReminderRepeat.weekly
        ? DateTime(paid.year, paid.month, paid.day - paid.weekday + 1)
        : paid;
    return switch (item.repeat) {
      ReminderRepeat.monthly => trf("tháng {0}/{1}", [date.month, date.year]),
      ReminderRepeat.yearly => trf("năm {0}", [date.year]),
      ReminderRepeat.weekly => trf("tuần bắt đầu {0}/{1}/{2}", [
        date.day,
        date.month,
        date.year,
      ]),
    };
  }

  String _time(DateTime date) {
    final today = DateTime.now();
    final dateOnly = DateTime(date.year, date.month, date.day);
    final todayOnly = DateTime(today.year, today.month, today.day);
    if (dateOnly == todayOnly) {
      return '${date.hour.toString().padLeft(2, '0')}:${date.minute.toString().padLeft(2, '0')}';
    }
    if (dateOnly == todayOnly.subtract(const Duration(days: 1)))
      return tr('Hôm qua');
    return '${date.day}/${date.month}';
  }

  String _groupName(DateTime date) {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final day = DateTime(date.year, date.month, date.day);
    if (day == today) return tr('Hôm nay');
    if (day.isAfter(today)) return tr('Sắp tới');
    return tr('Trước đó');
  }

  List<_NotificationEntry> get _filteredEntries {
    if (_selectedFilter == 0) return _entries;
    final kind = switch (_selectedFilter) {
      1 => {_NotificationKind.reminder, _NotificationKind.paid},
      2 => {_NotificationKind.transaction},
      _ => {_NotificationKind.budget},
    };
    return _entries.where((entry) => kind.contains(entry.kind)).toList();
  }

  Future<void> _markAllRead() async {
    final prefs = await SharedPreferences.getInstance();
    final read = prefs.getStringList(_readKey)?.toSet() ?? <String>{};
    read.addAll(_entries.map((entry) => entry.id));
    await prefs.setStringList(_readKey, read.toList());
    if (mounted)
      setState(
        () => _entries = _entries
            .map(
              (entry) => _NotificationEntry(
                id: entry.id,
                kind: entry.kind,
                title: entry.title,
                message: entry.message,
                date: entry.date,
                unread: false,
                reminder: entry.reminder,
              ),
            )
            .toList(),
      );
  }

  Future<void> _markRead(_NotificationEntry entry) async {
    if (!entry.unread) return;
    final prefs = await SharedPreferences.getInstance();
    final read = prefs.getStringList(_readKey)?.toSet() ?? <String>{};
    read.add(entry.id);
    await prefs.setStringList(_readKey, read.toList());
    if (mounted)
      setState(
        () => _entries = _entries
            .map(
              (item) => item.id == entry.id
                  ? _NotificationEntry(
                      id: item.id,
                      kind: item.kind,
                      title: item.title,
                      message: item.message,
                      date: item.date,
                      unread: false,
                      reminder: item.reminder,
                    )
                  : item,
            )
            .toList(),
      );
  }

  Future<void> _openReminder(RecurringReminder item) async {
    await Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => RecurringRemindersScreen(
          userId: widget.userId,
          categories: _categories,
          initialEditReminderId: item.id,
        ),
      ),
    );
    await _load();
  }

  Future<void> _markPaid(RecurringReminder item) async {
    if (_busy.contains(item.id)) return;
    setState(() => _busy.add(item.id));
    try {
      if (!await confirmReminderPayment(context, item) || !mounted) return;
      await _load();
    } catch (error) {
      if (mounted)
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(trf("Không cập nhật được thanh toán: {0}", [error])),
          ),
        );
    } finally {
      if (mounted) setState(() => _busy.remove(item.id));
    }
  }

  IconData _icon(_NotificationKind kind) => switch (kind) {
    _NotificationKind.reminder => Icons.refresh_rounded,
    _NotificationKind.transaction => Icons.restaurant_rounded,
    _NotificationKind.budget => Icons.pie_chart_outline_rounded,
    _NotificationKind.paid => Icons.check_circle_rounded,
  };

  Color _iconColor(_NotificationKind kind) => switch (kind) {
    _NotificationKind.reminder => SettingsColors.gold,
    _NotificationKind.transaction => SettingsColors.red,
    _NotificationKind.budget => SettingsColors.purple,
    _NotificationKind.paid => SettingsColors.green,
  };

  String? _iconText(_NotificationKind kind) => switch (kind) {
    _NotificationKind.reminder => '🔁',
    _NotificationKind.transaction => '🧾',
    _NotificationKind.budget => '📊',
    _NotificationKind.paid => null,
  };

  Widget _iconWidget(_NotificationKind kind) {
    final glyph = _iconText(kind);
    if (glyph != null) {
      return Center(
        child: Text(glyph, style: TextStyle(fontSize: 19.sp)),
      );
    }
    return Icon(_icon(kind), color: _iconColor(kind), size: 19.sp);
  }

  String _source(_NotificationKind kind) => switch (kind) {
    _NotificationKind.reminder ||
    _NotificationKind.paid => tr('Nhắc nhở định kì'),
    _NotificationKind.transaction => tr('Giao dịch'),
    _NotificationKind.budget => tr('Cảnh báo ngân sách'),
  };

  @override
  Widget build(BuildContext context) {
    final entries = _filteredEntries;
    final grouped = <String, List<_NotificationEntry>>{};
    for (final entry in entries) {
      grouped.putIfAbsent(_groupName(entry.date), () => []).add(entry);
    }
    final groupOrder = [tr('Hôm nay'), tr('Sắp tới'), tr('Trước đó')];
    return Scaffold(
      backgroundColor: SettingsColors.bg,
      appBar: AppBar(
        backgroundColor: SettingsColors.bg,
        foregroundColor: SettingsColors.textPrimary,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_rounded),
          onPressed: () => Navigator.pop(context),
        ),
        title: Text(
          tr('Thông báo'),
          style: TextStyle(fontSize: 16.sp, fontWeight: FontWeight.w800),
        ),
        actions: [
          TextButton(
            onPressed: _entries.isEmpty ? null : _markAllRead,
            child: Text(
              tr('Đọc tất cả'),
              style: TextStyle(
                color: _entries.isEmpty
                    ? SettingsColors.textSecondary
                    : SettingsColors.gold,
                fontSize: 11.sp,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
          SizedBox(width: 8.w),
        ],
      ),
      body: Column(
        children: [
          _buildFilters(),
          Expanded(
            child: _loading
                ? const Center(
                    child: CircularProgressIndicator(
                      color: SettingsColors.gold,
                    ),
                  )
                : RefreshIndicator(
                    color: SettingsColors.gold,
                    onRefresh: _load,
                    child: entries.isEmpty
                        ? ListView(
                            physics: const AlwaysScrollableScrollPhysics(),
                            children: [
                              SizedBox(height: 180.h),
                              Icon(
                                Icons.notifications_none_rounded,
                                size: 48.sp,
                                color: SettingsColors.textSecondary,
                              ),
                              SizedBox(height: 12.h),
                              Text(
                                tr('Chưa có thông báo'),
                                textAlign: TextAlign.center,
                                style: TextStyle(
                                  color: SettingsColors.textSecondary,
                                  fontSize: 13.sp,
                                ),
                              ),
                            ],
                          )
                        : ListView(
                            padding: EdgeInsets.fromLTRB(16.w, 8.h, 16.w, 24.h),
                            children: [
                              for (final group in groupOrder)
                                if ((grouped[group] ?? []).isNotEmpty) ...[
                                  Padding(
                                    padding: EdgeInsets.only(
                                      top: 12.h,
                                      bottom: 8.h,
                                    ),
                                    child: Text(
                                      group,
                                      style: TextStyle(
                                        color: SettingsColors.textSecondary,
                                        fontSize: 11.sp,
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                  ),
                                  for (final entry in grouped[group]!)
                                    _buildCard(entry),
                                ],
                            ],
                          ),
                  ),
          ),
        ],
      ),
    );
  }

  Widget _buildFilters() => SizedBox(
    height: 54.h,
    child: ListView.separated(
      padding: EdgeInsets.symmetric(horizontal: 14.w, vertical: 8.h),
      scrollDirection: Axis.horizontal,
      itemCount: _filters.length,
      separatorBuilder: (_, __) => SizedBox(width: 7.w),
      itemBuilder: (context, index) => ChoiceChip(
        label: Text(
          tr(_filters[index]),
          style: TextStyle(fontSize: 10.sp, fontWeight: FontWeight.w700),
        ),
        selected: _selectedFilter == index,
        onSelected: (_) => setState(() => _selectedFilter = index),
        selectedColor: SettingsColors.gold,
        backgroundColor: SettingsColors.card,
        side: BorderSide(
          color: _selectedFilter == index
              ? SettingsColors.gold
              : SettingsColors.border,
        ),
        labelStyle: TextStyle(
          color: _selectedFilter == index
              ? const Color(0xFF1A1200)
              : SettingsColors.textPrimary,
        ),
      ),
    ),
  );

  Widget _buildCard(_NotificationEntry entry) {
    final reminder = entry.reminder;
    final isReminder =
        reminder != null && entry.kind == _NotificationKind.reminder;
    return GestureDetector(
      onTap: () => _markRead(entry),
      child: Container(
        margin: EdgeInsets.only(bottom: 10.h),
        padding: EdgeInsets.all(13.w),
        decoration: BoxDecoration(
          color: SettingsColors.card,
          borderRadius: BorderRadius.circular(17.r),
          border: Border.all(
            color: entry.unread
                ? SettingsColors.gold.withValues(alpha: 0.35)
                : SettingsColors.border,
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  width: 38.w,
                  height: 38.w,
                  decoration: BoxDecoration(
                    color: _iconColor(entry.kind).withValues(alpha: 0.15),
                    borderRadius: BorderRadius.circular(12.r),
                  ),
                  child: _iconWidget(entry.kind),
                ),
                SizedBox(width: 10.w),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        entry.title,
                        style: TextStyle(
                          color: SettingsColors.textPrimary,
                          fontSize: 12.sp,
                          fontWeight: FontWeight.w800,
                          height: 1.3,
                        ),
                      ),
                      SizedBox(height: 4.h),
                      Text(
                        entry.message,
                        style: TextStyle(
                          color: SettingsColors.textSecondary,
                          fontSize: 10.sp,
                          height: 1.4,
                        ),
                      ),
                      SizedBox(height: 5.h),
                      Text(
                        '${_time(entry.date)} · ${_source(entry.kind)}',
                        style: TextStyle(
                          color: SettingsColors.textSecondary.withValues(
                            alpha: 0.8,
                          ),
                          fontSize: 9.sp,
                        ),
                      ),
                    ],
                  ),
                ),
                if (entry.unread)
                  Padding(
                    padding: EdgeInsets.only(left: 6.w, top: 5.h),
                    child: Container(
                      width: 8.w,
                      height: 8.w,
                      decoration: const BoxDecoration(
                        color: SettingsColors.gold,
                        shape: BoxShape.circle,
                      ),
                    ),
                  ),
              ],
            ),
            if (isReminder) ...[
              SizedBox(height: 10.h),
              Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  TextButton(
                    onPressed: () => _openReminder(reminder),
                    style: TextButton.styleFrom(
                      backgroundColor: SettingsColors.surface,
                      foregroundColor: SettingsColors.textPrimary,
                      padding: EdgeInsets.symmetric(horizontal: 13.w),
                      minimumSize: Size(0, 32.h),
                    ),
                    child: Text(
                      tr('Chỉnh sửa'),
                      style: TextStyle(
                        fontSize: 10.sp,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  SizedBox(width: 7.w),
                  ElevatedButton(
                    onPressed: _busy.contains(reminder.id)
                        ? null
                        : () => _markPaid(reminder),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: SettingsColors.gold,
                      foregroundColor: const Color(0xFF1A1200),
                      padding: EdgeInsets.symmetric(horizontal: 13.w),
                      minimumSize: Size(0, 32.h),
                      elevation: 0,
                    ),
                    child: Text(
                      _busy.contains(reminder.id)
                          ? tr('Đang lưu…')
                          : tr('Đánh dấu đã trả'),
                      style: TextStyle(
                        fontSize: 10.sp,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }
}
