import 'package:expense_tracker/features/page/SettingsPage/settings_text.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';

import '../../../../data/firebase/CategoryStorage.dart';
import '../../../../data/model/CategoryModel.dart';
import '../constants/settings_colors.dart';

class CategoryManagementScreen extends StatefulWidget {
  final String userId;
  final List<CategoryModel> categories;
  final VoidCallback onChanged;

  const CategoryManagementScreen({
    super.key,
    required this.userId,
    required this.categories,
    required this.onChanged,
  });

  @override
  State<CategoryManagementScreen> createState() =>
      _CategoryManagementScreenState();
}

class _CategoryManagementScreenState extends State<CategoryManagementScreen> {
  final CategoryStorage _storage = CategoryStorage();
  late List<CategoryModel> _categories;
  final Set<String> _customCategoryIds = {};
  bool _loading = false;

  static const _icons = [
    '🏷️',
    '🍔',
    '🛍️',
    '🚗',
    '💊',
    '🎬',
    '🏠',
    '📄',
    '📚',
    '✈️',
    '💸',
    '📈',
    '🛡️',
    '🐾',
    '🎀',
    '❤️',
    '💄',
    '⚽',
    '📱',
    '💰',
    '🎁',
  ];
  static const _colors = [
    '#E05555',
    '#D4A843',
    '#5B8CFF',
    '#2ECC8A',
    '#B05BFF',
    '#FF8C42',
    '#7A7A8C',
  ];

  @override
  void initState() {
    super.initState();
    _categories = List.from(widget.categories);
    _customCategoryIds.addAll(
      widget.categories
          .where((category) => int.tryParse(category.id) == null)
          .map((category) => category.id),
    );
  }

  Future<void> _reload() async {
    setState(() => _loading = true);
    try {
      final customs = await _storage.getCategories(widget.userId);
      if (!mounted) return;
      setState(() {
        _customCategoryIds
          ..clear()
          ..addAll(customs.map((category) => category.id));
        _categories = [
          ...widget.categories.where(
            (category) =>
                !_customCategoryIds.contains(category.id) &&
                int.tryParse(category.id) != null,
          ),
          ...customs,
        ];
      });
      widget.onChanged();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(trf("Không thể tải danh mục: {0}", [e]))),
        );
      }
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Color _parseColor(String hex) {
    final value = hex.replaceFirst('#', '').padLeft(8, 'FF');
    return Color(int.parse(value, radix: 16));
  }

  Future<void> _showCategoryDialog({CategoryModel? category}) async {
    final nameController = TextEditingController(text: category?.name ?? '');
    var selectedIcon = category?.icon ?? '🏷️';
    var selectedColor = category?.colorHex ?? '#5B8CFF';
    var selectedType = category?.type ?? CategoryType.expense;

    final saved = await showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        return StatefulBuilder(
          builder: (context, setDialogState) {
            return AlertDialog(
              backgroundColor: SettingsColors.card,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(20.r),
              ),
              title: Text(
                category == null ? tr('THÊM DANH MỤC') : tr('SỬA DANH MỤC'),
              ),
              content: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    TextField(
                      controller: nameController,
                      decoration: InputDecoration(
                        labelText: tr('Tên danh mục'),
                        hintText: tr('Ví dụ: Cà phê'),
                      ),
                    ),
                    SizedBox(height: 16.h),
                    SegmentedButton<CategoryType>(
                      segments: [
                        ButtonSegment(
                          value: CategoryType.expense,
                          label: Text(tr('Chi tiêu')),
                        ),
                        ButtonSegment(
                          value: CategoryType.income,
                          label: Text(tr('Thu nhập')),
                        ),
                      ],
                      selected: {selectedType},
                      onSelectionChanged: (values) {
                        setDialogState(() => selectedType = values.first);
                      },
                    ),
                    SizedBox(height: 16.h),
                    Text(tr('Biểu tượng')),
                    SizedBox(height: 8.h),
                    Wrap(
                      spacing: 8.w,
                      runSpacing: 8.h,
                      children: _icons.map((icon) {
                        final isSelected = icon == selectedIcon;
                        return GestureDetector(
                          onTap: () =>
                              setDialogState(() => selectedIcon = icon),
                          child: Container(
                            width: 42.w,
                            height: 42.w,
                            alignment: Alignment.center,
                            decoration: BoxDecoration(
                              color: isSelected
                                  ? SettingsColors.gold.withValues(alpha: 0.18)
                                  : SettingsColors.bg,
                              borderRadius: BorderRadius.circular(10.r),
                              border: Border.all(
                                color: isSelected
                                    ? SettingsColors.gold
                                    : SettingsColors.border,
                              ),
                            ),
                            child: Text(
                              icon,
                              style: TextStyle(fontSize: 20.sp),
                            ),
                          ),
                        );
                      }).toList(),
                    ),
                    SizedBox(height: 16.h),
                    Text(tr('Màu')),
                    SizedBox(height: 8.h),
                    Wrap(
                      spacing: 10.w,
                      children: _colors.map((colorHex) {
                        final color = _parseColor(colorHex);
                        final isSelected = colorHex == selectedColor;
                        return GestureDetector(
                          onTap: () =>
                              setDialogState(() => selectedColor = colorHex),
                          child: Container(
                            width: 34.w,
                            height: 34.w,
                            decoration: BoxDecoration(
                              color: color,
                              shape: BoxShape.circle,
                              border: isSelected
                                  ? Border.all(color: Colors.white, width: 3.w)
                                  : null,
                            ),
                          ),
                        );
                      }).toList(),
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
                  child: Text(category == null ? tr('Thêm') : tr('Lưu')),
                ),
              ],
            );
          },
        );
      },
    );

    if (saved != true) {
      nameController.dispose();
      return;
    }

    final name = nameController.text.trim();
    nameController.dispose();
    if (name.isEmpty) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(tr('Vui lòng nhập tên danh mục'))),
        );
      }
      return;
    }

    try {
      if (_categories.any(
        (c) =>
            c.id != category?.id &&
            c.type == selectedType &&
            c.name.trim().toLowerCase() == name.toLowerCase(),
      )) {
        if (mounted)
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text(tr('Danh mục này đã tồn tại'))),
          );
        return;
      }
      if (category == null) {
        await _storage.addCategory(
          userId: widget.userId,
          name: name,
          icon: selectedIcon,
          colorHex: selectedColor,
          type: selectedType,
        );
      } else {
        await _storage.updateCategory(
          categoryId: category.id,
          name: name,
          icon: selectedIcon,
          colorHex: selectedColor,
          type: selectedType,
        );
      }
      await _reload();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(trf("Không thể lưu danh mục: {0}", [e]))),
        );
      }
    }
  }

  Future<void> _deleteCategory(CategoryModel category) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: SettingsColors.card,
        title: Text(tr('XOÁ DANH MỤC')),
        content: Text(
          trf("Bạn có chắc muốn xoá \"{0}\"?", [category.displayName]),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: Text(tr('Huỷ')),
          ),
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: Text(tr('Xoá'), style: TextStyle(color: SettingsColors.red)),
          ),
        ],
      ),
    );

    if (confirmed != true) return;
    try {
      for (final collection in [
        'Transactions',
        'Budgets',
        'RecurringReminders',
      ]) {
        final references = await FirebaseFirestore.instance
            .collection(collection)
            .where('userId', isEqualTo: widget.userId)
            .where('categoryId', isEqualTo: category.id)
            .limit(1)
            .get(const GetOptions(source: Source.server));
        if (references.docs.isNotEmpty) {
          if (mounted)
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                content: Text(
                  tr(
                    'Danh mục đang dùng trong giao dịch, ngân sách hoặc nhắc nhở. Hãy chuyển dữ liệu trước khi xoá.',
                  ),
                ),
              ),
            );
          return;
        }
      }
      await _storage.deleteCategory(category.id);
      await _reload();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(trf("Không thể xoá danh mục: {0}", [e]))),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: SettingsColors.bg,
      appBar: AppBar(
        backgroundColor: SettingsColors.bg,
        foregroundColor: SettingsColors.textPrimary,
        title: Text(tr('Danh mục chi tiêu')),
        centerTitle: true,
        actions: [
          IconButton(
            tooltip: tr('Thêm danh mục'),
            onPressed: () => _showCategoryDialog(),
            icon: const Icon(Icons.add_circle_outline),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _showCategoryDialog(),
        backgroundColor: SettingsColors.gold,
        foregroundColor: Colors.black,
        icon: const Icon(Icons.add),
        label: Text(tr('Thêm danh mục')),
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : GridView.builder(
              padding: EdgeInsets.all(16.w),
              itemCount: _categories.length,
              gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: 3,
                crossAxisSpacing: 10.w,
                mainAxisSpacing: 10.h,
                mainAxisExtent: 112.h,
              ),
              itemBuilder: (context, index) {
                final category = _categories[index];
                final color = _parseColor(category.colorHex);
                final isDefault = !_customCategoryIds.contains(category.id);

                return InkWell(
                  onTap: isDefault
                      ? () {
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(
                              content: Text(
                                tr('Danh mục mặc định không thể chỉnh sửa'),
                              ),
                            ),
                          );
                        }
                      : () => _showCategoryDialog(category: category),
                  onLongPress: isDefault
                      ? null
                      : () => _deleteCategory(category),
                  borderRadius: BorderRadius.circular(16.r),
                  child: Container(
                    padding: EdgeInsets.symmetric(
                      horizontal: 8.w,
                      vertical: 10.h,
                    ),
                    decoration: BoxDecoration(
                      color: SettingsColors.card,
                      borderRadius: BorderRadius.circular(16.r),
                      border: Border.all(color: color.withValues(alpha: 0.35)),
                    ),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Container(
                          width: 46.w,
                          height: 46.w,
                          decoration: BoxDecoration(
                            color: color.withValues(alpha: 0.14),
                            borderRadius: BorderRadius.circular(14.r),
                          ),
                          child: Center(
                            child: Text(
                              category.icon,
                              style: TextStyle(fontSize: 21.sp),
                            ),
                          ),
                        ),
                        SizedBox(height: 8.h),
                        Text(
                          category.displayName,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            color: SettingsColors.textPrimary,
                            fontSize: 11.sp,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        SizedBox(height: 3.h),
                        Text(
                          category.type == CategoryType.income
                              ? tr('Thu nhập')
                              : tr('Chi tiêu'),
                          style: TextStyle(
                            color: color,
                            fontSize: 9.sp,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
    );
  }
}
