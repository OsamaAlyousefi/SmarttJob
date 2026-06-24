class Job {
  final String id;
  final String title;
  final String companyName;
  final String logoLabel;
  final String source;
  final String postedLabel;
  final String location;
  final String salary;
  final String jobType;   // fullTime | partTime | internship
  final String workMode;  // remote | hybrid | onsite
  final double matchScore; // 0.0–1.0
  final bool isSaved;
  final bool hasEasyApply;
  final List<String> skills;
  final String description;
  final List<String> matchedSkills;
  final String applyUrl;  // external job URL (Jooble/Adzuna redirect)
  final DateTime? postedAt; // parsed from the source's raw date when available

  const Job({
    required this.id,
    required this.title,
    required this.companyName,
    required this.logoLabel,
    required this.source,
    required this.postedLabel,
    required this.location,
    required this.salary,
    required this.jobType,
    required this.workMode,
    required this.matchScore,
    required this.isSaved,
    required this.hasEasyApply,
    required this.skills,
    required this.description,
    required this.matchedSkills,
    this.applyUrl = '',
    this.postedAt,
  });

  Job copyWith({
    bool? isSaved,
    double? matchScore,
    List<String>? matchedSkills,
  }) =>
      Job(
        id: id,
        title: title,
        companyName: companyName,
        logoLabel: logoLabel,
        source: source,
        postedLabel: postedLabel,
        location: location,
        salary: salary,
        jobType: jobType,
        workMode: workMode,
        matchScore: matchScore ?? this.matchScore,
        isSaved: isSaved ?? this.isSaved,
        hasEasyApply: hasEasyApply,
        skills: skills,
        description: description,
        matchedSkills: matchedSkills ?? this.matchedSkills,
        applyUrl: applyUrl,
        postedAt: postedAt,
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'title': title,
        'company_name': companyName,
        'logo_label': logoLabel,
        'source': source,
        'posted_label': postedLabel,
        'location': location,
        'salary': salary,
        'job_type': jobType,
        'work_mode': workMode,
        'match_score': matchScore,
        'has_easy_apply': hasEasyApply,
        'skills': skills,
        'description': description,
        'matched_skills': matchedSkills,
        'apply_url': applyUrl,
        'posted_at': postedAt?.toIso8601String(),
      };

  factory Job.fromJson(Map<String, dynamic> j) => Job(
        id: (j['id'] ?? '').toString(),
        title: (j['title'] ?? '').toString(),
        companyName: (j['company_name'] ?? '').toString(),
        logoLabel: (j['logo_label'] ?? '').toString(),
        source: (j['source'] ?? '').toString(),
        postedLabel: (j['posted_label'] ?? '').toString(),
        location: (j['location'] ?? '').toString(),
        salary: (j['salary'] ?? '').toString(),
        jobType: (j['job_type'] ?? 'fullTime').toString(),
        workMode: (j['work_mode'] ?? 'onsite').toString(),
        matchScore: (j['match_score'] as num?)?.toDouble() ?? 0.0,
        isSaved: false,
        hasEasyApply: j['has_easy_apply'] == true,
        skills: (j['skills'] as List?)?.map((e) => e.toString()).toList() ??
            const [],
        description: (j['description'] ?? '').toString(),
        matchedSkills:
            (j['matched_skills'] as List?)?.map((e) => e.toString()).toList() ??
                const [],
        applyUrl: (j['apply_url'] ?? '').toString(),
        postedAt: DateTime.tryParse((j['posted_at'] ?? '').toString()),
      );
}
