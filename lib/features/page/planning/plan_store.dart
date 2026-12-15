import 'package:expense_tracker/features/page/SettingsPage/settings_text.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

typedef RecordData = Map<String, dynamic>;

enum PlanKind { goal, loan }

bool isActivePlan(RecordData data) =>
    data['kind'] == 'goal' || data['kind'] == 'loan';
DateTime day(DateTime d) => DateTime(d.year, d.month, d.day);
String dateLabel(DateTime d) =>
    '${d.day.toString().padLeft(2, "0")}/${d.month.toString().padLeft(2, "0")}/${d.year}';

int dailySaving(int remaining, DateTime due, DateTime today) {
  final days =
      DateTime.utc(
        due.year,
        due.month,
        due.day,
      ).difference(DateTime.utc(today.year, today.month, today.day)).inDays +
      1;
  return days <= 0 || remaining <= 0 ? 0 : (remaining / days).ceil();
}

int? parseVnd(String raw) {
  final digits = raw.trim();
  if (!RegExp(r'^(?:\d+|\d{1,3}(?:\.\d{3})+)$').hasMatch(digits)) return null;
  final v = int.tryParse(digits.replaceAll('.', ''));
  return v == null || v < 1 || v > 999999999999999 ? null : v;
}

class Plan {
  final String id;
  final RecordData data;
  Plan(this.id, this.data);
  PlanKind get kind => PlanKind.values.byName(data['kind']);
  String get title => data['title'];
  int get amount => data['amount'];
  int get paid => data['paid'] ?? 0;
  int get revision => data['revision'] ?? 0;
  String get direction => data['direction'] ?? 'expense';
  DateTime get due => DateTime.parse(data['due']);
  bool get complete => paid >= amount;
  bool dueNow(DateTime now) => !complete && !due.isAfter(day(now));
  String get status => kind == PlanKind.goal
      ? tr('Đã tích lũy')
      : direction == 'borrow'
      ? tr('Đã trả')
      : tr('Đã thu');
}

RecordData advance(Plan plan, int value) {
  if (plan.amount <= 0 || plan.paid < 0 || plan.paid > plan.amount)
    throw StateError(tr('Dữ liệu kế hoạch không hợp lệ.'));
  final changes = <String, dynamic>{'revision': plan.revision + 1};
  if (value == 0 ||
      plan.paid + value < 0 ||
      plan.paid + value > plan.amount ||
      (value < 0 && plan.kind != PlanKind.goal))
    throw StateError(tr('Số tiền vượt quá phần còn lại.'));
  changes['paid'] = plan.paid + value;
  return changes;
}

class PlanStore {
  final String uid;
  PlanStore(this.uid);
  FirebaseFirestore get db => FirebaseFirestore.instance;
  CollectionReference<RecordData> get plans => db.collection('Plans');
  Stream<List<Plan>> watch() => plans
      .where('userId', isEqualTo: uid)
      .snapshots()
      .map(
        (s) =>
            s.docs
                .where((d) => isActivePlan(d.data()))
                .map((d) => Plan(d.id, d.data()))
                .toList()
              ..sort((a, b) => a.due.compareTo(b.due)),
      );
  Future<void> create(RecordData fields) async {
    await plans.add({...fields, 'userId': uid, 'revision': 0, 'paid': 0});
  }

  Future<void> mutate(
    Plan plan,
    Future<void> Function(Transaction, DocumentReference<RecordData>) action,
  ) async {
    final ref = plans.doc(plan.id);
    await db.runTransaction((tx) async {
      final latest = (await tx.get(ref)).data();
      if (latest == null ||
          latest['userId'] != uid ||
          latest['revision'] != plan.revision)
        throw StateError(tr('Dữ liệu đã thay đổi. Hãy kiểm tra lại.'));
      await action(tx, ref);
    });
  }

  Future<void> edit(Plan p, RecordData fields) => mutate(p, (tx, ref) async {
    if ((fields['amount'] ?? p.amount) < p.paid)
      throw StateError(tr('Số tiền nhỏ hơn phần đã ghi nhận.'));
    tx.update(ref, {...fields, 'revision': p.revision + 1});
  });
  Future<void> remove(Plan p) => mutate(p, (tx, ref) async {
    if (p.kind == PlanKind.goal && p.paid > 0)
      throw StateError(tr('Rút hết tiền trước khi xóa mục tiêu.'));
    tx.delete(ref);
  });
  Future<List<RecordData>> history(Plan p) async {
    final result = await db
        .collection('PlanEntries')
        .where('userId', isEqualTo: uid)
        .where('planId', isEqualTo: p.id)
        .get();
    return result.docs.map((d) => d.data()).toList()
      ..sort((a, b) => b['time'].compareTo(a['time']));
  }

  Future<void> apply(Plan p, int value, {String? walletId}) => mutate(p, (
    tx,
    ref,
  ) async {
    final now = DateTime.now();
    final update = advance(p, value);
    String? walletName;
    if (p.kind == PlanKind.goal) {
      final wallet = db.collection('Wallets').doc(walletId!);
      final data = (await tx.get(wallet)).data();
      if (data == null || data['userId'] != uid)
        throw StateError(tr('Không tìm thấy ví.'));
      walletName = data['name'];
      final delta = -value;
      final balance = (data['balance'] as num) + delta;
      if (delta < 0 && balance < 0) throw StateError(tr('Ví không đủ số dư.'));
      tx.update(wallet, {'balance': balance});
    }
    tx.update(ref, update);
    tx.set(db.collection('PlanEntries').doc(), {
      'userId': uid,
      'planId': p.id,
      'title': p.title,
      'kind': p.kind.name,
      'direction': p.direction,
      'wallet': walletName,
      if (p.kind == PlanKind.goal) 'walletId': walletId,
      'value': value,
      'due': p.data['due'],
      'time': now.toUtc().toIso8601String(),
    });
  });
}
