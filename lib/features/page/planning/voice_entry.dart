import 'package:expense_tracker/features/page/SettingsPage/settings_text.dart';
import 'package:flutter/material.dart';
import '../../../data/model/TransactionModel.dart';
import '../add_transaction/formatters/vnd_formatter.dart';
import 'speech_stub.dart'
    if (dart.library.js_interop) 'speech_web.dart'
    as speech;

class VoiceDraft {
  final String note;
  final int amount;
  final TransactionType type;
  final String? category;
  const VoiceDraft(this.note, this.amount, this.type, this.category);

  static const _digits = {
    'không': 0,
    'một': 1,
    'mốt': 1,
    'hai': 2,
    'ba': 3,
    'bốn': 4,
    'tư': 4,
    'năm': 5,
    'lăm': 5,
    'sáu': 6,
    'bảy': 7,
    'tám': 8,
    'chín': 9,
  };
  static final _spoken = RegExp(
    r'(^|[\s,;:])((?:(?:không|một|mốt|hai|ba|bốn|tư|năm|lăm|sáu|bảy|tám|chín|trăm|lẻ|linh|mười|mươi)\s+)+)(triệu|nghìn|ngàn|đồng|k)(?=$|[\s,.!?;])',
  );
  static String _normalize(String text) {
    return text
        .replaceAllMapped(_spoken, (match) {
          final words = match[2]!.trim().split(RegExp(r'\s+'));
          int amount = 0;
          if (words.length >= 2 && words[1] == 'trăm') {
            final digit = _digits[words.first];
            if (digit == null) return match[0]!;
            amount = digit * 100;
            words.removeRange(0, 2);
            if (words.isNotEmpty && ['linh', 'lẻ'].contains(words.first))
              words.removeAt(0);
          }
          if (words.isNotEmpty && words.first == 'mười') {
            amount += 10;
            words.removeAt(0);
          } else if (words.length >= 2 && words[1] == 'mươi') {
            final digit = _digits[words.first];
            if (digit == null) return match[0]!;
            amount += digit * 10;
            words.removeRange(0, 2);
          }
          if (words.isNotEmpty) {
            final digit = _digits[words.first];
            if (words.length != 1 || digit == null) return match[0]!;
            amount += digit;
          }
          return match[1]! + amount.toString() + ' ' + match[3]!;
        })
        .replaceAllMapped(
          RegExp(r'(\d+)\s*(triệu|nghìn|ngàn)\s+rưỡi(?=$|[\s,.!?;])'),
          (m) => m[1]! + ',5 ' + m[2]!,
        );
  }

  static VoiceDraft? parse(String input) {
    final text = _normalize(input.toLowerCase().trim());
    final matches = RegExp(
      r'(?:\d{1,3}(?:[., ]\d{3})+|\d+(?:[.,]\d{1,2})?)\s*(triệu|nghìn|ngàn|k|đồng|vnđ|vnd|đ)?',
    ).allMatches(text).toList();
    if (matches.length != 1 || RegExp(r'(?:-|âm )\s*\d').hasMatch(text))
      return null;
    final m = matches.single;
    final unit = m[1];
    final raw = m[0]!.replaceAll(RegExp(r'[^0-9.,]'), '');
    final multiplier = unit == 'triệu'
        ? 1000000
        : const ['k', 'ngàn', 'nghìn'].contains(unit)
        ? 1000
        : 1;
    final decimal = RegExp(r'^\d+[.,]\d{1,2}$').hasMatch(raw);
    if (decimal && multiplier == 1) return null;
    final n = double.tryParse(
      decimal ? raw.replaceAll(',', '.') : raw.replaceAll(RegExp(r'[.,]'), ''),
    );
    if (n == null || !n.isFinite || n <= 0 || n * multiplier > 999999999999999)
      return null;
    final income = RegExp(
      r'lương|thưởng|thu nhập|nhận tiền|^thu ',
    ).hasMatch(text);
    String? cat;
    if (income) {
      if (text.contains('thưởng'))
        cat = '8';
      else if (text.contains('lương'))
        cat = '7';
    } else {
      for (final entry in {
        '1': 'ăn|cà phê|cafe|phở|bún|trà sữa',
        '3': 'xăng|taxi|grab|xe buýt',
        '4': 'thuốc|khám bệnh',
        '6': 'thuê nhà',
        '9': 'tiền điện|tiền nước|internet',
        '10': 'học phí',
        '2': 'mua sắm|quần áo',
      }.entries) {
        if (RegExp(
          r'(?:^|[\s,.:;!?])(?:' + entry.value + r')(?=$|[\s,.:;!?])',
        ).hasMatch(text)) {
          cat = entry.key;
          break;
        }
      }
    }
    return VoiceDraft(
      input.trim(),
      (n * multiplier).round(),
      income ? TransactionType.income : TransactionType.expense,
      cat,
    );
  }
}

class VoiceEntry extends StatefulWidget {
  const VoiceEntry({super.key});
  @override
  State<VoiceEntry> createState() => _VoiceEntryState();
}

class _VoiceEntryState extends State<VoiceEntry> {
  final controller = TextEditingController();
  bool listening = false;
  String? error;
  bool _closing = false;

  void _endSession() {
    _closing = true;
    if (listening) {
      listening = false;
      speech.cancel();
    }
  }

  void _finish([VoiceDraft? draft]) {
    if (!mounted || _closing || ModalRoute.of(context)?.isCurrent != true)
      return;
    _endSession();
    Navigator.of(context).pop(draft);
  }

  @override
  void dispose() {
    _endSession();
    controller.dispose();
    super.dispose();
  }

  Future<void> record() async {
    if (listening || _closing) return;
    setState(() {
      listening = true;
      error = null;
    });
    try {
      final result = await speech.listen();
      if (mounted && !_closing) controller.text = result.trim();
    } catch (_) {
      if (!mounted || _closing) return;
      error = tr(
        'Không nghe rõ hoặc chưa có quyền micro. Hãy thử lại hoặc nhập bằng bàn phím.',
      );
    } finally {
      if (mounted && !_closing) setState(() => listening = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final draft = VoiceDraft.parse(controller.text);
    return PopScope<VoiceDraft>(
      onPopInvokedWithResult: (didPop, _) {
        if (didPop) _endSession();
      },
      child: Theme(
        data: ThemeData.dark(useMaterial3: true),
        child: AlertDialog(
          scrollable: true,
          title: Text(tr('Nhập nhanh một giao dịch')),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(tr('Ví dụ “Ăn sáng 35 nghìn” hoặc “Nhận lương 12 triệu”.')),
              if (speech.supported()) ...[
                const SizedBox(height: 10),
                Text(
                  tr(
                    'Trình duyệt có thể gửi âm thanh đến dịch vụ nhận dạng. Không đọc số thẻ hoặc mật khẩu.',
                  ),
                  style: TextStyle(fontSize: 12, color: Colors.white70),
                ),
                TextButton.icon(
                  onPressed: listening ? () => speech.stop() : record,
                  icon: Icon(listening ? Icons.stop : Icons.mic),
                  label: Text(
                    listening ? tr('Đang nghe · Dừng') : tr('Bắt đầu nói'),
                  ),
                ),
              ] else
                Text(
                  tr(
                    'Trình duyệt này chưa hỗ trợ micro. Bạn có thể nhập câu bên dưới.',
                  ),
                ),
              TextField(
                controller: controller,
                enabled: !listening,
                maxLines: 2,
                onChanged: (_) => setState(() => error = null),
                decoration: InputDecoration(
                  labelText: tr('Nội dung nhận được'),
                ),
              ),
              const SizedBox(height: 10),
              if (error != null)
                Text(error!, style: const TextStyle(color: Colors.orangeAccent))
              else if (draft != null)
                Text(
                  '${draft.type == TransactionType.income ? tr("Thu") : tr("Chi")} · ${VndFormatter.format(draft.amount)} ₫',
                  style: const TextStyle(
                    color: Colors.amber,
                    fontWeight: FontWeight.bold,
                  ),
                )
              else if (controller.text.isNotEmpty)
                Text(tr('Vui lòng nhập một số tiền rõ ràng bằng chữ số.')),
              const SizedBox(height: 8),
              Text(
                tr(
                  'Thông tin sẽ điền vào biểu mẫu. Kiểm tra ví, ngày và danh mục trước khi lưu.',
                ),
                style: TextStyle(fontSize: 12, color: Colors.white70),
              ),
            ],
          ),
          actions: [
            TextButton(onPressed: () => _finish(), child: Text(tr('Hủy'))),
            FilledButton(
              onPressed: draft == null || listening || error != null
                  ? null
                  : () => _finish(draft),
              child: Text(tr('Điền vào mẫu')),
            ),
          ],
        ),
      ),
    );
  }
}
