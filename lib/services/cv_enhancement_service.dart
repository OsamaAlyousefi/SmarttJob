import 'dart:convert';

import 'package:smart_job/services/ai_service.dart';
import 'package:smart_job/services/supabase_service.dart';

class CvEnhancementException implements Exception {
  final String message;
  CvEnhancementException(this.message);
  @override
  String toString() => 'CvEnhancementException: $message';
}

class CvEnhancementResult {
  final String enhancedSummary;
  final List<String> enhancedSkills;
  final List<Map<String, dynamic>> enhancedExperience;
  final List<Map<String, dynamic>> enhancedEducation;
  final List<Map<String, dynamic>> enhancedProjects;
  final List<Map<String, dynamic>> changesMade;

  /// True when the AI judged the CV strong enough that it should not
  /// be rewritten. UI can surface a "no changes needed" state instead
  /// of showing a pointless diff.
  final bool noChangesNeeded;

  const CvEnhancementResult({
    required this.enhancedSummary,
    required this.enhancedSkills,
    required this.enhancedExperience,
    required this.enhancedEducation,
    required this.enhancedProjects,
    required this.changesMade,
    required this.noChangesNeeded,
  });

  factory CvEnhancementResult.fromJson(Map<String, dynamic> j) {
    List<Map<String, dynamic>> listOfMaps(dynamic v) =>
        (v as List?)
            ?.map((e) => Map<String, dynamic>.from(e as Map))
            .toList() ??
        const [];
    final changes = listOfMaps(j['changes_made']);
    return CvEnhancementResult(
      enhancedSummary: (j['enhanced_summary'] ?? '').toString(),
      enhancedSkills:
          (j['enhanced_skills'] as List?)?.map((e) => e.toString()).toList() ??
              const [],
      enhancedExperience: listOfMaps(j['enhanced_experience']),
      enhancedEducation: listOfMaps(j['enhanced_education']),
      enhancedProjects: listOfMaps(j['enhanced_projects']),
      changesMade: changes,
      noChangesNeeded: j['no_changes_needed'] == true,
    );
  }

  Map<String, dynamic> toRow() => {
        'enhanced_summary': enhancedSummary,
        'enhanced_skills': enhancedSkills,
        'enhanced_experience': enhancedExperience,
        'enhanced_education': enhancedEducation,
        'changes_made': changesMade,
      };
}

class CvEnhancementService {
  CvEnhancementService._();
  static final CvEnhancementService instance = CvEnhancementService._();

  CvEnhancementResult? _cache;
  String? _cacheKey;

  CvEnhancementResult? getCached(String cvText) {
    if (_cache != null && _cacheKey == cvText) return _cache;
    return null;
  }

  void clearCache() {
    _cache = null;
    _cacheKey = null;
  }

  Future<CvEnhancementResult> enhance({required String cvText}) async {
    final cached = getCached(cvText);
    if (cached != null) return cached;

    final prompt = '''
You are a strict, senior CV coach. Evaluate the CV section by section against these criteria, and ONLY rewrite a section if it fails one or more of them. Leave strong sections unchanged.

Criteria (a section needs rewriting if it fails ANY of these):
- SUMMARY: specific role/identity, mentions 2+ technologies, includes a quantified outcome, ≤ 60 words, active voice
- SKILLS: at least 8 skills, mixes languages + frameworks + tools, no duplicates, no fluff ("hard-working")
- EXPERIENCE: every bullet starts with an action verb (Built/Shipped/Reduced/Implemented/Led), at least one quantified metric per role, no passive voice, no generic bullets
- EDUCATION: degree + institution + year range present, GPA if above 3.3, relevant coursework only for students
- PROJECTS: each has name + tech stack + what-you-did + outcome/impact

Rules:
- Keep ALL facts exactly as given — never invent jobs, companies, dates, degrees, or metrics. If no numeric metric exists, use approximate language ("significantly", "consistently") rather than fabricating.
- If a section already passes every criterion, copy the original VERBATIM into the enhanced field and do NOT add a changes_made entry for it.
- If the CV as a whole passes every criterion, set "no_changes_needed": true and return empty changes_made.
- changes_made must list only sections you actually changed, with a crisp "reason".

Return this exact JSON shape (no prose, no code fences):
{
  "no_changes_needed": false,
  "enhanced_summary": "",
  "enhanced_skills": [],
  "enhanced_experience": [{"title":"","company":"","start_date":"","end_date":"","description":""}],
  "enhanced_education": [{"degree":"","institution":"","start_year":"","end_year":"","gpa":"","coursework":""}],
  "enhanced_projects": [{"name":"","tech_stack":"","description":""}],
  "changes_made": [
    {"section": "Summary|Skills|Experience|Education|Projects", "original": "", "enhanced": "", "reason": ""}
  ]
}

CV:
---
$cvText
---
''';

    final raw = await AiService.instance.generate(prompt, jsonMode: true);
    final decoded = jsonDecode(stripJsonFences(raw));
    if (decoded is! Map<String, dynamic>) {
      throw CvEnhancementException('AI returned non-object JSON');
    }
    final result = CvEnhancementResult.fromJson(decoded);

    // Persist alongside existing analysis row.
    try {
      await SupabaseService.instance.upsertCvAnalysis(result.toRow());
    } catch (_) {}

    _cache = result;
    _cacheKey = cvText;
    return result;
  }
}
