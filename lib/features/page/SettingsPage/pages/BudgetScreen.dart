import 'package:expense_tracker/features/page/SettingsPage/settings_text.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';

import '../../../../data/model/BudgetModel.dart';
import '../../../../data/model/CategoryModel.dart';
import '../../add_transaction/models/sample_data.dart';
import '../constants/settings_colors.dart';

class BudgetScreen extends StatefulWidget {
  final String userId;
  final List<CategoryModel> categories;

  const BudgetScreen({
    super.key,
    required this.userId,
    this.categories = const [],
  });

  @override
  State<BudgetScreen> createState() => _BudgetScreenState();
}

class _BudgetScreenState extends State<BudgetScreen> {
  bool _loading = true;
  List<Budget> _budgets = [];

  @override
  void initState() {
    super.initState();
    _loadBudgets();
  }

  Future<void> _loadBudgets() async {
    setState(() => _loading = true);

    try {
      final now = DateTime.now();
      final startOfMonth = DateTime(now.year, now.month, 1);
      final endOfMonth = DateTime(now.year, now.month + 1);

      final budgetSnapshot = await FirebaseFirestore.instance
          .collection('Budgets')
          .where('userId', isEqualTo: widget.userId)
          .get();

      final transactionSnapshot = await FirebaseFirestore.instance
          .collection('Transactions')
          .where('userId', isEqualTo: widget.userId)
          .get();

      final budgets = budgetSnapshot.docs
          .map((doc) => Budget.fromJson({...doc.data(), 'id': doc.id}))
          .toList();

      final updated = <Budget>[];
      for (final budget in budgets) {
        double spent = 0;
        for (final doc in transactionSnapshot.docs) {
          final data = doc.data();
          if (data['categoryId'] != budget.categoryId) continue;
          if (data['type'] != 'expense') continue;

          DateTime date;
          final rawDate = data['date'];
          if (rawDate is Timestamp) {
            date = rawDate.toDate();
          } else {
            final parsed = DateTime.tryParse(rawDate?.toString() ?? '');
            if (parsed == null) continue;
            date = parsed.toLocal();
          }

          if (date.isBefore(startOfMonth) || !date.isBefore(endOfMonth))
            continue;
          spent += (data['amount'] as num).toDouble();
        }

        updated.add(
          Budget(
            id: budget.id,
            userId: budget.userId,
            categoryId: budget.categoryId,
            limitAmount: budget.limitAmount,
            spentAmount: spent,
            period: budget.period,
            startDate: budget.startDate,
            endDate: budget.endDate,
          ),
        );
      }

      if (!mounted) return;
      setState(() {
        _budgets = updated;
        _loading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() => _loading = false);
    }
  }

  Future<void> _addOrEditBudget({Budget? budget}) async {
    String categoryId = budget?.categoryId ?? '1';
    final limitController = TextEditingController(
      text: budget == null ? '' : budget.limitAmount.toStringAsFixed(0),
    );

    final allCategories = widget.categories.isNotEmpty
        ? widget.categories
        : SampleData.categories;
    final expenseCategories = allCategories
        .where((category) => category.type.name == 'expense')
        .toList();

    final saved = await showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        return StatefulBuilder(
          builder: (context, setDialogState) {
            final selected = expenseCategories.firstWhere(
              (category) => category.id == categoryId,
              orElse: () => expenseCategories.first,
            );

            return AlertDialog(
              backgroundColor: SettingsColors.card,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(20.r),
              ),
              title: Text(
                budget == null
                    ? tr('THÊM NGÂN SÁCH')
                    : tr('CẬP NHẬT NGÂN SÁCH'),
                style: TextStyle(
                  color: SettingsColors.textPrimary,
                  fontWeight: FontWeight.w800,
                  fontSize: 16.sp,
                ),
              ),
              content: SizedBox(
                width: 360.w,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      tr('Danh mục'),
                      style: TextStyle(color: SettingsColors.textSecondary),
                    ),
                    SizedBox(height: 8.h),
                    DropdownButtonFormField<String>(
                      initialValue: selected.id,
                      dropdownColor: SettingsColors.card,
                      decoration: InputDecoration(
                        filled: true,
                        fillColor: SettingsColors.surface,
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12.r),
                          borderSide: BorderSide(color: SettingsColors.border),
                        ),
                      ),
                      items: expenseCategories
                          .map(
                            (category) => DropdownMenuItem(
                              value: category.id,
                              child: Text(
                                '${category.icon}  ${category.displayName}',
                                style: const TextStyle(
                                  color: SettingsColors.textPrimary,
                                ),
                              ),
                            ),
                          )
                          .toList(),
                      onChanged: (value) {
                        if (value == null) return;
                        setDialogState(() => categoryId = value);
                      },
                    ),
                    SizedBox(height: 16.h),
                    Text(
                      tr('Hạn mức tháng'),
                      style: TextStyle(color: SettingsColors.textSecondary),
                    ),
                    SizedBox(height: 8.h),
                    TextField(
                      controller: limitController,
                      keyboardType: TextInputType.number,
                      style: const TextStyle(color: SettingsColors.textPrimary),
                      decoration: InputDecoration(
                        suffixText: '₫',
                        filled: true,
                        fillColor: SettingsColors.surface,
                        hintText: tr('Ví dụ: 2000000'),
                        hintStyle: const TextStyle(
                          color: SettingsColors.textSecondary,
                        ),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12.r),
                          borderSide: BorderSide(color: SettingsColors.border),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(dialogContext, false),
                  child: Text(tr('Huỷ')),
                ),
                ElevatedButton(
                  onPressed: () => Navigator.pop(dialogContext, true),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: SettingsColors.gold,
                    foregroundColor: const Color(0xFF1A1200),
                  ),
                  child: Text(tr('Lưu')),
                ),
              ],
            );
          },
        );
      },
    );

    if (saved != true) {
      limitController.dispose();
      return;
    }

    final limit =
        double.tryParse(limitController.text.replaceAll('.', '').trim()) ?? 0;
    limitController.dispose();

    if (!limit.isFinite || limit <= 0 || limit != limit.truncateToDouble()) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(tr('Vui lòng nhập hạn mức hợp lệ'))),
      );
      return;
    }

    if (_budgets.any((b) => b.id != budget?.id && b.categoryId == categoryId)) {
      if (mounted)
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              tr('Danh mục đã có ngân sách. Hãy sửa hạn mức hiện tại.'),
            ),
          ),
        );
      return;
    }
    final now = DateTime.now();
    final start = DateTime(now.year, now.month, 1);
    final end = DateTime(now.year, now.month + 1, 0, 23, 59, 59);

    try {
      final collection = FirebaseFirestore.instance.collection('Budgets');
      if (budget == null) {
        final doc = collection.doc();
        await doc.set(
          Budget(
            id: doc.id,
            userId: widget.userId,
            categoryId: categoryId,
            limitAmount: limit,
            spentAmount: 0,
            period: BudgetPeriod.monthly,
            startDate: start,
            endDate: end,
          ).toJson(),
        );
      } else {
        await collection.doc(budget.id).update({
          'categoryId': categoryId,
          'limitAmount': limit,
          'period': BudgetPeriod.monthly.name,
          'startDate': start.toIso8601String(),
          'endDate': end.toIso8601String(),
        });
      }
      await _loadBudgets();
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(tr('Không thể lưu ngân sách'))));
    }
  }

  Future<void> _deleteBudget(Budget budget) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: SettingsColors.card,
        title: Text(
          tr('Xoá ngân sách'),
          style: TextStyle(color: SettingsColors.textPrimary),
        ),
        content: Text(
          tr('Bạn có chắc muốn xoá ngân sách này?'),
          style: TextStyle(color: SettingsColors.textSecondary),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: Text(tr('Huỷ')),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            style: ElevatedButton.styleFrom(
              backgroundColor: SettingsColors.red,
            ),
            child: Text(tr('Xoá')),
          ),
        ],
      ),
    );

    if (confirmed != true) return;
    await FirebaseFirestore.instance
        .collection('Budgets')
        .doc(budget.id)
        .delete();
    await _loadBudgets();
  }

  String _formatMoney(double amount) {
    return amount.toInt().toString().replaceAllMapped(
      RegExp(r'(\d)(?=(\d{3})+$)'),
      (match) => '${match[1]}.',
    );
  }

  Color _parseColor(String hex) {
    try {
      return Color(int.parse(hex.replaceAll('#', ''), radix: 16) | 0xFF000000);
    } catch (_) {
      return SettingsColors.gold;
    }
  }

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();

    return Scaffold(
      backgroundColor: SettingsColors.bg,
      appBar: AppBar(
        backgroundColor: SettingsColors.bg,
        foregroundColor: SettingsColors.textPrimary,
        elevation: 0,
        centerTitle: true,
        title: Text(
          tr('NGÂN SÁCH'),
          style: TextStyle(fontWeight: FontWeight.w800, fontSize: 16.sp),
        ),
        actions: [
          IconButton(
            onPressed: () => _addOrEditBudget(),
            icon: const Icon(
              Icons.add_circle_outline_rounded,
              color: SettingsColors.gold,
            ),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _addOrEditBudget(),
        backgroundColor: SettingsColors.gold,
        foregroundColor: const Color(0xFF1A1200),
        icon: const Icon(Icons.add_rounded),
        label: Text(tr('THÊM NGÂN SÁCH')),
      ),
      body: RefreshIndicator(
        onRefresh: _loadBudgets,
        color: SettingsColors.gold,
        child: _loading
            ? const Center(
                child: CircularProgressIndicator(color: SettingsColors.gold),
              )
            : _budgets.isEmpty
            ? ListView(
                physics: const AlwaysScrollableScrollPhysics(),
                children: [
                  SizedBox(height: 120.h),
                  Icon(
                    Icons.savings_outlined,
                    size: 72.sp,
                    color: SettingsColors.textSecondary,
                  ),
                  SizedBox(height: 16.h),
                  Text(
                    tr('Chưa có ngân sách nào'),
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: SettingsColors.textPrimary,
                      fontSize: 16.sp,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  SizedBox(height: 8.h),
                  Text(
                    tr('Thêm hạn mức cho từng danh mục chi tiêu'),
                    textAlign: TextAlign.center,
                    style: TextStyle(color: SettingsColors.textSecondary),
                  ),
                ],
              )
            : ListView.builder(
                padding: EdgeInsets.fromLTRB(16.w, 16.h, 16.w, 96.h),
                itemCount: _budgets.length + 1,
                itemBuilder: (context, index) {
                  if (index == 0) {
                    return Container(
                      margin: EdgeInsets.only(bottom: 16.h),
                      padding: EdgeInsets.all(18.w),
                      decoration: BoxDecoration(
                        gradient: const LinearGradient(
                          colors: [Color(0xFF302414), Color(0xFF17120A)],
                        ),
                        borderRadius: BorderRadius.circular(20.r),
                        border: Border.all(
                          color: SettingsColors.gold.withValues(alpha: 0.25),
                        ),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            trf("THÁNG {0}/{1}", [now.month, now.year]),
                            style: TextStyle(
                              color: SettingsColors.gold,
                              fontSize: 11.sp,
                              letterSpacing: 1.2,
                            ),
                          ),
                          SizedBox(height: 8.h),
                          Text(
                            '${_formatMoney(_budgets.fold<double>(0, (sum, item) => sum + item.spentAmount))} ₫',
                            style: TextStyle(
                              color: SettingsColors.textPrimary,
                              fontSize: 25.sp,
                              fontWeight: FontWeight.w900,
                            ),
                          ),
                          SizedBox(height: 4.h),
                          Text(
                            tr('Đã chi trong tháng'),
                            style: TextStyle(
                              color: SettingsColors.textSecondary,
                            ),
                          ),
                        ],
                      ),
                    );
                  }

                  final budget = _budgets[index - 1];
                  final allCategories = widget.categories.isNotEmpty
                      ? widget.categories
                      : SampleData.categories;
                  final category = allCategories.firstWhere(
                    (item) => item.id == budget.categoryId,
                    orElse: () => allCategories.first,
                  );
                  final color = _parseColor(category.colorHex);
                  final progress = budget.limitAmount <= 0
                      ? 0.0
                      : (budget.spentAmount / budget.limitAmount).clamp(
                          0.0,
                          1.0,
                        );
                  final remaining = budget.limitAmount - budget.spentAmount;

                  return Container(
                    margin: EdgeInsets.only(bottom: 12.h),
                    padding: EdgeInsets.all(16.w),
                    decoration: BoxDecoration(
                      color: SettingsColors.card,
                      borderRadius: BorderRadius.circular(18.r),
                      border: Border.all(color: SettingsColors.border),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Container(
                              width: 44.w,
                              height: 44.w,
                              decoration: BoxDecoration(
                                color: color.withValues(alpha: 0.14),
                                borderRadius: BorderRadius.circular(12.r),
                              ),
                              child: Center(
                                child: Text(
                                  category.icon,
                                  style: TextStyle(fontSize: 20.sp),
                                ),
                              ),
                            ),
                            SizedBox(width: 12.w),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    category.displayName,
                                    style: TextStyle(
                                      color: SettingsColors.textPrimary,
                                      fontWeight: FontWeight.w700,
                                      fontSize: 14.sp,
                                    ),
                                  ),
                                  SizedBox(height: 4.h),
                                  Text(
                                    trf("Hạn mức: {0} ₫", [
                                      _formatMoney(budget.limitAmount),
                                    ]),
                                    style: TextStyle(
                                      color: SettingsColors.textSecondary,
                                      fontSize: 11.sp,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            PopupMenuButton<String>(
                              color: SettingsColors.card,
                              onSelected: (value) {
                                if (value == 'edit') {
                                  _addOrEditBudget(budget: budget);
                                } else if (value == 'delete') {
                                  _deleteBudget(budget);
                                }
                              },
                              itemBuilder: (_) => [
                                PopupMenuItem(
                                  value: 'edit',
                                  child: Text(tr('Sửa')),
                                ),
                                PopupMenuItem(
                                  value: 'delete',
                                  child: Text(tr('Xoá')),
                                ),
                              ],
                            ),
                          ],
                        ),
                        SizedBox(height: 14.h),
                        ClipRRect(
                          borderRadius: BorderRadius.circular(8.r),
                          child: LinearProgressIndicator(
                            value: progress,
                            minHeight: 8.h,
                            backgroundColor: SettingsColors.surface,
                            valueColor: AlwaysStoppedAnimation(
                              remaining < 0 ? SettingsColors.red : color,
                            ),
                          ),
                        ),
                        SizedBox(height: 8.h),
                        Row(
                          children: [
                            Expanded(
                              child: Text(
                                trf("Đã chi {0} ₫", [
                                  _formatMoney(budget.spentAmount),
                                ]),
                                style: TextStyle(
                                  color: SettingsColors.textSecondary,
                                  fontSize: 11.sp,
                                ),
                              ),
                            ),
                            Text(
                              remaining >= 0
                                  ? trf("Còn {0} ₫", [_formatMoney(remaining)])
                                  : trf("Vượt {0} ₫", [
                                      _formatMoney(remaining.abs()),
                                    ]),
                              style: TextStyle(
                                color: remaining >= 0
                                    ? SettingsColors.green
                                    : SettingsColors.red,
                                fontSize: 11.sp,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  );
                },
              ),
      ),
    );
  }
}
