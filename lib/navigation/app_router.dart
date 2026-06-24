import 'package:flutter/material.dart';
import 'package:lucide_icons/lucide_icons.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:smart_job/theme/app_colors.dart';
import 'package:smart_job/presentation/screens/ai_cv_builder_screen.dart';
import 'package:smart_job/presentation/screens/applications_screen.dart';
import 'package:smart_job/presentation/screens/create_account_screen.dart';
import 'package:smart_job/presentation/screens/cv_enhance_screen.dart';
import 'package:smart_job/presentation/screens/cv_fields_form_screen.dart';
import 'package:smart_job/presentation/screens/cv_onboarding_screen.dart';
import 'package:smart_job/presentation/screens/cv_template_editor_screen.dart';
import 'package:smart_job/presentation/screens/home_screen.dart';
import 'package:smart_job/presentation/screens/job_detail_screen.dart';
import 'package:smart_job/presentation/screens/login_screen.dart';
import 'package:smart_job/presentation/screens/profile_screen.dart';
import 'package:smart_job/presentation/screens/edit_profile_screen.dart';
import 'package:smart_job/presentation/screens/notification_settings_screen.dart';
import 'package:smart_job/presentation/screens/privacy_settings_screen.dart';
import 'package:smart_job/data/mock_data.dart';
import 'package:smart_job/domain/models/cv_data.dart';
import 'package:smart_job/domain/models/cv_data_json.dart';
import 'package:smart_job/domain/models/job.dart';
import 'package:smart_job/services/application_service.dart';
import 'package:smart_job/services/job_service.dart';
import 'package:smart_job/services/profile_controller.dart';
import 'package:smart_job/services/supabase_service.dart';
import 'package:supabase_flutter/supabase_flutter.dart' show AuthChangeEvent;
import 'dart:async' show StreamSubscription;

// ── Route names ────────────────────────────────────────────────────
class Routes {
  static const login = '/login';
  static const createAccount = '/create-account';
  static const cvOnboarding = '/cv-onboarding';
  static const aiCvBuilder = '/ai-cv-builder';
  static const cvFieldsForm = '/cv-fields-form';
  static const shell = '/';
  static const jobDetail = '/job-detail';
  static const cvViewer = '/cv-viewer';
  static const cvTemplateEditor = '/cv-template-editor';
  static const editProfile = '/edit-profile';
  static const notificationSettings = '/notification-settings';
  static const privacySettings = '/privacy-settings';
}

/// In-memory flag for CV onboarding. On a real backend this would live in
/// the user profile (e.g. `hasCompletedCvOnboarding: true`).
class OnboardingState {
  OnboardingState._();
  static bool completed = false;
}

/// In-memory authoritative CV the app is working with — written by the
/// signup flow, the AI-generated fields form, and the template editor.
class CvStore {
  CvStore._();
  static CvData current = const CvData();
  static CvTemplateKind selectedTemplate = CvTemplateKind.classic;
  // Default accent = app's primary teal.
  static Color accentColor = AppColors.teal;
  // Default body font color = pure black for max readability.
  static Color fontColor = const Color(0xFF000000);

  /// Bumped whenever [current] is replaced. Listeners (AppShell) rescore
  /// the in-memory job list so match percentages reflect the latest CV
  /// without a network refetch.
  static final ValueNotifier<int> revision = ValueNotifier<int>(0);

  /// Replace [current] and notify listeners. Use this instead of
  /// `CvStore.current = ...` whenever skills/profile fields change so
  /// dependent UI (job match scores, header greeting) updates.
  static void update(CvData next) {
    current = next;
    revision.value++;
  }

  /// Hydrate from Supabase `cv_data` when the user is signed in. Safe to
  /// call at startup — silently no-ops if the row doesn't exist or the
  /// request fails.
  static Future<void> hydrate() async {
    try {
      final row = await SupabaseService.instance.getCvData();
      if (row == null) return;
      current = CvDataJson.fromRow(row);
      final tpl = row['selected_template'] as String?;
      if (tpl != null) {
        selectedTemplate = CvTemplateKind.values.firstWhere(
          (t) => t.name == tpl,
          orElse: () => CvTemplateKind.classic,
        );
      }
      final accent = row['accent_color'] as String?;
      if (accent != null && accent.startsWith('#') && accent.length == 7) {
        accentColor =
            Color(int.parse('FF${accent.substring(1)}', radix: 16));
      }
      revision.value++;
    } catch (_) {}
  }
}

class ShellArguments {
  final int initialTabIndex;
  const ShellArguments({this.initialTabIndex = 0});
}

class CvTemplateEditorArgs {
  final CvData initial;
  final CvTemplateKind initialTemplate;
  /// If true, "Save & set as CV" pops with `true` instead of clearing the
  /// stack to the shell. Set from the CV Viewer so Edit CV → Save returns
  /// to the viewer with refreshed content.
  final bool popOnSave;
  const CvTemplateEditorArgs({
    required this.initial,
    this.initialTemplate = CvTemplateKind.classic,
    this.popOnSave = false,
  });
}

class CvFieldsFormArgs {
  final CvData initial;
  const CvFieldsFormArgs({required this.initial});
}

// ── Route generator ────────────────────────────────────────────────
Route<dynamic>? onGenerateRoute(RouteSettings settings) {
  switch (settings.name) {
    case Routes.login:
      return MaterialPageRoute(
        builder: (ctx) => LoginScreen(
          onLogin: () async {
            OnboardingState.completed = true;
            // Don't block navigation on these — a flaky network shouldn't
            // strand the user on the login screen after auth succeeded.
            // ignore: discarded_futures
            CvStore.hydrate();
            // ignore: discarded_futures
            ProfileController.instance.hydrate();
            if (!ctx.mounted) return;
            Navigator.of(ctx).pushReplacementNamed(Routes.shell);
          },
          onCreateAccount: () {
            // Push (not replace) so the Create Account back arrow can
            // simply pop back to Login.
            Navigator.of(ctx).pushNamed(Routes.createAccount);
          },
        ),
      );

    case Routes.createAccount:
      return MaterialPageRoute(
        builder: (ctx) => CreateAccountScreen(
          onCreated: (result) {
            // Seed the CV store with what we already know.
            CvStore.current = CvStore.current.copyWith(
              firstName: result.firstName,
              lastName: result.lastName,
              email: result.email,
            );
            Navigator.of(ctx).pushReplacementNamed(Routes.cvOnboarding);
          },
          onHaveAccount: () => Navigator.of(ctx).pop(),
        ),
      );

    case Routes.cvOnboarding:
      return MaterialPageRoute(builder: (_) => const CvOnboardingScreen());

    case Routes.aiCvBuilder:
      return MaterialPageRoute(
        builder: (_) => AiCvBuilderScreen(seed: CvStore.current),
      );

    case Routes.cvFieldsForm:
      final args = settings.arguments;
      final initial = args is CvFieldsFormArgs ? args.initial : CvStore.current;
      return MaterialPageRoute(
        builder: (_) => CvFieldsFormScreen(initial: initial),
      );

    case Routes.shell:
      final args = settings.arguments;
      final initialIndex =
          args is ShellArguments ? args.initialTabIndex : 0;
      return MaterialPageRoute(
          builder: (_) => AppShell(initialTabIndex: initialIndex));

    case Routes.jobDetail:
      final job = settings.arguments as Job;
      return MaterialPageRoute(
        builder: (ctx) => JobDetailScreen(
          job: job,
          onBack: () => Navigator.of(ctx).pop(),
          onToggleSave: () async {
            try {
              await ApplicationService.instance.toggleSave(job);
            } catch (_) {
              if (!ctx.mounted) return;
              ScaffoldMessenger.of(ctx).showSnackBar(SnackBar(
                content:
                    const Text("Couldn't save this job. Please try again."),
                backgroundColor: Theme.of(ctx).colorScheme.error,
                behavior: SnackBarBehavior.floating,
              ));
            }
          },
          onApply: () async {
            // Fire-and-forget the Supabase tracking so the browser
            // redirect isn't blocked on a slow network.
            // ignore: discarded_futures
            ApplicationService.instance.applyTo(job);
            final url = job.applyUrl.trim();
            if (url.isEmpty) {
              if (!ctx.mounted) return;
              ScaffoldMessenger.of(ctx).showSnackBar(const SnackBar(
                  content:
                      Text('No external link for this job — tracked in Applications')));
              return;
            }
            try {
              final uri = Uri.parse(url);
              final ok = await launchUrl(uri,
                  mode: LaunchMode.externalApplication,
                  webOnlyWindowName: '_blank');
              if (!ok) {
                throw Exception('Browser refused to open the link');
              }
            } catch (e) {
              if (!ctx.mounted) return;
              ScaffoldMessenger.of(ctx).showSnackBar(
                SnackBar(content: Text('Could not open link: $e')));
            }
          },
        ),
      );

    case Routes.cvViewer:
      final initialTab = (settings.arguments as String?) ?? 'original';
      return MaterialPageRoute(
        fullscreenDialog: true,
        builder: (_) => CVFullscreenViewer(initialTab: initialTab),
      );

    case Routes.editProfile:
      return MaterialPageRoute(builder: (_) => const EditProfileScreen());

    case Routes.notificationSettings:
      return MaterialPageRoute(
          builder: (_) => const NotificationSettingsScreen());

    case Routes.privacySettings:
      return MaterialPageRoute(
          builder: (_) => const PrivacySettingsScreen());

    case Routes.cvTemplateEditor:
      final args = settings.arguments;
      final initial = args is CvTemplateEditorArgs
          ? args.initial
          : CvStore.current;
      final initialTemplate = args is CvTemplateEditorArgs
          ? args.initialTemplate
          : CvTemplateKind.classic;
      final popOnSave =
          args is CvTemplateEditorArgs ? args.popOnSave : false;
      return MaterialPageRoute(
        fullscreenDialog: true,
        builder: (_) => CvTemplateEditorScreen(
          initial: initial,
          initialTemplate: initialTemplate,
          popOnSave: popOnSave,
        ),
      );

    default:
      return MaterialPageRoute(builder: (_) => const AppShell());
  }
}

// ── App shell with bottom nav ──────────────────────────────────────
class AppShell extends StatefulWidget {
  final int initialTabIndex;
  const AppShell({super.key, this.initialTabIndex = 0});

  @override
  State<AppShell> createState() => _AppShellState();
}

class _AppShellState extends State<AppShell> {
  late int _index = widget.initialTabIndex.clamp(0, _navItems.length - 1);

  List<Job> _jobs = const [];
  bool _loadingJobs = true;
  StreamSubscription<dynamic>? _authSub;

  static const _navItems = [
    (icon: LucideIcons.sparkles, label: 'Home'),
    (icon: LucideIcons.fileSpreadsheet, label: 'CV'),
    (icon: LucideIcons.barChart, label: 'Applications'),
    (icon: LucideIcons.user, label: 'Profile'),
  ];

  @override
  void initState() {
    super.initState();
    _bootstrap();
    ApplicationService.instance.revision.addListener(_onAppsChanged);
    ProfileController.instance.profile.addListener(_onProfileChanged);
    CvStore.revision.addListener(_onCvChanged);

    // Supabase restores the session asynchronously on web, so the very
    // first build often sees `currentUser == null`. Listen for the
    // signedIn event and rehydrate so the real name replaces the
    // placeholder without the user needing to refresh.
    _authSub = SupabaseService.instance.client.auth.onAuthStateChange
        .listen((data) async {
      switch (data.event) {
        case AuthChangeEvent.signedIn:
        case AuthChangeEvent.tokenRefreshed:
        case AuthChangeEvent.userUpdated:
          // Hydrate first so jobs are scored against the new user's CV,
          // not the placeholder we had before the session loaded.
          await CvStore.hydrate();
          await ProfileController.instance.hydrate();
          if (data.event == AuthChangeEvent.signedIn) {
            await _loadJobs();
          }
          break;
        case AuthChangeEvent.signedOut:
          CvStore.update(const CvData());
          await ProfileController.instance.hydrate();
          break;
        default:
          break;
      }
    });
  }

  @override
  void dispose() {
    _authSub?.cancel();
    ApplicationService.instance.revision.removeListener(_onAppsChanged);
    ProfileController.instance.profile.removeListener(_onProfileChanged);
    CvStore.revision.removeListener(_onCvChanged);
    super.dispose();
  }

  void _onAppsChanged() {
    if (mounted) setState(() {});
  }

  void _onProfileChanged() {
    if (mounted) setState(() {});
  }

  /// Re-score the in-memory job list against the latest CV skills so
  /// match percentages reflect improvements applied on the CV tab
  /// without forcing a network refetch.
  void _onCvChanged() {
    if (!mounted) return;
    setState(() {
      _jobs = _jobs.map(JobService.instance.rescore).toList();
    });
  }

  Future<void> _bootstrap() async {
    await ProfileController.instance.hydrate();
    await Future.wait([
      _loadJobs(),
      ApplicationService.instance.refresh(),
    ]);
  }

  Future<void> _loadJobs({String query = ''}) async {
    if (mounted) setState(() => _loadingJobs = true);
    try {
      final results = await JobService.instance.search(query: query);
      if (!mounted) return;
      setState(() {
        _jobs = results;
        _loadingJobs = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() => _loadingJobs = false);
    }
  }

  Future<void> _searchJobs(String query) => _loadJobs(query: query);

  List<Job> _mergedJobs() {
    final savedIds = {
      for (final r in ApplicationService.instance.rows)
        if (r['status'] == 'saved') r['job_id']?.toString()
    };
    return [
      for (final j in _jobs)
        savedIds.contains(j.id) ? j.copyWith(isSaved: true) : j,
    ];
  }

  @override
  Widget build(BuildContext context) {
    final mergedJobs = _mergedJobs();
    final apps = ApplicationService.instance;

    final savedFromApps = apps.savedJobs;
    final savedJobs = savedFromApps.isNotEmpty
        ? savedFromApps
        : mergedJobs.where((j) => j.isSaved).toList();

    // Always drive the shell from ProfileController. The HomeScreen
    // header falls back to "Welcome 👋" while the first hydrate is in
    // flight — that's still correct. Previously we fell back to
    // MockData.profile ("Amal") on the very first build because the
    // Supabase session hadn't been restored yet, which flashed the
    // mock name at the user.
    final profile = ProfileController.instance.profile.value;

    final screens = <Widget>[
      HomeScreen(
        jobs: mergedJobs,
        profile: profile,
        loading: _loadingJobs,
        onRefresh: () => _loadJobs(),
        onSearch: _searchJobs,
      ),
      CVEnhanceScreen(
        metrics: MockData.cvMetrics,
        issues: MockData.cvIssues,
      ),
      ApplicationsScreen(
        applications: apps.applications,
        savedJobs: savedJobs,
      ),
      ProfileScreen(profile: profile),
    ];

    return Scaffold(
      body: IndexedStack(index: _index, children: screens),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _index,
        onDestinationSelected: (i) => setState(() => _index = i),
        destinations: _navItems
            .map((item) => NavigationDestination(
                  icon: Icon(item.icon),
                  label: item.label,
                ))
            .toList(),
      ),
    );
  }
}
