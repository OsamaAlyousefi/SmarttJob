import 'package:flutter/material.dart';
import 'package:smart_job/domain/models/cv_data.dart';
import 'package:smart_job/presentation/shared/cv_templates/cv_template_fields.dart';

/// Classic — single-column, serif, black-on-white, horizontal rules between
/// sections, bold uppercase underlined headers. Reorder via drag handles.
class CvTemplateClassic extends StatelessWidget {
  final CvData data;
  final CvTemplateEditCallbacks callbacks;
  final Color accentColor;
  final Color fontColor;
  const CvTemplateClassic({
    super.key,
    required this.data,
    required this.callbacks,
    required this.accentColor,
    this.fontColor = const Color(0xFF000000),
  });

  TextStyle get _name => TextStyle(
        fontFamily: 'Georgia',
        fontWeight: FontWeight.w700,
        fontSize: 26,
        color: fontColor,
        height: 1.15,
      );
  TextStyle get _contact => TextStyle(
        fontFamily: 'Georgia',
        fontSize: 11,
        color: fontColor.withOpacity(0.75),
        height: 1.4,
      );
  TextStyle get _section => TextStyle(
        fontFamily: 'Georgia',
        fontWeight: FontWeight.w800,
        fontSize: 12,
        letterSpacing: 1.4,
        color: accentColor,
        decoration: TextDecoration.underline,
        decorationColor: accentColor,
        decorationThickness: 1.2,
      );
  TextStyle get _body => TextStyle(
        fontFamily: 'Georgia',
        fontSize: 11,
        height: 1.5,
        color: fontColor,
      );
  TextStyle get _bodyBold => TextStyle(
      fontFamily: 'Georgia',
      fontSize: 11,
      fontWeight: FontWeight.w700,
      color: fontColor);

  Widget _heading(Widget handle, String s) => Padding(
        padding: const EdgeInsets.only(top: 14, bottom: 6),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Divider(color: accentColor, thickness: 1, height: 1),
            Padding(
              padding: const EdgeInsets.only(top: 8, bottom: 4),
              child: Row(
                children: [
                  handle,
                  Text(s.toUpperCase(), style: _section),
                ],
              ),
            ),
          ],
        ),
      );

  @override
  Widget build(BuildContext context) {
    final contactLine = [
      data.email,
      data.phone,
      data.linkedIn,
      data.githubPortfolio,
    ].where((s) => s.trim().isNotEmpty).join(' · ');

    return Container(
      padding: const EdgeInsets.fromLTRB(32, 30, 32, 32),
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
          const SizedBox(height: 4),
          EditableCvField(
            value: contactLine,
            style: _contact,
            hint: 'Tap to add contact',
            onChanged: callbacks.onTaglineChanged,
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
                    _heading(h, 'Summary'),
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
                    _heading(h, 'Experience'),
                    ...List.generate(data.experience.length, (i) {
                      final e = data.experience[i];
                      return Padding(
                        padding: const EdgeInsets.only(bottom: 10),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Expanded(
                                  child: EditableCvField(
                                    value: e.jobTitle,
                                    style: _bodyBold,
                                    hint: 'Role',
                                    onChanged: (v) =>
                                        callbacks.onExperienceChanged(
                                            i, e.copyWith(jobTitle: v)),
                                  ),
                                ),
                                ConstrainedBox(
                                  constraints:
                                      const BoxConstraints(maxWidth: 130),
                                  child: EditableCvField(
                                    value: e.datesLabel,
                                    style: _body,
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
                            EditableCvField(
                              value: e.companyName,
                              style: _body.copyWith(
                                  fontStyle: FontStyle.italic),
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
                    _heading(h, 'Skills'),
                    EditableCvField(
                      value: data.allSkills.join(', '),
                      style: _body,
                      hint: 'Tap to add skills',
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
                    _heading(h, 'Education'),
                    ...List.generate(data.education.length, (i) {
                      final ed = data.education[i];
                      return Padding(
                        padding: const EdgeInsets.only(bottom: 10),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            EditableCvField(
                              value: ed.degree,
                              style: _bodyBold,
                              hint: 'Degree',
                              onChanged: (v) =>
                                  callbacks.onEducationChanged(
                                      i, ed.copyWith(degree: v)),
                            ),
                            EditableCvField(
                              value:
                                  '${ed.institution} · ${ed.datesLabel}',
                              style: _body,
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
                    _heading(h, 'Projects'),
                    ...List.generate(data.projects.length, (i) {
                      final p = data.projects[i];
                      return Padding(
                        padding: const EdgeInsets.only(bottom: 8),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            EditableCvField(
                              value: p.name,
                              style: _bodyBold,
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
                    _heading(h, 'Volunteer'),
                    ...data.volunteer.map((v) => Padding(
                          padding: const EdgeInsets.only(bottom: 6),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                  '${v.role}${v.organization.isNotEmpty ? ' — ${v.organization}' : ''}',
                                  style: _bodyBold),
                              if (v.dates.isNotEmpty)
                                Text(v.dates,
                                    style: _body.copyWith(
                                        fontStyle: FontStyle.italic)),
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
