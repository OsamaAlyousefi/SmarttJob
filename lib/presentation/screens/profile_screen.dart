import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:lucide_icons/lucide_icons.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:smart_job/navigation/app_router.dart';
import 'package:smart_job/services/profile_controller.dart';
import 'package:smart_job/theme/theme_controller.dart';
import 'package:smart_job/presentation/shared/widgets/smart_job_ui.dart';
import 'package:smart_job/domain/models/profile.dart';
import 'package:smart_job/domain/models/cv_data.dart';

class ProfileScreen extends StatelessWidget {
  final Profile profile;
  const ProfileScreen({super.key, required this.profile});

  String _appearanceSubtitle(ThemeMode mode) {
    switch (mode) {
      case ThemeMode.light:
        return 'Light mode';
      case ThemeMode.dark:
        return 'Dark mode';
      case ThemeMode.system:
        return 'System default';
    }
  }

  IconData _appearanceIcon(ThemeMode mode) {
    switch (mode) {
      case ThemeMode.light:
        return LucideIcons.sun;
      case ThemeMode.dark:
        return LucideIcons.moon;
      case ThemeMode.system:
        return LucideIcons.monitor;
    }
  }

  Future<void> _pickAppearance(BuildContext ctx) async {
    final current = ThemeController.instance.mode.value;
    final picked = await showModalBottomSheet<ThemeMode>(
      context: ctx,
      backgroundColor: Colors.transparent,
      builder: (_) => _AppearanceSheet(current: current),
    );
    if (picked != null) {
      await ThemeController.instance.setMode(picked);
    }
  }

  void _openMyCv(BuildContext context) {
    final hasCv = CvStore.current.firstName.isNotEmpty ||
        CvStore.current.experience.isNotEmpty ||
        CvStore.current.skills.isNotEmpty;
    if (hasCv) {
      Navigator.of(context)
          .pushNamed(Routes.cvViewer, arguments: 'original');
    } else {
      Navigator.of(context).pushNamed(Routes.cvOnboarding);
    }
  }

  Future<void> _logOut(BuildContext context) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Log out?'),
        content: const Text('Are you sure you want to log out?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Log out'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    if (!context.mounted) return;

    try {
      await Supabase.instance.client.auth.signOut();
    } catch (_) {}

    final sp = await SharedPreferences.getInstance();
    await sp.clear();

    CvStore.update(const CvData());
    OnboardingState.completed = false;

    if (!context.mounted) return;
    Navigator.of(context)
        .pushNamedAndRemoveUntil(Routes.login, (_) => false);
  }

  Future<void> _pickAndUploadAvatar(BuildContext context) async {
    try {
      final result = await FilePicker.platform.pickFiles(
        type: FileType.image,
        withData: true,
      );
      if (result == null || result.files.isEmpty) return;
      final f = result.files.single;
      if (f.bytes == null) return;
      await ProfileController.instance.uploadAvatar(
        bytes: f.bytes!,
        fileName: f.name,
      );
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Profile photo updated')),
      );
    } catch (e) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text('Upload failed: $e')));
    }
  }

  @override
  Widget build(BuildContext context) {
    final txt = Theme.of(context).textTheme;
    return Scaffold(
      body: SmartJobBackground(
        child: SafeArea(
          child: ListView(
            padding: const EdgeInsets.fromLTRB(18, 16, 18, 24),
            children: [
              SmartJobPanel(
                child: Column(
                  children: [
                    Stack(
                      clipBehavior: Clip.none,
                      children: [
                        InkWell(
                          onTap: () => _pickAndUploadAvatar(context),
                          borderRadius: BorderRadius.circular(18),
                          child: SmartJobAvatar(
                            label: profile.photoLabel,
                            size: 72,
                            imageUrl: profile.avatarUrl.isEmpty
                                ? null
                                : profile.avatarUrl,
                          ),
                        ),
                        Positioned(
                          right: -4,
                          bottom: -4,
                          child: Material(
                            color: Theme.of(context).colorScheme.primary,
                            shape: const CircleBorder(),
                            elevation: 2,
                            child: InkWell(
                              customBorder: const CircleBorder(),
                              onTap: () => _pickAndUploadAvatar(context),
                              child: Padding(
                                padding: const EdgeInsets.all(6),
                                child: Icon(
                                  LucideIcons.camera,
                                  size: 14,
                                  color:
                                      Theme.of(context).colorScheme.onPrimary,
                                ),
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    Text('${profile.firstName} ${profile.lastName}'.trim(),
                        style: txt.titleLarge),
                    const SizedBox(height: 2),
                    Text('${profile.title} · ${profile.location}',
                        style: txt.bodySmall),
                  ],
                ),
              ),
              const SizedBox(height: 14),
              _Row(
                  icon: LucideIcons.user,
                  title: 'Profile',
                  desc: 'Name, photo, contact details',
                  onTap: () => Navigator.of(context)
                      .pushNamed(Routes.editProfile)),
              const SizedBox(height: 10),
              _Row(
                  icon: LucideIcons.fileSpreadsheet,
                  title: 'My CV',
                  desc: 'Download PDF or share a link',
                  onTap: () => _openMyCv(context)),
              const SizedBox(height: 10),
              _Row(
                  icon: LucideIcons.info,
                  title: 'Notifications',
                  desc: 'Notification settings',
                  onTap: () => Navigator.of(context)
                      .pushNamed(Routes.notificationSettings)),
              const SizedBox(height: 10),
              ValueListenableBuilder<ThemeMode>(
                valueListenable: ThemeController.instance.mode,
                builder: (_, mode, __) => _Row(
                  icon: _appearanceIcon(mode),
                  title: 'Appearance',
                  desc: _appearanceSubtitle(mode),
                  onTap: () => _pickAppearance(context),
                ),
              ),
              const SizedBox(height: 10),
              _Row(
                  icon: LucideIcons.lock,
                  title: 'Privacy & public profile',
                  desc:
                      'Currently ${profile.publicProfileEnabled ? 'on' : 'off'}',
                  onTap: () => Navigator.of(context)
                      .pushNamed(Routes.privacySettings)),
              const SizedBox(height: 14),
              SmartJobOutlineButton(
                label: 'Log out',
                onTap: () => _logOut(context),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Row extends StatelessWidget {
  final IconData icon;
  final String title, desc;
  final VoidCallback? onTap;
  const _Row({
    required this.icon,
    required this.title,
    required this.desc,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final txt = Theme.of(context).textTheme;
    return Material(
      color: cs.surface,
      borderRadius: BorderRadius.circular(14),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(14),
        child: Ink(
          decoration: BoxDecoration(
            color: cs.surface,
            border: Border.all(color: cs.outline),
            borderRadius: BorderRadius.circular(14),
          ),
          padding: const EdgeInsets.all(14),
          child: Row(
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: cs.primaryContainer,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Icon(icon, size: 18, color: cs.primary),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(title, style: txt.titleMedium),
                    const SizedBox(height: 2),
                    Text(desc, style: txt.bodySmall),
                  ],
                ),
              ),
              Icon(LucideIcons.chevronRight,
                  size: 18, color: cs.onSurfaceVariant),
            ],
          ),
        ),
      ),
    );
  }
}

class _AppearanceSheet extends StatelessWidget {
  final ThemeMode current;
  const _AppearanceSheet({required this.current});

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final txt = Theme.of(context).textTheme;
    Widget option(ThemeMode mode, IconData icon, String label) {
      final selected = mode == current;
      return Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: Material(
          color: selected ? cs.primaryContainer : cs.surface,
          borderRadius: BorderRadius.circular(12),
          child: InkWell(
            onTap: () => Navigator.of(context).pop(mode),
            borderRadius: BorderRadius.circular(12),
            child: Ink(
              decoration: BoxDecoration(
                color: selected ? cs.primaryContainer : cs.surface,
                border: Border.all(
                    color: selected ? cs.primary : cs.outline),
                borderRadius: BorderRadius.circular(12),
              ),
              padding: const EdgeInsets.all(14),
              child: Row(
                children: [
                  Icon(icon,
                      size: 18,
                      color: selected ? cs.primary : cs.onSurface),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(label,
                        style: txt.titleMedium?.copyWith(
                            color:
                                selected ? cs.primary : cs.onSurface)),
                  ),
                  if (selected)
                    Icon(LucideIcons.check, size: 16, color: cs.primary),
                ],
              ),
            ),
          ),
        ),
      );
    }

    return Container(
      padding: const EdgeInsets.fromLTRB(20, 14, 20, 20),
      decoration: BoxDecoration(
        color: cs.surface,
        borderRadius:
            const BorderRadius.vertical(top: Radius.circular(20)),
        border: Border.all(color: cs.outline),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Center(
            child: Container(
              width: 40,
              height: 4,
              decoration: BoxDecoration(
                color: cs.outlineVariant,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
          ),
          const SizedBox(height: 14),
          Text('Appearance', style: txt.titleLarge),
          const SizedBox(height: 12),
          option(ThemeMode.light, LucideIcons.sun, 'Light'),
          option(ThemeMode.dark, LucideIcons.moon, 'Dark'),
          option(ThemeMode.system, LucideIcons.monitor, 'System default'),
        ],
      ),
    );
  }
}
