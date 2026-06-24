import 'package:flutter/material.dart';
import 'package:smart_job/domain/models/cv_data.dart';
import 'package:smart_job/presentation/shared/cv_templates/cv_template_fields.dart';

/// Academic — formal, dense single-column CV. Centred name + pipe-separated
/// contact. Reorder via drag handles (Education typically drags above
/// Experience to match academic priority).
class CvTemplateAcademic extends StatelessWidget {
  final CvData data;
  final CvTemplateEditCallbacks callbacks;
  const CvTemplateAcademic({
    super.key,
    required this.data,
    required this.callbacks,
  });

  static const _ink = Color(0xFF1A1A1A);
  static const _mute = Color(0xFF555555);

  static const _name = TextStyle(
    fontFamily: 'Georgia',
    fontSize: 22,
    fontWeight: FontWeight.w700,
    color: _ink,
    height: 1.1,
  );
  static const _contact = TextStyle(
    fontFamily: 'Georgia',
    fontSize: 10.5,
    color: _mute,
    height: 1.4,
  );
  static const _section = TextStyle(
    fontFamily: 'Georgia',
    fontSize: 11.5,
    fontWeight: FontWeight.w800,
    letterSpacing: 0.6,
    color: _ink,
  );
  static const _body = TextStyle(
    fontFamily: 'Georgia',
    fontSize: 10.5,
    height: 1.4,
    color: _ink,
  );
  static const _bodyBold = TextStyle(
    fontFamily: 'Georgia',
    fontSize: 10.5,
    fontWeight: FontWeight.w700,
    color: _ink,
  );

  Widget _sectionHead(Widget handle, String s) => Container(
        margin: const EdgeInsets.only(top: 14, bottom: 6),
        padding: const EdgeInsets.only(bottom: 3),
        decoration: const BoxDecoration(
          border:
              Border(bottom: BorderSide(color: _ink, width: 1)),
        ),
        child: Row(
          children: [handle, Text(s.toUpperCase(), style: _section)],
        ),
      );

  @override
  Widget build(BuildContext context) {
    final contact = [
      data.email,
      data.phone,
      data.linkedIn,
      data.githubPortfolio,
    ].where((s) => s.trim().isNotEmpty).join(' | ');

    return Container(
      padding: const EdgeInsets.fromLTRB(32, 30, 32, 30),
      color: Colors.white,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Center(
            child: EditableCvField(
              value: data.fullName,
              style: _name,
              hint: 'Full name',
              textAlign: TextAlign.center,
              onChanged: callbacks.onFullNameChanged,
            ),
          ),
          const SizedBox(height: 3),
          Center(
            child: EditableCvField(
              value: contact,
              style: _contact,
              hint: 'email | phone | linkedin',
              textAlign: TextAlign.center,
              onChanged: callbacks.onTaglineChanged,
            ),
          ),
          TemplateReorderableColumn(
            data: data,
            callbacks: callbacks,
            handleColor: _mute,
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
                        padding: const EdgeInsets.only(bottom: 8),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Expanded(
                                  child: EditableCvField(
                                    value: ed.degree,
                                    style: _bodyBold,
                                    hint: 'Degree',
                                    onChanged: (v) =>
                                        callbacks.onEducationChanged(
                                            i, ed.copyWith(degree: v)),
                                  ),
                                ),
                                SizedBox(
                                  width: 120,
                                  child: EditableCvField(
                                    value: ed.datesLabel,
                                    style: _body,
                                    hint: 'Years',
                                    textAlign: TextAlign.right,
                                    onChanged: (v) =>
                                        callbacks.onEducationChanged(
                                            i,
                                            ed.copyWith(
                                                startYear: v, endYear: '')),
                                  ),
                                ),
                              ],
                            ),
                            EditableCvField(
                              value: ed.institution,
                              style: _body.copyWith(
                                  fontStyle: FontStyle.italic),
                              hint: 'Institution',
                              onChanged: (v) =>
                                  callbacks.onEducationChanged(
                                      i, ed.copyWith(institution: v)),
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
                            if (ed.relevantCoursework.trim().isNotEmpty)
                              EditableCvField(
                                value:
                                    'Relevant coursework: ${ed.relevantCoursework}',
                                style: _body,
                                hint: 'Relevant coursework',
                                maxLines: null,
                                onChanged: (v) {
                                  final cleaned = v.replaceFirst(
                                      RegExp(r'^Relevant coursework:\s*'),
                                      '');
                                  callbacks.onEducationChanged(
                                      i,
                                      ed.copyWith(
                                          relevantCoursework: cleaned));
                                },
                              ),
                          ],
                        ),
                      );
                    }),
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
                        padding: const EdgeInsets.only(bottom: 8),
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
                                SizedBox(
                                  width: 120,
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
              'projects': (h) {
                if (!data.projects.any((p) =>
                    p.name.isNotEmpty || p.description.isNotEmpty)) {
                  return null;
                }
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _sectionHead(h, 'Publications / Projects'),
                    ...List.generate(data.projects.length, (i) {
                      final p = data.projects[i];
                      return Padding(
                        padding: const EdgeInsets.only(bottom: 6),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            EditableCvField(
                              value: p.name,
                              style: _bodyBold,
                              hint: 'Title',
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
              'skills': (h) {
                if (data.allSkills.isEmpty) return null;
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _sectionHead(h, 'Technical Skills'),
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
              'volunteer': (h) {
                if (!data.volunteer.any((v) =>
                    v.role.isNotEmpty ||
                    v.organization.isNotEmpty ||
                    v.description.isNotEmpty)) return null;
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _sectionHead(h, 'Volunteer Work'),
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
