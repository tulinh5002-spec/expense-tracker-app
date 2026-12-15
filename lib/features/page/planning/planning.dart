import 'package:expense_tracker/features/page/SettingsPage/settings_text.dart';
import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../../../data/model/WalletModel.dart';
import '../../../data/model/CategoryModel.dart';
import '../HomePage/bloc/transaction_bloc/transaction_bloc.dart';
import '../HomePage/bloc/transaction_bloc/transaction_event.dart';
import '../HomePage/bloc/transaction_bloc/transaction_state.dart';
import '../HomePage/bloc/wallet_bloc/wallet_bloc.dart';
import '../HomePage/bloc/wallet_bloc/wallet_state.dart';
import '../HomePage/bloc/wallet_bloc/wallet_event.dart';
import '../SettingsPage/pages/display_options.dart';
import 'plan_form.dart';
import 'calendar_page.dart';
import 'plan_store.dart';

const gold = Color(0xffefc970);
String cash(num amount) => money(amount.toDouble(), '₫', 1);

mixin _DateRefresh<T extends StatefulWidget> on State<T> {
  Timer? _midnight;
  @override
  void initState() {
    super.initState();
    schedule();
  }

  void schedule() {
    final now = DateTime.now();
    _midnight = Timer(
      DateTime(now.year, now.month, now.day + 1).difference(now) +
          const Duration(seconds: 1),
      () {
        if (mounted) {
          setState(() {});
          schedule();
        }
      },
    );
  }

  @override
  void dispose() {
    _midnight?.cancel();
    super.dispose();
  }
}

class PlanningLinks extends StatefulWidget {
  final String uid;
  final List<CategoryModel> categories;
  const PlanningLinks({super.key, required this.uid, required this.categories});
  @override
  State<PlanningLinks> createState() => _PlanningLinksState();
}

class _PlanningLinksState extends State<PlanningLinks>
    with _DateRefresh<PlanningLinks> {
  late final store = PlanStore(widget.uid);
  late final stream = store.watch();
  void open(PlanKind? kind) {
    final tx = context.read<TransactionBloc>();
    final wallets = context.read<WalletBloc>();
    final state = tx.state;
    if (kind == null && state is! TransactionLoaded) {
      tx.add(RefreshTransactions(widget.uid));
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(tr('Đang tải giao dịch. Vui lòng thử lại.'))),
      );
      return;
    }
    final theme = ThemeData(
      brightness: Brightness.dark,
      scaffoldBackgroundColor: const Color(0xff0c0d14),
      colorScheme: ColorScheme.fromSeed(
        seedColor: gold,
        brightness: Brightness.dark,
        primary: gold,
        surface: const Color(0xff191b25),
      ),
      appBarTheme: const AppBarTheme(
        backgroundColor: Color(0xff0c0d14),
        titleTextStyle: TextStyle(fontSize: 19, fontWeight: FontWeight.bold),
      ),
      inputDecorationTheme: InputDecorationTheme(
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(14)),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          minimumSize: const Size(0, 48),
          foregroundColor: Colors.black,
        ),
      ),
    );
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => Theme(
          data: theme,
          child: kind == null
              ? CalendarPage(
                  transactions: (state as TransactionLoaded).transactions,
                  names: {
                    for (final c in widget.categories) c.id: c.displayName,
                  },
                )
              : PlanPage(
                  kind: kind,
                  store: store,
                  wallets: wallets,
                  theme: theme,
                ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) => StreamBuilder<List<Plan>>(
    stream: stream,
    builder: (_, snap) {
      final due = (snap.data ?? <Plan>[]).where(
        (p) => p.dueNow(DateTime.now()),
      );
      return Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            for (final item in <(PlanKind?, String, IconData, Color)>[
              (
                null,
                tr('Lịch thu chi'),
                Icons.calendar_month_outlined,
                Colors.lightBlueAccent,
              ),
              (PlanKind.goal, tr('Tiết kiệm'), Icons.savings_outlined, gold),
              (
                PlanKind.loan,
                tr('Vay nợ'),
                Icons.handshake_outlined,
                Colors.deepPurpleAccent,
              ),
            ])
              Expanded(
                child: TextButton(
                  onPressed: () => open(item.$1),
                  style: TextButton.styleFrom(
                    padding: const EdgeInsets.symmetric(
                      vertical: 6,
                      horizontal: 2,
                    ),
                  ),
                  child: Column(
                    children: [
                      Badge(
                        isLabelVisible: due.any((p) => p.kind == item.$1),
                        child: CircleAvatar(
                          backgroundColor: item.$4.withValues(alpha: .13),
                          child: Icon(item.$3, color: item.$4),
                        ),
                      ),
                      const SizedBox(height: 7),
                      Text(
                        item.$2,
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 12,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
          ],
        ),
      );
    },
  );
}

class PlanPage extends StatefulWidget {
  final PlanKind kind;
  final PlanStore store;
  final WalletBloc wallets;
  final ThemeData theme;
  const PlanPage({
    super.key,
    required this.kind,
    required this.store,
    required this.wallets,
    required this.theme,
  });
  @override
  State<PlanPage> createState() => _PlanPageState();
}

class _PlanPageState extends State<PlanPage> with _DateRefresh<PlanPage> {
  late Stream<List<Plan>> stream = widget.store.watch();
  bool busy = false;
  bool get goal => widget.kind == PlanKind.goal;
  List<WalletModel> get wallets {
    final state = widget.wallets.state;
    return state is WalletLoaded ? state.wallets : <WalletModel>[];
  }

  void message(String text) {
    if (mounted)
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));
  }

  Future<void> run(
    Future<void> Function() action, {
    String? success,
    bool refresh = false,
  }) async {
    if (busy || !mounted) return;
    setState(() => busy = true);
    try {
      await action();
      if (refresh && !widget.wallets.isClosed) {
        widget.wallets.add(RefreshWallets(widget.store.uid));
      }
      message(success ?? tr('Đã lưu thay đổi'));
    } on StateError catch (e) {
      message(e.message);
    } catch (_) {
      message(tr('Không thể lưu. Kiểm tra kết nối và thử lại.'));
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> edit([Plan? p]) async {
    final fields = await Navigator.push<RecordData>(
      context,
      MaterialPageRoute(
        builder: (_) => Theme(
          data: widget.theme,
          child: PlanForm(kind: widget.kind, existing: p),
        ),
      ),
    );
    if (fields != null)
      await run(
        () => p == null
            ? widget.store.create(fields)
            : widget.store.edit(p, fields),
      );
  }

  Future<bool> confirm(String title, String body, String action) async =>
      await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: Text(title),
          content: Text(body),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: Text(tr('Hủy')),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: Text(action),
            ),
          ],
        ),
      ) ??
      false;
  Future<void> settle(Plan p, {bool withdraw = false}) async {
    final options = wallets;
    if (goal && options.isEmpty) {
      message(tr('Hãy tạo ví trước khi chuyển tiền.'));
      return;
    }
    final limit = withdraw ? p.paid : p.amount - p.paid;
    final form = GlobalKey<FormState>();
    String? wallet = withdraw && options.length > 1
        ? null
        : options.firstOrNull?.id;
    int value = 0;
    final title = goal
        ? (withdraw ? tr('Rút về ví') : tr('Nạp từ ví'))
        : (p.direction == 'borrow'
              ? tr('Ghi nhận trả nợ')
              : tr('Ghi nhận thu nợ'));
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        scrollable: true,
        title: Text(title),
        content: Form(
          key: form,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(p.title),
              const SizedBox(height: 12),
              if (goal)
                DropdownButtonFormField<String>(
                  initialValue: wallet,
                  decoration: InputDecoration(
                    labelText: withdraw
                        ? tr('Ví nhận tiền')
                        : tr('Ví trích tiền'),
                  ),
                  validator: (id) => id == null ? tr('Hãy chọn ví') : null,
                  isExpanded: true,
                  items: [
                    for (final w in options)
                      DropdownMenuItem(value: w.id, child: Text(w.name)),
                  ],
                  onChanged: (v) => wallet = v,
                ),
              const SizedBox(height: 14),
              TextFormField(
                autofocus: true,
                keyboardType: TextInputType.number,
                decoration: InputDecoration(
                  labelText: tr('Số tiền (VND)'),
                  helperText: trf("Tối đa {0}", [cash(limit)]),
                ),
                validator: (v) {
                  value = parseVnd(v ?? '') ?? 0;
                  return value < 1 || value > limit
                      ? tr('Số tiền không hợp lệ')
                      : null;
                },
              ),
              if (!goal)
                Text(tr('Chỉ cập nhật sổ vay nợ, không trừ hoặc cộng vào ví.')),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: Text(tr('Hủy')),
          ),
          FilledButton(
            onPressed: () {
              if (form.currentState!.validate()) Navigator.pop(ctx, true);
            },
            child: Text(tr('Xác nhận')),
          ),
        ],
      ),
    );
    if (ok == true)
      await run(
        () =>
            widget.store.apply(p, withdraw ? -value : value, walletId: wallet),
        refresh: goal,
        success: withdraw
            ? trf('Đã rút {0} về {1}', [
                cash(value),
                options.firstWhere((w) => w.id == wallet).name,
              ])
            : null,
      );
  }

  Future<void> history(Plan p) async {
    final future = widget.store.history(p);
    await showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (_) => SafeArea(
        child: FutureBuilder<List<RecordData>>(
          future: future,
          builder: (_, snap) {
            if (snap.hasError)
              return Center(child: Text(tr('Không tải được lịch sử.')));
            if (!snap.hasData)
              return const Center(child: CircularProgressIndicator());
            final rows = snap.requireData;
            if (rows.isEmpty)
              return Center(child: Text(tr('Chưa có hoạt động.')));
            return ListView.builder(
              itemCount: rows.length,
              itemBuilder: (_, i) {
                final row = rows[i];
                final value = row['value'] as int;
                final action = goal
                    ? (value < 0 ? tr('Rút') : tr('Nạp'))
                    : p.status;
                return ListTile(
                  title: Text('$action · ${cash(value.abs())}'),
                  subtitle: Text(
                    [
                      if (row['wallet'] != null) row['wallet'],
                      DateTime.parse(
                        row['time'],
                      ).toLocal().toString().substring(0, 16),
                    ].join(' · '),
                  ),
                );
              },
            );
          },
        ),
      ),
    );
  }

  Widget card(Plan p) {
    final now = DateTime.now();
    final remaining = p.amount - p.paid;
    final overdue = p.dueNow(now);
    final label = p.complete
        ? tr('Hoàn thành')
        : overdue
        ? (p.due.isBefore(day(now)) ? tr('Quá hạn') : tr('Đến hạn hôm nay'))
        : tr('Đến hạn');
    return Card(
      margin: const EdgeInsets.only(bottom: 14),
      child: Padding(
        padding: const EdgeInsets.all(17),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    p.title,
                    style: const TextStyle(
                      fontSize: 19,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
                PopupMenuButton<String>(
                  onSelected: (v) async {
                    if (v == 'edit') await edit(p);
                    if (v == 'remove' &&
                        await confirm(
                          trf("Xóa {0}?", [p.title]),
                          tr('Không hoàn tác các giao dịch đã lưu trong ví.'),
                          tr('Xóa'),
                        ))
                      await run(() => widget.store.remove(p));
                  },
                  itemBuilder: (_) => [
                    PopupMenuItem(value: 'edit', child: Text(tr('Chỉnh sửa'))),
                    PopupMenuItem(value: 'remove', child: Text(tr('Xóa'))),
                  ],
                ),
              ],
            ),
            Text(
              '$label · ${dateLabel(p.due)}',
              style: TextStyle(
                color: overdue ? Colors.orangeAccent : Colors.white60,
              ),
            ),
            const SizedBox(height: 12),
            if (!goal)
              Text(p.direction == 'borrow' ? tr('Đi vay') : tr('Cho vay')),
            Text(
              '${p.status}  ${cash(p.paid)} / ${cash(p.amount)}',
              style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
            ),
            const SizedBox(height: 12),
            LinearProgressIndicator(
              value: p.paid / p.amount,
              minHeight: 8,
              borderRadius: BorderRadius.circular(8),
              color: Colors.tealAccent,
            ),
            const SizedBox(height: 10),
            Text(trf("Còn lại  {0}", [cash(remaining)])),
            if (goal && !p.complete && !p.due.isBefore(day(now)))
              Text(
                trf("Cần dành {0} mỗi ngày", [
                  cash(dailySaving(remaining, p.due, now)),
                ]),
                style: const TextStyle(color: gold),
              ),
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              runSpacing: 6,
              children: [
                if (!p.complete)
                  FilledButton(
                    onPressed: () => settle(p),
                    child: Text(
                      goal
                          ? tr('Nạp tiền')
                          : p.direction == 'borrow'
                          ? tr('Trả nợ')
                          : tr('Thu nợ'),
                    ),
                  ),
                if (goal && p.paid > 0)
                  OutlinedButton(
                    onPressed: () => settle(p, withdraw: true),
                    child: Text(tr('Rút tiền')),
                  ),
                TextButton(
                  onPressed: () => history(p),
                  child: Text(tr('Lịch sử')),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: Text(tr(titles[widget.kind]!))),
    floatingActionButton: FloatingActionButton.extended(
      onPressed: busy ? null : () => edit(),
      icon: const Icon(Icons.add),
      label: Text(tr('Tạo mới')),
    ),
    body: Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 620),
        child: AbsorbPointer(
          absorbing: busy,
          child: StreamBuilder<List<Plan>>(
            stream: stream,
            builder: (_, snap) {
              if (snap.hasError)
                return Center(
                  child: TextButton(
                    onPressed: () =>
                        setState(() => stream = widget.store.watch()),
                    child: Text(tr('Không tải được kế hoạch · Thử lại')),
                  ),
                );
              if (!snap.hasData)
                return const Center(child: CircularProgressIndicator());
              final items = snap.requireData
                  .where((p) => p.kind == widget.kind)
                  .toList();
              return ListView(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 104),
                children: [
                  if (busy) const LinearProgressIndicator(),
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 16),
                    child: Text(
                      goal
                          ? trf(
                              "Đã dành riêng  ·  {0}\nKhoản này nằm ngoài số dư các ví.",
                              [
                                cash(
                                  items.fold<int>(0, (sum, p) => sum + p.paid),
                                ),
                              ],
                            )
                          : trf("Cần trả  ·  {0}\nCần thu  ·  {1}", [
                              cash(
                                items
                                    .where((p) => p.direction == "borrow")
                                    .fold<int>(
                                      0,
                                      (s, p) => s + p.amount - p.paid,
                                    ),
                              ),
                              cash(
                                items
                                    .where((p) => p.direction == "lend")
                                    .fold<int>(
                                      0,
                                      (s, p) => s + p.amount - p.paid,
                                    ),
                              ),
                            ]),
                      style: const TextStyle(
                        color: Colors.white70,
                        height: 1.6,
                      ),
                    ),
                  ),
                  if (items.isEmpty)
                    Padding(
                      padding: const EdgeInsets.only(top: 48),
                      child: Column(
                        children: [
                          Icon(
                            goal
                                ? Icons.savings_outlined
                                : Icons.handshake_outlined,
                            size: 64,
                            color: gold,
                          ),
                          const SizedBox(height: 18),
                          Text(
                            goal
                                ? tr('Bạn muốn tiết kiệm cho điều gì?')
                                : tr('Tạo khoản vay hoặc cho vay đầu tiên.'),
                            textAlign: TextAlign.center,
                          ),
                        ],
                      ),
                    ),
                  for (final p in items) card(p),
                ],
              );
            },
          ),
        ),
      ),
    ),
  );
}
