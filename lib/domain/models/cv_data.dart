class ExperienceEntry {
  final String jobTitle;
  final String companyName;
  final String type; // Internship | Freelance | Part-time | Full-time
  final String startDate;
  final String endDate;
  final bool isPresent;
  final String description;

  const ExperienceEntry({
    this.jobTitle = '',
    this.companyName = '',
    this.type = 'Full-time',
    this.startDate = '',
    this.endDate = '',
    this.isPresent = false,
    this.description = '',
  });

  ExperienceEntry copyWith({
    String? jobTitle,
    String? companyName,
    String? type,
    String? startDate,
    String? endDate,
    bool? isPresent,
    String? description,
  }) {
    return ExperienceEntry(
      jobTitle: jobTitle ?? this.jobTitle,
      companyName: companyName ?? this.companyName,
      type: type ?? this.type,
      startDate: startDate ?? this.startDate,
      endDate: endDate ?? this.endDate,
      isPresent: isPresent ?? this.isPresent,
      description: description ?? this.description,
    );
  }

  /// "May 2023 – Present" style for template rendering.
  String get datesLabel {
    if (startDate.isEmpty && endDate.isEmpty && !isPresent) return '';
    final end = isPresent ? 'Present' : endDate;
    if (startDate.isEmpty) return end;
    return '$startDate – $end';
  }
}

class EducationEntry {
  final String degree;
  final String institution;
  final String startYear;
  final String endYear;
  final String gpa;
  final String relevantCoursework;

  const EducationEntry({
    this.degree = '',
    this.institution = '',
    this.startYear = '',
    this.endYear = '',
    this.gpa = '',
    this.relevantCoursework = '',
  });

  EducationEntry copyWith({
    String? degree,
    String? institution,
    String? startYear,
    String? endYear,
    String? gpa,
    String? relevantCoursework,
  }) {
    return EducationEntry(
      degree: degree ?? this.degree,
      institution: institution ?? this.institution,
      startYear: startYear ?? this.startYear,
      endYear: endYear ?? this.endYear,
      gpa: gpa ?? this.gpa,
      relevantCoursework: relevantCoursework ?? this.relevantCoursework,
    );
  }

  String get datesLabel {
    if (startYear.isEmpty && endYear.isEmpty) return '';
    if (startYear.isEmpty) return endYear;
    if (endYear.isEmpty) return startYear;
    return '$startYear – $endYear';
  }
}

class ProjectEntry {
  final String name;
  final String techStack;
  final String description;

  const ProjectEntry({
    this.name = '',
    this.techStack = '',
    this.description = '',
  });

  ProjectEntry copyWith({
    String? name,
    String? techStack,
    String? description,
  }) {
    return ProjectEntry(
      name: name ?? this.name,
      techStack: techStack ?? this.techStack,
      description: description ?? this.description,
    );
  }
}

class VolunteerEntry {
  final String role;
  final String organization;
  final String dates;
  final String description;

  const VolunteerEntry({
    this.role = '',
    this.organization = '',
    this.dates = '',
    this.description = '',
  });

  VolunteerEntry copyWith({
    String? role,
    String? organization,
    String? dates,
    String? description,
  }) {
    return VolunteerEntry(
      role: role ?? this.role,
      organization: organization ?? this.organization,
      dates: dates ?? this.dates,
      description: description ?? this.description,
    );
  }
}

/// Canonical section order used by templates. The user can reorder these
/// via the Template Editor's section-reorder panel.
const kDefaultSectionOrder = <String>[
  'contact',
  'summary',
  'skills',
  'experience',
  'education',
  'projects',
  'volunteer',
];

class CvData {
  // Contact
  final String firstName;
  final String lastName;
  final String phone;
  final String email;
  final String linkedIn;
  final String githubPortfolio;

  // Summary
  final String professionalSummary;

  // Flat list of skills (no grouping).
  final List<String> skills;

  // Lists
  final List<ExperienceEntry> experience;
  final List<EducationEntry> education;
  final List<ProjectEntry> projects;
  final List<VolunteerEntry> volunteer;

  /// Ordered list of section ids driving render order in the templates.
  final List<String> sectionOrder;

  const CvData({
    this.firstName = '',
    this.lastName = '',
    this.phone = '',
    this.email = '',
    this.linkedIn = '',
    this.githubPortfolio = '',
    this.professionalSummary = '',
    this.skills = const [],
    this.experience = const [],
    this.education = const [],
    this.projects = const [],
    this.volunteer = const [],
    this.sectionOrder = kDefaultSectionOrder,
  });

  CvData copyWith({
    String? firstName,
    String? lastName,
    String? phone,
    String? email,
    String? linkedIn,
    String? githubPortfolio,
    String? professionalSummary,
    List<String>? skills,
    List<ExperienceEntry>? experience,
    List<EducationEntry>? education,
    List<ProjectEntry>? projects,
    List<VolunteerEntry>? volunteer,
    List<String>? sectionOrder,
  }) {
    return CvData(
      firstName: firstName ?? this.firstName,
      lastName: lastName ?? this.lastName,
      phone: phone ?? this.phone,
      email: email ?? this.email,
      linkedIn: linkedIn ?? this.linkedIn,
      githubPortfolio: githubPortfolio ?? this.githubPortfolio,
      professionalSummary: professionalSummary ?? this.professionalSummary,
      skills: skills ?? this.skills,
      experience: experience ?? this.experience,
      education: education ?? this.education,
      projects: projects ?? this.projects,
      volunteer: volunteer ?? this.volunteer,
      sectionOrder: sectionOrder ?? this.sectionOrder,
    );
  }

  // ── Template helpers ────────────────────────────────────────────
  String get fullName => [firstName, lastName]
      .where((s) => s.trim().isNotEmpty)
      .join(' ')
      .trim();

  String get tagline {
    final contact = [email, phone]
        .where((s) => s.trim().isNotEmpty)
        .join(' · ');
    return contact;
  }

  /// Kept for template back-compat — aliases the flat `skills` list.
  List<String> get allSkills => skills;

  static const sample = CvData(
    firstName: 'Amal',
    lastName: 'Rahman',
    phone: '+971 50 123 4567',
    email: 'amal.rahman@uni.ac.ae',
    linkedIn: 'linkedin.com/in/amalr',
    githubPortfolio: 'github.com/amalr',
    professionalSummary:
        'Final-year CS student and Flutter developer — shipped 3 production apps to 2k+ users. Seeking a mobile-engineering internship where I can own features end-to-end.',
    skills: [
      'Dart',
      'Python',
      'Java',
      'Flutter',
      'Provider',
      'React',
      'Git',
      'VS Code',
      'Figma',
      'CI/CD',
      'Firebase',
      'Hive',
      'PostgreSQL',
      'OpenAI API',
      'LangChain',
    ],
    experience: [
      ExperienceEntry(
        jobTitle: 'Student Developer',
        companyName: 'Uni Makerspace',
        type: 'Part-time',
        startDate: '2023',
        endDate: '',
        isPresent: true,
        description:
            'Rebuilt the lab website in Next.js, cutting load time 40% and adding an event-booking flow used by 200+ students.',
      ),
    ],
    education: [
      EducationEntry(
        degree: 'B.Sc. Computer Science',
        institution: 'Sheikh University',
        startYear: '2022',
        endYear: '2026',
        gpa: '3.7 / 4.0',
        relevantCoursework: 'Data Structures, Mobile Systems, HCI',
      ),
    ],
    projects: [
      ProjectEntry(
        name: 'SmartJob',
        techStack: 'Flutter, Supabase, Hive',
        description:
            'Student-first career workspace — CV builder, job feed, and application tracker in one Flutter app.',
      ),
    ],
  );
}
