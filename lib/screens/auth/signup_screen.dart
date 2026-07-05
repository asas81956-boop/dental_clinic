import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../core/theme/app_theme.dart';
import '../../providers/auth_provider.dart';

// ═══════════════════════════════════════════════════════════
// 🔥 ENHANCED SIGNUP SCREEN - APPROVAL WORKFLOW
// ✅ يستخدم AuthService.signup() → registration_requests
// ═══════════════════════════════════════════════════════════

class SignupScreen extends ConsumerStatefulWidget {
  const SignupScreen({super.key});

  @override
  ConsumerState<SignupScreen> createState() => _SignupScreenState();
}

class _SignupScreenState extends ConsumerState<SignupScreen>
    with TickerProviderStateMixin {
  final _name = TextEditingController();
  final _email = TextEditingController();
  final _phone = TextEditingController();
  final _clinic = TextEditingController();
  final _license = TextEditingController();
  final _password = TextEditingController();
  final _confirm = TextEditingController();

  bool _loading = false;
  bool _obscurePassword = true;
  bool _obscureConfirm = true;
  bool _agreeTerms = false;

  // Password strength state
  double _passwordStrength = 0.0;
  String _strengthLabel = '';
  Color _strengthColor = Colors.grey;
  List<bool> _rulesMet = [false, false, false, false, false];

  late AnimationController _animController;
  late AnimationController _shakeController;
  late Animation<double> _fadeAnim;
  late Animation<Offset> _slideAnim;
  late Animation<double> _logoScaleAnim;

  @override
  void initState() {
    super.initState();
    _initAnimations();
    _password.addListener(_checkPasswordStrength);
  }

  void _initAnimations() {
    _animController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1200),
    );

    _shakeController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 400),
    );

    _fadeAnim = Tween<double>(begin: 0, end: 1).animate(
      CurvedAnimation(
        parent: _animController,
        curve: const Interval(0.0, 0.6, curve: Curves.easeOut),
      ),
    );

    _slideAnim = Tween<Offset>(
      begin: const Offset(0, 0.3),
      end: Offset.zero,
    ).animate(
      CurvedAnimation(
        parent: _animController,
        curve: const Interval(0.1, 0.7, curve: Curves.easeOutCubic),
      ),
    );

    _logoScaleAnim = Tween<double>(begin: 0.5, end: 1.0).animate(
      CurvedAnimation(
        parent: _animController,
        curve: const Interval(0.0, 0.5, curve: Curves.elasticOut),
      ),
    );

    _animController.forward();
  }

  @override
  void dispose() {
    _password.removeListener(_checkPasswordStrength);
    _animController.dispose();
    _shakeController.dispose();
    _name.dispose();
    _email.dispose();
    _phone.dispose();
    _clinic.dispose();
    _license.dispose();
    _password.dispose();
    _confirm.dispose();
    super.dispose();
  }

  // ═══════════════════════════════════════════════════════════
  // 🔐 PASSWORD STRENGTH CHECKER
  // ═══════════════════════════════════════════════════════════
  void _checkPasswordStrength() {
    final password = _password.text;

    bool hasMinLength = password.length >= 8;
    bool hasUppercase = RegExp(r'[A-Z]').hasMatch(password);
    bool hasLowercase = RegExp(r'[a-z]').hasMatch(password);
    bool hasNumber = RegExp(r'[0-9]').hasMatch(password);
    bool hasSpecial = RegExp(r'[!@#\$%^&*(),.?":{}|<>]').hasMatch(password);

    setState(() {
      _rulesMet = [
        hasMinLength,
        hasUppercase,
        hasLowercase,
        hasNumber,
        hasSpecial
      ];

      int score = _rulesMet.where((r) => r).length;

      if (password.isEmpty) {
        _passwordStrength = 0.0;
        _strengthLabel = '';
        _strengthColor = Colors.grey;
      } else if (score <= 1) {
        _passwordStrength = 0.2;
        _strengthLabel = 'ضعيفة جداً';
        _strengthColor = Colors.red.shade700;
      } else if (score == 2) {
        _passwordStrength = 0.4;
        _strengthLabel = 'ضعيفة';
        _strengthColor = Colors.orange.shade700;
      } else if (score == 3) {
        _passwordStrength = 0.6;
        _strengthLabel = 'متوسطة';
        _strengthColor = Colors.amber.shade700;
      } else if (score == 4) {
        _passwordStrength = 0.8;
        _strengthLabel = 'قوية';
        _strengthColor = Colors.lightGreen.shade700;
      } else if (score == 5) {
        _passwordStrength = 1.0;
        _strengthLabel = 'قوية جداً';
        _strengthColor = Colors.green.shade700;
      }
    });
  }

  bool get _isPasswordStrong => _passwordStrength >= 0.6;

  // ═══════════════════════════════════════════════════════════
  // 📧 EMAIL SIGNUP - APPROVAL WORKFLOW (✅ FIXED)
  // ═══════════════════════════════════════════════════════════
  Future<void> _submit() async {
    // Validation
    if (_name.text.trim().isEmpty) {
      _showError('الرجاء إدخال الاسم الكامل');
      _shake();
      return;
    }
    if (_email.text.trim().isEmpty || !_email.text.contains('@')) {
      _showError('الرجاء إدخال بريد إلكتروني صحيح');
      _shake();
      return;
    }
    if (_password.text.length < 8) {
      _showError('كلمة المرور يجب أن تكون 8 أحرف على الأقل');
      _shake();
      return;
    }
    if (!_isPasswordStrong) {
      _showError('كلمة المرور ضعيفة. استخدم حروف كبيرة وصغيرة وأرقام ورموز');
      _shake();
      return;
    }
    if (_password.text != _confirm.text) {
      _showError('كلمات المرور غير متطابقة');
      _shake();
      return;
    }
    if (!_agreeTerms) {
      _showError('الرجاء الموافقة على الشروط والأحكام');
      _shake();
      return;
    }

    setState(() => _loading = true);
    try {
      // ✅ استخدم AuthService.signup() - يحفظ في registration_requests
      final authService = ref.read(authServiceProvider);
      await authService.signup(
        email: _email.text.trim().toLowerCase(),
        password: _password.text,
        fullName: _name.text.trim(),
        phone: _phone.text.trim(),
        clinicName: _clinic.text.trim(),
        licenseNumber: _license.text.trim(),
        specialization: 'طب الأسنان العام',
      );

      // signup() تعمل signOut تلقائياً
      if (mounted) {
        _showPendingApprovalDialog();
      }
    } on AuthException catch (e) {
      if (mounted) {
        debugPrint('❌ خطأ في Authentication: ${e.message}');
        _showError('خطأ في التسجيل: ${e.message}');
      }
    } catch (e) {
      if (mounted) {
        debugPrint('❌ خطأ عام: $e');
        final errorMsg = e.toString().replaceAll('Exception: ', '');
        _showError(errorMsg.isEmpty ? 'حدث خطأ ما، حاول مرة أخرى' : errorMsg);
      }
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  void _shake() {
    _shakeController.forward().then((_) => _shakeController.reset());
  }

  // ═══════════════════════════════════════════════════════════
  // 🎨 UI HELPERS
  // ═══════════════════════════════════════════════════════════
  void _showError(String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(6),
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: 0.2),
                shape: BoxShape.circle,
              ),
              child: const Icon(Icons.error_outline,
                  color: Colors.white, size: 18),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                message,
                style: const TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.w600,
                  fontSize: 13,
                ),
              ),
            ),
          ],
        ),
        backgroundColor: Colors.red.shade600,
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        margin: const EdgeInsets.all(16),
        duration: const Duration(seconds: 4),
      ),
    );
  }

  void _showPendingApprovalDialog() {
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (context) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
        title: const Text(
          '✅ تم إنشاء الحساب بنجاح',
          textAlign: TextAlign.center,
          style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              padding: const EdgeInsets.all(24),
              decoration: BoxDecoration(
                color: Colors.orange.shade50,
                shape: BoxShape.circle,
              ),
              child: Icon(
                Icons.hourglass_top_rounded,
                size: 48,
                color: Colors.orange.shade600,
              ),
            ),
            const SizedBox(height: 24),
            Text(
              'حسابك في انتظار موافقة الإدارة',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w700,
                color: Colors.grey.shade800,
              ),
            ),
            const SizedBox(height: 12),
            Text(
              'سيتم التحقق من بيانات رخصتك والتأكد منها قريباً. ستتلقى بريداً إلكترونياً بمجرد موافقة الإدارة.',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 13,
                color: Colors.grey.shade600,
                height: 1.5,
              ),
            ),
            const SizedBox(height: 24),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: Colors.blue.shade50,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: Colors.blue.shade200),
              ),
              child: Row(
                children: [
                  Icon(Icons.info_outline,
                      color: Colors.blue.shade600, size: 20),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      'البريد: ${_email.text}',
                      style: TextStyle(
                        fontSize: 12,
                        color: Colors.blue.shade700,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
        actions: [
          FilledButton(
            onPressed: () {
              Navigator.pop(context);
              context.go('/login');
            },
            style: FilledButton.styleFrom(
              backgroundColor: AppColors.primary,
              minimumSize: const Size.fromHeight(48),
            ),
            child: const Text(
              'العودة لصفحة الدخول',
              style: TextStyle(fontWeight: FontWeight.w700, fontSize: 14),
            ),
          ),
        ],
      ),
    );
  }

  // ═══════════════════════════════════════════════════════════
  // BUILD
  // ═══════════════════════════════════════════════════════════
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.scaffoldBg,
      body: Stack(
        children: [
          SingleChildScrollView(
            padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const SizedBox(height: 20),
                FadeTransition(
                  opacity: _fadeAnim,
                  child: ScaleTransition(
                    scale: _logoScaleAnim,
                    child: Center(
                      child: _ToothIcon(size: 60),
                    ),
                  ),
                ),
                const SizedBox(height: 24),
                FadeTransition(
                  opacity: _fadeAnim,
                  child: Center(
                    child: Text(
                      'إنشاء حساب طبيب',
                      style: TextStyle(
                        fontSize: 28,
                        fontWeight: FontWeight.w900,
                        color: AppColors.primary,
                        letterSpacing: 0.5,
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 8),
                FadeTransition(
                  opacity: _fadeAnim,
                  child: Center(
                    child: Text(
                      'انضم إلى منصتنا وأدر عيادتك بكفاءة',
                      style: TextStyle(
                        fontSize: 14,
                        color: Colors.grey.shade600,
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 32),
                SlideTransition(
                  position: _slideAnim,
                  child: Form(
                    child: Column(
                      children: [
                        _buildTextField(
                          controller: _name,
                          label: 'الاسم الكامل',
                          hint: 'أدخل الاسم الكامل',
                          icon: Icons.person_outline_rounded,
                        ),
                        const SizedBox(height: 16),
                        _buildTextField(
                          controller: _email,
                          label: 'البريد الإلكتروني',
                          hint: 'your@email.com',
                          icon: Icons.email_outlined,
                          keyboardType: TextInputType.emailAddress,
                        ),
                        const SizedBox(height: 16),
                        _buildTextField(
                          controller: _phone,
                          label: 'رقم الهاتف',
                          hint: '+963 9XX XXX XXX',
                          icon: Icons.phone_outlined,
                          keyboardType: TextInputType.phone,
                        ),
                        const SizedBox(height: 16),
                        _buildTextField(
                          controller: _clinic,
                          label: 'اسم العيادة',
                          hint: 'أدخل اسم العيادة',
                          icon: Icons.local_hospital_outlined,
                        ),
                        const SizedBox(height: 16),
                        _buildTextField(
                          controller: _license,
                          label: 'رقم الرخصة',
                          hint: 'أدخل رقم الرخصة الطبية',
                          icon: Icons.badge_outlined,
                        ),
                        const SizedBox(height: 16),
                        _buildPasswordField(
                          controller: _password,
                          label: 'كلمة المرور',
                          hint: 'أدخل كلمة مرور قوية',
                          obscureText: _obscurePassword,
                          onToggle: () => setState(
                              () => _obscurePassword = !_obscurePassword),
                        ),
                        if (_password.text.isNotEmpty) ...[
                          const SizedBox(height: 12),
                          Container(
                            padding: const EdgeInsets.all(12),
                            decoration: BoxDecoration(
                              color: _strengthColor.withValues(alpha: 0.08),
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(
                                color: _strengthColor.withValues(alpha: 0.2),
                              ),
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: [
                                    Expanded(
                                      child: ClipRRect(
                                        borderRadius: BorderRadius.circular(4),
                                        child: LinearProgressIndicator(
                                          value: _passwordStrength,
                                          minHeight: 6,
                                          backgroundColor: Colors.grey.shade200,
                                          valueColor: AlwaysStoppedAnimation(
                                            _strengthColor,
                                          ),
                                        ),
                                      ),
                                    ),
                                    const SizedBox(width: 12),
                                    Text(
                                      _strengthLabel,
                                      style: TextStyle(
                                        color: _strengthColor,
                                        fontWeight: FontWeight.w700,
                                        fontSize: 12,
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 8),
                                Wrap(
                                  spacing: 8,
                                  runSpacing: 6,
                                  children: [
                                    _buildPasswordRequirement(
                                      'أحرف كبيرة وصغيرة',
                                      _rulesMet[1] && _rulesMet[2],
                                    ),
                                    _buildPasswordRequirement(
                                      '8 أحرف على الأقل',
                                      _rulesMet[0],
                                    ),
                                    _buildPasswordRequirement(
                                      'أرقام',
                                      _rulesMet[3],
                                    ),
                                    _buildPasswordRequirement(
                                      'رموز خاصة',
                                      _rulesMet[4],
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          ),
                        ],
                        const SizedBox(height: 16),
                        _buildPasswordField(
                          controller: _confirm,
                          label: 'تأكيد كلمة المرور',
                          hint: 'أعد كتابة كلمة المرور',
                          obscureText: _obscureConfirm,
                          onToggle: () => setState(
                              () => _obscureConfirm = !_obscureConfirm),
                          isConfirm: true,
                        ),
                        const SizedBox(height: 20),
                        Container(
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: Colors.blue.shade50,
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(
                              color: Colors.blue.shade200,
                            ),
                          ),
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Checkbox(
                                value: _agreeTerms,
                                onChanged: (v) =>
                                    setState(() => _agreeTerms = v ?? false),
                                activeColor: AppColors.primary,
                              ),
                              Expanded(
                                child: Padding(
                                  padding: const EdgeInsets.only(top: 8),
                                  child: GestureDetector(
                                    onTap: () => setState(
                                        () => _agreeTerms = !_agreeTerms),
                                    child: RichText(
                                      text: TextSpan(
                                        text: 'أوافق على ',
                                        style: TextStyle(
                                          color: Colors.grey.shade700,
                                          fontSize: 12,
                                          fontWeight: FontWeight.w500,
                                        ),
                                        children: [
                                          TextSpan(
                                            text: 'الشروط والأحكام',
                                            style: TextStyle(
                                              color: AppColors.primary,
                                              fontWeight: FontWeight.w700,
                                              decoration:
                                                  TextDecoration.underline,
                                            ),
                                          ),
                                          TextSpan(
                                            text: ' و',
                                            style: TextStyle(
                                              color: Colors.grey.shade700,
                                            ),
                                          ),
                                          TextSpan(
                                            text: 'سياسة الخصوصية',
                                            style: TextStyle(
                                              color: AppColors.primary,
                                              fontWeight: FontWeight.w700,
                                              decoration:
                                                  TextDecoration.underline,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 24),
                        Material(
                          color: Colors.transparent,
                          child: InkWell(
                            onTap: _loading ? null : _submit,
                            borderRadius: BorderRadius.circular(16),
                            child: Container(
                              width: double.infinity,
                              height: 56,
                              decoration: BoxDecoration(
                                gradient: LinearGradient(
                                  colors: _loading
                                      ? [
                                          Colors.grey.shade400,
                                          Colors.grey.shade500
                                        ]
                                      : [
                                          AppColors.primary,
                                          AppColors.primaryDark
                                        ],
                                ),
                                borderRadius: BorderRadius.circular(16),
                                boxShadow: [
                                  if (!_loading)
                                    BoxShadow(
                                      color: AppColors.primary.withValues(
                                        alpha: 0.3,
                                      ),
                                      blurRadius: 12,
                                      offset: const Offset(0, 4),
                                    ),
                                ],
                              ),
                              child: Center(
                                child: _loading
                                    ? const SizedBox(
                                        height: 24,
                                        width: 24,
                                        child: CircularProgressIndicator(
                                          strokeWidth: 3,
                                          valueColor:
                                              AlwaysStoppedAnimation<Color>(
                                            Colors.white,
                                          ),
                                        ),
                                      )
                                    : const Text(
                                        'إنشاء الحساب',
                                        style: TextStyle(
                                          color: Colors.white,
                                          fontSize: 16,
                                          fontWeight: FontWeight.w800,
                                          letterSpacing: 0.5,
                                        ),
                                      ),
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(height: 20),
                        Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 24, vertical: 16),
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(20),
                            border: Border.all(
                              color: Colors.grey.shade200,
                              width: 1,
                            ),
                          ),
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Text(
                                'لديك حساب بالفعل؟',
                                style: TextStyle(
                                  color: Colors.grey.shade600,
                                  fontWeight: FontWeight.w600,
                                  fontSize: 14,
                                ),
                              ),
                              const SizedBox(width: 8),
                              GestureDetector(
                                onTap: () => context.go('/login'),
                                child: Container(
                                  padding: const EdgeInsets.symmetric(
                                      horizontal: 16, vertical: 8),
                                  decoration: BoxDecoration(
                                    gradient: LinearGradient(
                                      colors: [
                                        AppColors.primary
                                            .withValues(alpha: 0.1),
                                        AppColors.primary
                                            .withValues(alpha: 0.05),
                                      ],
                                    ),
                                    borderRadius: BorderRadius.circular(12),
                                    border: Border.all(
                                      color: AppColors.primary
                                          .withValues(alpha: 0.2),
                                    ),
                                  ),
                                  child: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Text(
                                        'تسجيل الدخول',
                                        style: TextStyle(
                                          color: AppColors.primary,
                                          fontWeight: FontWeight.w800,
                                          fontSize: 14,
                                        ),
                                      ),
                                      const SizedBox(width: 6),
                                      Icon(
                                        Icons.login_rounded,
                                        color: AppColors.primary,
                                        size: 16,
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 40),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildPasswordRequirement(String text, bool met) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: met ? Colors.green.shade50 : Colors.grey.shade100,
        borderRadius: BorderRadius.circular(6),
        border: Border.all(
          color: met ? Colors.green.shade200 : Colors.grey.shade200,
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            met ? Icons.check_circle : Icons.radio_button_unchecked,
            size: 12,
            color: met ? Colors.green.shade600 : Colors.grey.shade400,
          ),
          const SizedBox(width: 4),
          Text(
            text,
            style: TextStyle(
              fontSize: 11,
              color: met ? Colors.green.shade700 : Colors.grey.shade600,
              fontWeight: FontWeight.w500,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildTextField({
    required TextEditingController controller,
    required String label,
    required String hint,
    required IconData icon,
    TextInputType? keyboardType,
    bool obscureText = false,
    Widget? suffixIcon,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.w700,
            color: Colors.grey.shade700,
          ),
        ),
        const SizedBox(height: 8),
        TextField(
          controller: controller,
          keyboardType: keyboardType,
          obscureText: obscureText,
          textAlignVertical: TextAlignVertical.center,
          style: const TextStyle(
            fontSize: 15,
            fontWeight: FontWeight.w600,
          ),
          decoration: InputDecoration(
            hintText: hint,
            hintStyle: TextStyle(
              color: Colors.grey.shade400,
              fontWeight: FontWeight.w500,
            ),
            prefixIcon: Icon(icon, color: AppColors.primary, size: 22),
            suffixIcon: suffixIcon,
            filled: true,
            fillColor: const Color(0xFFF8FAFC),
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(16),
              borderSide: BorderSide.none,
            ),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(16),
              borderSide: BorderSide(color: Colors.grey.shade200, width: 1.5),
            ),
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(16),
              borderSide: BorderSide(
                color: AppColors.primary.withValues(alpha: 0.5),
                width: 2,
              ),
            ),
            contentPadding: const EdgeInsets.symmetric(
              horizontal: 16,
              vertical: 16,
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildPasswordField({
    required TextEditingController controller,
    required String label,
    required String hint,
    required bool obscureText,
    required VoidCallback onToggle,
    bool isConfirm = false,
  }) {
    final bool matches = isConfirm &&
        controller.text.isNotEmpty &&
        _password.text == controller.text;

    final bool mismatch = isConfirm &&
        controller.text.isNotEmpty &&
        _password.text != controller.text;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.w700,
            color: Colors.grey.shade700,
          ),
        ),
        const SizedBox(height: 8),
        TextField(
          controller: controller,
          obscureText: obscureText,
          textAlignVertical: TextAlignVertical.center,
          style: const TextStyle(
            fontSize: 15,
            fontWeight: FontWeight.w600,
          ),
          decoration: InputDecoration(
            hintText: hint,
            hintStyle: TextStyle(
              color: Colors.grey.shade400,
              fontWeight: FontWeight.w500,
            ),
            prefixIcon: Icon(
              Icons.lock_outline_rounded,
              color: AppColors.primary,
              size: 22,
            ),
            suffixIcon: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (isConfirm && matches)
                  Container(
                    margin: const EdgeInsets.only(left: 8),
                    padding: const EdgeInsets.all(4),
                    decoration: BoxDecoration(
                      color: Colors.green.withValues(alpha: 0.15),
                      shape: BoxShape.circle,
                    ),
                    child: Icon(
                      Icons.check_rounded,
                      color: Colors.green.shade600,
                      size: 16,
                    ),
                  ),
                if (isConfirm && mismatch)
                  Container(
                    margin: const EdgeInsets.only(left: 8),
                    padding: const EdgeInsets.all(4),
                    decoration: BoxDecoration(
                      color: Colors.red.withValues(alpha: 0.15),
                      shape: BoxShape.circle,
                    ),
                    child: Icon(
                      Icons.close_rounded,
                      color: Colors.red.shade600,
                      size: 16,
                    ),
                  ),
                IconButton(
                  icon: Icon(
                    obscureText
                        ? Icons.visibility_off_outlined
                        : Icons.visibility_outlined,
                    color: Colors.grey.shade400,
                    size: 20,
                  ),
                  onPressed: onToggle,
                ),
              ],
            ),
            filled: true,
            fillColor: const Color(0xFFF8FAFC),
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(16),
              borderSide: BorderSide.none,
            ),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(16),
              borderSide: BorderSide(
                color: isConfirm && mismatch
                    ? Colors.red.shade200
                    : isConfirm && matches
                        ? Colors.green.shade200
                        : Colors.grey.shade200,
                width: 1.5,
              ),
            ),
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(16),
              borderSide: BorderSide(
                color: isConfirm && mismatch
                    ? Colors.red.shade400
                    : isConfirm && matches
                        ? Colors.green.shade400
                        : AppColors.primary.withValues(alpha: 0.5),
                width: 2,
              ),
            ),
            contentPadding: const EdgeInsets.symmetric(
              horizontal: 16,
              vertical: 16,
            ),
          ),
        ),
      ],
    );
  }
}

// ═══════════════════════════════════════════════════════════
// TOOTH ICON
// ═══════════════════════════════════════════════════════════
class _ToothIcon extends StatelessWidget {
  final double size;
  const _ToothIcon({required this.size});

  @override
  Widget build(BuildContext context) {
    return CustomPaint(
      size: Size(size, size),
      painter: _ToothPainter(),
    );
  }
}

class _ToothPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = Colors.white
      ..style = PaintingStyle.fill;

    final path = Path();
    final w = size.width;
    final h = size.height;

    path.moveTo(w * 0.5, h * 0.08);
    path.cubicTo(w * 0.15, h * 0.08, w * 0.05, h * 0.25, w * 0.08, h * 0.45);
    path.cubicTo(w * 0.1, h * 0.6, w * 0.08, h * 0.75, w * 0.15, h * 0.92);
    path.cubicTo(w * 0.2, h * 0.98, w * 0.3, h * 0.88, w * 0.35, h * 0.82);
    path.cubicTo(w * 0.4, h * 0.78, w * 0.45, h * 0.78, w * 0.5, h * 0.82);
    path.cubicTo(w * 0.55, h * 0.78, w * 0.6, h * 0.78, w * 0.65, h * 0.82);
    path.cubicTo(w * 0.7, h * 0.88, w * 0.8, h * 0.98, w * 0.85, h * 0.92);
    path.cubicTo(w * 0.92, h * 0.75, w * 0.9, h * 0.6, w * 0.92, h * 0.45);
    path.cubicTo(w * 0.95, h * 0.25, w * 0.85, h * 0.08, w * 0.5, h * 0.08);
    path.close();

    canvas.drawPath(path, paint);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
