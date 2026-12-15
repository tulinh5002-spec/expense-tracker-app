import '../exchange_rates.dart';
import 'package:flutter/material.dart';
import '../preferences.dart';
import '../settings_text.dart';

const currencies = {
  '₫': '🇻🇳 VND · ₫',
  'VND': '🇻🇳 VND',
  'đ': '🇻🇳 VND · đ',
  'USD': '🇺🇸 USD · US\$',
  'EUR': '🇪🇺 EUR · €',
  'JPY': '🇯🇵 JPY · ¥',
  'GBP': '🇬🇧 GBP · £',
  'CNY': '🇨🇳 CNY · ¥',
  'KRW': '🇰🇷 KRW · ₩',
  'THB': '🇹🇭 THB · ฿',
  'SGD': '🇸🇬 SGD · S\$',
  'AUD': '🇦🇺 AUD · A\$',
  'CAD': '🇨🇦 CAD · C\$',
  'INR': '🇮🇳 INR · ₹',
  'CHF': '🇨🇭 CHF',
  'TWD': '🇹🇼 TWD · NT\$',
  'HKD': '🇭🇰 HKD · HK\$',
  'MYR': '🇲🇾 MYR · RM',
  'IDR': '🇮🇩 IDR · Rp',
};
bool isDong(String unit) => const ['₫', 'đ', 'VND'].contains(unit);
String money(double amount, String unit, double rate) {
  final local = isDong(unit);
  final digits = local || unit == 'JPY' || unit == 'KRW' ? 0 : 2;
  final parts = (local ? amount : amount / rate)
      .toStringAsFixed(digits)
      .split('.');
  final prefix = parts.first.replaceAllMapped(
    RegExp(r'(\d)(?=(\d{3})+$)'),
    (m) => '${m[1]}${local ? "." : ","}',
  );
  return '$prefix${digits == 0 ? "" : ".${parts.last}"} $unit';
}

class DisplayOptions extends StatefulWidget {
  final SettingsPrefs prefs;
  final bool language;
  const DisplayOptions({
    super.key,
    required this.prefs,
    required this.language,
  });
  @override
  State<DisplayOptions> createState() => _DisplayOptionsState();
}

class _DisplayOptionsState extends State<DisplayOptions> {
  late String choice = widget.language
      ? widget.prefs.text.language
      : widget.prefs.selectedUnit;
  ExchangeRates? table;
  bool loading = false;
  bool offline = false;
  SettingsPrefs get prefs => widget.prefs;
  bool get foreign => !widget.language && !isDong(choice);
  String? error;
  bool busy = false;
  Future<void> loadRate({bool force = false}) async {
    if (!foreign || loading) return;
    setState(() => loading = true);
    final next = await ExchangeRates.refresh(prefs.store, force: force);
    if (!mounted) return;
    setState(() {
      loading = false;
      offline = next == null;
      table = next ?? table;
    });
  }

  @override
  void initState() {
    super.initState();
    table = ExchangeRates.cached(prefs.store);
    loadRate();
  }

  Future<void> save() async {
    final value = table?.rates[choice];
    if (foreign && value == null) return;
    setState(() => busy = true);
    try {
      final ok = widget.language
          ? await prefs.store.setString(prefs.key('language'), choice)
          : await prefs.setUnit(choice);
      if (!ok) throw StateError('prefs');
      if (widget.language) {
        appLanguage.value = choice;
        await prefs.store.setString('ui.language', choice);
      }
      if (mounted) Navigator.pop(context, true);
    } catch (_) {
      if (mounted)
        setState(() {
          busy = false;
          error = prefs.text('Không thể lưu. Kiểm tra kết nối và thử lại.');
        });
    }
  }

  @override
  Widget build(BuildContext context) {
    final lang = widget.language;
    final t = lang ? SettingsText(choice) : prefs.text;
    final value = table?.rates[choice];
    return Scaffold(
      appBar: AppBar(title: Text(t(lang ? 'Ngôn ngữ' : 'Đơn vị tiền tệ'))),
      body: SafeArea(
        child: Align(
          alignment: Alignment.topCenter,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 540),
            child: ListView(
              padding: const EdgeInsets.all(20),
              children: [
                Text(
                  t(
                    lang
                        ? 'Áp dụng cho giao diện ứng dụng. Nội dung bạn nhập được giữ nguyên.'
                        : 'Chỉ quy đổi trên trang chủ. Sổ giao dịch vẫn dùng VND.',
                  ),
                  style: const TextStyle(color: Colors.white70, height: 1.5),
                ),
                const SizedBox(height: 22),
                if (lang)
                  for (final entry in languages.entries)
                    Card(
                      child: ListTile(
                        title: Text(entry.value),
                        onTap: busy
                            ? null
                            : () => setState(() => choice = entry.key),
                        trailing: choice == entry.key
                            ? const Icon(
                                Icons.check_circle,
                                color: Colors.amber,
                              )
                            : null,
                      ),
                    )
                else ...[
                  DropdownButtonFormField<String>(
                    initialValue: choice,
                    isExpanded: true,
                    menuMaxHeight: 360,
                    items: [
                      for (final c in currencies.entries)
                        DropdownMenuItem(value: c.key, child: Text(c.value)),
                    ],
                    onChanged: busy
                        ? null
                        : (v) {
                            setState(() => choice = v!);
                            loadRate();
                          },
                  ),
                  const SizedBox(height: 20),
                  if (foreign) ...[
                    if (loading) const LinearProgressIndicator(),
                    ListTile(
                      contentPadding: EdgeInsets.zero,
                      title: Text(
                        value == null
                            ? (loading
                                  ? t('Tỷ giá tham khảo')
                                  : t('Chưa tải được tỷ giá'))
                            : '1 $choice ≈ ' +
                                  value.toStringAsFixed(4) +
                                  ' VND',
                      ),
                      subtitle: Text(
                        [
                          if (offline && value != null)
                            t('Đang dùng tỷ giá đã lưu'),
                          if (table != null)
                            table!.date.toIso8601String().split('T').first,
                          'Currency API · jsDelivr / Cloudflare',
                        ].join(' · '),
                      ),
                      trailing: IconButton(
                        tooltip: t('Cập nhật'),
                        onPressed: loading ? null : () => loadRate(force: true),
                        icon: const Icon(Icons.refresh),
                      ),
                    ),
                  ],
                  if (!foreign || value != null)
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 22),
                      child: Text(
                        '1.000.000 ₫  ≈  ${money(1000000, choice, value ?? 1)}',
                        style: const TextStyle(
                          fontSize: 18,
                          color: Colors.amber,
                        ),
                      ),
                    ),
                ],
                if (error != null) Text(error!),
                const SizedBox(height: 16),
                FilledButton(
                  onPressed: busy || (foreign && (value == null || loading))
                      ? null
                      : save,
                  child: Text(t('Lưu thay đổi')),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
