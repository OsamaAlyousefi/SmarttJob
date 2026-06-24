import 'package:flutter/material.dart';
import 'package:lucide_icons/lucide_icons.dart';
import 'package:smart_job/theme/tokens.dart';
import 'package:smart_job/presentation/shared/widgets/smart_job_ui.dart';
import 'package:smart_job/domain/models/application.dart';
import 'package:smart_job/domain/models/job.dart';
import 'package:smart_job/services/application_service.dart';
import 'package:url_launcher/url_launcher.dart';

class ApplicationsScreen extends StatelessWidget {
  final List<Application> applications;
  final List<Job> savedJobs;
  const ApplicationsScreen({
    super.key,
    required this.applications,
    required this.savedJobs,
  });

  @override
  Widget build(BuildContext context) {
    final txt = Theme.of(context).textTheme;
    return Scaffold(
      body: SmartJobBackground(
        child: SafeArea(
          child: ListView(
            padding: const EdgeInsets.fromLTRB(18, 16, 18, 24),
            children: [
              Text('Applications', style: txt.headlineSmall),
              const SizedBox(height: 4),
              Text("Track every role you've touched.",
                  style: txt.bodySmall),
              const SizedBox(height: 20),

              _SectionHead(
                  title: 'Applied Jobs', meta: '${applications.length} total'),
              const SizedBox(height: 10),
              if (applications.isEmpty)
                const SmartJobEmptyState(
                  icon: LucideIcons.briefcase,
                  title: 'No applications yet',
                  message:
                      "When you apply to jobs you'll see them tracked here.",
                )
              else
                ...applications.map((a) => Padding(
                      padding: const EdgeInsets.only(bottom: 10),
                      child: _AppliedRow(
                        application: a,
                        onTap: () async {
                          final job = ApplicationService.instance
                              .jobForApplicationId(a.id);
                          if (job == null) return;
                          await Navigator.of(context)
                              .pushNamed('/job-detail', arguments: job);
                          // ignore: discarded_futures
                          ApplicationService.instance.refresh();
                        },
                      ),
                    )),

              const SizedBox(height: 20),
              _SectionHead(
                  title: 'Saved Jobs', meta: '${savedJobs.length} saved'),
              const SizedBox(height: 10),
              if (savedJobs.isEmpty)
                const SmartJobEmptyState(
                  icon: LucideIcons.bookmark,
                  title: "No saved jobs",
                  message: 'Tap the bookmark on any job to save it for later.',
                )
              else
                ...savedJobs.map((j) => Padding(
                      padding: const EdgeInsets.only(bottom: 10),
                      child: _SavedRow(job: j),
                    )),
            ],
          ),
        ),
      ),
    );
  }
}

class _SectionHead extends StatelessWidget {
  final String title, meta;
  const _SectionHead({required this.title, required this.meta});

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final txt = Theme.of(context).textTheme;
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(title, style: txt.titleMedium),
        Text(meta.toUpperCase(),
            style: txt.labelSmall
                ?.copyWith(color: cs.onSurfaceVariant, letterSpacing: 0.6)),
      ],
    );
  }
}

Color _matchColor(BuildContext context, double score) {
  final tokens = Theme.of(context).extension<SmartJobTokens>()!;
  final p = (score.clamp(0.0, 1.0) * 100).round();
  if (p >= 80) return tokens.scoreExcellent;
  if (p >= 60) return tokens.scoreGood;
  if (p >= 40) return tokens.scoreMid;
  return tokens.scoreBad;
}

class _AppliedRow extends StatelessWidget {
  final Application application;
  final VoidCallback onTap;
  const _AppliedRow({required this.application, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final txt = Theme.of(context).textTheme;
    final percent = (application.matchScore.clamp(0.0, 1.0) * 100).round();
    final color = _matchColor(context, application.matchScore);

    return Material(
      color: cs.surface,
      borderRadius: BorderRadius.circular(14),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(14),
        child: Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            border: Border.all(color: cs.outline),
            borderRadius: BorderRadius.circular(14),
          ),
          child: Row(
            children: [
              SmartJobAvatar(label: application.logoLabel, size: 42),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(application.jobTitle,
                        style: txt.titleMedium,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis),
                    const SizedBox(height: 2),
                    Text('${application.company} · ${application.appliedAt}',
                        style: txt.bodySmall),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: color.withOpacity(0.12),
                  border: Border.all(color: color.withOpacity(0.3)),
                  borderRadius: BorderRadius.circular(6),
                ),
                child: Text('$percent%',
                    style: txt.labelSmall?.copyWith(
                        color: color, fontWeight: FontWeight.w800)),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _SavedRow extends StatelessWidget {
  final Job job;
  const _SavedRow({required this.job});

  Future<void> _openDetails(BuildContext context) async {
    await Navigator.of(context).pushNamed('/job-detail', arguments: job);
    // Refresh so any apply action taken on the details screen promotes
    // this row from Saved to Applied when the user returns.
    // ignore: discarded_futures
    ApplicationService.instance.refresh();
  }

  Future<void> _applyExternal(BuildContext context) async {
    final messenger = ScaffoldMessenger.of(context);
    final url = job.applyUrl.trim();
    if (url.isEmpty) {
      messenger.showSnackBar(const SnackBar(
          content: Text('No application link available for this job.')));
      return;
    }
    // Fire-and-forget the Supabase tracking so the browser redirect isn't
    // blocked on a slow network. applyTo() upserts the row to 'pending',
    // which moves it from Saved Jobs to Applied Jobs on the next rebuild.
    // ignore: discarded_futures
    ApplicationService.instance.applyTo(job);
    try {
      final uri = Uri.parse(url);
      final ok = await launchUrl(uri,
          mode: LaunchMode.externalApplication,
          webOnlyWindowName: '_blank');
      if (!ok) throw Exception('Browser refused to open the link');
      if (!context.mounted) return;
      messenger.showSnackBar(
          const SnackBar(content: Text('Application recorded!')));
    } catch (e) {
      if (!context.mounted) return;
      messenger.showSnackBar(SnackBar(content: Text('Could not open link: $e')));
    }
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final txt = Theme.of(context).textTheme;
    return Material(
      color: cs.surface,
      borderRadius: BorderRadius.circular(14),
      child: InkWell(
        onTap: () => _openDetails(context),
        borderRadius: BorderRadius.circular(14),
        child: Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            border: Border.all(color: cs.outline),
            borderRadius: BorderRadius.circular(14),
          ),
          child: Row(
            children: [
              SmartJobAvatar(label: job.logoLabel, size: 42),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(job.title,
                        style: txt.titleMedium,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis),
                    const SizedBox(height: 2),
                    Text('${job.companyName} · ${job.location}',
                        style: txt.bodySmall),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              ElevatedButton(
                onPressed: () => _applyExternal(context),
                style: ElevatedButton.styleFrom(
                  padding: const EdgeInsets.symmetric(
                      horizontal: 14, vertical: 8),
                  minimumSize: const Size(0, 36),
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                ),
                child: const Text('Apply'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
