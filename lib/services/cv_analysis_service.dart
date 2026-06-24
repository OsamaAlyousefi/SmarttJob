import 'dart:convert';

import 'package:smart_job/services/ai_service.dart';
import 'package:smart_job/services/supabase_service.dart';

class CvAnalysisException implements Exception {
  final String message;
  CvAnalysisException(this.message);
  @override
  String toString() => 'CvAnalysisException: $message';
}

/// Runs the strict CV scoring prompt via [AiService] and persists the full
/// result into `cv_analysis` (one row per user). Also mirrors headline
/// scores onto the profiles row.
class CvAnalysisService {
  CvAnalysisService._();
  static final CvAnalysisService instance = CvAnalysisService._();

  Future<Map<String, dynamic>> analyzeAndStore({
    String? cvDataId,
    required String cvText,
    String targetRole = 'Junior Software Engineer',
  }) async {
    final prompt = _buildPrompt(cvText: cvText, targetRole: targetRole);
    final raw = await AiService.instance.generate(prompt, jsonMode: true);
    final analysis = _safeJsonDecode(raw);

    _fillMissingScores(analysis);

    final payload = <String, dynamic>{
      'overall_score': analysis['overall_score'],
      'ats_score': analysis['ats_score'],
      'match_score': analysis['match_score'],
      'keyword_score': analysis['keyword_score'],
      'analysis_details': analysis['analysis_details'] ??
          {
            // Fall back to the legacy flat shape if the model didn't nest it.
            'overall_breakdown': analysis['overall_breakdown'],
            'ats_details': analysis['ats_details'],
            'keyword_analysis': analysis['keyword_analysis'],
            'match_analysis': analysis['match_analysis'],
            'context_sentence': analysis['context_sentence'],
          },
      'issues': analysis['issues'] ?? const [],
      'suggestions': analysis['suggestions'] ?? const [],
      'missing_keywords': (analysis['missing_keywords'] as List?)
              ?.map((e) => e.toString())
              .toList() ??
          (analysis['keyword_analysis']?['missing_keywords'] as List?)
              ?.map((e) => e.toString())
              .toList() ??
          const <String>[],
      'found_keywords': (analysis['found_keywords'] as List?)
              ?.map((e) => e.toString())
              .toList() ??
          (analysis['keyword_analysis']?['found_keywords'] as List?)
              ?.map((e) => e.toString())
              .toList() ??
          const <String>[],
    };

    await SupabaseService.instance.upsertCvAnalysis(payload);

    // Mirror headline scores onto profiles (best-effort; schema-tolerant).
    final overall = analysis['overall_score'];
    final ats = analysis['ats_score'];
    await SupabaseService.instance.updateProfileCvFields(
      cvScore: overall is num ? overall : null,
      cvAtsScore: ats is num ? ats : null,
    );

    return analysis;
  }

  String _buildPrompt({
    required String cvText,
    required String targetRole,
  }) =>
      '''
You are a strict, expert CV analyst and ATS specialist. Analyze the following CV and return scores and detailed feedback. Be accurate and honest — do NOT inflate scores.

Return a JSON object with this EXACT structure:
{
  "overall_score": 0,
  "ats_score": 0,
  "match_score": 0,
  "keyword_score": 0,
  "analysis_details": {
    "overall_breakdown": {
      "ats_contribution": 0,
      "keyword_contribution": 0,
      "readability_contribution": 0,
      "completeness_contribution": 0
    },
    "ats_details": {
      "is_text_based": true,
      "has_standard_headers": true,
      "no_complex_formatting": true,
      "contact_in_body": true,
      "issues_found": [],
      "improvement_tip": ""
    },
    "keyword_analysis": {
      "total_target_keywords": 0,
      "found_count": 0,
      "advice": ""
    },
    "match_analysis": {
      "average_match": 0,
      "good_matches": 0,
      "strong_matches": 0,
      "excellent_matches": 0,
      "improvement_tip": ""
    },
    "context_sentence": ""
  },
  "issues": [
    {
      "id": 1,
      "category": "SUMMARY",
      "severity": "critical",
      "title": "",
      "description": "",
      "fix_suggestion": "",
      "score_impact": "+0 points",
      "before": "",
      "after": "",
      "missing_keywords": [],
      "present_keywords": []
    }
  ],
  "missing_keywords": [],
  "found_keywords": []
}

Output budget (CRITICAL — exceeding the token cap truncates the JSON and the app drops the whole analysis):
- Return at most 3 issues, ordered most impactful first.
- Each "before" ≤ 200 characters. Each "after" ≤ 300 characters.
- Each "description" / "fix_suggestion" ≤ 160 characters.
- Keep arrays compact — no whitespace beyond what JSON needs.

Required issue fields (MUST all be non-empty for every issue — empty fields make the UI show a blank improvement card):
- "title": short human-readable name of the problem (≤ 60 chars). Example: "Lack of quantified impact".
- "description": one sentence explaining what's wrong and why it matters.
- "fix_suggestion": one sentence telling the user what to change.
- "score_impact": realistic point gain when fixed, e.g. "+8 points" — never "+0 points".

Required top-level scores (MUST all be > 0 for any non-empty CV):
- "match_score": integer 0–100. NEVER return 0 unless the CV is completely empty. If unsure, derive from keyword coverage for the target role.
- "overall_score", "ats_score", "keyword_score": integer 0–100, all populated.

Issue rewrite rules (CRITICAL — the app uses these to apply fixes automatically):
- For category=SUMMARY: "before" = the candidate's current professional summary verbatim, "after" = a rewritten summary that fixes the issue (≤ 60 words, active voice, quantified, mentions 2+ technologies). Never invent facts — only rephrase, restructure, or quantify what's already implied. If no summary exists, write one based ONLY on the experience/education present in the CV.
- For category=SKILLS: "missing_keywords" = the specific skills the candidate should add (real technologies/tools, not fluff). Leave "before"/"after" empty for SKILLS.
- For category=EXPERIENCE: "before" = the existing description text of the weakest bullet/entry verbatim, "after" = the same content rewritten with action verbs and a quantified outcome. Never fabricate metrics, dates, or responsibilities.
- For category=PROJECTS: "before" = the existing project description verbatim, "after" = a rewrite using "Built X with Y to achieve Z" structure. Never invent functionality.
- For category=EDUCATION or FORMAT: leave "before"/"after"/"missing_keywords" empty — these are advisory only.
- "present_keywords" = high-value keywords already detected in the CV for context (used by the UI to show what's working).

Scoring criteria (follow strictly):
- OVERALL = (ATS × 0.4) + (Keywords × 0.3) + (Readability × 0.2) + (Completeness × 0.1)
- ATS (0-100): Text-based PDF? Standard headers (Experience/Education/Skills)? No tables/columns/images breaking parsers? Contact info in body text?
- KEYWORDS (0-100): Percentage of high-value keywords for the target role present in the CV.
- READABILITY (0-100): Action verbs in bullets? Concise bullets? 1-2 pages? Quantified achievements?
- COMPLETENESS (0-100): Contact, Summary, Experience, Education, Skills required. Projects = bonus.

Typical student CV: 50-70. Strong student CV: 70-85. Exceptional: 85+. Do NOT give above 85 unless the CV is genuinely excellent.

category must be one of: SUMMARY, SKILLS, EXPERIENCE, EDUCATION, PROJECTS, FORMAT.
severity must be one of: critical, important, nice_to_have.

Target role: $targetRole

IMPORTANT: The CV text below was extracted programmatically from a PDF, so section headings may appear on the same line as content or use inconsistent capitalization. DO NOT penalize the candidate for "missing sections" or "unstructured text" if the content itself is present — judge on the actual content, not on whitespace/formatting artifacts introduced by text extraction.

Return ONLY JSON — no prose, no code fences.

CV:
---
$cvText
---
''';

  /// Weaker models (e.g. llama3.1-8b) often fill `analysis_details` but
  /// leave the top-level `ats_score`/`match_score`/`keyword_score` at 0.
  /// Derive them from the nested breakdowns so the UI never shows a
  /// mathematically impossible "overall 35 / ats 0" combination.
  static void _fillMissingScores(Map<String, dynamic> analysis) {
    num? num0(dynamic v) =>
        (v is num && v > 0) ? v : null;
    num? numAny(dynamic v) =>
        (v is num) ? v : null;

    final details = (analysis['analysis_details'] as Map?) ?? const {};
    final breakdown =
        (details['overall_breakdown'] as Map?) ?? const {};
    final match = (details['match_analysis'] as Map?) ?? const {};

    // ATS: overall_breakdown.ats_contribution is ATS × 0.4
    if (num0(analysis['ats_score']) == null) {
      final c = numAny(breakdown['ats_contribution']);
      if (c != null) {
        analysis['ats_score'] = (c / 0.4).clamp(0, 100).round();
      }
    }
    // KEYWORD: keyword_contribution is KEYWORD × 0.3
    if (num0(analysis['keyword_score']) == null) {
      final c = numAny(breakdown['keyword_contribution']);
      if (c != null) {
        analysis['keyword_score'] = (c / 0.3).clamp(0, 100).round();
      }
    }
    // MATCH: prefer explicit match_analysis.average_match. If the model
    // returned 0 there too (very common for weaker models — they ignore
    // match_score entirely), derive a sensible value from the keyword
    // and ATS scores so the user doesn't see a perpetual "Match 0/100".
    // Keyword coverage is the closest deterministic signal we have for
    // role fit without running the full job-feed scoring.
    if (num0(analysis['match_score']) == null) {
      final m = numAny(match['average_match']);
      if (m != null && m > 0) {
        analysis['match_score'] = m.clamp(0, 100).round();
      } else {
        final kw = numAny(analysis['keyword_score']) ?? 0;
        final ats = numAny(analysis['ats_score']) ?? 0;
        if (kw > 0 || ats > 0) {
          // 70% keyword coverage + 30% ATS — same blend the home job
          // matcher implicitly leans on (skill overlap + parseability).
          final derived = (kw * 0.7) + (ats * 0.3);
          analysis['match_score'] =
              derived.clamp(0, 100).round();
        }
      }
    }
    // Derive overall from components if still zero.
    if (num0(analysis['overall_score']) == null) {
      final ats = numAny(analysis['ats_score']) ?? 0;
      final kw = numAny(analysis['keyword_score']) ?? 0;
      final rd = numAny(breakdown['readability_contribution']) ?? 0;
      final cp = numAny(breakdown['completeness_contribution']) ?? 0;
      final overall = (ats * 0.4) + (kw * 0.3) + rd + cp;
      if (overall > 0) {
        analysis['overall_score'] = overall.clamp(0, 100).round();
      }
    }
  }

  /// Drop the issue with [issueId] from the stored `cv_analysis.issues`
  /// list so it doesn't reappear next login. Best-effort — if the
  /// current row can't be fetched we silently no-op so applying a fix
  /// still succeeds locally.
  Future<void> resolveIssue(String issueId) async {
    try {
      final row = await SupabaseService.instance.getCvAnalysis();
      if (row == null) return;
      final issues = (row['issues'] as List?) ?? const [];
      final kept = issues.where((j) {
        if (j is! Map) return true;
        return (j['id']?.toString() ?? '') != issueId;
      }).toList();
      if (kept.length == issues.length) return; // nothing to remove

      // Preserve all other fields; only rewrite issues.
      final payload = Map<String, dynamic>.from(row);
      payload['issues'] = kept;
      payload.remove('id'); // let upsert resolve by user_id
      payload.remove('analyzed_at'); // service will bump it
      await SupabaseService.instance.upsertCvAnalysis(payload);
    } catch (e) {
      // Non-fatal — UI already removed the issue locally.
    }
  }

  static Map<String, dynamic> _safeJsonDecode(String s) {
    final t = stripJsonFences(s);
    dynamic decoded;
    try {
      decoded = jsonDecode(t);
    } on FormatException {
      // AIs occasionally hit their max-tokens cap mid-response, leaving
      // an unterminated string or open brace. Repair and retry once
      // before surfacing the failure to the caller.
      final repaired = repairTruncatedJson(t);
      decoded = jsonDecode(repaired);
    }
    if (decoded is! Map<String, dynamic>) {
      throw CvAnalysisException('AI returned non-object JSON');
    }
    return decoded;
  }
}
