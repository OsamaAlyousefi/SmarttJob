import 'package:flutter/material.dart';
import 'package:lucide_icons/lucide_icons.dart';
import 'package:smart_job/domain/models/cv_data.dart';
import 'package:smart_job/presentation/shared/cv_templates/cv_template_fields.dart';

/// Minimal — single column, airy, no borders. Name in thin lightweight
/// font; contact info as small icon-prefixed items; section headers
/// small/uppercase/letter-spaced/muted grey. Reorder via drag handles.
class CvTemplateMinimal extends StatelessWidget {
  final CvData data;
  final CvTemplateEditCallbacks callbacks;
  final Color accentColor;
  final Color fontColor;
  const CvTemplateMinimal({
    super.key,
    required this.data,
    required this.callbacks,
    required this.accentColor,
    this.fontColor = const Color(0xFF000000),
  });

  static const _muted = Color(0xFF8A8A8A);
  static const _ink = Color(0xFF1A1A1A);

  static const _name = TextStyle(
    fontFamily: 'Inter',
    fontWeight: FontWeight.w300,
    fontSize: 34,
    letterSpacing: 0.3,
    color: _ink,
    height: 1.05,
  );
  static const _contact = TextStyle(
    fontFamily: 'Inter',
    fontSize: 10.5,
    color: _muted,
    height: 1.5,
  );
  TextStyle get _section => TextStyle(
        fontFamily: 'Inter',
        fontWeight: FontWeight.w600,
        fontSize: 10,
        letterSpacing: 2.4,
        color: accentColor,
      );
  TextStyle get _body => TextStyle(
        fontFamily: 'Inter',
        fontSize: 11,
        height: 1.7,
        color: fontColor,
      );

  Widget _sectionHead(Widget handle, String s) => Padding(
        padding: const EdgeInsets.only(top: 24, bottom: 10),
        child: Row(
          children: [handle, Text(s.toUpperCase(), style: _section)],
        ),
      );

  Widget _contactItem(IconData icon, String value) {
    if (value.trim().isEmpty) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(right: 16, top: 2),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 12, color: accentColor),
          const SizedBox(width: 5),
          Text(value, style: _contact),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(36, 42, 36, 40),
      color: Colors.white,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          EditableCvField(
            value: data.fullName,
            style: _name,
            hint: 'Full name',
            onChanged: callbacks.onFullNameChanged,
          ),
          const SizedBox(height: 10),
          Wrap(
            children: [
              _contactItem(LucideIcons.mail, data.email),
              _contactItem(LucideIcons.phone, data.phone),
              _contactItem(LucideIcons.linkedin, data.linkedIn),
              _contactItem(LucideIcons.github, data.githubPortfolio),
            ],
          ),
          TemplateReorderableColumn(
            data: data,
            callbacks: callbacks,
            handleColor: accentColor,
            builders: {
              'summary': (h) {
                if (data.professionalSummary.trim().isEmpty) return null;
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _sectionHead(h, 'Profile'),
                    EditableCvField(
                      value: data.professionalSummary,
                      style: _body,
                      hint: 'Tap to add summary',
                      maxLines: null,
                      onChanged: callbacks.onSummaryChanged,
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
                    _sectionHead(h, 'Experience'),
                    ...List.generate(data.experience.length, (i) {
                      final e = data.experience[i];
                      return Padding(
                        padding: const EdgeInsets.only(bottom: 14),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              crossAxisAlignment: CrossAxisAlignment.baseline,
                              textBaseline: TextBaseline.alphabetic,
                              children: [
                                Expanded(
                                  child: EditableCvField(
                                    value:
                                        '${e.jobTitle} — ${e.companyName}',
                                    style: _body.copyWith(
                                        fontWeight: FontWeight.w600,
                                        color: _ink),
                                    hint: 'Role — Company',
                                    onChanged: (v) {
                                      final parts = v.split('—');
                                      callbacks.onExperienceChanged(
                                        i,
                                        e.copyWith(
                                          jobTitle: parts.isNotEmpty
                                              ? parts.first.trim()
                                              : '',
                                          companyName: parts.length > 1
                                              ? parts
                                                  .sublist(1)
                                                  .join('—')
                                                  .trim()
                                              : '',
                                        ),
                                      );
                                    },
                                  ),
                                ),
                                SizedBox(
                                  width: 110,
                                  child: EditableCvField(
                                    value: e.datesLabel,
                                    style: _contact,
                                    hint: 'Dates',
                                    textAlign: TextAlign.right,
                                    onChanged: (v) =>
                                        callbacks.onExperienceChanged(
                                            i,
                                            e.copyWith(
                                                startDate: v,
                                                endDate: '',
                                                isPresent: false)),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 4),
                            EditableCvField(
                              value: e.description,
                              style: _body,
                              hint: 'Tap to add description',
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
              'skills': (h) {
                if (data.allSkills.isEmpty) return null;
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _sectionHead(h, 'Expertise'),
                    EditableCvField(
                      value: data.allSkills.join(' · '),
                      style: _body,
                      hint: 'Tap to add skills',
                      maxLines: null,
                      onChanged: (v) => callbacks.onSkillsChanged(v
                          .split(RegExp(r'[·,]'))
                          .map((s) => s.trim())
                          .where((s) => s.isNotEmpty)
                          .toList()),
                    ),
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
                    _sectionHead(h, 'Education'),
                    ...List.generate(data.education.length, (i) {
                      final ed = data.education[i];
                      return Padding(
                        padding: const EdgeInsets.only(bottom: 10),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            EditableCvField(
                              value:
                                  '${ed.degree} — ${ed.institution}',
                              style: _body.copyWith(
                                  fontWeight: FontWeight.w600, color: _ink),
                              hint: 'Degree — Institution',
                              onChanged: (v) {
                                final parts = v.split('—');
                                callbacks.onEducationChanged(
                                  i,
                                  ed.copyWith(
                                    degree: parts.isNotEmpty
                                        ? parts.first.trim()
                                        : '',
                                    institution: parts.length > 1
                                        ? parts.sublist(1).join('—').trim()
                                        : '',
                                  ),
                                );
                              },
                            ),
                            EditableCvField(
                              value: ed.datesLabel,
                              style: _contact,
                              hint: 'Years',
                              onChanged: (v) =>
                                  callbacks.onEducationChanged(
                                      i,
                                      ed.copyWith(
                                          startYear: v, endYear: '')),
                            ),
                            if (ed.gpa.isNotEmpty)
                              EditableCvField(
                                value: ed.gpa,
                                style: _contact,
                                hint: 'GPA',
                                onChanged: (v) =>
                                    callbacks.onEducationChanged(
                                        i, ed.copyWith(gpa: v)),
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
                    _sectionHead(h, 'Projects'),
                    ...List.generate(data.projects.length, (i) {
                      final p = data.projects[i];
                      return Padding(
                        padding: const EdgeInsets.only(bottom: 10),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            EditableCvField(
                              value: p.name,
                              style: _body.copyWith(
                                  fontWeight: FontWeight.w600, color: _ink),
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
                    _sectionHead(h, 'Volunteer'),
                    ...data.volunteer.map((v) => Padding(
                          padding: const EdgeInsets.only(bottom: 8),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                  '${v.role}${v.organization.isNotEmpty ? ' — ${v.organization}' : ''}',
                                  style: _body.copyWith(
                                      fontWeight: FontWeight.w600,
                                      color: _ink)),
                              if (v.dates.isNotEmpty)
                                Text(v.dates, style: _contact),
                              if (v.description.isNotEmpty)
                                Text(v.description, style: _body),
                            ],
                          ),
                        )),
                  ],
                );
              },
            },
          ),
        ],
      ),
    );
  }
}
