import 'package:expense_tracker/features/page/SettingsPage/settings_text.dart';
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';

import '../../../data/repositories/services/PasswordResetService.dart';

/// Quên mật khẩu bằng mã OTP gửi qua email, 3 bước:
/// 1. Nhập email -> 2. Nhập mã 6 số -> 3. Đặt mật khẩu mới.
/// Khi thành công, màn hình trả về email đã đặt lại (để điền sẵn ở Đăng nhập).
class ForgotPasswordScreen extends StatefulWidget {
  final String initialEmail;
  const ForgotPasswordScreen({super.key, this.initialEmail = ''});

  @override
  State<ForgotPasswordScreen> createState() => _ForgotPasswordScreenState();
}

class _ForgotPasswordScreenState extends State<ForgotPasswordScreen> {
  // ── Design tokens (khớp LoginScreen) ───────────────────────────
  static const _bg = Color(0xFF0A0A0F);
  static const _card = Color(0xFF1C1C26);
  static const _gold = Color(0xFFD4A843);
  static const _textPrimary = Color(0xFFF2F0E8);
  static const _textSecondary = Color(0xFF7A7A8C);
  static const _border = Color(0xFF2A2A38);
  static const _red = Color(0xFFE05555);

  static const _minPasswordLength = 8;

  late final TextEditingController _emailCtrl;
  final _codeCtrl = TextEditingController();
  final _passCtrl = TextEditingController();
  final _confirmCtrl = TextEditingController();

  int _step = 0; // 0 = email, 1 = mã, 2 = mật khẩu mới
  bool _loading = false;
  bool _obscure = true;
  String? _error;

  Timer? _timer;
  int _resendIn = 0;

  @override
  void initState() {
    super.initState();
    _emailCtrl = TextEditingController(text: widget.initialEmail);
  }

  @override
  void dispose() {
    _timer?.cancel();
    _emailCtrl.dispose();
    _codeCtrl.dispose();
    _passCtrl.dispose();
    _confirmCtrl.dispose();
    super.dispose();
  }

  String get _email => _emailCtrl.text.trim().toLowerCase();

  void _startCountdown(int seconds) {
    _timer?.cancel();
    setState(() => _resendIn = seconds);
    _timer = Timer.periodic(const Duration(seconds: 1), (t) {
      if (!mounted) return t.cancel();
      setState(() => _resendIn--);
      if (_resendIn <= 0) t.cancel();
    });
  }

  /// Chạy một thao tác gọi server, hiển thị loading và lỗi.
  Future<bool> _run(Future<void> Function() action) async {
    FocusScope.of(context).unfocus();
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      await action();
      return true;
    } on PasswordResetException catch (e) {
      if (e.retryAfterSeconds != null) _startCountdown(e.retryAfterSeconds!);
      setState(() => _error = e.message);
      return false;
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  // ── Bước 1: gửi mã ──────────────────────────────────────────────
  Future<void> _sendCode({bool resend = false}) async {
    if (!RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(_email)) {
      setState(() => _error = tr('Email không hợp lệ'));
      return;
    }
    final ok = await _run(() async {
      final wait = await PasswordResetService.sendCode(_email);
      _startCountdown(wait);
    });
    if (!ok || !mounted) return;
    _codeCtrl.clear();
    setState(() => _step = 1);
    if (resend) _snack(trf("Đã gửi lại mã mới tới {0}", [_email]));
  }

  // ── Bước 2: kiểm tra mã ─────────────────────────────────────────
  Future<void> _verifyCode() async {
    if (_codeCtrl.text.length != 6) {
      setState(() => _error = tr('Vui lòng nhập đủ 6 chữ số'));
      return;
    }
    final ok = await _run(
      () => PasswordResetService.verifyCode(_email, _codeCtrl.text),
    );
    if (ok && mounted) setState(() => _step = 2);
  }

  // ── Bước 3: đặt mật khẩu mới ────────────────────────────────────
  Future<void> _resetPassword() async {
    if (_passCtrl.text.length < _minPasswordLength) {
      setState(
        () => _error = trf("Mật khẩu phải có ít nhất {0} ký tự", [
          _minPasswordLength,
        ]),
      );
      return;
    }
    if (_passCtrl.text != _confirmCtrl.text) {
      setState(() => _error = tr('Mật khẩu xác nhận không khớp'));
      return;
    }
    final ok = await _run(
      () => PasswordResetService.resetPassword(
        _email,
        _codeCtrl.text,
        _passCtrl.text,
      ),
    );
    if (!ok || !mounted) return;

    await showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => AlertDialog(
        backgroundColor: _card,
        icon: const Icon(
          Icons.check_circle_rounded,
          color: Color(0xFF2ECC8A),
          size: 48,
        ),
        title: Text(
          tr('Đặt lại thành công'),
          style: TextStyle(color: _textPrimary),
        ),
        content: Text(
          tr('Mật khẩu đã được thay đổi. Hãy đăng nhập bằng mật khẩu mới.'),
          textAlign: TextAlign.center,
          style: TextStyle(color: _textSecondary),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: Text(tr('Đăng nhập'), style: TextStyle(color: _gold)),
          ),
        ],
      ),
    );
    if (mounted) Navigator.pop(context, _email);
  }

  void _snack(String msg) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          msg,
          style: TextStyle(color: _textPrimary, fontSize: 13.sp),
        ),
        backgroundColor: _card,
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  void _back() {
    if (_step == 0 || _loading) {
      Navigator.maybePop(context);
      return;
    }
    setState(() {
      _error = null;
      _step = _step == 2 ? 1 : 0;
    });
  }

  // ── UI ──────────────────────────────────────────────────────────
  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: _step == 0,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _back();
      },
      child: Scaffold(
        backgroundColor: _bg,
        appBar: AppBar(
          backgroundColor: _bg,
          elevation: 0,
          leading: IconButton(
            icon: const Icon(
              Icons.arrow_back_ios_new_rounded,
              color: _textPrimary,
            ),
            onPressed: _back,
          ),
        ),
        body: SafeArea(
          child: SingleChildScrollView(
            padding: EdgeInsets.symmetric(horizontal: 24.w, vertical: 8.h),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _buildProgress(),
                SizedBox(height: 28.h),
                AnimatedSwitcher(
                  duration: const Duration(milliseconds: 250),
                  child: KeyedSubtree(
                    key: ValueKey(_step),
                    child: switch (_step) {
                      0 => _buildEmailStep(),
                      1 => _buildCodeStep(),
                      _ => _buildPasswordStep(),
                    },
                  ),
                ),
                if (_error != null) ...[
                  SizedBox(height: 14.h),
                  Row(
                    children: [
                      Icon(
                        Icons.error_outline_rounded,
                        color: _red,
                        size: 18.sp,
                      ),
                      SizedBox(width: 8.w),
                      Expanded(
                        child: Text(
                          _error!,
                          style: TextStyle(color: _red, fontSize: 13.sp),
                        ),
                      ),
                    ],
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildProgress() {
    return Row(
      children: List.generate(3, (i) {
        final active = i <= _step;
        return Expanded(
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 250),
            height: 4.h,
            margin: EdgeInsets.only(right: i < 2 ? 6.w : 0),
            decoration: BoxDecoration(
              color: active ? _gold : _border,
              borderRadius: BorderRadius.circular(2.r),
            ),
          ),
        );
      }),
    );
  }

  Widget _title(String title, String subtitle) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          title,
          style: TextStyle(
            fontSize: 24.sp,
            fontWeight: FontWeight.w800,
            color: _textPrimary,
            letterSpacing: -0.5,
          ),
        ),
        SizedBox(height: 8.h),
        Text(
          subtitle,
          style: TextStyle(fontSize: 14.sp, color: _textSecondary, height: 1.4),
        ),
        SizedBox(height: 28.h),
      ],
    );
  }

  Widget _buildEmailStep() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _title(
          tr('Quên mật khẩu'),
          tr(
            'Nhập email đã đăng ký. Chúng tôi sẽ gửi mã xác nhận gồm 6 chữ số.',
          ),
        ),
        _field(
          controller: _emailCtrl,
          label: 'Email',
          icon: Icons.mail_outline_rounded,
          keyboardType: TextInputType.emailAddress,
          onSubmitted: (_) => _sendCode(),
        ),
        SizedBox(height: 24.h),
        _primaryButton(tr('Gửi mã xác nhận'), () => _sendCode()),
      ],
    );
  }

  Widget _buildCodeStep() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _title(
          tr('Nhập mã xác nhận'),
          trf(
            "Mã 6 số đã được gửi tới {0}. Mã có hiệu lực trong 10 phút — nhớ kiểm tra cả thư rác.",
            [_email],
          ),
        ),
        TextField(
          controller: _codeCtrl,
          autofocus: true,
          keyboardType: TextInputType.number,
          textAlign: TextAlign.center,
          maxLength: 6,
          inputFormatters: [FilteringTextInputFormatter.digitsOnly],
          cursorColor: _gold,
          style: TextStyle(
            color: _gold,
            fontSize: 30.sp,
            fontWeight: FontWeight.w800,
            letterSpacing: 14,
          ),
          onChanged: (v) {
            if (_error != null) setState(() => _error = null);
            if (v.length == 6) _verifyCode(); // đủ 6 số thì tự kiểm tra
          },
          decoration: _decoration(hint: '••••••').copyWith(counterText: ''),
        ),
        SizedBox(height: 24.h),
        _primaryButton(tr('Xác nhận'), _verifyCode),
        SizedBox(height: 16.h),
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Text(
              tr('Chưa nhận được mã? '),
              style: TextStyle(color: _textSecondary, fontSize: 13.sp),
            ),
            GestureDetector(
              onTap: (_resendIn > 0 || _loading)
                  ? null
                  : () => _sendCode(resend: true),
              child: Text(
                _resendIn > 0
                    ? trf("Gửi lại sau {0}s", [_resendIn])
                    : tr('Gửi lại mã'),
                style: TextStyle(
                  color: _resendIn > 0 ? _textSecondary : _gold,
                  fontSize: 13.sp,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildPasswordStep() {
    final eye = IconButton(
      icon: Icon(
        _obscure ? Icons.visibility_outlined : Icons.visibility_off_outlined,
        color: _textSecondary,
        size: 20.sp,
      ),
      onPressed: () => setState(() => _obscure = !_obscure),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _title(
          tr('Đặt mật khẩu mới'),
          trf("Mật khẩu mới cần có ít nhất {0} ký tự.", [_minPasswordLength]),
        ),
        _field(
          controller: _passCtrl,
          label: tr('Mật khẩu mới'),
          icon: Icons.lock_outline_rounded,
          obscure: _obscure,
          suffix: eye,
          autofocus: true,
        ),
        SizedBox(height: 14.h),
        _field(
          controller: _confirmCtrl,
          label: tr('Xác nhận mật khẩu'),
          icon: Icons.lock_reset_rounded,
          obscure: _obscure,
          onSubmitted: (_) => _resetPassword(),
        ),
        SizedBox(height: 24.h),
        _primaryButton(tr('Đặt lại mật khẩu'), _resetPassword),
      ],
    );
  }

  InputDecoration _decoration({
    String? label,
    String? hint,
    IconData? icon,
    Widget? suffix,
  }) {
    return InputDecoration(
      labelText: label,
      hintText: hint,
      hintStyle: const TextStyle(color: _textSecondary),
      labelStyle: TextStyle(color: _textSecondary, fontSize: 14.sp),
      floatingLabelStyle: const TextStyle(color: _gold),
      prefixIcon: icon != null
          ? Icon(icon, color: _textSecondary, size: 20.sp)
          : null,
      suffixIcon: suffix,
      filled: true,
      fillColor: _card,
      contentPadding: EdgeInsets.symmetric(horizontal: 16.w, vertical: 16.h),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14.r),
        borderSide: const BorderSide(color: _border),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14.r),
        borderSide: const BorderSide(color: _gold, width: 1.5),
      ),
    );
  }

  Widget _field({
    required TextEditingController controller,
    required String label,
    required IconData icon,
    TextInputType? keyboardType,
    bool obscure = false,
    bool autofocus = false,
    Widget? suffix,
    ValueChanged<String>? onSubmitted,
  }) {
    return TextField(
      controller: controller,
      keyboardType: keyboardType,
      obscureText: obscure,
      autofocus: autofocus,
      cursorColor: _gold,
      onSubmitted: onSubmitted,
      onChanged: (_) {
        if (_error != null) setState(() => _error = null);
      },
      style: TextStyle(color: _textPrimary, fontSize: 15.sp),
      decoration: _decoration(label: label, icon: icon, suffix: suffix),
    );
  }

  Widget _primaryButton(String text, VoidCallback? onPressed) {
    return SizedBox(
      height: 54.h,
      child: ElevatedButton(
        onPressed: _loading ? null : onPressed,
        style: ElevatedButton.styleFrom(
          backgroundColor: _gold,
          foregroundColor: _bg,
          disabledBackgroundColor: _gold.withValues(alpha: 0.35),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14.r),
          ),
        ),
        child: _loading
            ? SizedBox(
                width: 22.w,
                height: 22.w,
                child: const CircularProgressIndicator(
                  strokeWidth: 2.5,
                  color: _bg,
                ),
              )
            : Text(
                text,
                style: TextStyle(fontSize: 16.sp, fontWeight: FontWeight.w700),
              ),
      ),
    );
  }
}
