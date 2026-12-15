import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';

import '../../../features/page/add_transaction/models/sample_data.dart';
import '../../model/CategoryModel.dart';

/// Tải danh mục dùng chung (collection `Categories` có `isGlobal == true`, do web admin quản lý).
/// Nếu chưa có hoặc lỗi mạng, app giữ danh mục mặc định trong SampleData.
class CategoryService {
  CategoryService._();
  static final Future<void> ready = load();

  static Future<void> load() async {
    try {
      final snap = await FirebaseFirestore.instance
          .collection('Categories')
          .where('isGlobal', isEqualTo: true)
          .get()
          .timeout(const Duration(seconds: 6));
      final list = snap.docs
          .map((d) => CategoryModel.fromJson({...d.data(), 'id': d.id}))
          .where((c) => c.name.isNotEmpty)
          .toList()
        ..sort((a, b) => _order(a).compareTo(_order(b)));
      if (list.isNotEmpty) SampleData.categories = list;
    } catch (e) {
      debugPrint('CategoryService: dùng danh mục mặc định ($e)');
    }
  }

  // Chi trước, thu sau; trong mỗi nhóm giữ thứ tự theo số id
  static int _order(CategoryModel c) =>
      (c.type == CategoryType.income ? 100000 : 0) + (int.tryParse(c.id) ?? 9999);
}
