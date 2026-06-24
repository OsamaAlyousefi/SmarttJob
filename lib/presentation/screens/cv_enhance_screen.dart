import 'package:flutter/material.dart';
import 'package:lucide_icons/lucide_icons.dart';
import 'package:smart_job/domain/models/cv_data.dart';
import 'package:smart_job/domain/models/cv_data_json.dart';
import 'package:smart_job/navigation/app_router.dart';
import 'package:smart_job/services/cv_analysis_service.dart';
import 'package:smart_job/services/cv_enhancement_service.dart';
import 'package:smart_job/services/cv_upload_service.dart';
import 'package:smart_job/services/pdf_export_service.dart';
import 'package:smart_job/services/supabase_service.dart';
import 'package:smart_job/theme/app_colors.dart';
import 'package:smart_job/theme/tokens.dart';
import 'package:smart_job/presentation/shared/widgets/smart_job_ui.dart';

String _cvFileName(String fullName) {
  final slug = fullName.trim().isEmpty
      ? 'my'
      : fullName.trim().toLowerCase().replaceAll(RegExp(r'\s+'), '-');
  return '$slug-cv.pdf';
}

// ── Data models (move to /domain/models when you wire real data) ─────
class CVIssue {
  final String id, section, sev, title, sub, why;
  final List<String> how;
  final String? before, after;
  final List<String>? missingKeywords, presentKeywords;
  /// Estimated score-impact when this issue is fixed (in points, 0–30).
  /// Parsed from the AI's "+8 points" string. Used by the apply flow to
  /// deterministically bump the four scores instead of re-running the AI.
  final int scoreImpact;
  const CVIssue({
    required this.id,
    required this.section,
    required this.sev,
    required this.title,
    required this.sub,
    required this.why,
    required this.how,
    this.before,
    this.after,
    this.missingKeywords,
    this.presentKeywords,
    this.scoreImpact = 0,
  });
}

class CVMetric {
  final String id, name;
  final int value;
  final Color color;
  final String blurb;

  // Optional rich-detail fields, consumed by the metric bottom-sheet.
  // TODO: populate from AI analysis.
  final String? contextSentence;
  final String? atsImprovement;
  final String? targetRole;
  final int? targetJobsSampleSize;
  final int? jobsLow;
  final int? jobsMid;
  final int? jobsHigh;
  final String? improvementTip;
  final List<String>? missingKeywords;
  final List<String>? presentKeywords;

  const CVMetric({
    required this.id,
    required this.name,
    required this.value,
    required this.color,
    required this.blurb,
    this.contextSentence,
    this.atsImprovement,
    this.targetRole,
    this.targetJobsSampleSize,
    this.jobsLow,
    this.jobsMid,
    this.jobsHigh,
    this.improvementTip,
    this.missingKeywords,
    this.presentKeywords,
  });
}

// ── Screen ─────────────────────────────────────────────────────────
class CVEnhanceScreen extends StatefulWidget {
  final List<CVMetric> metrics;
  final List<CVIssue> issues;
  const CVEnhanceScreen({
    super.key,
    required this.metrics,
    required this.issues,
  });

  @override
  State<CVEnhanceScreen> createState() => _CVEnhanceScreenState();
}

class _CVEnhanceScreenState extends State<CVEnhanceScreen> {
  late List<CVMetric> _metrics = widget.metrics;
  late List<CVIssue> _issues = widget.issues;
  int? _overallScore;
  String? _analyzedAt;
  bool _loading = false;

  @override
  void initState() {
    super.initState();
    _loadFromSupabase();
  }

  /// Default load: re-uses an existing analysis row if present, only
  /// runs the AI analyzer when there is no row yet. Cheap.
  Future<void> _loadFromSupabase() async {
    return _hydrateAndLoad(forceReanalyze: false);
  }

  /// Force the AI to re-score the current CvStore and overwrite the
  /// analysis row. Called after the user applies improvements or
  /// accepts AI-enhanced content so the four metric values change.
  Future<void> _reanalyzeAndReload() async {
    return _hydrateAndLoad(forceReanalyze: true);
  }

  Future<void> _hydrateAndLoad({required bool forceReanalyze}) async {
    setState(() => _loading = true);
    try {
      await SupabaseService.instance.ensureSignedIn();

      // Hydrate CvStore from Supabase if it's still the sample.
      if (_looksLikeSample(CvStore.current)) {
        await CvStore.hydrate();
        if (mounted) setState(() {});
      }

      var row = await SupabaseService.instance.getCvAnalysis();

      final hasCv = !_looksLikeSample(CvStore.current) &&
          _plainTextFromStore().trim().isNotEmpty;
      final shouldAnalyze = hasCv && (row == null || forceReanalyze);

      if (shouldAnalyze) {
        try {
          await CvAnalysisService.instance
              .analyzeAndStore(cvText: _plainTextFromStore());
          row = await SupabaseService.instance.getCvAnalysis();
        } catch (e) {
          // Only surface analysis failures when the user explicitly
          // asked for a fresh analysis (pull-to-refresh / Apply fix).
          // Auto-runs on login should fail quietly — a transient AI
          // error shouldn't slap a black snackbar on the home screen.
          debugPrint('[CvEnhance] analysis failed: $e');
          if (mounted && forceReanalyze) {
            ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(content: Text('Analysis failed: $e')));
          }
        }
      }

      if (row == null) return;

      final metrics = _metricsFromRow(row);
      final issues = _issuesFromRow(row);
      final ts = row['analyzed_at'] as String?;
      final overall = (row['overall_score'] as num?)?.round();

      if (!mounted) return;
      setState(() {
        if (metrics.isNotEmpty) _metrics = metrics;
        _issues = issues;
        _overallScore = overall;
        _analyzedAt = ts;
      });
    } catch (_) {
      // Silent — fall back to mock data so the screen is never blank.
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  static bool _looksLikeSample(CvData d) =>
      d.firstName == CvData.sample.firstName &&
      d.lastName == CvData.sample.lastName &&
      d.email == CvData.sample.email;

  static String _plainTextFromStore() {
    final d = CvStore.current;
    final b = StringBuffer();
    b.writeln(d.fullName);
    final contact = [d.email, d.phone, d.linkedIn, d.githubPortfolio]
        .where((s) => s.isNotEmpty)
        .join(' · ');
    if (contact.isNotEmpty) b.writeln(contact);
    if (d.professionalSummary.isNotEmpty) {
      b.writeln('\nSummary\n${d.professionalSummary}');
    }
    if (d.experience.isNotEmpty) {
      b.writeln('\nExperience');
      for (final e in d.experience) {
        b.writeln(
            '- ${e.jobTitle} · ${e.companyName} (${e.startDate} — ${e.isPresent ? 'Present' : e.endDate})');
        if (e.description.isNotEmpty) b.writeln('  ${e.description}');
      }
    }
    if (d.education.isNotEmpty) {
      b.writeln('\nEducation');
      for (final e in d.education) {
        b.writeln(
            '- ${e.degree} · ${e.institution} (${e.startYear} — ${e.endYear})');
        if (e.gpa.isNotEmpty) b.writeln('  GPA: ${e.gpa}');
      }
    }
    if (d.skills.isNotEmpty) b.writeln('\nSkills\n${d.skills.join(', ')}');
    if (d.projects.isNotEmpty) {
      b.writeln('\nProjects');
      for (final p in d.projects) {
        b.writeln('- ${p.name} · ${p.techStack}\n  ${p.description}');
      }
    }
    return b.toString();
  }

  List<CVMetric> _metricsFromRow(Map<String, dynamic> row) {
    final details = (row['analysis_details'] as Map?) ?? const {};
    final match = (details['match_analysis'] as Map?) ?? const {};
    final ats = (details['ats_details'] as Map?) ?? const {};

    int n(dynamic v) => (v is num) ? v.round() : 0;

    final overall = n(row['overall_score']);
    final atsScore = n(row['ats_score']);
    final matchScore = n(row['match_score']);
    final keywordScore = n(row['keyword_score']);

    Color scoreColor(int s) {
      if (s >= 80) return const Color(0xFF3D8E53);
      if (s >= 60) return const Color(0xFF0A8379);
      if (s >= 40) return const Color(0xFFCA8A10);
      return const Color(0xFFCB473F);
    }

    return [
      CVMetric(
        id: 'overall',
        name: 'Overall',
        value: overall,
        color: scoreColor(overall),
        blurb: 'Your composite CV score.',
        contextSentence: (details['context_sentence'] as String?) ?? '',
      ),
      CVMetric(
        id: 'ats',
        name: 'ATS',
        value: atsScore,
        color: scoreColor(atsScore),
        blurb: 'How well a parser can read your CV.',
        atsImprovement: (ats['improvement_tip'] as String?) ?? '',
      ),
      CVMetric(
        id: 'match',
        name: 'Match',
        value: matchScore,
        color: scoreColor(matchScore),
        blurb: 'Average match against your target roles.',
        improvementTip: (match['improvement_tip'] as String?) ?? '',
        jobsLow: (match['good_matches'] as num?)?.toInt(),
        jobsMid: (match['strong_matches'] as num?)?.toInt(),
        jobsHigh: (match['excellent_matches'] as num?)?.toInt(),
      ),
      CVMetric(
        id: 'keywords',
        name: 'Keywords',
        value: keywordScore,
        color: scoreColor(keywordScore),
        blurb: 'High-value keyword coverage.',
        missingKeywords:
            (row['missing_keywords'] as List?)?.map((e) => e.toString()).toList(),
        presentKeywords:
            (row['found_keywords'] as List?)?.map((e) => e.toString()).toList(),
      ),
    ];
  }

  List<CVIssue> _issuesFromRow(Map<String, dynamic> row) {
    final raw = row['issues'];
    if (raw is! List) return const [];
    final sevOrder = {'critical': 0, 'important': 1, 'nice_to_have': 2};
    List<String>? strList(dynamic v) => (v as List?)
        ?.map((e) => e.toString())
        .where((s) => s.isNotEmpty)
        .toList();
    int parseImpact(dynamic v, String sev) {
      // The AI returns "+8 points" or "8" or sometimes a plain int. Pull
      // the first number out and clamp into a believable range. If the
      // model omits it, fall back to a default per severity so apply
      // still moves the scores.
      if (v is num) return v.round().clamp(0, 30);
      final s = v?.toString() ?? '';
      final m = RegExp(r'-?\d+').firstMatch(s);
      final n = m == null ? null : int.tryParse(m.group(0)!);
      if (n != null) return n.clamp(0, 30);
      return sev == 'critical' ? 10 : (sev == 'important' ? 6 : 3);
    }
    // Sensible per-section fallbacks for when the AI omits title/
    // description (cheaper/weaker models drop these under token pressure
    // even though we tell them not to). An empty card is worse than a
    // generic-but-readable one.
    String defaultTitle(String section) {
      switch (section.toUpperCase()) {
        case 'SUMMARY':
          return 'Strengthen your professional summary';
        case 'SKILLS':
          return 'Add high-value skills';
        case 'EXPERIENCE':
          return 'Improve your experience bullets';
        case 'EDUCATION':
          return 'Round out your education entry';
        case 'PROJECTS':
          return 'Tighten a project description';
        case 'FORMAT':
          return 'Fix a formatting issue';
        default:
          return 'Improve this section';
      }
    }
    String defaultDescription(String section) {
      switch (section.toUpperCase()) {
        case 'SUMMARY':
          return 'Recruiters skim summaries first — quantify impact and name the role you want.';
        case 'SKILLS':
          return 'A short skills list signals "junior" to ATS and recruiters; aim for 8+ relevant ones.';
        case 'EXPERIENCE':
          return 'Each bullet should start with an action verb and end with a measurable outcome.';
        case 'EDUCATION':
          return 'Include degree, institution, and graduation year so recruiters can verify quickly.';
        case 'PROJECTS':
          return 'Use "Built X with Y to achieve Z" so the impact is obvious in three seconds.';
        case 'FORMAT':
          return 'Layout choices like tables or columns can break ATS parsers.';
        default:
          return 'This section can be sharper.';
      }
    }
    String defaultHow(String section) {
      switch (section.toUpperCase()) {
        case 'SUMMARY':
          return 'Rewrite to ≤ 60 words, name your target role, and include one quantified result.';
        case 'SKILLS':
          return 'Add the missing keywords listed below to your Skills section.';
        case 'EXPERIENCE':
          return 'Edit the bullet to start with a verb (Built / Shipped / Reduced) and add a number.';
        case 'EDUCATION':
          return 'Add any missing field — degree, institution, year range, GPA if ≥ 3.3.';
        case 'PROJECTS':
          return 'Restructure as "Built X with Y to achieve Z" with concrete numbers.';
        case 'FORMAT':
          return 'Switch to a single-column, text-based layout with standard section headers.';
        default:
          return 'Edit this section using the suggestion above.';
      }
    }
    final items = raw.map((j) {
      final m = Map<String, dynamic>.from(j as Map);
      final sev = (m['severity'] ?? 'nice_to_have').toString();
      final section = (m['category'] ?? 'GENERAL').toString();
      final before = (m['before'] ?? '').toString();
      final after = (m['after'] ?? '').toString();
      var title = (m['title'] ?? '').toString().trim();
      if (title.isEmpty) title = defaultTitle(section);
      var description = (m['description'] ?? '').toString().trim();
      if (description.isEmpty) description = defaultDescription(section);
      var fix = (m['fix_suggestion'] ?? '').toString().trim();
      if (fix.isEmpty) fix = defaultHow(section);
      return CVIssue(
        id: (m['id'] ?? 0).toString(),
        section: section,
        sev: sev == 'critical'
            ? 'high'
            : sev == 'important'
                ? 'med'
                : 'low',
        title: title,
        sub: description,
        why: description,
        how: [fix],
        before: before.isEmpty ? null : before,
        after: after.isEmpty ? null : after,
        missingKeywords: strList(m['missing_keywords']),
        presentKeywords: strList(m['present_keywords']),
        scoreImpact: parseImpact(m['score_impact'], sev),
      );
    }).toList();
    items.sort((a, b) =>
        (sevOrder[a.sev == 'high' ? 'critical' : a.sev == 'med' ? 'important' : 'nice_to_have'] ?? 2)
            .compareTo(sevOrder[b.sev == 'high' ? 'critical' : b.sev == 'med' ? 'important' : 'nice_to_have'] ?? 2));
    return items;
  }

  void _openViewer(BuildContext ctx, String initialTab) {
    Navigator.of(ctx).push(MaterialPageRoute(
      fullscreenDialog: true,
      builder: (_) => CVFullscreenViewer(initialTab: initialTab),
    ));
  }

  void _openIssueSheet(BuildContext ctx, CVIssue it) {
    showModalBottomSheet(
      context: ctx,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => _SheetShell(
        child: _IssueDetailContent(
          issue: it,
          onApply: () => _applyFix(it),
        ),
      ),
    );
  }

  /// Apply a fix to CvStore + persist to Supabase, then deterministically
  /// bump the four scores by the issue's `scoreImpact` instead of asking
  /// the AI to re-score (which used to cause Match scores to ping-pong
  /// from 60 → 0 between runs). The user can pull-to-refresh for a
  /// fresh full AI analysis when they want one.
  Future<void> _applyFix(CVIssue it) async {
    final current = CvStore.current;
    final messenger = ScaffoldMessenger.of(context);
    CvData updated = current;
    String? appliedSummary;

    final section = it.section.toUpperCase();
    final after = it.after?.trim() ?? '';
    final before = it.before?.trim() ?? '';

    if (section.contains('SUMMARY') && after.isNotEmpty) {
      updated = current.copyWith(professionalSummary: after);
      appliedSummary = 'Summary rewritten';
    } else if (section.contains('SKILL')) {
      final missing = (it.missingKeywords ?? const [])
          .map((s) => s.trim())
          .where((s) => s.isNotEmpty)
          .toList();
      if (missing.isNotEmpty) {
        final lowerExisting =
            current.skills.map((s) => s.toLowerCase()).toSet();
        final toAdd =
            missing.where((s) => !lowerExisting.contains(s.toLowerCase()));
        final merged = [...current.skills, ...toAdd];
        updated = current.copyWith(skills: merged);
        appliedSummary =
            'Added ${toAdd.length} skill${toAdd.length == 1 ? '' : 's'}';
      }
    } else if (section.contains('EXPERIENCE') && after.isNotEmpty) {
      final list = [...current.experience];
      int idx = -1;
      if (before.isNotEmpty) {
        idx = list.indexWhere((e) => e.description.trim() == before);
      }
      if (idx == -1) {
        idx = list.indexWhere((e) => e.description.trim().isNotEmpty);
      }
      if (idx == -1 && list.isNotEmpty) idx = 0;
      if (idx != -1) {
        list[idx] = list[idx].copyWith(description: after);
        updated = current.copyWith(experience: list);
        appliedSummary = 'Experience bullet rewritten';
      }
    } else if (section.contains('PROJECT') && after.isNotEmpty) {
      final list = [...current.projects];
      int idx = -1;
      if (before.isNotEmpty) {
        idx = list.indexWhere((p) => p.description.trim() == before);
      }
      if (idx == -1) {
        idx = list.indexWhere((p) => p.description.trim().isNotEmpty);
      }
      if (idx == -1 && list.isNotEmpty) idx = 0;
      if (idx != -1) {
        list[idx] = list[idx].copyWith(description: after);
        updated = current.copyWith(projects: list);
        appliedSummary = 'Project description rewritten';
      }
    }

    final didChange = !identical(updated, current);
    var saveFailed = false;

    if (didChange) {
      try {
        await SupabaseService.instance.upsertCvData(updated.toRow());
      } catch (e) {
        saveFailed = true;
        debugPrint('[CvEnhance] upsertCvData failed: $e');
      }
      // Bumps revision so AppShell rescues the job feed against the
      // updated CV. Does NOT trigger re-analysis here.
      CvStore.update(updated);
    }

    // Bump the four metric scores locally and persist them alongside
    // the issue removal. The score_impact value comes straight from the
    // AI's own estimate of how much fixing this issue is worth.
    final delta = didChange ? it.scoreImpact : 0;
    final newMetrics =
        _bumpMetrics(_metrics, section: section, delta: delta);
    final newOverall = newMetrics
        .firstWhere((m) => m.id == 'overall', orElse: () => _metrics.first)
        .value;

    // ignore: discarded_futures
    _persistAppliedFix(it.id, section: section, delta: delta);

    if (!mounted) return;
    setState(() {
      _metrics = newMetrics;
      _overallScore = newOverall;
      _issues = _issues.where((x) => x.id != it.id).toList();
    });

    final msg = saveFailed
        ? 'Could not save CV changes — check your connection.'
        : didChange
            ? '$appliedSummary (+$delta points)'
            : 'Marked resolved — manual edit needed for this one.';
    messenger.showSnackBar(SnackBar(content: Text(msg)));
  }

  /// Apply [delta] to the metrics most affected by [section]:
  ///   SUMMARY  → Overall + Match
  ///   SKILLS   → Overall + Keywords + Match
  ///   EXPERIENCE / PROJECTS → Overall + Match
  ///   FORMAT / EDUCATION → Overall + ATS
  ///   anything else → Overall only
  /// Each metric is clamped to 0..100. Re-uses the same scoreColor curve
  /// as the load path so the badge tint stays in sync with the value.
  static List<CVMetric> _bumpMetrics(
    List<CVMetric> metrics, {
    required String section,
    required int delta,
  }) {
    if (delta == 0) return metrics;
    Color scoreColor(int s) {
      if (s >= 80) return const Color(0xFF3D8E53);
      if (s >= 60) return const Color(0xFF0A8379);
      if (s >= 40) return const Color(0xFFCA8A10);
      return const Color(0xFFCB473F);
    }
    final affects = <String>{'overall'};
    if (section.contains('SUMMARY') ||
        section.contains('EXPERIENCE') ||
        section.contains('PROJECT')) {
      affects.add('match');
    }
    if (section.contains('SKILL')) {
      affects.addAll(const ['keywords', 'match']);
    }
    if (section.contains('FORMAT') || section.contains('EDUCATION')) {
      affects.add('ats');
    }
    return metrics.map((m) {
      if (!affects.contains(m.id)) return m;
      final next = (m.value + delta).clamp(0, 100);
      return CVMetric(
        id: m.id,
        name: m.name,
        value: next,
        color: scoreColor(next),
        blurb: m.blurb,
        contextSentence: m.contextSentence,
        atsImprovement: m.atsImprovement,
        targetRole: m.targetRole,
        targetJobsSampleSize: m.targetJobsSampleSize,
        jobsLow: m.jobsLow,
        jobsMid: m.jobsMid,
        jobsHigh: m.jobsHigh,
        improvementTip: m.improvementTip,
        missingKeywords: m.missingKeywords,
        presentKeywords: m.presentKeywords,
      );
    }).toList();
  }

  /// Persist the applied fix to Supabase: drop the resolved issue from
  /// `cv_analysis.issues` AND raise the four scores by `delta` so they
  /// survive a relogin. Best-effort — failure logs and no-ops; the
  /// local state has already been updated.
  Future<void> _persistAppliedFix(
    String issueId, {
    required String section,
    required int delta,
  }) async {
    try {
      final row = await SupabaseService.instance.getCvAnalysis();
      if (row == null) return;
      final payload = Map<String, dynamic>.from(row);

      // Remove the resolved issue.
      final issues = (payload['issues'] as List?) ?? const [];
      payload['issues'] = issues.where((j) {
        if (j is! Map) return true;
        return (j['id']?.toString() ?? '') != issueId;
      }).toList();

      if (delta > 0) {
        int bump(dynamic v) {
          final n = (v is num) ? v.round() : 0;
          return (n + delta).clamp(0, 100);
        }
        // Same affects-mapping as _bumpMetrics, kept inline so we don't
        // need to round-trip through CVMetric just to mirror to Supabase.
        payload['overall_score'] = bump(payload['overall_score']);
        if (section.contains('SUMMARY') ||
            section.contains('EXPERIENCE') ||
            section.contains('PROJECT')) {
          payload['match_score'] = bump(payload['match_score']);
        }
        if (section.contains('SKILL')) {
          payload['keyword_score'] = bump(payload['keyword_score']);
          payload['match_score'] = bump(payload['match_score']);
        }
        if (section.contains('FORMAT') || section.contains('EDUCATION')) {
          payload['ats_score'] = bump(payload['ats_score']);
        }
      }

      payload.remove('id');
      payload.remove('analyzed_at');
      await SupabaseService.instance.upsertCvAnalysis(payload);
    } catch (e) {
      debugPrint('[CvEnhance] _persistAppliedFix failed: $e');
    }
  }

  void _openMetricSheet(BuildContext ctx, CVMetric m) {
    showModalBottomSheet(
      context: ctx,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => _SheetShell(child: _MetricDetailContent(metric: m)),
    );
  }

  @override
  Widget build(BuildContext context) {
    final txt = Theme.of(context).textTheme;
    final subtitle = _analyzedAt == null
        ? (_loading ? 'Analyzing…' : 'Tap a CV card to view details.')
        : 'Analyzed ${_formatTs(_analyzedAt!)}';
    return Scaffold(
      body: SmartJobBackground(
        child: SafeArea(
          child: RefreshIndicator(
            onRefresh: _reanalyzeAndReload,
            child: ListView(
              padding: const EdgeInsets.fromLTRB(18, 16, 18, 80),
              children: [
                Text('Your CV', style: txt.headlineSmall),
                const SizedBox(height: 4),
                Text(subtitle, style: txt.bodySmall),
                const SizedBox(height: 16),
                SmartJobPanel(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      _CVPreviewCard(
                        onTap: () => _openViewer(context, 'original'),
                        issuesCount: _issues.length,
                      ),
                      const SizedBox(height: 14),
                      _HeroScoreRow(
                        overallScore: _overallScore,
                        issueCount: _issues.length,
                      ),
                      const SizedBox(height: 12),
                      SmartJobPrimaryButton(
                        label: 'Auto-enhance (2 min)',
                        onTap: () => _openViewer(context, 'enhanced'),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 20),
                const _SectionHead(
                    title: 'What we analyzed', meta: 'TAP ANY CARD'),
                const SizedBox(height: 10),
                _MetricGrid(
                  metrics: _metrics,
                  onTap: (m) => _openMetricSheet(context, m),
                ),
                const SizedBox(height: 14),
                const _InsightPill(),
                const SizedBox(height: 20),
                _SectionHead(
                    title: 'Improvements · ${_issues.length}',
                    meta: 'SORTED BY IMPACT'),
                const SizedBox(height: 10),
                ..._issues.map((it) => Padding(
                      padding: const EdgeInsets.only(bottom: 10),
                      child: _IssueCard(
                        issue: it,
                        onTap: () => _openIssueSheet(context, it),
                      ),
                    )),
              ],
            ),
          ),
        ),
      ),
    );
  }

  static String _formatTs(String iso) {
    try {
      final dt = DateTime.parse(iso).toLocal();
      return '${dt.year}-${dt.month.toString().padLeft(2, '0')}-${dt.day.toString().padLeft(2, '0')}';
    } catch (_) {
      return iso;
    }
  }
}

// ── Hero score row (ring + copy) ────────────────────────────────────
class _HeroScoreRow extends StatelessWidget {
  final int? overallScore;
  final int issueCount;
  const _HeroScoreRow({this.overallScore, this.issueCount = 0});

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final txt = Theme.of(context).textTheme;
    final hasScore = overallScore != null;
    final score = overallScore ?? 0;
    final tagline = !hasScore
        ? 'Run an analysis to see your CV score'
        : score >= 80
            ? 'Strong CV — polish a few details'
            : score >= 60
                ? 'Good foundation — fixable gaps'
                : 'Lots of room to grow';
    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        SizedBox(
          width: 84,
          height: 84,
          child: Stack(
            alignment: Alignment.center,
            children: [
              CustomPaint(
                size: const Size(84, 84),
                painter: _ScoreRingPainter(
                    progress: hasScore ? score / 100.0 : 0,
                    color: cs.primary,
                    trackColor: cs.outlineVariant,
                    stroke: 6),
              ),
              Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Text(hasScore ? '$score' : '—',
                      style: txt.headlineSmall?.copyWith(
                          fontWeight: FontWeight.w800, color: cs.primary)),
                  Text('/ 100',
                      style: txt.labelSmall
                          ?.copyWith(color: cs.onSurfaceVariant)),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(width: 14),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(tagline, style: txt.titleMedium),
              const SizedBox(height: 4),
              if (hasScore)
                Text.rich(
                  TextSpan(
                    style: txt.bodySmall,
                    children: [
                      const TextSpan(text: 'We found '),
                      TextSpan(
                          text:
                              '$issueCount improvement${issueCount == 1 ? '' : 's'}',
                          style:
                              const TextStyle(fontWeight: FontWeight.w700)),
                      const TextSpan(
                          text:
                              '. Applying the top ones will significantly lift your match scores.'),
                    ],
                  ),
                ),
            ],
          ),
        ),
      ],
    );
  }
}

// ── Live CV thumbnail card ──────────────────────────────────────────
class _CVPreviewCard extends StatelessWidget {
  final VoidCallback onTap;
  final int issuesCount;
  const _CVPreviewCard({required this.onTap, this.issuesCount = 0});

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final txt = Theme.of(context).textTheme;
    final tokens = Theme.of(context).extension<SmartJobTokens>()!;
    return Material(
      color: cs.surfaceContainer,
      borderRadius: BorderRadius.circular(14),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(14),
        child: Ink(
          decoration: BoxDecoration(
            color: cs.surfaceContainer,
            border: Border.all(color: cs.outline),
            borderRadius: BorderRadius.circular(14),
          ),
          padding: const EdgeInsets.all(12),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              _CVThumbnail(issuesCount: issuesCount),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(_cvFileName(CvStore.current.fullName),
                        style: txt.titleSmall,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis),
                    const SizedBox(height: 4),
                    Text('Live preview',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: txt.bodySmall),
                    const SizedBox(height: 2),
                    Text(
                        '$issuesCount issue${issuesCount == 1 ? '' : 's'} highlighted on CV',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: txt.labelMedium?.copyWith(
                            color: tokens.sevHighFg,
                            fontWeight: FontWeight.w700)),
                    const SizedBox(height: 4),
                    Row(children: [
                      Icon(LucideIcons.chevronRight,
                          size: 12, color: cs.primary),
                      const SizedBox(width: 5),
                      Flexible(
                        child: Text('Tap to view full CV',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: txt.labelMedium
                                ?.copyWith(color: cs.primary)),
                      ),
                    ]),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _CVThumbnail extends StatelessWidget {
  final int issuesCount;
  const _CVThumbnail({this.issuesCount = 0});

  @override
  Widget build(BuildContext context) {
    return Stack(
      clipBehavior: Clip.none,
      children: [
        Container(
          width: 86,
          height: 120,
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: Colors.black.withOpacity(0.05)),
            boxShadow: [
              BoxShadow(
                color: AppColors.midnight.withOpacity(0.12),
                blurRadius: 14,
                offset: const Offset(0, 4),
              ),
            ],
          ),
          padding: const EdgeInsets.fromLTRB(7, 8, 7, 8),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _bar(width: 0.6, color: AppColors.midnight, height: 10),
              const SizedBox(height: 4),
              _bar(width: 0.85, color: const Color(0xFFC7CDD6), height: 4),
              const SizedBox(height: 5),
              _section(),
              _bar(width: 0.9, color: const Color(0xFFDFE3EA)),
              _bar(width: 0.75, color: const Color(0xFFDFE3EA)),
              _bar(width: 0.6, color: const Color(0xFFDFE3EA)),
              const SizedBox(height: 5),
              _section(),
              _bar(width: 0.9, color: const Color(0xFFDFE3EA)),
              _bar(width: 0.5, color: const Color(0xFFDFE3EA)),
            ],
          ),
        ),
        Positioned(
          top: 26, left: 7, right: 7,
          child: _HighlightBox(color: AppColors.coral, height: 14),
        ),
        Positioned(
          top: 68, left: 7, right: 42,
          child: _HighlightBox(color: AppColors.warning, height: 10),
        ),
        if (issuesCount > 0)
          Positioned(
            bottom: -6, right: -6,
            child: Container(
              width: 22,
              height: 22,
              decoration: BoxDecoration(
                color: AppColors.coral,
                borderRadius: BorderRadius.circular(11),
                boxShadow: [
                  BoxShadow(
                    color: AppColors.coral.withOpacity(0.45),
                    blurRadius: 6,
                    offset: const Offset(0, 2),
                  ),
                ],
              ),
              alignment: Alignment.center,
              child: Text(issuesCount > 99 ? '99+' : '$issuesCount',
                  style: const TextStyle(
                      color: Colors.white,
                      fontSize: 10,
                      fontWeight: FontWeight.w800)),
            ),
          ),
      ],
    );
  }

  Widget _bar(
          {required double width,
          required Color color,
          double height = 2.5}) =>
      Padding(
        padding: const EdgeInsets.symmetric(vertical: 1.5),
        child: FractionallySizedBox(
          alignment: Alignment.centerLeft,
          widthFactor: width,
          child: Container(
            height: height,
            decoration:
                BoxDecoration(color: color, borderRadius: BorderRadius.circular(2)),
          ),
        ),
      );

  Widget _section() => Padding(
        padding: const EdgeInsets.only(bottom: 3),
        child: FractionallySizedBox(
          alignment: Alignment.centerLeft,
          widthFactor: 0.35,
          child: Container(
            height: 5,
            decoration: BoxDecoration(
              color: AppColors.midnight.withOpacity(0.85),
              borderRadius: BorderRadius.circular(1),
            ),
          ),
        ),
      );
}

class _HighlightBox extends StatelessWidget {
  final Color color;
  final double height;
  const _HighlightBox({required this.color, required this.height});

  @override
  Widget build(BuildContext context) {
    return Container(
      height: height,
      decoration: BoxDecoration(
        border: Border.all(color: color, width: 1.5),
        borderRadius: BorderRadius.circular(5),
        color: color.withOpacity(0.12),
      ),
    );
  }
}

// ── Metric grid ─────────────────────────────────────────────────────
class _MetricGrid extends StatelessWidget {
  final List<CVMetric> metrics;
  final void Function(CVMetric) onTap;
  const _MetricGrid({required this.metrics, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final txt = Theme.of(context).textTheme;
    return LayoutBuilder(
      builder: (context, constraints) {
        const spacing = 10.0;
        final cardWidth = (constraints.maxWidth - spacing) / 2;
        return Wrap(
          spacing: spacing,
          runSpacing: spacing,
          children: metrics
              .map((m) => SizedBox(
                    width: cardWidth,
                    child: Material(
                      color: cs.surface,
                      borderRadius: BorderRadius.circular(14),
                      child: InkWell(
                        onTap: () => onTap(m),
                        borderRadius: BorderRadius.circular(14),
                        child: Ink(
                          decoration: BoxDecoration(
                            color: cs.surface,
                            border: Border.all(color: cs.outline),
                            borderRadius: BorderRadius.circular(14),
                          ),
                          padding: const EdgeInsets.all(14),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                mainAxisAlignment:
                                    MainAxisAlignment.spaceBetween,
                                children: [
                                  Expanded(
                                    child: Text(m.name.toUpperCase(),
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: txt.labelSmall?.copyWith(
                                            color: cs.onSurfaceVariant,
                                            letterSpacing: 0.4)),
                                  ),
                                  Icon(LucideIcons.info,
                                      size: 14, color: cs.onSurfaceVariant),
                                ],
                              ),
                              const SizedBox(height: 6),
                              Text.rich(TextSpan(children: [
                                TextSpan(
                                  text: '${m.value}',
                                  style: txt.headlineSmall?.copyWith(
                                      color: m.color,
                                      fontWeight: FontWeight.w800),
                                ),
                                TextSpan(
                                  text: ' / 100',
                                  style: txt.labelMedium
                                      ?.copyWith(color: cs.onSurfaceVariant),
                                ),
                              ])),
                              const SizedBox(height: 10),
                              Container(
                                height: 6,
                                decoration: BoxDecoration(
                                  color: cs.surfaceContainerHighest,
                                  borderRadius: BorderRadius.circular(999),
                                ),
                                child: FractionallySizedBox(
                                  alignment: Alignment.centerLeft,
                                  widthFactor: m.value / 100,
                                  child: Container(
                                    decoration: BoxDecoration(
                                      color: m.color,
                                      borderRadius:
                                          BorderRadius.circular(999),
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ))
              .toList(),
        );
      },
    );
  }
}

// ── Insight pill ────────────────────────────────────────────────────
class _InsightPill extends StatelessWidget {
  const _InsightPill();

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final txt = Theme.of(context).textTheme;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: cs.primaryContainer,
        border: Border.all(color: cs.primary.withOpacity(0.25)),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Row(
        children: [
          Icon(LucideIcons.sparkles, size: 16, color: cs.primary),
          const SizedBox(width: 8),
          Expanded(
            child: Text.rich(TextSpan(
              style: txt.bodySmall?.copyWith(color: cs.primary),
              children: const [
                TextSpan(text: 'Fixing '),
                TextSpan(
                    text: 'Summary',
                    style: TextStyle(fontWeight: FontWeight.w700)),
                TextSpan(text: ' + '),
                TextSpan(
                    text: 'Skills',
                    style: TextStyle(fontWeight: FontWeight.w700)),
                TextSpan(text: ' raises your Match from 54 → ~74.'),
              ],
            )),
          ),
        ],
      ),
    );
  }
}

// ── Issue card ──────────────────────────────────────────────────────
class _IssueCard extends StatelessWidget {
  final CVIssue issue;
  final VoidCallback onTap;
  const _IssueCard({required this.issue, required this.onTap});

  ({Color fg, Color bg}) _sev(SmartJobTokens t) {
    switch (issue.sev) {
      case 'high':
        return (fg: t.sevHighFg, bg: t.sevHighBg);
      case 'med':
        return (fg: t.sevMedFg, bg: t.sevMedBg);
      default:
        return (fg: t.sevLowFg, bg: t.sevLowBg);
    }
  }

  String get _sevLabel => issue.sev == 'high'
      ? 'High impact'
      : issue.sev == 'med'
          ? 'Medium'
          : 'Nice to have';

  IconData get _sevIcon => issue.sev == 'high'
      ? LucideIcons.sparkles
      : issue.sev == 'med'
          ? LucideIcons.info
          : LucideIcons.check;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final txt = Theme.of(context).textTheme;
    final tokens = Theme.of(context).extension<SmartJobTokens>()!;
    final sev = _sev(tokens);
    return Material(
      color: cs.surface,
      borderRadius: BorderRadius.circular(14),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(14),
        child: Ink(
          decoration: BoxDecoration(
            color: cs.surface,
            border: Border.all(color: cs.outline),
            borderRadius: BorderRadius.circular(14),
          ),
          padding: const EdgeInsets.all(14),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 38,
                height: 38,
                decoration: BoxDecoration(
                  color: sev.bg,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Icon(_sevIcon, size: 18, color: sev.fg),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(children: [
                      Flexible(
                        child: Text(issue.section.toUpperCase(),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: txt.labelSmall?.copyWith(
                                color: cs.onSurfaceVariant,
                                letterSpacing: 0.4)),
                      ),
                      const SizedBox(width: 8),
                      Flexible(
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 8, vertical: 2),
                          decoration: BoxDecoration(
                            color: sev.bg,
                            borderRadius: BorderRadius.circular(6),
                          ),
                          child: Text(_sevLabel,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: txt.labelSmall?.copyWith(
                                  color: sev.fg,
                                  fontWeight: FontWeight.w700)),
                        ),
                      ),
                    ]),
                    const SizedBox(height: 4),
                    Text(issue.title, style: txt.titleMedium),
                    const SizedBox(height: 2),
                    Text(issue.sub, style: txt.bodySmall),
                    const SizedBox(height: 8),
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 10, vertical: 5),
                      decoration: BoxDecoration(
                        color: cs.primaryContainer,
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(LucideIcons.sparkles,
                              size: 12, color: cs.primary),
                          const SizedBox(width: 6),
                          Text('Why & how to fix',
                              style: txt.labelMedium?.copyWith(
                                  color: cs.primary,
                                  fontWeight: FontWeight.w700)),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// ── Section heading ────────────────────────────────────────────────
class _SectionHead extends StatelessWidget {
  final String title, meta;
  const _SectionHead({required this.title, required this.meta});

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final txt = Theme.of(context).textTheme;
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        Flexible(
          child: Text(title,
              style: txt.titleMedium,
              maxLines: 1,
              overflow: TextOverflow.ellipsis),
        ),
        const SizedBox(width: 8),
        Flexible(
          child: Text(meta,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: txt.labelSmall?.copyWith(
                  color: cs.onSurfaceVariant, letterSpacing: 0.6)),
        ),
      ],
    );
  }
}

// ── Bottom sheet shell + contents ──────────────────────────────────
class _SheetShell extends StatelessWidget {
  final Widget child;
  const _SheetShell({required this.child});

  @override
  Widget build(BuildContext context) {
    return DraggableScrollableSheet(
      initialChildSize: 0.75,
      maxChildSize: 0.92,
      minChildSize: 0.4,
      expand: false,
      builder: (ctx, scrollController) {
        final cs = Theme.of(ctx).colorScheme;
        return Container(
          padding: const EdgeInsets.fromLTRB(20, 14, 20, 18),
          decoration: BoxDecoration(
            color: cs.surface,
            borderRadius:
                const BorderRadius.vertical(top: Radius.circular(20)),
            border: Border.all(color: cs.outline),
          ),
          child: Column(
            children: [
              Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: cs.outlineVariant,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
              const SizedBox(height: 14),
              Expanded(
                child: SingleChildScrollView(
                    controller: scrollController, child: child),
              ),
            ],
          ),
        );
      },
    );
  }
}

class _MetricDetailContent extends StatelessWidget {
  final CVMetric metric;
  const _MetricDetailContent({required this.metric});

  @override
  Widget build(BuildContext context) {
    final txt = Theme.of(context).textTheme;
    Widget body;
    String title;
    switch (metric.id) {
      case 'overall':
        title = 'Overall CV score';
        body = _OverallDetail(metric: metric);
        break;
      case 'ats':
        title = 'What is an ATS score?';
        body = _AtsDetail(metric: metric);
        break;
      case 'match':
        title = 'Match for your target roles';
        body = _MatchDetail(metric: metric);
        break;
      case 'keywords':
        title = 'Keyword coverage';
        body = _KeywordsDetail(metric: metric);
        break;
      default:
        title = metric.name;
        body = Text(metric.blurb, style: txt.bodyMedium);
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(title, style: txt.titleLarge),
        const SizedBox(height: 10),
        DefaultTextStyle(
            style: txt.bodyMedium ?? const TextStyle(), child: body),
        const SizedBox(height: 16),
        SmartJobOutlineButton(
          label: 'Got it',
          onTap: () => Navigator.of(context).pop(),
        ),
      ],
    );
  }
}

class _OverallDetail extends StatelessWidget {
  final CVMetric metric;
  const _OverallDetail({required this.metric});

  @override
  Widget build(BuildContext context) {
    final txt = Theme.of(context).textTheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'A single number that combines everything the analyzer checks:',
          style: txt.bodyMedium,
        ),
        const SizedBox(height: 12),
        _Block(
          title: "How it's calculated",
          body: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: const [
              _BreakdownRow(percent: '40%', label: 'ATS friendliness'),
              _BreakdownRow(
                  percent: '30%',
                  label: 'Keyword match for your target jobs'),
              _BreakdownRow(
                  percent: '20%',
                  label:
                      'Readability (bullet quality, verb strength, length)'),
              _BreakdownRow(
                  percent: '10%',
                  label: 'Completeness of required sections'),
            ],
          ),
        ),
        const SizedBox(height: 12),
        if (metric.contextSentence != null)
          Text(metric.contextSentence!, style: txt.bodySmall),
      ],
    );
  }
}

class _AtsDetail extends StatelessWidget {
  final CVMetric metric;
  const _AtsDetail({required this.metric});

  @override
  Widget build(BuildContext context) {
    final txt = Theme.of(context).textTheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'ATS stands for Applicant Tracking System — software that 90% of Fortune 500 companies use to filter CVs before a human sees them. The ATS reads your PDF, extracts your text, and scores it on format, keywords, section headings, and structure. CVs below 60 are usually auto-rejected.',
          style: txt.bodyMedium,
        ),
        const SizedBox(height: 12),
        _Block(
          title: 'What we check for you',
          body: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: const [
              _BulletRow(text: 'PDF is text-based, not a scanned image'),
              _BulletRow(
                  text:
                      'Standard section headers (Experience, Education, Skills)'),
              _BulletRow(
                  text:
                      'No tables, columns, or headers/footers that break parsing'),
              _BulletRow(
                  text:
                      'Contact info appears in the body text, not an image'),
            ],
          ),
        ),
        const SizedBox(height: 14),
        Text("How to improve yours (you're at ${metric.value})",
            style: txt.labelLarge),
        const SizedBox(height: 6),
        if (metric.atsImprovement != null)
          Text(metric.atsImprovement!, style: txt.bodySmall),
      ],
    );
  }
}

class _MatchDetail extends StatelessWidget {
  final CVMetric metric;
  const _MatchDetail({required this.metric});

  @override
  Widget build(BuildContext context) {
    final txt = Theme.of(context).textTheme;
    final role = metric.targetRole ?? 'target';
    final sample = metric.targetJobsSampleSize ?? 20;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'We compared your CV against the $sample most recent $role jobs in your feed, using the same matching algorithm that powers your job cards.',
          style: txt.bodyMedium,
        ),
        const SizedBox(height: 12),
        _Block(
          title: 'Your average is ${metric.value}%',
          body: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (metric.jobsLow != null)
                _BulletRow(
                    text:
                        '${metric.jobsLow} jobs score 40–59 (Good) — beatable with keyword fixes'),
              if (metric.jobsMid != null)
                _BulletRow(
                    text: '${metric.jobsMid} jobs score 60–79 (Strong)'),
              if (metric.jobsHigh != null)
                _BulletRow(
                    text: '${metric.jobsHigh} jobs score 80+ (Excellent)'),
            ],
          ),
        ),
        const SizedBox(height: 12),
        if (metric.improvementTip != null)
          Text(metric.improvementTip!, style: txt.bodySmall),
      ],
    );
  }
}

class _KeywordsDetail extends StatelessWidget {
  final CVMetric metric;
  const _KeywordsDetail({required this.metric});

  @override
  Widget build(BuildContext context) {
    final txt = Theme.of(context).textTheme;
    final tokens = Theme.of(context).extension<SmartJobTokens>()!;
    final missing = metric.missingKeywords ?? const [];
    final present = metric.presentKeywords ?? const [];
    final total = missing.length + present.length;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'From your 20 target jobs, we built a list of $total high-value keywords (ones appearing in ≥60% of the postings). Your CV currently contains ${present.length} of $total.',
          style: txt.bodyMedium,
        ),
        const SizedBox(height: 12),
        if (missing.isNotEmpty)
          _KeywordBox(
            title: 'Missing (${missing.length})',
            keywords: missing,
            background: tokens.diffRemoveBg,
            border: tokens.diffRemoveFg.withOpacity(0.35),
            tagColor: tokens.diffRemoveFg,
          ),
        if (missing.isNotEmpty) const SizedBox(height: 10),
        if (present.isNotEmpty)
          _KeywordBox(
            title: 'Already in your CV (${present.length})',
            keywords: present,
            background: tokens.diffAddBg,
            border: tokens.diffAddFg.withOpacity(0.35),
            tagColor: tokens.diffAddFg,
          ),
        const SizedBox(height: 12),
        Text(
          'Only add keywords for skills you can defend in an interview. Keyword-stuffing fails the second ATS round.',
          style: txt.bodySmall,
        ),
      ],
    );
  }
}

class _BreakdownRow extends StatelessWidget {
  final String percent;
  final String label;
  const _BreakdownRow({required this.percent, required this.label});

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final txt = Theme.of(context).textTheme;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 44,
            child: Text(percent,
                style: txt.labelLarge?.copyWith(
                    fontWeight: FontWeight.w800, color: cs.primary)),
          ),
          Expanded(child: Text(label, style: txt.bodyMedium)),
        ],
      ),
    );
  }
}

class _BulletRow extends StatelessWidget {
  final String text;
  const _BulletRow({required this.text});

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final txt = Theme.of(context).textTheme;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 6,
            height: 6,
            margin: const EdgeInsets.only(top: 7, right: 10),
            decoration: BoxDecoration(
              color: cs.primary,
              shape: BoxShape.circle,
            ),
          ),
          Expanded(child: Text(text, style: txt.bodyMedium)),
        ],
      ),
    );
  }
}

class _KeywordBox extends StatelessWidget {
  final String title;
  final List<String> keywords;
  final Color background;
  final Color border;
  final Color tagColor;
  const _KeywordBox({
    required this.title,
    required this.keywords,
    required this.background,
    required this.border,
    required this.tagColor,
  });

  @override
  Widget build(BuildContext context) {
    final txt = Theme.of(context).textTheme;
    return Container(
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
      decoration: BoxDecoration(
        color: background,
        border: Border.all(color: border),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title,
              style: txt.labelLarge?.copyWith(
                  color: tagColor, fontWeight: FontWeight.w800)),
          const SizedBox(height: 8),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: keywords
                .map((k) => Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 10, vertical: 4),
                      decoration: BoxDecoration(
                        color: tagColor.withOpacity(0.14),
                        borderRadius: BorderRadius.circular(999),
                      ),
                      child: Text(k,
                          style: txt.labelSmall?.copyWith(
                              color: tagColor,
                              fontWeight: FontWeight.w700)),
                    ))
                .toList(),
          ),
        ],
      ),
    );
  }
}

class _IssueDetailContent extends StatelessWidget {
  final CVIssue issue;
  final Future<void> Function()? onApply;
  const _IssueDetailContent({required this.issue, this.onApply});

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final txt = Theme.of(context).textTheme;
    final tokens = Theme.of(context).extension<SmartJobTokens>()!;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(issue.title, style: txt.titleLarge),
        const SizedBox(height: 4),
        Text(
          '${issue.section} · ${issue.sev == 'high' ? 'High priority' : issue.sev == 'med' ? 'Medium priority' : 'Nice to have'}',
          style: txt.bodySmall,
        ),
        const SizedBox(height: 14),
        _Block(title: 'Why this matters', body: Text(issue.why)),
        _Block(
          title: 'How to fix it',
          body: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: issue.how
                .map((h) => Padding(
                      padding: const EdgeInsets.symmetric(vertical: 4),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Container(
                            width: 6,
                            height: 6,
                            margin: const EdgeInsets.only(top: 7, right: 8),
                            decoration: BoxDecoration(
                              color: cs.primary,
                              shape: BoxShape.circle,
                            ),
                          ),
                          Expanded(child: Text(h)),
                        ],
                      ),
                    ))
                .toList(),
          ),
        ),
        if (issue.before != null)
          _Block(
            title: 'Before',
            body: Text('"${issue.before}"',
                style: txt.bodyMedium?.copyWith(
                    fontStyle: FontStyle.italic,
                    color: tokens.diffRemoveFg)),
          ),
        if (issue.after != null)
          _Block(
            title: "After (we'll write this with you)",
            body: Text('"${issue.after}"',
                style: txt.bodyMedium?.copyWith(color: tokens.diffAddFg)),
          ),
        const SizedBox(height: 14),
        Row(children: [
          Expanded(
            child: ElevatedButton(
              onPressed: onApply == null
                  ? null
                  : () async {
                      final nav = Navigator.of(context);
                      final messenger = ScaffoldMessenger.of(context);
                      try {
                        await onApply!();
                        nav.pop();
                        messenger.showSnackBar(const SnackBar(
                            content: Text('Fix applied to your CV')));
                      } catch (e) {
                        messenger.showSnackBar(
                            SnackBar(content: Text('Apply failed: $e')));
                      }
                    },
              child: const Text("Apply SmartJob's fix"),
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: OutlinedButton(
              onPressed: () => Navigator.of(context).pop(),
              child: const Text('Dismiss'),
            ),
          ),
        ]),
      ],
    );
  }
}

class _Block extends StatelessWidget {
  final String title;
  final Widget body;
  const _Block({required this.title, required this.body});

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final txt = Theme.of(context).textTheme;
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
      decoration: BoxDecoration(
        color: cs.surfaceContainer,
        border: Border.all(color: cs.outlineVariant),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title,
              style: txt.labelLarge?.copyWith(fontWeight: FontWeight.w700)),
          const SizedBox(height: 4),
          DefaultTextStyle(
              style: txt.bodyMedium ?? const TextStyle(), child: body),
        ],
      ),
    );
  }
}

// ── Fullscreen viewer (Original / Enhanced / Side-by-side) ─────────
class CVFullscreenViewer extends StatefulWidget {
  final String initialTab;
  const CVFullscreenViewer({super.key, required this.initialTab});

  @override
  State<CVFullscreenViewer> createState() => _CVFullscreenViewerState();
}

class _CVFullscreenViewerState extends State<CVFullscreenViewer> {
  late String _tab =
      widget.initialTab == 'enhanced' ? 'diff' : widget.initialTab;
  CvEnhancementResult? _enhancement;
  bool _enhancing = false;
  String? _enhanceError;

  @override
  void initState() {
    super.initState();
    if (_tab == 'diff') _runEnhancement();
  }

  Future<void> _runEnhancement() async {
    if (_enhancement != null || _enhancing) return;
    setState(() {
      _enhancing = true;
      _enhanceError = null;
    });
    try {
      final cvText = _plainTextFromStore();
      if (cvText.trim().isEmpty) {
        throw Exception('No CV text available. Upload or build a CV first.');
      }
      final result =
          await CvEnhancementService.instance.enhance(cvText: cvText);
      if (!mounted) return;
      setState(() => _enhancement = result);
    } catch (e) {
      if (!mounted) return;
      setState(() => _enhanceError = e.toString());
      ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Enhancement failed: $_enhanceError')));
    } finally {
      if (mounted) setState(() => _enhancing = false);
    }
  }

  /// Force a rebuild so every `CvStore.current` reader inside the viewer
  /// (document, filename, contact line) re-reads the latest data.
  void _refreshFromStore() {
    if (!mounted) return;
    setState(() {});
  }

  Future<void> _acceptEnhancement() async {
    final e = _enhancement;
    if (e == null) return;
    final messenger = ScaffoldMessenger.of(context);
    try {
      final cur = CvStore.current;
      String s(dynamic v) => v?.toString().trim() ?? '';

      // Merge enhanced experience by index — the AI is told to keep
      // facts (jobs/dates) intact and only rewrite the description, so
      // we update only the description and leave job_title/company/dates
      // alone unless they were genuinely missing on the original.
      final expMerged = [
        for (var i = 0; i < cur.experience.length; i++)
          (i < e.enhancedExperience.length)
              ? cur.experience[i].copyWith(
                  description: s(e.enhancedExperience[i]['description'])
                          .isEmpty
                      ? cur.experience[i].description
                      : s(e.enhancedExperience[i]['description']),
                )
              : cur.experience[i],
      ];

      final eduMerged = [
        for (var i = 0; i < cur.education.length; i++)
          (i < e.enhancedEducation.length)
              ? cur.education[i].copyWith(
                  relevantCoursework:
                      s(e.enhancedEducation[i]['coursework']).isEmpty
                          ? cur.education[i].relevantCoursework
                          : s(e.enhancedEducation[i]['coursework']),
                )
              : cur.education[i],
      ];

      final projMerged = [
        for (var i = 0; i < cur.projects.length; i++)
          (i < e.enhancedProjects.length)
              ? cur.projects[i].copyWith(
                  description: s(e.enhancedProjects[i]['description']).isEmpty
                      ? cur.projects[i].description
                      : s(e.enhancedProjects[i]['description']),
                )
              : cur.projects[i],
      ];

      final updated = cur.copyWith(
        professionalSummary: e.enhancedSummary.isEmpty
            ? cur.professionalSummary
            : e.enhancedSummary,
        skills: e.enhancedSkills.isEmpty ? cur.skills : e.enhancedSkills,
        experience: expMerged,
        education: eduMerged,
        projects: projMerged,
      );

      await SupabaseService.instance.upsertCvData(updated.toRow());
      CvStore.update(updated);
      CvEnhancementService.instance.clearCache();
      if (!mounted) return;
      messenger.showSnackBar(
          const SnackBar(content: Text('Enhanced CV saved as your new CV.')));
      setState(() {
        _tab = 'original';
        _enhancement = null;
      });
    } catch (err) {
      messenger.showSnackBar(
          SnackBar(content: Text('Could not save enhanced CV: $err')));
    }
  }

  String _plainTextFromStore() {
    final d = CvStore.current;
    final b = StringBuffer();
    b.writeln(d.fullName);
    if (d.tagline.isNotEmpty) b.writeln(d.tagline);
    if (d.professionalSummary.isNotEmpty) {
      b.writeln('\nSummary\n${d.professionalSummary}');
    }
    if (d.experience.isNotEmpty) {
      b.writeln('\nExperience');
      for (final e in d.experience) {
        b.writeln(
            '- ${e.jobTitle} · ${e.companyName} (${e.startDate} — ${e.isPresent ? 'Present' : e.endDate})');
        if (e.description.isNotEmpty) b.writeln('  ${e.description}');
      }
    }
    if (d.education.isNotEmpty) {
      b.writeln('\nEducation');
      for (final e in d.education) {
        b.writeln('- ${e.degree} · ${e.institution} (${e.startYear} — ${e.endYear})');
      }
    }
    if (d.skills.isNotEmpty) b.writeln('\nSkills\n${d.skills.join(', ')}');
    if (d.projects.isNotEmpty) {
      b.writeln('\nProjects');
      for (final p in d.projects) {
        b.writeln('- ${p.name} · ${p.techStack}\n  ${p.description}');
      }
    }
    return b.toString();
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final txt = Theme.of(context).textTheme;
    return Scaffold(
      backgroundColor: cs.surfaceContainerLow,
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 10),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(_cvFileName(CvStore.current.fullName),
                            style: txt.titleMedium),
                        Text(
                            CvStore.current.fullName.isEmpty
                                ? 'Your CV'
                                : CvStore.current.fullName,
                            style: txt.bodySmall),
                      ],
                    ),
                  ),
                  Material(
                    color: cs.surface,
                    shape: const CircleBorder(),
                    child: InkWell(
                      onTap: () => Navigator.of(context).pop(),
                      customBorder: const CircleBorder(),
                      child: Ink(
                        width: 34,
                        height: 34,
                        decoration: BoxDecoration(
                          color: cs.surface,
                          border: Border.all(color: cs.outline),
                          shape: BoxShape.circle,
                        ),
                        child: Icon(LucideIcons.x,
                            size: 18, color: cs.onSurface),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Row(
                children: [
                  _tabBtn(context, 'original', 'Original'),
                  const SizedBox(width: 6),
                  _tabBtn(context, 'diff', 'Enhanced',
                      icon: LucideIcons.sparkles),
                ],
              ),
            ),
            const SizedBox(height: 10),
            Expanded(
              child: Container(
                color: cs.surfaceContainer,
                padding: const EdgeInsets.all(16),
                child: SingleChildScrollView(
                    child: _CVDocument(tab: _tab, enhancement: _enhancement)),
              ),
            ),
            _ViewerFooter(
              tab: _tab,
              onAccept: _acceptEnhancement,
              onEdited: _refreshFromStore,
              onReuploaded: _refreshFromStore,
            ),
          ],
        ),
      ),
    );
  }

  Widget _tabBtn(BuildContext context, String key, String label,
      {IconData? icon}) {
    final cs = Theme.of(context).colorScheme;
    final txt = Theme.of(context).textTheme;
    final selected = _tab == key;
    final fg = selected ? cs.onPrimary : cs.onSurfaceVariant;
    return Expanded(
      child: Material(
        color: selected ? cs.primary : Colors.transparent,
        borderRadius: BorderRadius.circular(8),
        child: InkWell(
          onTap: () {
            setState(() => _tab = key);
            if (key == 'diff') _runEnhancement();
          },
          borderRadius: BorderRadius.circular(8),
          child: Ink(
            padding: const EdgeInsets.symmetric(vertical: 8),
            decoration: BoxDecoration(
              color: selected ? cs.primary : Colors.transparent,
              border: Border.all(color: selected ? cs.primary : cs.outline),
              borderRadius: BorderRadius.circular(8),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                if (icon != null) ...[
                  Icon(icon, size: 12, color: fg),
                  const SizedBox(width: 5),
                ],
                Text(label,
                    style: txt.labelMedium?.copyWith(
                        color: fg, fontWeight: FontWeight.w600)),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _CVDocument extends StatelessWidget {
  final String tab;
  final CvEnhancementResult? enhancement;
  const _CVDocument({required this.tab, this.enhancement});

  @override
  Widget build(BuildContext context) {
    final d = CvStore.current;
    final showEnhanced = tab == 'diff' && enhancement != null;
    final summary = showEnhanced && enhancement!.enhancedSummary.isNotEmpty
        ? enhancement!.enhancedSummary
        : d.professionalSummary;
    final skills = showEnhanced && enhancement!.enhancedSkills.isNotEmpty
        ? enhancement!.enhancedSkills
        : d.skills;
    final contactLine = [d.email, d.phone, d.linkedIn, d.githubPortfolio]
        .where((s) => s.isNotEmpty)
        .join(' · ');
    return Container(
      constraints: const BoxConstraints(maxWidth: 340),
      margin: const EdgeInsets.only(bottom: 14),
      padding: const EdgeInsets.fromLTRB(22, 22, 22, 26),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(6),
        boxShadow: [
          BoxShadow(
            color: AppColors.midnight.withOpacity(0.18),
            blurRadius: 30,
            offset: const Offset(0, 10),
          ),
        ],
      ),
      child: DefaultTextStyle(
        style: const TextStyle(
          fontFamily: 'Georgia',
          fontSize: 10,
          height: 1.45,
          color: Color(0xFF2A3442),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (showEnhanced && enhancement!.noChangesNeeded) ...[
              Container(
                padding: const EdgeInsets.symmetric(
                    horizontal: 10, vertical: 8),
                margin: const EdgeInsets.only(bottom: 12),
                decoration: BoxDecoration(
                  color: const Color(0xFFE7F5EE),
                  border: Border.all(color: const Color(0xFF9FD5B8)),
                  borderRadius: BorderRadius.circular(6),
                ),
                child: const Text(
                  'Your CV already meets the criteria — no changes recommended.',
                  style: TextStyle(
                    fontFamily: 'Georgia',
                    fontSize: 10,
                    color: Color(0xFF1F6A45),
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
            Text(
              d.fullName.isEmpty ? 'Your CV' : d.fullName,
              style: const TextStyle(
                fontFamily: 'Georgia',
                fontSize: 18,
                fontWeight: FontWeight.w700,
                color: Color(0xFF0E1722),
              ),
            ),
            if (contactLine.isNotEmpty) ...[
              const SizedBox(height: 2),
              Text(
                contactLine,
                style: const TextStyle(
                    fontSize: 9.5,
                    color: Color(0xFF556073),
                    height: 1.4),
              ),
            ],
            if (summary.isNotEmpty) ...[
              const SizedBox(height: 10),
              _h2('Summary'),
              const SizedBox(height: 6),
              if (tab == 'diff' && enhancement != null)
                _DiffSummary(
                  originalSummary: d.professionalSummary,
                  enhancedSummary: enhancement!.enhancedSummary,
                )
              else
                Text(summary),
            ],
            if (d.experience.isNotEmpty) ...[
              const SizedBox(height: 10),
              _h2('Experience'),
              ...d.experience.map((e) => Padding(
                    padding: const EdgeInsets.only(top: 6),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        _role(
                          e.jobTitle,
                          [
                            e.companyName,
                            [
                              e.startDate,
                              e.isPresent ? 'present' : e.endDate,
                            ].where((s) => s.isNotEmpty).join(' – '),
                          ].where((s) => s.isNotEmpty).join(' · '),
                        ),
                        if (e.description.isNotEmpty) Text(e.description),
                      ],
                    ),
                  )),
            ],
            if (skills.isNotEmpty) ...[
              const SizedBox(height: 10),
              _h2('Skills'),
              const SizedBox(height: 6),
              Text(skills.join(', ')),
            ],
            if (d.education.isNotEmpty) ...[
              const SizedBox(height: 10),
              _h2('Education'),
              ...d.education.map((e) => Padding(
                    padding: const EdgeInsets.only(top: 6),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        _role(
                          e.degree,
                          [
                            e.institution,
                            [e.startYear, e.endYear]
                                .where((s) => s.isNotEmpty)
                                .join(' – '),
                          ].where((s) => s.isNotEmpty).join(' · '),
                        ),
                        if (e.gpa.isNotEmpty) Text('GPA: ${e.gpa}'),
                      ],
                    ),
                  )),
            ],
            if (d.projects.isNotEmpty) ...[
              const SizedBox(height: 10),
              _h2('Projects'),
              ...d.projects.map((p) => Padding(
                    padding: const EdgeInsets.only(top: 6),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          p.techStack.isEmpty
                              ? p.name
                              : '${p.name} · ${p.techStack}',
                          style: const TextStyle(
                              fontWeight: FontWeight.w700,
                              color: Color(0xFF0E1722)),
                        ),
                        if (p.description.isNotEmpty) Text(p.description),
                      ],
                    ),
                  )),
            ],
          ],
        ),
      ),
    );
  }

  Widget _h2(String s) => Container(
        margin: const EdgeInsets.only(top: 10, bottom: 4),
        padding: const EdgeInsets.only(bottom: 2),
        decoration: const BoxDecoration(
          border: Border(
              bottom:
                  BorderSide(color: Color(0xFFC7CDD6), width: 1)),
        ),
        child: Text(s.toUpperCase(),
            style: const TextStyle(
              fontFamily: 'Georgia',
              fontSize: 11,
              fontWeight: FontWeight.w700,
              letterSpacing: 1.2,
              color: Color(0xFF0E1722),
            )),
      );

  Widget _role(String left, String right) => Padding(
        padding: const EdgeInsets.only(top: 6),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Flexible(
              child: Text(left,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                      fontSize: 9.5,
                      fontWeight: FontWeight.w700,
                      color: Color(0xFF0E1722))),
            ),
            const SizedBox(width: 8),
            Flexible(
              child: Text(right,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  textAlign: TextAlign.right,
                  style: const TextStyle(
                      fontSize: 9.5, color: Color(0xFF667285))),
            ),
          ],
        ),
      );
}

class _DiffSummary extends StatelessWidget {
  final String originalSummary;
  final String enhancedSummary;
  const _DiffSummary({
    required this.originalSummary,
    required this.enhancedSummary,
  });

  @override
  Widget build(BuildContext context) {
    final tokens = Theme.of(context).extension<SmartJobTokens>()!;
    final unchanged =
        enhancedSummary.trim() == originalSummary.trim() ||
            enhancedSummary.isEmpty;

    if (unchanged) {
      // AI judged the summary already strong — show it plainly with a
      // small "No changes needed" hint instead of a misleading diff.
      return Padding(
        padding: const EdgeInsets.only(top: 4),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(originalSummary),
            const SizedBox(height: 4),
            Text('No changes needed',
                style: TextStyle(
                    fontSize: 10,
                    fontStyle: FontStyle.italic,
                    color: tokens.diffAddFg)),
          ],
        ),
      );
    }

    final del = TextStyle(
      color: tokens.diffRemoveFg,
      backgroundColor: tokens.diffRemoveBg,
      decoration: TextDecoration.lineThrough,
      decorationColor: tokens.diffRemoveFg,
    );
    final add = TextStyle(
      color: tokens.diffAddFg,
      backgroundColor: tokens.diffAddBg,
    );
    return Padding(
      padding: const EdgeInsets.only(top: 4),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (originalSummary.isNotEmpty)
            Text(originalSummary, style: del),
          if (originalSummary.isNotEmpty && enhancedSummary.isNotEmpty)
            const SizedBox(height: 4),
          Text(enhancedSummary, style: add),
        ],
      ),
    );
  }
}

class _ViewerFooter extends StatelessWidget {
  final String tab;
  final VoidCallback? onAccept;
  final VoidCallback? onEdited;
  final VoidCallback? onReuploaded;
  const _ViewerFooter({
    required this.tab,
    this.onAccept,
    this.onEdited,
    this.onReuploaded,
  });

  Future<void> _downloadCv(BuildContext context) async {
    final messenger = ScaffoldMessenger.of(context);
    try {
      await PdfExportService.instance.downloadCv(
        data: CvStore.current,
        template: CvStore.selectedTemplate,
        accentColor: CvStore.accentColor,
        fontColor: CvStore.fontColor,
      );
    } catch (e) {
      messenger.showSnackBar(
          SnackBar(content: Text('PDF export failed: $e')));
    }
  }

  Future<void> _reuploadCv(BuildContext context) async {
    final messenger = ScaffoldMessenger.of(context);
    try {
      final picked = await CvUploadService.instance.pickCvFile();
      if (picked == null) return;
      if (!context.mounted) return;
      showDialog(
        context: context,
        barrierDismissible: false,
        builder: (_) => const Center(child: CircularProgressIndicator()),
      );
      final upload = await CvUploadService.instance.processFile(
        bytes: picked.bytes,
        fileName: picked.name,
        mimeType: picked.mimeType,
      );
      CvStore.current = upload.data;
      // Re-run analysis; errors are non-fatal for the upload itself.
      await CvAnalysisService.instance
          .analyzeAndStore(
            cvDataId: upload.cvDataId,
            cvText: upload.rawText,
          )
          .catchError((_) => <String, dynamic>{});
      if (!context.mounted) return;
      Navigator.of(context).pop(); // dismiss progress
      onReuploaded?.call(); // rebuild viewer with new data
      messenger.showSnackBar(const SnackBar(
          content: Text('CV re-uploaded and re-analyzed.')));
    } catch (e) {
      if (context.mounted) Navigator.of(context).maybePop();
      messenger
          .showSnackBar(SnackBar(content: Text('Re-upload failed: $e')));
    }
  }

  @override
  Widget build(BuildContext context) {
    Widget content;
    if (tab == 'original') {
      // Two rows so buttons don't cramp on phone widths.
      content = Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              Expanded(
                child: SmartJobOutlineButton(
                  label: 'Download CV',
                  onTap: () => _downloadCv(context),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: SmartJobOutlineButton(
                  label: 'Edit CV',
                  onTap: () async {
                    final changed = await Navigator.of(context).pushNamed(
                      Routes.cvTemplateEditor,
                      arguments: CvTemplateEditorArgs(
                        initial: CvStore.current,
                        initialTemplate: CvStore.selectedTemplate,
                        popOnSave: true,
                      ),
                    );
                    if (changed == true) onEdited?.call();
                  },
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          SmartJobPrimaryButton(
            label: 'Re-upload',
            onTap: () => _reuploadCv(context),
          ),
        ],
      );
    } else {
      final cs = Theme.of(context).colorScheme;
      final txt = Theme.of(context).textTheme;
      final tokens = Theme.of(context).extension<SmartJobTokens>()!;
      content = Row(
        children: [
          Expanded(
            child: Text.rich(
              TextSpan(
                style: txt.bodySmall?.copyWith(color: cs.onSurfaceVariant),
                children: [
                  TextSpan(
                      text: 'red',
                      style: TextStyle(color: tokens.diffRemoveFg)),
                  const TextSpan(text: ' = removed · '),
                  TextSpan(
                      text: 'green',
                      style: TextStyle(color: tokens.diffAddFg)),
                  const TextSpan(text: ' = added'),
                ],
              ),
            ),
          ),
          const SizedBox(width: 8),
          ElevatedButton(
            onPressed: onAccept,
            style: ElevatedButton.styleFrom(
              padding:
                  const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              minimumSize: const Size(0, 40),
              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
            ),
            child: const Text('Accept & set as original'),
          ),
        ],
      );
    }

    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
        child: content,
      ),
    );
  }
}

class _ScoreRingPainter extends CustomPainter {
  final double progress;
  final Color color;
  final Color trackColor;
  final double stroke;
  _ScoreRingPainter({
    required this.progress,
    required this.color,
    required this.trackColor,
    required this.stroke,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final center = size.center(Offset.zero);
    final radius = (size.width - stroke) / 2;
    final bg = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke
      ..color = trackColor;
    final fg = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke
      ..strokeCap = StrokeCap.round
      ..color = color;
    canvas.drawCircle(center, radius, bg);
    canvas.drawArc(
      Rect.fromCircle(center: center, radius: radius),
      -1.5708,
      progress * 6.2832,
      false,
      fg,
    );
  }

  @override
  bool shouldRepaint(covariant _ScoreRingPainter old) =>
      old.progress != progress ||
      old.color != color ||
      old.trackColor != trackColor;
}
