import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../../../../data/model/CategoryModel.dart';
import '../../../../data/model/TransactionModel.dart';
import '../../../../data/model/WalletModel.dart';
import '../../SettingsPage/settings_text.dart';
import '../../SettingsPage/pages/display_options.dart';
import '../../planning/plan_store.dart';
import '../bloc/transaction_bloc/transaction_bloc.dart';
import '../bloc/transaction_bloc/transaction_state.dart';
import '../bloc/wallet_bloc/wallet_bloc.dart';
import '../bloc/wallet_bloc/wallet_state.dart';

typedef Movement = ({DateTime date, String title, String note, double delta});

List<Movement> walletMovements(
  WalletModel wallet,
  List<WalletModel> wallets,
  List<TransactionModel> transactions,
  List<RecordData> entries,
  List<CategoryModel> categories,
) {
  final rows = <Movement>[];
  final names = {for (final w in wallets) w.id: w.name};
  final labels = {for (final c in categories) c.id: c.displayName};
  for (final tx in transactions) {
    if (tx.userId != wallet.userId) continue;
    final transfer = tx.type == TransactionType.transfer;
    final received = transfer && tx.toWalletId == wallet.id;
    if (!received && tx.walletId != wallet.id) continue;
    final incoming = received || tx.type == TransactionType.income;
    final peer = names[received ? tx.walletId : tx.toWalletId];
    final title = transfer
        ? peer == null
              ? tr('Chuyển khoản')
              : [received ? tr('Chuyển từ') : tr('Chuyển đến'), peer].join(' ')
        : labels[tx.categoryId] ?? (incoming ? tr('Thu') : tr('Chi'));
    rows.add((
      date: tx.date.toLocal(),
      title: title,
      note: tx.note?.trim() ?? '',
      delta: incoming ? tx.amount : -tx.amount,
    ));
  }
  final uniqueName = wallets.where((w) => w.name == wallet.name).length == 1;
  for (final entry in entries) {
    if (entry['userId'] != wallet.userId || entry['kind'] != 'goal') continue;
    if (entry['walletId'] != null
        ? entry['walletId'] != wallet.id
        : !uniqueName || entry['wallet'] != wallet.name)
      continue;
    final amount = entry['value'];
    final date = DateTime.tryParse(entry['time'].toString());
    if (date == null || amount is! num || amount == 0) continue;
    rows.add((
      date: date.toLocal(),
      title: amount < 0 ? tr('Rút về ví') : tr('Nạp từ ví'),
      note: entry['title']?.toString() ?? '',
      delta: -amount.toDouble(),
    ));
  }
  return rows..sort((a, b) => b.date.compareTo(a.date));
}

class WalletHistory extends StatefulWidget {
  final String uid, walletId, unit;
  final double rate;
  final bool hidden;
  final WalletBloc wallets;
  final TransactionBloc transactions;
  final List<CategoryModel> categories;
  const WalletHistory({
    super.key,
    required this.uid,
    required this.walletId,
    required this.unit,
    required this.rate,
    required this.hidden,
    required this.wallets,
    required this.transactions,
    required this.categories,
  });
  @override
  State<WalletHistory> createState() => _WalletHistoryState();
}

class _WalletHistoryState extends State<WalletHistory> {
  static const gold = Color(0xffD4A843);
  int filter = 0;
  late final entries = FirebaseFirestore.instance
      .collection('PlanEntries')
      .where('userId', isEqualTo: widget.uid)
      .where('kind', isEqualTo: 'goal')
      .snapshots()
      .map((s) => s.docs.map((doc) => doc.data()).toList());
  String format(double amount) =>
      widget.hidden ? '••••••' : money(amount, widget.unit, widget.rate);
  Widget get loading =>
      const Center(child: CircularProgressIndicator(color: gold));
  @override
  Widget build(BuildContext context) => Theme(
    data: ThemeData.dark(useMaterial3: true).copyWith(
      colorScheme: ColorScheme.fromSeed(
        seedColor: gold,
        brightness: Brightness.dark,
      ),
    ),
    child: Scaffold(
      backgroundColor: const Color(0xff0A0A0F),
      appBar: AppBar(
        title: Text(tr('Biến động số dư')),
        backgroundColor: Colors.transparent,
      ),
      body: SafeArea(
        child: BlocBuilder<WalletBloc, WalletState>(
          bloc: widget.wallets,
          builder: (_, ws) {
            if (ws is WalletError)
              return Center(child: Text(tr('Không tải được lịch sử.')));
            if (ws is! WalletLoaded) return loading;
            final wallet = ws.wallets
                .where((w) => w.id == widget.walletId && w.userId == widget.uid)
                .firstOrNull;
            if (wallet == null)
              return Center(child: Text(tr('Không tìm thấy ví.')));
            return BlocBuilder<TransactionBloc, TransactionState>(
              bloc: widget.transactions,
              builder: (_, ts) {
                if (ts is TransactionError)
                  return Center(child: Text(tr('Không tải được lịch sử.')));
                if (ts is! TransactionLoaded) return loading;
                return StreamBuilder<List<RecordData>>(
                  stream: entries,
                  builder: (_, snapshot) {
                    final rows =
                        walletMovements(
                              wallet,
                              ws.wallets,
                              ts.transactions,
                              snapshot.data ?? [],
                              widget.categories,
                            )
                            .where(
                              (r) =>
                                  filter == 0 ||
                                  (filter == 1 ? r.delta > 0 : r.delta < 0),
                            )
                            .toList();
                    final options = [
                      tr('Tất cả'),
                      tr('Tiền vào'),
                      tr('Tiền ra'),
                    ];
                    return ListView.builder(
                      padding: const EdgeInsets.all(16),
                      itemCount: rows.length + 1,
                      itemBuilder: (_, index) {
                        if (index == 0)
                          return Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              Container(
                                padding: const EdgeInsets.all(20),
                                decoration: BoxDecoration(
                                  color: const Color(0xff24202a),
                                  borderRadius: BorderRadius.circular(20),
                                  border: Border.all(
                                    color: gold.withValues(alpha: .4),
                                  ),
                                ),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      wallet.name,
                                      style: const TextStyle(
                                        color: gold,
                                        fontSize: 17,
                                      ),
                                    ),
                                    const SizedBox(height: 8),
                                    Text(
                                      format(wallet.balance),
                                      style: const TextStyle(
                                        fontWeight: FontWeight.bold,
                                        fontSize: 26,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(height: 16),
                              Wrap(
                                spacing: 8,
                                children: [
                                  for (int i = 0; i < 3; i++)
                                    ChoiceChip(
                                      showCheckmark: false,
                                      label: Text(options[i]),
                                      selected: filter == i,
                                      onSelected: (_) =>
                                          setState(() => filter = i),
                                    ),
                                ],
                              ),
                              const SizedBox(height: 16),
                              if (snapshot.hasError)
                                Text(
                                  tr('Không tải được lịch sử.'),
                                  style: const TextStyle(color: gold),
                                )
                              else if (!snapshot.hasData)
                                const LinearProgressIndicator()
                              else if (rows.isEmpty)
                                Center(
                                  child: Text(tr('Chưa có giao dịch nào')),
                                ),
                            ],
                          );
                        final row = rows[index - 1];
                        final plus = row.delta > 0;
                        final color = plus
                            ? const Color(0xff53d7a6)
                            : const Color(0xffff8484);
                        return Container(
                          padding: const EdgeInsets.symmetric(vertical: 14),
                          decoration: const BoxDecoration(
                            border: Border(
                              bottom: BorderSide(color: Colors.white12),
                            ),
                          ),
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Icon(
                                plus ? Icons.south_west : Icons.north_east,
                                color: color,
                                size: 19,
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      row.title,
                                      style: const TextStyle(
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                    if (row.note.isNotEmpty)
                                      Text(
                                        row.note,
                                        style: const TextStyle(
                                          color: Colors.white70,
                                        ),
                                      ),
                                    const SizedBox(height: 4),
                                    Text(
                                      dateLabel(row.date) +
                                          ' · ' +
                                          row.date.toString().substring(11, 16),
                                      style: const TextStyle(
                                        color: Colors.white60,
                                        fontSize: 12,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(width: 8),
                              Flexible(
                                child: Text(
                                  (plus && !widget.hidden ? '+' : '') +
                                      format(row.delta),
                                  textAlign: TextAlign.end,
                                  style: TextStyle(
                                    color: color,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        );
                      },
                    );
                  },
                );
              },
            );
          },
        ),
      ),
    ),
  );
}
