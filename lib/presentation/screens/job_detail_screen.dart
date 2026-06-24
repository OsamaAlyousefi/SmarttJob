import 'package:flutter/material.dart';
import 'package:lucide_icons/lucide_icons.dart';
import 'package:smart_job/presentation/shared/widgets/smart_job_ui.dart';
import 'package:smart_job/domain/models/job.dart';

class JobDetailScreen extends StatelessWidget {
  final Job job;
  final VoidCallback onBack;
  final VoidCallback onToggleSave;
  final VoidCallback onApply;
  const JobDetailScreen({
    super.key,
    required this.job,
    required this.onBack,
    required this.onToggleSave,
    required this.onApply,
  });

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final txt = Theme.of(context).textTheme;
    return Scaffold(
      body: SmartJobBackground(
        child: SafeArea(
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(18, 8, 18, 8),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    _IconButton(
                        icon: LucideIcons.chevronLeft, onTap: onBack),
                    SmartJobSaveButton(
                        saved: job.isSaved, onTap: onToggleSave),
                  ],
                ),
              ),
              Expanded(
                child: ListView(
                  padding: const EdgeInsets.fromLTRB(18, 4, 18, 24),
                  children: [
                    SmartJobPanel(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              SmartJobAvatar(
                                  label: job.logoLabel, size: 58),
                              const SizedBox(width: 14),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment:
                                      CrossAxisAlignment.start,
                                  children: [
                                    Text(job.title,
                                        style: txt.titleLarge,
                                        maxLines: 2,
                                        overflow: TextOverflow.ellipsis),
                                    const SizedBox(height: 2),
                                    Text(
                                        '${job.companyName} · via ${job.source}',
                                        style: txt.bodySmall),
                                  ],
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 14),
                          Wrap(
                            spacing: 8,
                            runSpacing: 8,
                            children: [
                              SmartJobInfoChip(
                                  icon: LucideIcons.mapPin,
                                  label: job.location),
                              SmartJobInfoChip(
                                  icon: LucideIcons.banknote,
                                  label: job.salary),
                              SmartJobInfoChip(
                                icon: LucideIcons.briefcase,
                                label: job.jobType == 'fullTime'
                                    ? 'Full time'
                                    : job.jobType == 'internship'
                                        ? 'Internship'
                                        : 'Part time',
                              ),
                            ],
                          ),
                          const SizedBox(height: 14),
                          SmartJobMatchIndicator(
                            score: job.matchScore,
                            matchedSkills: job.matchedSkills,
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 20),
                    Text('ABOUT THIS ROLE',
                        style: txt.labelSmall?.copyWith(
                            color: cs.onSurfaceVariant, letterSpacing: 0.6)),
                    const SizedBox(height: 10),
                    if (job.description.trim().length >= 80)
                      Text(job.description,
                          style: txt.bodyMedium?.copyWith(height: 1.5))
                    else ...[
                      if (job.description.trim().isNotEmpty) ...[
                        Text(job.description,
                            style: txt.bodyMedium?.copyWith(height: 1.5)),
                        const SizedBox(height: 8),
                      ],
                      Text(
                        '${job.source} only shares a short preview here. Tap "Apply on site" to view the full description on ${job.source}.',
                        style: txt.bodySmall
                            ?.copyWith(color: cs.onSurfaceVariant),
                      ),
                    ],
                    const SizedBox(height: 20),
                    Text('SKILLS',
                        style: txt.labelSmall?.copyWith(
                            color: cs.onSurfaceVariant, letterSpacing: 0.6)),
                    const SizedBox(height: 10),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: job.skills
                          .map((s) => SmartJobSkillTag(label: s))
                          .toList(),
                    ),
                    const SizedBox(height: 20),
                    SmartJobPrimaryButton(
                      label: job.hasEasyApply
                          ? 'Easy apply'
                          : 'Apply on site',
                      onTap: onApply,
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _IconButton extends StatelessWidget {
  final IconData icon;
  final VoidCallback onTap;
  const _IconButton({required this.icon, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Material(
      color: cs.surface,
      borderRadius: BorderRadius.circular(8),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(8),
        child: Ink(
          width: 40,
          height: 40,
          decoration: BoxDecoration(
            color: cs.surface,
            border: Border.all(color: cs.outline),
            borderRadius: BorderRadius.circular(8),
          ),
          child: Icon(icon, size: 20, color: cs.onSurface),
        ),
      ),
    );
  }
}
