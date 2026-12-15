import 'package:expense_tracker/features/page/SettingsPage/settings_text.dart';
import '../admin_guard.dart';
import '../session_method.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:expense_tracker/core/widget/Main_bottom_nav.dart';
import 'package:expense_tracker/data/model/UserModel.dart';
import 'package:expense_tracker/data/repositories/prefs/UserPrefsService.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:google_sign_in/google_sign_in.dart';
import '../../../core/helper/aleart.dart';
import 'ForgotPasswordScreen.dart';
import 'RegisterScreen.dart';

class LoginScreen extends StatefulWidget {
  final Future<bool> Function()? onBiometric;
  final VoidCallback? onAuthenticated;
  final Future<void> Function()? onSignOut;
  final bool justEnabled;
  const LoginScreen({
    super.key,
    this.onBiometric,
    this.onAuthenticated,
    this.onSignOut,
    this.justEnabled = false,
  });

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen>
    with SingleTickerProviderStateMixin {
  static Future<void>? _googleInitialization;
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  bool _obscurePassword = true;
  bool _isLoading = false;
  bool _checking = false;
  String? _notice;
  Future<void> _biometric() async {
    if (_isLoading) return;
    final verify = widget.onBiometric;
    if (verify == null) {
      setState(
        () => _notice = tr(
          'Chỉ hỗ trợ đăng nhập bằng email và mật khẩu. Hãy đăng nhập thủ công rồi bật sinh trắc học trong Cài đặt → Bảo mật.',
        ),
      );
      return;
    }
    FocusScope.of(context).unfocus();
    setState(() {
      _isLoading = true;
      _checking = true;
      _notice = null;
    });
    bool valid = false;
    try {
      valid = await verify();
    } finally {
      if (mounted)
        setState(() {
          _isLoading = false;
          _checking = false;
          if (!valid) _notice = tr('Xác minh chưa thành công');
        });
    }
  }

  late AnimationController _animController;
  late Animation<double> _fadeAnim;
  late Animation<Offset> _slideAnim;

  // ── Design tokens ──────────────────────────────────────────────
  static const _bg = Color(0xFF0A0A0F);
  static const _surface = Color(0xFF13131A);
  static const _card = Color(0xFF1C1C26);
  static const _gold = Color(0xFFD4A843);
  static const _textPrimary = Color(0xFFF2F0E8);
  static const _textSecondary = Color(0xFF7A7A8C);
  static const _border = Color(0xFF2A2A38);

  @override
  void initState() {
    super.initState();
    _animController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 900),
    );
    _fadeAnim = CurvedAnimation(
      parent: _animController,
      curve: const Interval(0.0, 0.7, curve: Curves.easeOut),
    );
    _slideAnim = Tween<Offset>(begin: const Offset(0, 0.06), end: Offset.zero)
        .animate(
          CurvedAnimation(
            parent: _animController,
            curve: const Interval(0.0, 0.8, curve: Curves.easeOut),
          ),
        );
    _animController.forward();
  }

  @override
  void dispose() {
    _animController.dispose();
    _emailController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  Future<void> _handleLogin({bool withGoogle = false}) async {
    if (_isLoading) return;
    setState(() => _isLoading = true);
    try {
      await signIn(withGoogle: withGoogle);
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Future<void> _openForgotPassword() async {
    final email = await Navigator.push<String>(
      context,
      MaterialPageRoute(
        builder: (_) =>
            ForgotPasswordScreen(initialEmail: _emailController.text.trim()),
      ),
    );
    if (email != null && mounted) {
      _emailController.text = email;
      _passwordController.clear();
    }
  }

  Future<UserCredential> _signInWithGoogle() async {
    final auth = FirebaseAuth.instance;
    if (kIsWeb) {
      final provider = GoogleAuthProvider()
        ..setCustomParameters({'prompt': 'select_account'});
      return auth.signInWithPopup(provider);
    }

    final google = GoogleSignIn.instance;
    await (_googleInitialization ??= google.initialize());
    final account = await google.authenticate();
    final idToken = account.authentication.idToken;
    if (idToken == null) {
      throw StateError('Google did not return an ID token.');
    }

    final credential = GoogleAuthProvider.credential(idToken: idToken);
    return auth.signInWithCredential(credential);
  }

  Future<void> signIn({required bool withGoogle}) async {
    try {
      final credential = withGoogle
          ? await _signInWithGoogle()
          : await FirebaseAuth.instance.signInWithEmailAndPassword(
              email: _emailController.text.trim(),
              password: _passwordController.text,
            );
      final authUser = credential.user;
      if (authUser == null)
        throw Exception(tr('Không thể lấy thông tin tài khoản'));

      if (await AdminGuard.blockIfAdmin(authUser.uid)) {
        if (mounted) {
          displayMessageToUser(
            context,
            AdminGuard.blockedMessage,
            isSuccess: false,
          );
        }
        return;
      }

      SessionMethod.record(
        authUser.uid,
        withGoogle ? 'google.com' : 'password',
      );
      final firestore = FirebaseFirestore.instance;
      final uid = authUser.uid;
      final profile = firestore.collection('Users').doc(uid);
      final user = await firestore.runTransaction<UserModel>((
        transaction,
      ) async {
        final data = (await transaction.get(profile)).data();
        if (data != null) return UserModel.fromJson(data);

        final newUser = UserModel(
          id: uid,
          name: authUser.displayName ?? 'Người dùng',
          email: authUser.email ?? '',
          createdAt: authUser.metadata.creationTime ?? DateTime.now(),
        );
        transaction.set(profile, newUser.toJson());
        return newUser;
      });
      await UserPrefsService.saveUser(user);
      if (!withGoogle) TextInput.finishAutofillContext();
      if (!mounted) return;
      if (widget.onAuthenticated != null) {
        widget.onAuthenticated!();
        return;
      }
      Navigator.pushReplacement(
        context,
        PageRouteBuilder(
          pageBuilder: (context, animation, secondaryAnimation) =>
              MainNavigationScreen(user: user),
          transitionsBuilder: (context, animation, secondaryAnimation, child) {
            const begin = Offset(1.0, 0.0); // Bắt đầu bên phải màn hình
            const end = Offset.zero; // Kết thúc ở vị trí hiện tại
            final tween = Tween(begin: begin, end: end);
            final curvedAnimation = CurvedAnimation(
              parent: animation,
              curve: Curves.ease,
            );

            return SlideTransition(
              position: tween.animate(curvedAnimation),
              child: child,
            );
          },
          transitionDuration: const Duration(
            milliseconds: 1000,
          ), // thời gian chuyển cảnh
        ),
      );
    } on GoogleSignInException catch (error) {
      if (context.mounted && error.code != GoogleSignInExceptionCode.canceled) {
        displayMessageToUser(
          context,
          trf("Không thể đăng nhập bằng Google ({0}).", [error.code.name]),
          isSuccess: false,
        );
      }
    } on FirebaseAuthException catch (error) {
      if (context.mounted) {
        final message = withGoogle
            ? switch (error.code) {
                'unauthorized-domain' => tr(
                  'Tên miền web chưa được Firebase Authorization cho phép.',
                ),
                'operation-not-allowed' => tr(
                  'Google Sign-In chưa được bật trong Firebase Authentication.',
                ),
                'popup-blocked' => tr(
                  'Trình duyệt đã chặn cửa sổ Google. Hãy mở bằng Chrome/Safari.',
                ),
                'missing-initial-state' => tr(
                  'Trình duyệt Zalo/WebView không giữ phiên Google. Hãy mở app bằng Chrome hoặc Safari ngoài Zalo.',
                ),
                'popup-closed-by-user' => tr(
                  'Bạn đã đóng cửa sổ đăng nhập Google.',
                ),
                _ => trf("Không thể đăng nhập bằng Google ({0}).", [
                  error.code,
                ]),
              }
            : tr('Tài khoản hoặc mật khẩu không đúng');
        displayMessageToUser(context, message, isSuccess: false);
      }
    } catch (e) {
      if (context.mounted) {
        displayMessageToUser(
          context,
          trf("Có lỗi xảy ra: {0}", [e]),
          isSuccess: false,
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    SystemChrome.setSystemUIOverlayStyle(
      const SystemUiOverlayStyle(
        statusBarColor: Colors.transparent,
        statusBarIconBrightness: Brightness.light,
      ),
    );

    return Scaffold(
      backgroundColor: _bg,
      body: Stack(
        children: [
          // ── Background orb top-right ────────────────────────────
          Positioned(
            top: -80.h,
            right: -60.w,
            child: Container(
              width: 260.w,
              height: 260.w,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: RadialGradient(
                  colors: [
                    _gold.withValues(alpha: 0.18),
                    _gold.withValues(alpha: 0.0),
                  ],
                ),
              ),
            ),
          ),
          // ── Background orb bottom-left ──────────────────────────
          Positioned(
            bottom: 80.h,
            left: -80.w,
            child: Container(
              width: 200.w,
              height: 200.w,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: RadialGradient(
                  colors: [
                    const Color(0xFF4A3F8F).withValues(alpha: 0.25),
                    Colors.transparent,
                  ],
                ),
              ),
            ),
          ),

          // ── Scrollable body ─────────────────────────────────────
          SafeArea(
            child: FadeTransition(
              opacity: _fadeAnim,
              child: SlideTransition(
                position: _slideAnim,
                child: SingleChildScrollView(
                  padding: EdgeInsets.symmetric(horizontal: 28.w),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      SizedBox(height: 48.h),
                      _buildHeader(),
                      SizedBox(
                        height: widget.onBiometric == null ? 52.h : 18.h,
                      ),
                      AutofillGroup(child: _buildFormCard()),
                      SizedBox(height: 28.h),
                      if (widget.onSignOut == null)
                        _buildRegisterLink()
                      else
                        Center(
                          child: TextButton(
                            onPressed: _isLoading ? null : widget.onSignOut,
                            child: Text(
                              tr('Đăng xuất phiên đã lưu'),
                              style: TextStyle(color: _textSecondary),
                            ),
                          ),
                        ),
                      SizedBox(height: 32.h),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  // ── Header ──────────────────────────────────────────────────────
  Widget _buildHeader() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Logo box
        Container(
          width: 150.w,
          height: 52.h,
          decoration: BoxDecoration(
            color: _surface,
            borderRadius: BorderRadius.circular(16.r),
            border: Border.all(color: _gold.withValues(alpha: 0.4), width: 1.w),
          ),
          child: Padding(
            padding: EdgeInsets.all(8.w),
            child: Center(
              child: Text(
                'DoctorDong',
                style: TextStyle(
                  fontSize: 20.sp,
                  fontWeight: FontWeight.w700,
                  color: _gold,
                  height: 1,
                ),
              ),
            ),
          ),
        ),
        SizedBox(height: 32.h),
        Text(
          tr('Chào mừng\ntrở lại'),
          style: TextStyle(
            fontSize: 36.sp,
            fontWeight: FontWeight.w700,
            color: _textPrimary,
            height: 1.15,
            letterSpacing: -0.5,
          ),
        ),
        SizedBox(height: 10.h),
        Text(
          widget.onBiometric == null
              ? tr('Đăng nhập để quản lý tài chính của bạn')
              : tr(
                  'Dùng nút khuôn mặt để mở phiên đã lưu hoặc đăng nhập bằng tài khoản khác.',
                ),
          style: TextStyle(fontSize: 15.sp, color: _textSecondary, height: 1.5),
        ),
      ],
    );
  }

  // ── Form card ───────────────────────────────────────────────────
  Widget _buildFormCard() {
    return Container(
      padding: EdgeInsets.all(24.w),
      decoration: BoxDecoration(
        color: _card,
        borderRadius: BorderRadius.circular(24.r),
        border: Border.all(color: _border, width: 1.w),
      ),
      child: Column(
        children: [
          _buildTextField(
            controller: _emailController,
            label: 'Email',
            hint: 'you@example.com',
            icon: Icons.mail_outline_rounded,
            keyboardType: TextInputType.emailAddress,
          ),
          SizedBox(height: 16.h),
          _buildTextField(
            controller: _passwordController,
            label: tr('Mật khẩu'),
            hint: '••••••••',
            icon: Icons.lock_outline_rounded,
            obscure: _obscurePassword,
            suffix: IconButton(
              icon: Icon(
                _obscurePassword
                    ? Icons.visibility_off_outlined
                    : Icons.visibility_outlined,
                color: _textSecondary,
                size: 20.sp,
              ),
              onPressed: () =>
                  setState(() => _obscurePassword = !_obscurePassword),
            ),
          ),
          SizedBox(height: 12.h),
          Align(
            alignment: Alignment.centerRight,
            child: GestureDetector(
              onTap: _isLoading ? null : _openForgotPassword,
              child: Text(
                tr('Quên mật khẩu?'),
                style: TextStyle(
                  fontSize: 13.sp,
                  color: _gold,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ),
          ),
          SizedBox(height: 24.h),
          Row(
            children: [
              Expanded(child: _buildLoginButton()),
              const SizedBox(width: 12),
              SizedBox.square(
                dimension: 54.h.clamp(48.0, 64.0).toDouble(),
                child: IconButton(
                  key: const ValueKey('biometric-login'),
                  tooltip: tr('Đăng nhập bằng sinh trắc học'),
                  onPressed: _isLoading ? null : _biometric,
                  style: IconButton.styleFrom(
                    foregroundColor: _gold,
                    backgroundColor: _gold.withValues(alpha: 0.10),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                      side: const BorderSide(color: _gold),
                    ),
                  ),
                  icon: _checking
                      ? const SizedBox.square(
                          dimension: 20,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: _gold,
                          ),
                        )
                      : const Icon(Icons.face_retouching_natural, size: 29),
                ),
              ),
            ],
          ),
          if (_notice != null ||
              widget.justEnabled ||
              widget.onBiometric != null) ...[
            const SizedBox(height: 12),
            Text(
              _notice ??
                  (widget.justEnabled
                      ? tr(
                          'Đã bật xác thực sinh trắc học. Nhấn biểu tượng khuôn mặt để thử ngay.',
                        )
                      : tr('Face ID · Vân tay · Mã thiết bị')),
              style: TextStyle(
                fontSize: 13,
                height: 1.4,
                color: _notice != null
                    ? Colors.orangeAccent
                    : const Color(0xff77dfb2),
              ),
              textAlign: TextAlign.center,
            ),
          ],
          SizedBox(height: 20.h),
          _buildDivider(),
          SizedBox(height: 20.h),
          _buildSocialButton(
            icon: Icons.g_mobiledata_rounded,
            label: tr('Tiếp tục với Google'),
          ),
        ],
      ),
    );
  }

  // ── Text field ──────────────────────────────────────────────────
  Widget _buildTextField({
    required TextEditingController controller,
    required String label,
    required String hint,
    required IconData icon,
    TextInputType? keyboardType,
    bool obscure = false,
    Widget? suffix,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: TextStyle(
            fontSize: 13.sp,
            fontWeight: FontWeight.w500,
            color: _textSecondary,
            letterSpacing: 0.3,
          ),
        ),
        SizedBox(height: 8.h),
        TextField(
          controller: controller,
          autofillHints: controller == _passwordController
              ? const [AutofillHints.password]
              : const [AutofillHints.username, AutofillHints.email],
          obscureText: obscure,
          keyboardType: keyboardType,
          style: TextStyle(color: _textPrimary, fontSize: 15.sp),
          decoration: InputDecoration(
            hintText: hint,
            hintStyle: TextStyle(color: _textSecondary.withValues(alpha: 0.5)),
            prefixIcon: Icon(icon, color: _textSecondary, size: 20.sp),
            suffixIcon: suffix,
            filled: true,
            fillColor: _surface,
            contentPadding: EdgeInsets.symmetric(
              horizontal: 16.w,
              vertical: 16.h,
            ),
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(14.r),
              borderSide: BorderSide(color: _border, width: 1.w),
            ),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(14.r),
              borderSide: BorderSide(color: _border, width: 1.w),
            ),
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(14.r),
              borderSide: BorderSide(
                color: _gold.withValues(alpha: 0.6),
                width: 1.5.w,
              ),
            ),
          ),
        ),
      ],
    );
  }

  // ── Login button ────────────────────────────────────────────────
  Widget _buildLoginButton() {
    return SizedBox(
      width: double.infinity,
      height: 54.h,
      child: ElevatedButton(
        onPressed: _isLoading ? null : _handleLogin,
        style: ElevatedButton.styleFrom(
          backgroundColor: _gold,
          foregroundColor: const Color(0xFF1A1200),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14.r),
          ),
          elevation: 0,
        ),
        child: _isLoading && !_checking
            ? SizedBox(
                width: 22.w,
                height: 22.w,
                child: const CircularProgressIndicator(
                  strokeWidth: 2.5,
                  color: Color(0xFF1A1200),
                ),
              )
            : Text(
                tr('Đăng nhập'),
                style: TextStyle(
                  fontSize: 16.sp,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 0.3,
                ),
              ),
      ),
    );
  }

  // ── Divider ─────────────────────────────────────────────────────
  Widget _buildDivider() {
    return Row(
      children: [
        Expanded(
          child: Divider(color: _border, thickness: 1.h),
        ),
        Padding(
          padding: EdgeInsets.symmetric(horizontal: 12.w),
          child: Text(
            tr('hoặc'),
            style: TextStyle(fontSize: 13.sp, color: _textSecondary),
          ),
        ),
        Expanded(
          child: Divider(color: _border, thickness: 1.h),
        ),
      ],
    );
  }

  // ── Social button ───────────────────────────────────────────────
  Widget _buildSocialButton({required IconData icon, required String label}) {
    return SizedBox(
      width: double.infinity,
      height: 54.h,
      child: OutlinedButton.icon(
        onPressed: _isLoading ? null : () => _handleLogin(withGoogle: true),
        icon: _isLoading
            ? const SizedBox(
                width: 20,
                height: 20,
                child: CircularProgressIndicator(strokeWidth: 2),
              )
            : Icon(icon, color: _textPrimary, size: 22.sp),
        label: Text(
          label,
          style: TextStyle(
            color: _textPrimary,
            fontSize: 15.sp,
            fontWeight: FontWeight.w500,
          ),
        ),
        style: OutlinedButton.styleFrom(
          side: BorderSide(color: _border, width: 1.w),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14.r),
          ),
        ),
      ),
    );
  }

  // ── Register link ────────────────────────────────────────────────
  Widget _buildRegisterLink() {
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Text(
          tr('Chưa có tài khoản? '),
          style: TextStyle(color: _textSecondary, fontSize: 14.sp),
        ),
        GestureDetector(
          onTap: () => Navigator.push(
            context,
            PageRouteBuilder(
              pageBuilder: (_, a, _) => const RegisterScreen(),
              transitionsBuilder: (_, anim, _, child) =>
                  FadeTransition(opacity: anim, child: child),
              transitionDuration: const Duration(milliseconds: 300),
            ),
          ),
          child: Text(
            tr('Đăng ký ngay'),
            style: TextStyle(
              color: _gold,
              fontSize: 14.sp,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
      ],
    );
  }
}
