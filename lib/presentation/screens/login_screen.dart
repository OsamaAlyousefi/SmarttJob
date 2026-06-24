import 'dart:async' show StreamSubscription;

import 'package:flutter/material.dart';
import 'package:lucide_icons/lucide_icons.dart';
import 'package:smart_job/navigation/app_router.dart' show Routes;
import 'package:smart_job/services/supabase_service.dart';
import 'package:smart_job/theme/app_colors.dart';
import 'package:smart_job/theme/app_text_styles.dart';
import 'package:supabase_flutter/supabase_flutter.dart' show AuthChangeEvent;

class LoginScreen extends StatefulWidget {
  final VoidCallback? onLogin;
  final VoidCallback? onCreateAccount;
  const LoginScreen({super.key, this.onLogin, this.onCreateAccount});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _email = TextEditingController();
  final _pw = TextEditingController();
  bool _obscure = true;
  bool _busy = false;
  StreamSubscription<dynamic>? _authSub;

  @override
  void initState() {
    super.initState();
    // OAuth (Google) completes asynchronously — the user goes to a
    // browser, picks their account, and Supabase redirects back with
    // the session. Without this listener the screen sits there forever
    // even though auth succeeded. New OAuth users have no cv_data row,
    // so route them through CV onboarding instead of dropping them in
    // an empty Home; returning users skip straight to the shell.
    _authSub = SupabaseService.instance.client.auth.onAuthStateChange
        .listen((data) async {
      if (!mounted) return;
      if (data.event != AuthChangeEvent.signedIn || data.session == null) {
        return;
      }
      final hasCv = await _userHasCv();
      if (!mounted) return;
      if (hasCv) {
        widget.onLogin?.call();
      } else {
        Navigator.of(context).pushNamedAndRemoveUntil(
            Routes.cvOnboarding, (_) => false);
      }
    });
  }

  /// True when the signed-in user has a `cv_data` row that's been
  /// populated with at least their name or some skills. We treat an
  /// empty row the same as no row — the user still needs onboarding.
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
      // Network hiccup — be optimistic and let the user into Home;
      // worst case they see an empty state and can re-trigger upload.
      return true;
    }
  }

  @override
  void dispose() {
    _authSub?.cancel();
    _email.dispose();
    _pw.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final messenger = ScaffoldMessenger.of(context);
    final email = _email.text.trim();
    final pw = _pw.text;
    if (email.isEmpty || pw.isEmpty) {
      messenger.showSnackBar(
          const SnackBar(content: Text('Enter email and password.')));
      return;
    }
    setState(() => _busy = true);
    try {
      await SupabaseService.instance
          .signInEmail(email: email, password: pw);
      if (!mounted) return;
      widget.onLogin?.call();
    } catch (e) {
      if (!mounted) return;
      messenger.showSnackBar(SnackBar(content: Text('Login failed: $e')));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  bool get _isDark => Theme.of(context).brightness == Brightness.dark;
  Color get _onBg => Theme.of(context).colorScheme.onSurface;
  Color get _sub => _onBg.withOpacity(0.65);
  Color get _muted => _onBg.withOpacity(0.45);
  Color get _fieldBorder => _onBg.withOpacity(0.14);

  @override
  Widget build(BuildContext context) {
    final wide = MediaQuery.of(context).size.width > 700;

    return Scaffold(
      body: SafeArea(
        child: wide ? _wideLayout() : _narrowLayout(),
      ),
    );
  }

  // ── Wide: side-by-side (tablet / desktop / web) ──────────────────
  Widget _wideLayout() {
    return Row(
      children: [
        Expanded(
          child: SingleChildScrollView(child: _heroSection()),
        ),
        SizedBox(
          width: 420,
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(32),
              child: _loginCard(),
            ),
          ),
        ),
      ],
    );
  }

  // ── Narrow: stacked (phone) ──────────────────────────────────────
  Widget _narrowLayout() {
    return SingleChildScrollView(
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(24, 32, 24, 24),
            child: _heroSectionCompact(),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(18, 0, 18, 32),
            child: _loginCard(),
          ),
        ],
      ),
    );
  }

  // ── Hero section (left side on wide, top on narrow) ──────────────
  Widget _heroSection() {
    // Gradient adapts per-theme: dark navy in dark mode, soft teal tint in
    // light mode so the scene looks calm either way.
    final gradientColors = _isDark
        ? [
            AppColors.midnight,
            AppColors.teal.withOpacity(0.3),
            AppColors.midnight,
          ]
        : [
            AppColors.canvas,
            AppColors.teal.withOpacity(0.14),
            AppColors.canvas,
          ];

    return Container(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: gradientColors,
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(48, 48, 48, 48),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Image.asset(
              'assets/images/logo.png',
              height: 52,
              fit: BoxFit.contain,
            ),
            const SizedBox(height: 24),
            // Hero label pill
            Container(
              padding:
                  const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
              decoration: BoxDecoration(
                color: AppColors.sand.withOpacity(0.18),
                borderRadius: BorderRadius.circular(18),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(LucideIcons.sparkles,
                      size: 14, color: AppColors.sand),
                  const SizedBox(width: 8),
                  Text('Student-first career workspace',
                      style: TextStyle(
                          color: AppColors.sand,
                          fontSize: 13,
                          fontWeight: FontWeight.w700)),
                ],
              ),
            ),
            const SizedBox(height: 24),
            // Headline
            Text(
              'Find jobs faster.\nApply smarter.\nTrack everything\nin one place.',
              style: AppTextStyles.displayLg.copyWith(
                color: _onBg,
                height: 1.15,
              ),
            ),
            const SizedBox(height: 16),
            // Subtitle
            Text(
              'SmartJob combines your CV builder, personalized job feed, and application tracker into one calm, polished workflow.',
              style: AppTextStyles.body.copyWith(
                color: _sub,
                height: 1.5,
              ),
            ),
            const SizedBox(height: 24),
            // Feature pills
            Wrap(
              spacing: 10,
              runSpacing: 10,
              children: [
                _FeaturePill(
                    icon: LucideIcons.fileSpreadsheet,
                    label: 'Modular CV builder'),
                _FeaturePill(
                    icon: LucideIcons.briefcase,
                    label: 'Smarter job matching'),
                _FeaturePill(
                    icon: LucideIcons.barChart,
                    label: 'Application tracking'),
              ],
            ),
          ],
        ),
      ),
    );
  }

  // ── Compact hero for narrow layout ───────────────────────────────
  Widget _heroSectionCompact() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Image.asset(
          'assets/images/logo.png',
          height: 44,
          fit: BoxFit.contain,
        ),
        const SizedBox(height: 20),
        Text(
          'Find jobs faster.\nApply smarter.',
          style: AppTextStyles.displayMd.copyWith(
            color: _onBg,
            height: 1.15,
          ),
        ),
        const SizedBox(height: 12),
        Text(
          'Your CV, job feed, and applications in one place.',
          style: AppTextStyles.body.copyWith(color: _sub),
        ),
      ],
    );
  }

  // ── Login card ───────────────────────────────────────────────────
  Widget _loginCard() {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: scheme.surface,
        border: Border.all(color: _fieldBorder),
        borderRadius: BorderRadius.circular(28),
        boxShadow: const [
          BoxShadow(
            color: Color(0x14000000),
            blurRadius: 20,
            offset: Offset(0, 8),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text('Login',
              style: AppTextStyles.displaySm.copyWith(color: _onBg)),
          const SizedBox(height: 6),
          Text(
            'Use your SmartJob account to jump back into applications, CV editing, and recruiter updates.',
            style: AppTextStyles.bodySm.copyWith(color: _sub),
          ),
          const SizedBox(height: 20),
          _themedField(
            icon: LucideIcons.mail,
            hint: 'Email',
            controller: _email,
          ),
          const SizedBox(height: 12),
          _themedField(
            icon: LucideIcons.lock,
            hint: 'Password',
            controller: _pw,
            obscureText: _obscure,
            suffixIcon: GestureDetector(
              onTap: () => setState(() => _obscure = !_obscure),
              child: Icon(
                _obscure ? LucideIcons.eyeOff : LucideIcons.eye,
                size: 18,
                color: _muted,
              ),
            ),
          ),
          const SizedBox(height: 20),
          // Login button — keeps teal regardless of mode.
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
              child: Text(_busy ? 'Signing in…' : 'Login',
                  style: AppTextStyles.label.copyWith(
                      fontSize: 14,
                      fontWeight: FontWeight.w700,
                      color: Colors.white)),
            ),
          ),
          const SizedBox(height: 16),
          _OrDivider(color: _fieldBorder, textColor: _muted),
          const SizedBox(height: 16),
          SizedBox(
            height: 48,
            child: OutlinedButton.icon(
              onPressed: _busy ? null : _signInWithGoogle,
              icon: const _GoogleIcon(),
              style: OutlinedButton.styleFrom(
                foregroundColor: _onBg,
                side: BorderSide(color: _fieldBorder),
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(22)),
              ),
              label: Text('Continue with Google',
                  style: AppTextStyles.label.copyWith(
                      fontSize: 14,
                      fontWeight: FontWeight.w700,
                      color: _onBg)),
            ),
          ),
          const SizedBox(height: 12),
          // Create account button
          SizedBox(
            height: 48,
            child: OutlinedButton(
              onPressed: widget.onCreateAccount,
              style: OutlinedButton.styleFrom(
                foregroundColor: _onBg,
                side: BorderSide(color: _fieldBorder),
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(22)),
              ),
              child: Text('Create account',
                  style: AppTextStyles.label.copyWith(
                      fontSize: 14,
                      fontWeight: FontWeight.w700,
                      color: _onBg)),
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _signInWithGoogle() async {
    final messenger = ScaffoldMessenger.of(context);
    setState(() => _busy = true);
    try {
      await SupabaseService.instance.signInWithGoogle();
      // The OAuth redirect completes asynchronously. The auth-state
      // listener in initState fires onLogin when the session arrives.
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

  Widget _themedField({
    required IconData icon,
    required String hint,
    required TextEditingController controller,
    bool obscureText = false,
    Widget? suffixIcon,
  }) {
    // Fill, border, radius, and padding come from the global
    // InputDecorationTheme — no outer Container decoration.
    return TextField(
      controller: controller,
      obscureText: obscureText,
      decoration: InputDecoration(
        hintText: hint,
        prefixIcon: Icon(icon, size: 18),
        suffixIcon: suffixIcon,
      ),
    );
  }
}

class _FeaturePill extends StatelessWidget {
  final IconData icon;
  final String label;
  const _FeaturePill({required this.icon, required this.label});

  @override
  Widget build(BuildContext context) {
    final onBg = Theme.of(context).colorScheme.onSurface;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: onBg.withOpacity(0.05),
        border: Border.all(color: onBg.withOpacity(0.14)),
        borderRadius: BorderRadius.circular(22),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 14, color: AppColors.teal),
          const SizedBox(width: 8),
          Text(label,
              style: TextStyle(
                  color: onBg.withOpacity(0.85),
                  fontSize: 13,
                  fontWeight: FontWeight.w600)),
        ],
      ),
    );
  }
}

/// "──── OR CONTINUE WITH ────" divider used between the login button and
/// the Google sign-in button.
class _OrDivider extends StatelessWidget {
  final Color color;
  final Color textColor;
  const _OrDivider({required this.color, required this.textColor});

  @override
  Widget build(BuildContext context) {
    final line = Expanded(
      child: Container(height: 1, color: color),
    );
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

/// Small multicolor Google "G" rendered with a CustomPainter so we don't
/// need to ship an asset.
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

    // Four Google-brand arcs approximating the "G" ring.
    wedge(-20, -90, const Color(0xFFEA4335)); // red (top-right → top)
    wedge(-110, -90, const Color(0xFFFBBC05)); // yellow (top → left)
    wedge(160, 90, const Color(0xFF34A853)); // green (left → bottom)
    wedge(70, 90, const Color(0xFF4285F4)); // blue (bottom → right)

    // Blue horizontal crossbar for the "G".
    final bar = Paint()..color = const Color(0xFF4285F4);
    canvas.drawRect(
      Rect.fromLTWH(center.dx, center.dy - 1.2, r * 0.95, 2.4),
      bar,
    );
  }

  @override
  bool shouldRepaint(covariant _GoogleGPainter oldDelegate) => false;
}
