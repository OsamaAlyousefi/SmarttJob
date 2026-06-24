import 'package:smart_job/domain/models/cv_data.dart';

String _s(dynamic v) => v == null ? '' : v.toString();
bool _b(dynamic v) => v == true;

extension ExperienceEntryJson on ExperienceEntry {
  Map<String, dynamic> toJson() => {
        'job_title': jobTitle,
        'company_name': companyName,
        'type': type,
        'start_date': startDate,
        'end_date': endDate,
        'is_present': isPresent,
        'description': description,
      };
  static ExperienceEntry fromJson(Map<String, dynamic> j) => ExperienceEntry(
        jobTitle: _s(j['job_title'] ?? j['title']),
        companyName: _s(j['company_name'] ?? j['company']),
        type: _s(j['type']).isEmpty ? 'Full-time' : _s(j['type']),
        startDate: _s(j['start_date']),
        endDate: _s(j['end_date']),
        isPresent: _b(j['is_present']),
        description: _s(j['description']),
      );
}

extension EducationEntryJson on EducationEntry {
  Map<String, dynamic> toJson() => {
        'degree': degree,
        'institution': institution,
        'start_year': startYear,
        'end_year': endYear,
        'gpa': gpa,
        'relevant_coursework': relevantCoursework,
      };
  static EducationEntry fromJson(Map<String, dynamic> j) => EducationEntry(
        degree: _s(j['degree']),
        institution: _s(j['institution'] ?? j['university']),
        startYear: _s(j['start_year']),
        endYear: _s(j['end_year']),
        gpa: _s(j['gpa']),
        relevantCoursework: _s(j['relevant_coursework']),
      );
}

extension ProjectEntryJson on ProjectEntry {
  Map<String, dynamic> toJson() => {
        'name': name,
        'tech_stack': techStack,
        'description': description,
      };
  static ProjectEntry fromJson(Map<String, dynamic> j) => ProjectEntry(
        name: _s(j['name'] ?? j['title']),
        techStack: _s(j['tech_stack']),
        description: _s(j['description']),
      );
}

extension VolunteerEntryJson on VolunteerEntry {
  Map<String, dynamic> toJson() => {
        'role': role,
        'organization': organization,
        'dates': dates,
        'description': description,
      };
  static VolunteerEntry fromJson(Map<String, dynamic> j) => VolunteerEntry(
        role: _s(j['role']),
        organization: _s(j['organization']),
        dates: _s(j['dates']),
        description: _s(j['description']),
      );
}

extension CvDataJson on CvData {
  /// Row shape matching the Supabase `cv_data` table.
  Map<String, dynamic> toRow({
    String? selectedTemplate,
    String? accentColorHex,
  }) =>
      {
        'first_name': firstName,
        'last_name': lastName,
        'email': email,
        'phone': phone,
        'linkedin': linkedIn,
        'github_portfolio': githubPortfolio,
        'professional_summary': professionalSummary,
        'skills': skills,
        'experience': experience.map((e) => e.toJson()).toList(),
        'education': education.map((e) => e.toJson()).toList(),
        'projects': projects.map((p) => p.toJson()).toList(),
        'volunteer': volunteer.map((v) => v.toJson()).toList(),
        'section_order': sectionOrder,
        if (selectedTemplate != null) 'selected_template': selectedTemplate,
        if (accentColorHex != null) 'accent_color': accentColorHex,
      };

  static CvData fromRow(Map<String, dynamic> r) => CvData(
        firstName: _s(r['first_name']),
        lastName: _s(r['last_name']),
        email: _s(r['email']),
        phone: _s(r['phone']),
        linkedIn: _s(r['linkedin']),
        githubPortfolio: _s(r['github_portfolio']),
        professionalSummary: _s(r['professional_summary']),
        skills: (r['skills'] as List?)?.map(_s).toList() ?? const [],
        experience: (r['experience'] as List?)
                ?.map((e) =>
                    ExperienceEntryJson.fromJson(Map<String, dynamic>.from(e)))
                .toList() ??
            const [],
        education: (r['education'] as List?)
                ?.map((e) =>
                    EducationEntryJson.fromJson(Map<String, dynamic>.from(e)))
                .toList() ??
            const [],
        projects: (r['projects'] as List?)
                ?.map((e) =>
                    ProjectEntryJson.fromJson(Map<String, dynamic>.from(e)))
                .toList() ??
            const [],
        volunteer: (r['volunteer'] as List?)
                ?.map((e) =>
                    VolunteerEntryJson.fromJson(Map<String, dynamic>.from(e)))
                .toList() ??
            const [],
        sectionOrder:
            (r['section_order'] as List?)?.map(_s).toList() ??
                kDefaultSectionOrder,
      );
}
