import 'package:flutter/material.dart';
import 'package:smart_job/domain/models/cv_data.dart';
import 'package:smart_job/presentation/shared/cv_templates/cv_template_fields.dart';

/// Modern — two-column layout: narrow dark sidebar (name + contact +
/// skill chips) and a wider white content column (summary, experience,
/// education, projects). Main-column sections reorder via drag handles.
class CvTemplateModern extends StatelessWidget {
  final CvData data;
  final CvTemplateEditCallbacks callbacks;
  final Color accentColor;
  final Color fontColor;
  const CvTemplateModern({
    super.key,
    required this.data,
    required this.callbacks,
    required this.accentColor,
    this.fontColor = const Color(0xFF000000),
  });
  static const _sidebarName = TextStyle(
    fontFamily: 'Sora',
    fontSize: 20,
    fontWeight: FontWeight.w800,
    color: Colors.white,
    height: 1.1,
  );
  static const _sidebarText = TextStyle(
    fontFamily: 'Inter',
    fontSize: 10.5,
    height: 1.6,
    color: Color(0xFFD5DCE5),
  );
  static const _sidebarSection = TextStyle(
    fontFamily: 'Sora',
    fontSize: 10,
    fontWeight: FontWeight.w700,
    letterSpacing: 1.6,
    color: Colors.white,
  );
  TextStyle get _section => TextStyle(
        fontFamily: 'Sora',
        fontWeight: FontWeight.w800,
        fontSize: 11,
        letterSpacing: 1.5,
        color: accentColor,
      );
  TextStyle get _body => TextStyle(
        fontFamily: 'Inter',
        fontSize: 11,
        height: 1.55,
        color: fontColor,
      );
  TextStyle get _bodyMuted => TextStyle(
        fontFamily: 'Inter',
        fontSize: 11,
        height: 1.55,
        color: fontColor.withOpacity(0.6),
      );

  Widget _sidebarHead(String s) => Padding(
        padding: const EdgeInsets.only(top: 14, bottom: 6),
        child: Text(s.toUpperCase(), style: _sidebarSection),
      );

  Widget _rightHead(Widget handle, String s) => Padding(
        padding: const EdgeInsets.only(top: 14, bottom: 6),
        child: Row(
          children: [handle, Text(s.toUpperCase(), style: _section)],
        ),
      );

  @override
  Widget build(BuildContext context) {
    final skills = data.allSkills;

    final contactLines = [
      data.email,
      data.phone,
      data.linkedIn,
      data.githubPortfolio,
    ].where((s) => s.trim().isNotEmpty).join('\n');

    final sidebar = Container(
      width: 150,
      padding: const EdgeInsets.fromLTRB(16, 22, 14, 22),
      color: accentColor,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          EditableCvField(
            value: data.fullName,
            style: _sidebarName,
            hint: 'Full name',
            maxLines: null,
            onChanged: callbacks.onFullNameChanged,
          ),
          const SizedBox(height: 10),
          _sidebarHead('Contact'),
          EditableCvField(
            value: contactLines,
            style: _sidebarText,
            hint: 'Tap to add contact',
            maxLines: null,
            onChanged: (v) {
              final lines = v.split('\n');
              callbacks.onTaglineChanged(lines.take(2).join(' · '));
            },
          ),
          if (skills.isNotEmpty) ...[
            _sidebarHead('Skills'),
            Wrap(
              spacing: 5,
              runSpacing: 5,
              children: skills
                  .map((s) => Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 8, vertical: 3),
                        decoration: BoxDecoration(
                          color: Colors.white.withOpacity(0.12),
                          borderRadius: BorderRadius.circular(999),
                        ),
                        child: Text(s,
                            style: _sidebarText.copyWith(
                                color: Colors.white,
                                fontSize: 9.5,
                                fontWeight: FontWeight.w600)),
                      ))
                  .toList(),
            ),
          ],
        ],
      ),
    );

    final content = Expanded(
      child: Container(
        color: Colors.white,
        padding: const EdgeInsets.fromLTRB(20, 22, 20, 24),
        child: TemplateReorderableColumn(
          data: data,
          callbacks: callbacks,
          handleColor: accentColor,
          builders: {
            // Skills are rendered in the sidebar; exclude from main-column
            // reorder list to avoid duplicate headings.
            'skills': (h) => null,
            'summary': (h) {
              if (data.professionalSummary.trim().isEmpty) return null;
              return Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _rightHead(h, 'Summary'),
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
                  _rightHead(h, 'Experience'),
                  ...List.generate(data.experience.length, (i) {
                    final e = data.experience[i];
                    return Padding(
                      padding: const EdgeInsets.only(bottom: 12),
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
                  _rightHead(h, 'Education'),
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
                  _rightHead(h, 'Projects'),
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
                  _rightHead(h, 'Volunteer'),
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
    );

    // IntrinsicHeight + ReorderableListView(shrinkWrap) creates a probing
    // loop that collapses the preview to zero height, so use a plain Row.
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [sidebar, content],
    );
  }
}
