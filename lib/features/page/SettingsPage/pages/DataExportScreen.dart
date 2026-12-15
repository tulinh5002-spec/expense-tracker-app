import 'package:expense_tracker/features/page/SettingsPage/settings_text.dart';
import 'dart:convert';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../add_transaction/models/sample_data.dart';
import '../constants/settings_colors.dart';
import 'csv_download.dart' if (dart.library.html) 'csv_download_web.dart';

String csvCell(Object? value) {
  var text = value?.toString() ?? '';
  if (value is String && RegExp(r'^[\s]*[=+@-]').hasMatch(text))
    text = "'$text";
  return '"${text.replaceAll('"', '""')}"';
}

String exportDate(dynamic raw) => raw is Timestamp
    ? raw.toDate().toLocal().toIso8601String()
    : raw?.toString() ?? '';

class DataExportScreen extends StatefulWidget {
  final String userId;
  final bool backup;
  const DataExportScreen({
    super.key,
    required this.userId,
    this.backup = false,
  });
  @override
  State<DataExportScreen> createState() => _DataExportScreenState();
}

class _DataExportScreenState extends State<DataExportScreen> {
  bool busy = false;
  DateTimeRange? range;
  bool get backup => widget.backup;
  Future<void> export() async {
    setState(() => busy = true);
    try {
      final collections = [
        'Transactions',
        'Wallets',
        'Categories',
        if (backup) ...[
          'Budgets',
          'Plans',
          'PlanEntries',
          'RecurringReminders',
        ],
      ];
      final data = <String, List<Map<String, dynamic>>>{};
      await Future.wait(
        collections.map((name) async {
          final docs = await FirebaseFirestore.instance
              .collection(name)
              .where('userId', isEqualTo: widget.userId)
              .get(const GetOptions(source: Source.server));
          data[name] = docs.docs
              .map((doc) => {...doc.data(), 'id': doc.id}..remove('cardNumber'))
              .toList();
        }),
      );
      String output;
      if (backup) {
        output = jsonEncode(
          {
            'version': 1,
            'exportedAt': DateTime.now().toUtc().toIso8601String(),
            ...data,
          },
          toEncodable: (value) => value is Timestamp
              ? value.toDate().toUtc().toIso8601String()
              : throw FormatException(),
        );
      } else {
        final names = {
          for (final c in SampleData.categories) c.id: c.displayName,
          for (final c in data['Categories']!) c['id']: c['name'],
        };
        final wallets = {for (final w in data['Wallets']!) w['id']: w['name']};
        final rows = <List<dynamic>>[
          [
            tr('Ngày'),
            tr('Loại'),
            tr('Danh mục'),
            tr('Số tiền (VND)'),
            tr('Ví'),
            tr('Ghi chú'),
          ],
        ];
        for (final t in data['Transactions']!) {
          final date = DateTime.tryParse(exportDate(t['date']))?.toLocal();
          final r = range;
          if (r != null &&
              (date == null ||
                  DateUtils.dateOnly(date).isBefore(r.start) ||
                  DateUtils.dateOnly(date).isAfter(r.end)))
            continue;
          rows.add([
            date?.toIso8601String() ?? exportDate(t['date']),
            switch (t['type']) {
              'expense' => tr('Chi tiêu'),
              'income' => tr('Thu nhập'),
              _ => t['type'],
            },
            names[t['categoryId']] ?? t['categoryId'],
            t['amount'],
            wallets[t['walletId']] ?? t['walletId'],
            t['note'],
          ]);
        }
        if (rows.length == 1) {
          message(tr('Không có giao dịch trong khoảng đã chọn.'));
          return;
        }
        output = rows.map((row) => row.map(csvCell).join(',')).join('\r\n');
      }
      if (!mounted) return;
      if (kIsWeb) {
        await exportCsvForWeb(output, backup: backup);
        message(tr('Đã yêu cầu trình duyệt tải tệp.'));
      } else {
        await Clipboard.setData(ClipboardData(text: output));
        message(tr('Đã sao chép vào bộ nhớ tạm.'));
      }
    } catch (_) {
      message(tr('Xuất thất bại. Kiểm tra kết nối và đăng nhập lại.'));
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  void message(String text) {
    if (mounted)
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));
  }

  @override
  Widget build(BuildContext context) {
    final title = backup ? tr('Sao lưu JSON') : tr('Xuất giao dịch CSV');
    return Scaffold(
      backgroundColor: SettingsColors.bg,
      appBar: AppBar(
        backgroundColor: SettingsColors.bg,
        foregroundColor: Colors.white,
        title: Text(title),
      ),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 560),
          child: ListView(
            padding: const EdgeInsets.all(22),
            children: [
              Icon(
                backup
                    ? Icons.cloud_download_outlined
                    : Icons.table_chart_outlined,
                color: SettingsColors.gold,
                size: 48,
              ),
              const SizedBox(height: 20),
              Text(
                backup
                    ? tr(
                        'Gồm ví, danh mục tự tạo, ngân sách, giao dịch, kế hoạch và lịch sử kế hoạch. Không gồm số thẻ, thông tin đăng nhập hay cấu hình thiết bị.',
                      )
                    : tr(
                        'Gồm ngày, loại, tên danh mục, số tiền, tên ví và ghi chú. Mở tệp CSV bằng Excel hoặc Google Sheets.',
                      ),
                style: const TextStyle(color: Colors.white, height: 1.6),
              ),
              if (!backup) ...[
                const SizedBox(height: 16),
                OutlinedButton(
                  onPressed: busy
                      ? null
                      : () async {
                          final picked = await showDateRangePicker(
                            context: context,
                            firstDate: DateTime(1900),
                            lastDate: DateTime(2200),
                            initialDateRange: range,
                          );
                          if (mounted && picked != null)
                            setState(() => range = picked);
                        },
                  child: Text(
                    range == null
                        ? tr('Tất cả ngày · Chọn khoảng thời gian')
                        : '${range!.start.toString().split(" ").first} – ${range!.end.toString().split(" ").first}',
                    style: const TextStyle(color: SettingsColors.gold),
                  ),
                ),
                if (range != null)
                  TextButton(
                    onPressed: busy ? null : () => setState(() => range = null),
                    child: Text(
                      tr('Bỏ lọc'),
                      style: TextStyle(color: Colors.white),
                    ),
                  ),
              ],
              const SizedBox(height: 24),
              Text(
                kIsWeb
                    ? tr(
                        'Tệp chứa thông tin tài chính chưa mã hóa. Hãy lưu ở nơi riêng tư.',
                      )
                    : tr(
                        'Thao tác này đưa dữ liệu tài chính vào bộ nhớ tạm của thiết bị.',
                      ),
                style: const TextStyle(color: Colors.white70),
              ),
              const SizedBox(height: 12),
              FilledButton(
                onPressed: busy ? null : export,
                style: FilledButton.styleFrom(
                  backgroundColor: SettingsColors.gold,
                  foregroundColor: Colors.black,
                ),
                child: Text(
                  busy
                      ? tr('Đang chuẩn bị…')
                      : kIsWeb
                      ? tr('Tải tệp về máy')
                      : tr('Sao chép dữ liệu'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
