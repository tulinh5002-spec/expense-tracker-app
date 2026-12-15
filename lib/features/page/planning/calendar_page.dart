import 'package:expense_tracker/features/page/SettingsPage/settings_text.dart';
import 'package:flutter/material.dart';
import '../../../data/model/TransactionModel.dart';
import '../SettingsPage/pages/display_options.dart';
import 'plan_store.dart';

class CalendarPage extends StatefulWidget {
  final List<TransactionModel> transactions;
  final Map<String, String> names;
  const CalendarPage({
    super.key,
    required this.transactions,
    required this.names,
  });
  @override
  State<CalendarPage> createState() => _CalendarPageState();
}

class _CalendarPageState extends State<CalendarPage> {
  DateTime selected = day(DateTime.now());
  final groups = <DateTime, List<TransactionModel>>{};
  @override
  void initState() {
    super.initState();
    for (final tx in widget.transactions) {
      (groups[day(tx.date.toLocal())] ??= []).add(tx);
    }
  }

  void move(int direction) => setState(
    () => selected = DateTime(selected.year, selected.month + direction),
  );
  @override
  Widget build(BuildContext context) {
    final first = DateTime(selected.year, selected.month);
    final offset = first.weekday - 1;
    final days = DateTime(first.year, first.month + 1, 0).day;
    final expenses = <DateTime, double>{};
    double income = 0, expense = 0;
    for (int n = 1; n <= days; n++) {
      final d = DateTime(first.year, first.month, n);
      for (final tx in groups[d] ?? <TransactionModel>[]) {
        if (tx.type == TransactionType.expense) {
          expenses[d] = (expenses[d] ?? 0) + tx.amount;
          expense += tx.amount;
        }
        if (tx.type == TransactionType.income) income += tx.amount;
      }
    }
    final max = expenses.values.fold<double>(0, (a, b) => a > b ? a : b);
    final entries = groups[selected] ?? <TransactionModel>[];
    return Scaffold(
      appBar: AppBar(
        title: Text(tr('Lịch thu chi')),
        actions: [
          TextButton(
            onPressed: () => setState(() => selected = day(DateTime.now())),
            child: Text(tr('Hôm nay')),
          ),
        ],
      ),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 620),
          child: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  IconButton(
                    tooltip: tr('Tháng trước'),
                    onPressed: () => move(-1),
                    icon: const Icon(Icons.chevron_left),
                  ),
                  Text(
                    trf("Tháng {0} / {1}", [first.month, first.year]),
                    style: const TextStyle(
                      fontSize: 19,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  IconButton(
                    tooltip: tr('Tháng sau'),
                    onPressed: () => move(1),
                    icon: const Icon(Icons.chevron_right),
                  ),
                ],
              ),
              Wrap(
                alignment: WrapAlignment.spaceEvenly,
                spacing: 14,
                children: [
                  Text(
                    tr("Thu") + '  ${money(income, "₫", 1)}',
                    style: const TextStyle(color: Colors.greenAccent),
                  ),
                  Text(
                    tr("Chi") + '  ${money(expense, "₫", 1)}',
                    style: const TextStyle(color: Colors.redAccent),
                  ),
                ],
              ),
              const SizedBox(height: 20),
              Row(
                children: [
                  for (final label in [
                    tr('T2'),
                    tr('T3'),
                    tr('T4'),
                    tr('T5'),
                    tr('T6'),
                    tr('T7'),
                    tr('CN'),
                  ])
                    Expanded(
                      child: Center(
                        child: Text(
                          label,
                          style: const TextStyle(color: Colors.white60),
                        ),
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 8),
              GridView.builder(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: 7,
                  mainAxisSpacing: 5,
                  crossAxisSpacing: 5,
                  mainAxisExtent: 47,
                ),
                itemCount: days + offset,
                itemBuilder: (_, i) {
                  if (i < offset) return const SizedBox.shrink();
                  final d = DateTime(first.year, first.month, i - offset + 1);
                  final spent = expenses[d] ?? 0;
                  final earned =
                      groups[d]?.any(
                        (tx) => tx.type == TransactionType.income,
                      ) ??
                      false;
                  return Semantics(
                    button: true,
                    selected: selected == d,
                    label: '${dateLabel(d)}, chi ${money(spent, "₫", 1)}',
                    child: InkWell(
                      onTap: () => setState(() => selected = d),
                      child: Container(
                        decoration: BoxDecoration(
                          color: spent > 0
                              ? Colors.redAccent.withValues(
                                  alpha: .12 + .62 * spent / max,
                                )
                              : Colors.white.withValues(alpha: .055),
                          borderRadius: BorderRadius.circular(11),
                          border: selected == d
                              ? Border.all(color: Colors.amber, width: 2)
                              : null,
                        ),
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Text('${d.day}'),
                            const SizedBox(height: 3),
                            CircleAvatar(
                              radius: 3,
                              backgroundColor: earned
                                  ? Colors.greenAccent
                                  : groups.containsKey(d)
                                  ? Colors.white60
                                  : Colors.transparent,
                            ),
                          ],
                        ),
                      ),
                    ),
                  );
                },
              ),
              const SizedBox(height: 12),
              Text(
                tr('Đỏ đậm hơn khi chi nhiều hơn • Chấm xanh khi có thu'),
                style: TextStyle(color: Colors.white60, fontSize: 12),
              ),
              const Divider(height: 34),
              Text(
                trf("{0}  ·  {1} giao dịch", [
                  dateLabel(selected),
                  entries.length,
                ]),
                style: const TextStyle(
                  fontWeight: FontWeight.bold,
                  fontSize: 17,
                ),
              ),
              if (entries.isEmpty)
                Padding(
                  padding: EdgeInsets.only(top: 20),
                  child: Text(tr('Ngày này chưa có giao dịch.')),
                ),
              for (final tx in entries)
                Card(
                  child: ListTile(
                    title: Text(
                      widget.names[tx.categoryId] ??
                          (tx.type == TransactionType.transfer
                              ? tr('Chuyển ví')
                              : tr('Khác')),
                    ),
                    subtitle: Text(
                      [
                        if (tx.note?.isNotEmpty == true) tx.note!,
                        money(tx.amount, '₫', 1),
                      ].join(' · '),
                    ),
                    leading: Icon(
                      switch (tx.type) {
                        TransactionType.income => Icons.south_west,
                        TransactionType.expense => Icons.north_east,
                        _ => Icons.swap_horiz,
                      },
                      color: switch (tx.type) {
                        TransactionType.income => Colors.greenAccent,
                        TransactionType.expense => Colors.redAccent,
                        _ => Colors.lightBlueAccent,
                      },
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
