import 'dart:async' show StreamSubscription;

import 'package:flutter/material.dart';
import 'package:lucide_icons/lucide_icons.dart';
import 'package:smart_job/navigation/app_router.dart' show Routes;
import 'package:smart_job/services/supabase_service.dart';
import 'package:smart_job/theme/app_colors.dart';
import 'package:smart_job/theme/app_text_styles.dart';
import 'package:supabase_flutter/supabase_flutter.dart' show AuthChangeEvent;

/// Result pushed back by a successful signup.
class SignupResult {
  final String firstName;
  final String lastName;
  final String email;
  const SignupResult({
    required this.firstName,
    required this.lastName,
    required this.email,
  });
}

class CreateAccountScreen extends StatefulWidget {
  final void Function(SignupResult result) onCreated;
  final VoidCallback? onHaveAccount;
  final VoidCallback? onBack;
  const CreateAccountScreen({
    super.key,
    required this.onCreated,
    this.onHaveAccount,
    this.onBack,
  });

  @override
  State<CreateAccountScreen> createState() => _CreateAccountScreenState();
}

class _CreateAccountScreenState extends State<CreateAccountScreen> {
  final _formKey = GlobalKey<FormState>();
  final _firstName = TextEditingController();
  final _lastName = TextEditingController();
  final _email = TextEditingController();
  final _password = TextEditingController();
  final _confirm = TextEditingController();
  bool _obscurePw = true;
  bool _obscureConfirm = true;
  bool _busy = false;
  StreamSubscription<dynamic>? _authSub;

  @override
  void initState() {
    super.initState();
    // Google OAuth completes asynchronously after the redirect. New
    // OAuth users land here without a cv_data row, so we MUST route
    // them through CV onboarding (upload or build) — skipping it
    // drops them in an empty Home with no jobs matched and no profile.
    // Returning users with an existing CV go straight to the shell.
    _authSub = SupabaseService.instance.client.auth.onAuthStateChange
        .listen((data) async {
      if (!mounted) return;
      if (data.event != AuthChangeEvent.signedIn || data.session == null) {
        return;
      }
      final hasCv = await _userHasCv();
      if (!mounted) return;
      Navigator.of(context).pushNamedAndRemoveUntil(
        hasCv ? Routes.shell : Routes.cvOnboarding,
        (_) => false,
      );
    });
  }

  Future<bool> _userHasCv() async {
    try {
      final row = await SupabaseService.instance.getCvData();
      if (row == null) return false;
      final hasName = (row['first_name']?.toString().trim().isNotEmpty ??
              false) ||
          (row['last_name']?.toString().trim().isNotEmpty ?? false);
      final hasSkills = ((row['skills'] as List?) ?? const []).isNotEmpty;
      final hasSummary = (row['professional_summary']
                  ?.toString()
                  .trim()
                  .isNotEmpty ??
              false);
      return hasName || hasSkills || hasSummary;
    } catch (_) {
      return true;
    }
  }

  @override
  void dispose() {
    _authSub?.cancel();
    _firstName.dispose();
    _lastName.dispose();
    _email.dispose();
    _password.dispose();
    _confirm.dispose();
    super.dispose();
  }

  String? _validateFirstName(String? v) {
    if (v == null || v.trim().isEmpty) return 'First name is required';
    return null;
  }

  String? _validateLastName(String? v) {
    if (v == null || v.trim().isEmpty) return 'Last name is required';
    return null;
  }

  String? _validateEmail(String? v) {
    if (v == null || v.trim().isEmpty) return 'Email is required';
    final rx = RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]+$');
    if (!rx.hasMatch(v.trim())) return 'Enter a valid email';
    return null;
  }

  String? _validatePassword(String? v) {
    if (v == null || v.isEmpty) return 'Password is required';
    if (v.length < 8) return 'Needs at least 8 characters';
    if (!RegExp(r'[A-Z]').hasMatch(v)) return 'Needs one uppercase letter';
    if (!RegExp(r'\d').hasMatch(v)) return 'Needs one number';
    if (!RegExp(r'[!@#$%^&*(),.?":{}|<>_\-+=/\\\[\]~`]').hasMatch(v)) {
      return 'Needs one special character';
    }
    return null;
  }

  String? _validateConfirm(String? v) {
    if (v == null || v.isEmpty) return 'Confirm your password';
    if (v != _password.text) return 'Passwords do not match';
    return null;
  }

  Future<void> _submit() async {
    if (_formKey.currentState?.validate() != true) return;
    final messenger = ScaffoldMessenger.of(context);
    setState(() => _busy = true);
    try {
      await SupabaseService.instance.signUpEmail(
        email: _email.text.trim(),
        password: _password.text,
        firstName: _firstName.text.trim(),
        lastName: _lastName.text.trim(),
      );
      if (!mounted) return;
      widget.onCreated(SignupResult(
        firstName: _firstName.text.trim(),
        lastName: _lastName.text.trim(),
        email: _email.text.trim(),
      ));
    } catch (e) {
      if (!mounted) return;
      messenger.showSnackBar(SnackBar(content: Text('Signup failed: $e')));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _handleBack() {
    if (widget.onBack != null) {
      widget.onBack!();
    } else if (Navigator.of(context).canPop()) {
      Navigator.of(context).pop();
    }
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final onBg = scheme.onSurface;
    final sub = scheme.onSurface.withOpacity(0.65);
    final muted = scheme.onSurface.withOpacity(0.55);

    return Scaffold(
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(22, 14, 22, 28),
          child: Form(
            key: _formKey,
            autovalidateMode: AutovalidateMode.onUserInteraction,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    IconButton(
                      icon: const Icon(Icons.arrow_back),
                      color: onBg,
                      onPressed: _handleBack,
                      tooltip: 'Back',
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Text('Create your account',
                    style: AppTextStyles.displayMd.copyWith(color: onBg)),
                const SizedBox(height: 6),
                Text('Start your SmartJob workspace.',
                    style: AppTextStyles.body.copyWith(color: sub)),
                const SizedBox(height: 24),
                _ThemedField(
                  icon: LucideIcons.user,
                  hint: 'First Name',
                  controller: _firstName,
                  validator: _validateFirstName,
                ),
                const SizedBox(height: 12),
                _ThemedField(
                  icon: LucideIcons.user,
                  hint: 'Last Name',
                  controller: _lastName,
                  validator: _validateLastName,
                ),
                const SizedBox(height: 12),
                _ThemedField(
                  icon: LucideIcons.mail,
                  hint: 'Email',
                  controller: _email,
                  keyboardType: TextInputType.emailAddress,
                  validator: _validateEmail,
                ),
                const SizedBox(height: 12),
                _ThemedField(
                  icon: LucideIcons.lock,
                  hint: 'Password',
                  controller: _password,
                  obscureText: _obscurePw,
                  validator: _validatePassword,
                  suffix: IconButton(
                    icon: Icon(
                      _obscurePw ? LucideIcons.eyeOff : LucideIcons.eye,
                      size: 18,
                      color: sub,
                    ),
                    onPressed: () =>
                        setState(() => _obscurePw = !_obscurePw),
                  ),
                ),
                const SizedBox(height: 12),
                _ThemedField(
                  icon: LucideIcons.lock,
                  hint: 'Confirm Password',
                  controller: _confirm,
                  obscureText: _obscureConfirm,
                  validator: _validateConfirm,
                  suffix: IconButton(
                    icon: Icon(
                      _obscureConfirm
                          ? LucideIcons.eyeOff
                          : LucideIcons.eye,
                      size: 18,
                      color: sub,
                    ),
                    onPressed: () => setState(
                        () => _obscureConfirm = !_obscureConfirm),
                  ),
                ),
                const SizedBox(height: 10),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 4),
                  child: Text(
                    'Password rules: 8+ characters, one uppercase letter, one number, and one special character.',
                    style: AppTextStyles.bodySm.copyWith(
                        color: muted, fontSize: 11, height: 1.4),
                  ),
                ),
                const SizedBox(height: 20),
                SizedBox(
                  height: 48,
                  child: ElevatedButton(
                    onPressed: _busy ? null : _submit,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppColors.teal,
                      foregroundColor: Colors.white,
                      shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(22)),
                      elevation: 0,
                    ),
                    child: Text(_busy ? 'Creating…' : 'Create account',
                        style: AppTextStyles.label.copyWith(
                            fontSize: 14,
                            fontWeight: FontWeight.w700,
                            color: Colors.white)),
                  ),
                ),
                const SizedBox(height: 16),
                _OrDivider(
                  color: scheme.onSurface.withOpacity(0.14),
                  textColor: scheme.onSurface.withOpacity(0.55),
                ),
                const SizedBox(height: 16),
                SizedBox(
                  height: 48,
                  child: OutlinedButton.icon(
                    onPressed: _busy ? null : _signInWithGoogle,
                    icon: const _GoogleIcon(),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: onBg,
                      side: BorderSide(
                          color: scheme.onSurface.withOpacity(0.2)),
                      shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(22)),
                    ),
                    label: Text('Continue with Google',
                        style: AppTextStyles.label.copyWith(
                            fontSize: 14,
                            fontWeight: FontWeight.w700,
                            color: onBg)),
                  ),
                ),
                const SizedBox(height: 10),
                SizedBox(
                  height: 48,
                  child: OutlinedButton(
                    onPressed: widget.onHaveAccount,
                    style: OutlinedButton.styleFrom(
                      foregroundColor: onBg,
                      side: BorderSide(color: scheme.onSurface.withOpacity(0.2)),
                      shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(22)),
                    ),
                    child: Text('I already have an account',
                        style: AppTextStyles.label.copyWith(
                            fontSize: 14,
                            fontWeight: FontWeight.w700,
                            color: onBg)),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Future<void> _signInWithGoogle() async {
    final messenger = ScaffoldMessenger.of(context);
    setState(() => _busy = true);
    try {
      await SupabaseService.instance.signInWithGoogle();
      // OAuth completes via redirect; the auth-state listener in
      // initState routes the user to Home when the session arrives.
    } catch (_) {
      if (!mounted) return;
      messenger.showSnackBar(SnackBar(
        content:
            const Text("Couldn't start Google sign-in. Please try again."),
        backgroundColor: Theme.of(context).colorScheme.error,
        behavior: SnackBarBehavior.floating,
      ));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }
}

/// "──── OR CONTINUE WITH ────" divider between Create account and Google.
class _OrDivider extends StatelessWidget {
  final Color color;
  final Color textColor;
  const _OrDivider({required this.color, required this.textColor});

  @override
  Widget build(BuildContext context) {
    final line = Expanded(child: Container(height: 1, color: color));
    return Row(
      children: [
        line,
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 10),
          child: Text(
            'OR CONTINUE WITH',
            style: TextStyle(
              fontFamily: 'Inter',
              fontSize: 11.5,
              fontWeight: FontWeight.w600,
              letterSpacing: 0.8,
              color: textColor,
            ),
          ),
        ),
        line,
      ],
    );
  }
}

class _GoogleIcon extends StatelessWidget {
  const _GoogleIcon();

  @override
  Widget build(BuildContext context) => const SizedBox(
        width: 18,
        height: 18,
        child: CustomPaint(painter: _GoogleGPainter()),
      );
}

class _GoogleGPainter extends CustomPainter {
  const _GoogleGPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    final center = rect.center;
    final r = size.width / 2;

    void wedge(double startDeg, double sweepDeg, Color color) {
      final paint = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = size.width * 0.22
        ..strokeCap = StrokeCap.butt
        ..color = color;
      canvas.drawArc(
        Rect.fromCircle(center: center, radius: r * 0.78),
        startDeg * 3.14159 / 180,
        sweepDeg * 3.14159 / 180,
        false,
        paint,
      );
    }

    wedge(-20, -90, const Color(0xFFEA4335));
    wedge(-110, -90, const Color(0xFFFBBC05));
    wedge(160, 90, const Color(0xFF34A853));
    wedge(70, 90, const Color(0xFF4285F4));

    final bar = Paint()..color = const Color(0xFF4285F4);
    canvas.drawRect(
      Rect.fromLTWH(center.dx, center.dy - 1.2, r * 0.95, 2.4),
      bar,
    );
  }

  @override
  bool shouldRepaint(covariant _GoogleGPainter oldDelegate) => false;
}

class _ThemedField extends StatelessWidget {
  final IconData icon;
  final String hint;
  final TextEditingController controller;
  final bool obscureText;
  final TextInputType? keyboardType;
  final FormFieldValidator<String>? validator;
  final Widget? suffix;
  const _ThemedField({
    required this.icon,
    required this.hint,
    required this.controller,
    this.obscureText = false,
    this.keyboardType,
    this.validator,
    this.suffix,
  });

  @override
  Widget build(BuildContext context) {
    // All visual concerns (fill, border, radius, content padding) come
    // from the global InputDecorationTheme.
    return TextFormField(
      controller: controller,
      obscureText: obscureText,
      keyboardType: keyboardType,
      validator: validator,
      decoration: InputDecoration(
        hintText: hint,
        prefixIcon: Icon(icon, size: 18),
        suffixIcon: suffix,
      ),
    );
  }
}
