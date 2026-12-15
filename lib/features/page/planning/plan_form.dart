import 'package:expense_tracker/features/page/SettingsPage/settings_text.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'plan_store.dart';

const titles = {
  PlanKind.goal: 'Mục tiêu tiết kiệm',
  PlanKind.loan: 'Vay và cho vay',
};

class PlanForm extends StatefulWidget {
  final PlanKind kind;
  final Plan? existing;
  const PlanForm({super.key, required this.kind, this.existing});
  @override
  State<PlanForm> createState() => _PlanFormState();
}

class _PlanFormState extends State<PlanForm> {
  final form = GlobalKey<FormState>();
  Plan? get old => widget.existing;
  bool get loan => widget.kind == PlanKind.loan;
  late String direction = old?.direction ?? (loan ? 'borrow' : 'expense');
  late DateTime due =
      old?.due ?? day(DateTime.now()).add(const Duration(days: 30));
  late String title = old?.title ?? '';
  int amount = 0;
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(tr(titles[widget.kind]!))),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 520),
            child: Form(
              key: form,
              child: ListView(
                padding: const EdgeInsets.all(20),
                children: [
                  if (loan) ...[
                    SegmentedButton<String>(
                      segments: [
                        ButtonSegment(
                          value: 'borrow',
                          label: Text(tr('Đi vay')),
                        ),
                        ButtonSegment(
                          value: 'lend',
                          label: Text(tr('Cho vay')),
                        ),
                      ],
                      selected: {direction},
                      onSelectionChanged: loan && old != null
                          ? null
                          : (v) => setState(() => direction = v.first),
                    ),
                    const SizedBox(height: 18),
                  ],
                  TextFormField(
                    initialValue: title,
                    maxLength: 64,
                    decoration: InputDecoration(
                      labelText: loan
                          ? tr('Tên người giao dịch')
                          : tr('Tên mục tiêu'),
                      hintText: loan ? tr('Ví dụ: Minh') : tr('Quỹ dự phòng'),
                    ),
                    validator: (v) => v == null || v.trim().isEmpty
                        ? tr('Vui lòng nhập tên')
                        : null,
                    onSaved: (v) => title = v!.trim(),
                  ),
                  TextFormField(
                    initialValue: old?.amount.toString(),
                    keyboardType: TextInputType.number,
                    inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                    decoration: InputDecoration(
                      labelText: loan
                          ? tr('Số tiền gốc')
                          : tr('Số tiền mục tiêu'),
                      suffixText: '₫',
                    ),
                    validator: (v) {
                      final value = parseVnd(v ?? '');
                      return value == null || value < (old?.paid ?? 0)
                          ? tr(
                              'Nhập số tiền hợp lệ, không thấp hơn phần đã ghi nhận',
                            )
                          : null;
                    },
                    onSaved: (v) => amount = parseVnd(v!)!,
                  ),
                  const SizedBox(height: 18),
                  Card(
                    child: ListTile(
                      leading: const Icon(Icons.calendar_month_outlined),
                      title: Text(tr('Ngày đến hạn')),
                      subtitle: Text(dateLabel(due)),
                      trailing: const Icon(Icons.edit_calendar_outlined),
                      onTap: () async {
                        final date = await showDatePicker(
                          context: context,
                          initialDate: due,
                          firstDate: DateTime(2000),
                          lastDate: DateTime(2200),
                        );
                        if (mounted && date != null) setState(() => due = date);
                      },
                    ),
                  ),
                  const SizedBox(height: 12),
                  Text(
                    loan
                        ? tr(
                            'Sổ theo dõi riêng. Ghi nợ hoặc trả nợ tại đây không làm thay đổi số dư ví.',
                          )
                        : tr(
                            'Tạo mục tiêu chưa trừ tiền. Khi nạp, tiền được chuyển từ ví sang mục tiêu và không tính vào chi tiêu.',
                          ),
                    style: const TextStyle(color: Colors.white70, height: 1.5),
                  ),
                  const SizedBox(height: 24),
                  FilledButton(
                    onPressed: () {
                      if (!form.currentState!.validate()) return;
                      form.currentState!.save();
                      Navigator.pop(context, <String, dynamic>{
                        'kind': widget.kind.name,
                        'title': title,
                        'amount': amount,
                        'due': day(due).toIso8601String(),
                        'direction': direction,
                      });
                    },
                    child: Text(
                      old == null ? tr('Tạo mới') : tr('Lưu thay đổi'),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
