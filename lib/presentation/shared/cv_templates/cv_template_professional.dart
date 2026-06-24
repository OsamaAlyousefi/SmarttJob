import 'package:flutter/material.dart';
import 'package:smart_job/domain/models/cv_data.dart';
import 'package:smart_job/presentation/shared/cv_templates/cv_template_fields.dart';

/// Professional — single-column CV with a teal banner header (name +
/// contact) and a white body below with short underline accents on
/// section headers. Main-column sections can be reordered via drag.
class CvTemplateProfessional extends StatelessWidget {
  final CvData data;
  final CvTemplateEditCallbacks callbacks;
  final Color accentColor;
  final Color fontColor;
  const CvTemplateProfessional({
    super.key,
    required this.data,
    required this.callbacks,
    required this.accentColor,
    this.fontColor = const Color(0xFF000000),
  });

  Color get _banner => accentColor;
  static const _ink = Color(0xFF1A2233);

  static const _name = TextStyle(
    fontFamily: 'Sora',
    fontSize: 24,
    fontWeight: FontWeight.w800,
    color: Colors.white,
    letterSpacing: -0.2,
  );
  static const _contact = TextStyle(
    fontFamily: 'Inter',
    fontSize: 11,
    color: Colors.white,
    height: 1.5,
  );
  static const _section = TextStyle(
    fontFamily: 'Sora',
    fontSize: 12,
    fontWeight: FontWeight.w800,
    letterSpacing: 0.4,
    color: _ink,
  );
  TextStyle get _body => TextStyle(
        fontFamily: 'Inter',
        fontSize: 11,
        height: 1.5,
        color: fontColor,
      );
  static const _bodyMuted = TextStyle(
    fontFamily: 'Inter',
    fontSize: 11,
    color: Color(0xFF6A6458),
  );

  Widget _sectionHead(Widget handle, String s) => Padding(
        padding: const EdgeInsets.only(top: 16, bottom: 10),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [handle, Text(s, style: _section)],
            ),
            const SizedBox(height: 4),
            Container(height: 2.5, width: 40, color: _banner),
          ],
        ),
      );

  @override
  Widget build(BuildContext context) {
    final contactItems = [
      data.email,
      data.phone,
      data.linkedIn,
      data.githubPortfolio,
    ].where((s) => s.trim().isNotEmpty).toList();
    final contactLine = contactItems.join(' · ');

    return Container(
      color: Colors.white,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Banner
          Container(
            padding: const EdgeInsets.fromLTRB(24, 22, 24, 20),
            color: _banner,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                EditableCvField(
                  value: data.fullName,
                  style: _name,
                  hint: 'Full name',
                  onChanged: callbacks.onFullNameChanged,
                ),
                const SizedBox(height: 4),
                EditableCvField(
                  value: contactLine,
                  style: _contact,
                  hint: 'Tap to add contact',
                  onChanged: callbacks.onTaglineChanged,
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(24, 10, 24, 26),
            child: TemplateReorderableColumn(
              data: data,
              callbacks: callbacks,
              handleColor: _ink.withOpacity(0.55),
              builders: {
                'summary': (h) {
                  if (data.professionalSummary.trim().isEmpty) return null;
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      _sectionHead(h, 'Summary'),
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
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              SizedBox(
                                width: 90,
                                child: EditableCvField(
                                  value: e.datesLabel,
                                  style: _bodyMuted,
                                  hint: 'Dates',
                                  maxLines: null,
                                  onChanged: (v) =>
                                      callbacks.onExperienceChanged(
                                          i,
                                          e.copyWith(
                                              startDate: v,
                                              endDate: '',
                                              isPresent: false)),
                                ),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment:
                                      CrossAxisAlignment.start,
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
                                      value: e.companyName,
                                      style: _bodyMuted,
                                      hint: 'Company',
                                      onChanged: (v) =>
                                          callbacks.onExperienceChanged(
                                              i, e.copyWith(companyName: v)),
                                    ),
                                    const SizedBox(height: 4),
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
                      _sectionHead(h, 'Skills'),
                      Wrap(
                        spacing: 14,
                        runSpacing: 4,
                        children: data.allSkills
                            .map((s) => Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Container(
                                      width: 4,
                                      height: 4,
                                      decoration: BoxDecoration(
                                        color: _banner,
                                        shape: BoxShape.circle,
                                      ),
                                    ),
                                    const SizedBox(width: 6),
                                    Text(s, style: _body),
                                  ],
                                ))
                            .toList(),
                      ),
                      const SizedBox(height: 6),
                      EditableCvField(
                        value: data.allSkills.join(', '),
                        style: _bodyMuted,
                        hint: 'Tap to edit skills',
                        maxLines: null,
                        onChanged: (v) => callbacks.onSkillsChanged(v
                            .split(',')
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
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              SizedBox(
                                width: 90,
                                child: EditableCvField(
                                  value: ed.datesLabel,
                                  style: _bodyMuted,
                                  hint: 'Years',
                                  onChanged: (v) =>
                                      callbacks.onEducationChanged(
                                          i,
                                          ed.copyWith(
                                              startYear: v, endYear: '')),
                                ),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment:
                                      CrossAxisAlignment.start,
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
                                      value: ed.institution,
                                      style: _bodyMuted,
                                      hint: 'Institution',
                                      onChanged: (v) =>
                                          callbacks.onEducationChanged(
                                              i,
                                              ed.copyWith(institution: v)),
                                    ),
                                    if (ed.gpa.isNotEmpty)
                                      EditableCvField(
                                        value: ed.gpa,
                                        style: _body,
                                        hint: 'GPA',
                                        onChanged: (v) =>
                                            callbacks.onEducationChanged(
                                                i, ed.copyWith(gpa: v)),
                                      ),
                                  ],
                                ),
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
                      _sectionHead(h, 'Volunteer'),
                      ...data.volunteer.map((v) => Padding(
                            padding: const EdgeInsets.only(bottom: 6),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                    '${v.role}${v.organization.isNotEmpty ? ' — ${v.organization}' : ''}',
                                    style: _body.copyWith(
                                        fontWeight: FontWeight.w700)),
                                if (v.dates.isNotEmpty)
                                  Text(v.dates, style: _bodyMuted),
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
          ),
        ],
      ),
    );
  }
}
