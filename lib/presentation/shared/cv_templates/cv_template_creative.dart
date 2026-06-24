import 'package:flutter/material.dart';
import 'package:lucide_icons/lucide_icons.dart';
import 'package:smart_job/domain/models/cv_data.dart';
import 'package:smart_job/presentation/shared/cv_templates/cv_template_fields.dart';
import 'package:smart_job/theme/app_colors.dart';

/// Creative — two-column with a gradient (teal → navy) sidebar holding
/// avatar, name, tagline, contact, skills as progress bars. Right column
/// is the main content; its sections reorder via drag handles.
class CvTemplateCreative extends StatelessWidget {
  final CvData data;
  final CvTemplateEditCallbacks callbacks;
  const CvTemplateCreative({
    super.key,
    required this.data,
    required this.callbacks,
  });

  static const _sidebarTop = AppColors.teal;
  static const _sidebarBottom = Color(0xFF14243A);
  static const _accent = AppColors.teal;

  static const _avatarInitials = TextStyle(
    fontFamily: 'Sora',
    fontSize: 26,
    fontWeight: FontWeight.w800,
    color: Colors.white,
  );
  static const _sidebarName = TextStyle(
    fontFamily: 'Sora',
    fontSize: 20,
    fontWeight: FontWeight.w800,
    color: Colors.white,
    height: 1.1,
  );
  static const _sidebarTagline = TextStyle(
    fontFamily: 'Inter',
    fontSize: 11,
    fontWeight: FontWeight.w500,
    color: Color(0xFFB9D5D8),
    height: 1.4,
  );
  static const _sidebarSection = TextStyle(
    fontFamily: 'Sora',
    fontSize: 10,
    fontWeight: FontWeight.w700,
    letterSpacing: 1.6,
    color: Colors.white,
  );
  static const _sidebarBody = TextStyle(
    fontFamily: 'Inter',
    fontSize: 10.5,
    height: 1.6,
    color: Colors.white,
  );
  static const _section = TextStyle(
    fontFamily: 'Sora',
    fontSize: 12,
    fontWeight: FontWeight.w800,
    color: _accent,
    letterSpacing: 0.3,
  );
  static const _body = TextStyle(
    fontFamily: 'Inter',
    fontSize: 11,
    height: 1.55,
    color: Color(0xFF1A2233),
  );
  static const _bodyMuted = TextStyle(
    fontFamily: 'Inter',
    fontSize: 11,
    color: Color(0xFF6A6458),
  );

  String get _initials {
    final parts = data.fullName.trim().split(RegExp(r'\s+'));
    if (parts.isEmpty || parts.first.isEmpty) return '—';
    if (parts.length == 1) return parts.first.substring(0, 1).toUpperCase();
    return (parts.first.substring(0, 1) + parts.last.substring(0, 1))
        .toUpperCase();
  }

  Widget _sectionHead(Widget handle, String label, IconData icon) => Padding(
        padding: const EdgeInsets.only(top: 16, bottom: 10),
        child: Row(
          children: [
            handle,
            Container(
              width: 22,
              height: 22,
              decoration: BoxDecoration(
                color: _accent.withOpacity(0.15),
                borderRadius: BorderRadius.circular(7),
              ),
              child: Icon(icon, size: 13, color: _accent),
            ),
            const SizedBox(width: 8),
            Text(label.toUpperCase(), style: _section),
          ],
        ),
      );

  Widget _skillBar(String label, double level) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(
                child: Text(label,
                    overflow: TextOverflow.ellipsis,
                    style: _sidebarBody.copyWith(
                        fontWeight: FontWeight.w600)),
              ),
              const SizedBox(width: 4),
              Text('${(level * 100).round()}%',
                  style: _sidebarBody.copyWith(
                      color: Colors.white.withOpacity(0.85),
                      fontSize: 9.5)),
            ],
          ),
          const SizedBox(height: 4),
          Stack(
            children: [
              Container(
                height: 4,
                decoration: BoxDecoration(
                  color: Colors.white.withOpacity(0.18),
                  borderRadius: BorderRadius.circular(999),
                ),
              ),
              FractionallySizedBox(
                widthFactor: level.clamp(0.0, 1.0),
                child: Container(
                  height: 4,
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(999),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final skills = data.allSkills;
    final contactLines = [
      data.email,
      data.phone,
      data.linkedIn,
      data.githubPortfolio,
    ].where((s) => s.trim().isNotEmpty).join('\n');

    // Stable but visually varied skill levels (80%, 70%, 90%, …).
    final levels = [0.85, 0.75, 0.9, 0.65, 0.8, 0.7, 0.95];

    final sidebar = Container(
      width: 160,
      padding: const EdgeInsets.fromLTRB(18, 22, 16, 22),
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [_sidebarTop, _sidebarBottom],
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Center(
            child: Container(
              width: 72,
              height: 72,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: Colors.white.withOpacity(0.14),
                border: Border.all(
                    color: Colors.white.withOpacity(0.35), width: 1.5),
              ),
              child: Text(_initials, style: _avatarInitials),
            ),
          ),
          const SizedBox(height: 14),
          EditableCvField(
            value: data.fullName,
            style: _sidebarName,
            hint: 'Full name',
            maxLines: null,
            onChanged: callbacks.onFullNameChanged,
          ),
          const SizedBox(height: 4),
          EditableCvField(
            value: data.tagline,
            style: _sidebarTagline,
            hint: 'Tagline',
            maxLines: null,
            onChanged: callbacks.onTaglineChanged,
          ),
          Padding(
            padding: const EdgeInsets.only(top: 14, bottom: 6),
            child: Text('CONTACT', style: _sidebarSection),
          ),
          EditableCvField(
            value: contactLines,
            style: _sidebarBody,
            hint: 'Tap to add contact',
            maxLines: null,
            onChanged: (v) {
              final lines = v.split('\n');
              callbacks.onTaglineChanged(lines.take(2).join(' · '));
            },
          ),
          if (skills.isNotEmpty) ...[
            Padding(
              padding: const EdgeInsets.only(top: 14, bottom: 6),
              child: Text('SKILLS', style: _sidebarSection),
            ),
            for (var i = 0; i < skills.length; i++)
              _skillBar(skills[i], levels[i % levels.length]),
          ],
        ],
      ),
    );

    final content = Expanded(
      child: Container(
        color: Colors.white,
        padding: const EdgeInsets.fromLTRB(22, 22, 22, 26),
        child: TemplateReorderableColumn(
          data: data,
          callbacks: callbacks,
          handleColor: _accent,
          builders: {
            // Skills live in the sidebar — exclude from main-column order.
            'skills': (h) => null,
            'summary': (h) {
              if (data.professionalSummary.trim().isEmpty) return null;
              return Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _sectionHead(h, 'Summary', LucideIcons.user),
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: const Color(0xFFF7F5F0),
                      borderRadius: BorderRadius.circular(12),
                      boxShadow: const [
                        BoxShadow(
                          color: Color(0x0A000000),
                          blurRadius: 8,
                          offset: Offset(0, 2),
                        ),
                      ],
                    ),
                    child: EditableCvField(
                      value: data.professionalSummary,
                      style: _body,
                      hint: 'Tap to add summary',
                      maxLines: null,
                      onChanged: callbacks.onSummaryChanged,
                    ),
                  ),
                ],
              );
            },
            'experience': (h) {
              if (!data.experience.any((e) =>
                  e.jobTitle.isNotEmpty ||
                  e.companyName.isNotEmpty ||
                  e.description.isNotEmpty)) return null;
              return Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _sectionHead(h, 'Experience', LucideIcons.briefcase),
                  ...List.generate(data.experience.length, (i) {
                    final e = data.experience[i];
                    return Container(
                      margin: const EdgeInsets.only(bottom: 10),
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: const Color(0xFFF7F5F0),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          EditableCvField(
                            value: e.jobTitle,
                            style: _body.copyWith(
                                fontWeight: FontWeight.w700),
                            hint: 'Role',
                            onChanged: (v) =>
                                callbacks.onExperienceChanged(
                                    i, e.copyWith(jobTitle: v)),
                          ),
                          EditableCvField(
                            value:
                                '${e.companyName} · ${e.datesLabel}',
                            style: _bodyMuted,
                            hint: 'Company · dates',
                            onChanged: (v) {
                              final parts = v.split('·');
                              callbacks.onExperienceChanged(
                                i,
                                e.copyWith(
                                  companyName: parts.isNotEmpty
                                      ? parts.first.trim()
                                      : '',
                                  startDate: parts.length > 1
                                      ? parts.sublist(1).join('·').trim()
                                      : '',
                                  endDate: '',
                                  isPresent: false,
                                ),
                              );
                            },
                          ),
                          EditableCvField(
                            value: e.description,
                            style: _body,
                            hint: 'Description',
                            maxLines: null,
                            onChanged: (v) =>
                                callbacks.onExperienceChanged(
                                    i, e.copyWith(description: v)),
                          ),
                        ],
                      ),
                    );
                  }),
                ],
              );
            },
            'education': (h) {
              if (!data.education.any((e) =>
                  e.degree.isNotEmpty || e.institution.isNotEmpty)) {
                return null;
              }
              return Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _sectionHead(h, 'Education', LucideIcons.graduationCap),
                  ...List.generate(data.education.length, (i) {
                    final ed = data.education[i];
                    return Padding(
                      padding: const EdgeInsets.only(bottom: 10),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          EditableCvField(
                            value: ed.degree,
                            style: _body.copyWith(
                                fontWeight: FontWeight.w700),
                            hint: 'Degree',
                            onChanged: (v) =>
                                callbacks.onEducationChanged(
                                    i, ed.copyWith(degree: v)),
                          ),
                          EditableCvField(
                            value:
                                '${ed.institution} · ${ed.datesLabel}',
                            style: _bodyMuted,
                            hint: 'Institution · years',
                            onChanged: (v) {
                              final parts = v.split('·');
                              callbacks.onEducationChanged(
                                i,
                                ed.copyWith(
                                  institution: parts.isNotEmpty
                                      ? parts.first.trim()
                                      : '',
                                  startYear: parts.length > 1
                                      ? parts.sublist(1).join('·').trim()
                                      : '',
                                  endYear: '',
                                ),
                              );
                            },
                          ),
                        ],
                      ),
                    );
                  }),
                ],
              );
            },
            'projects': (h) {
              if (!data.projects.any((p) =>
                  p.name.isNotEmpty || p.description.isNotEmpty)) {
                return null;
              }
              return Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _sectionHead(h, 'Projects', LucideIcons.sparkles),
                  ...List.generate(data.projects.length, (i) {
                    final p = data.projects[i];
                    return Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          EditableCvField(
                            value: p.name,
                            style: _body.copyWith(
                                fontWeight: FontWeight.w700),
                            hint: 'Project name',
                            onChanged: (v) =>
                                callbacks.onProjectChanged(
                                    i, p.copyWith(name: v)),
                          ),
                          EditableCvField(
                            value: p.description,
                            style: _body,
                            hint: 'Description',
                            maxLines: null,
                            onChanged: (v) =>
                                callbacks.onProjectChanged(
                                    i, p.copyWith(description: v)),
                          ),
                        ],
                      ),
                    );
                  }),
                ],
              );
            },
            'volunteer': (h) {
              if (!data.volunteer.any((v) =>
                  v.role.isNotEmpty ||
                  v.organization.isNotEmpty ||
                  v.description.isNotEmpty)) return null;
              return Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _sectionHead(h, 'Volunteer', LucideIcons.heart),
                  ...data.volunteer.map((v) => Padding(
                        padding: const EdgeInsets.only(bottom: 6),
                        child: Text(
                          '${v.role} — ${v.organization} · ${v.dates}'
                              .trim(),
                          style: _bodyMuted,
                        ),
                      )),
                ],
              );
            },
          },
        ),
      ),
    );

    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [sidebar, content],
      ),
    );
  }
}
