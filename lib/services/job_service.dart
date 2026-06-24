import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:smart_job/domain/models/job.dart';
import 'package:smart_job/navigation/app_router.dart';
import 'package:smart_job/services/env_service.dart';

/// Searches real job boards. Aggregates multiple free APIs:
/// - Jooble (UAE/MENA, keyed)
/// - Adzuna (GB, keyed)
/// - The Muse (global, no key)
/// - Arbeitnow (EU/remote, no key)
/// - Remotive (remote, no key)
///
/// Results are deduplicated by id and scored against the user's CV
/// skills. Match score weights title matches 3× description matches and
/// falls back to a sensible floor so no real job reads as "0% match".
class JobService {
  JobService._();
  static final JobService instance = JobService._();

  static const _joobleBase = 'https://jooble.org/api/';
  static const _remotiveBase = 'https://remotive.com/api/remote-jobs';
  static const _jobicyBase = 'https://jobicy.com/api/v2/remote-jobs';
  static const _remoteOkBase = 'https://remoteok.com/api';

  /// Listings older than this are dropped regardless of source. The Muse
  /// in particular returns 5-year-old positions that were never unpublished.
  static const _maxJobAgeDays = 180;

  /// Fetch jobs. Runs all sources in parallel, deduplicates, re-scores
  /// against CV skills, returns match-sorted.
  Future<List<Job>> search({
    String query = '',
    String location = 'Dubai',
    int pageSize = 40,
  }) async {
    final skills = CvStore.current.skills
        .map(_normSkill)
        .where((s) => s.isNotEmpty)
        .toSet();

    final userQuery = query.trim();
    final skillSeed = CvStore.current.skills.take(2).join(' ').trim();
    final effectiveQuery = userQuery.isNotEmpty
        ? userQuery
        : skillSeed.isNotEmpty
            ? skillSeed
            : 'software engineer';

    // Only the 6 GCC hubs that actually return meaningful volume.
    // Dropped Sharjah/Kuwait City/Manama/Muscat/Fujairah/RAK — these
    // either 0-out or duplicate the main hub results and cost ~1s each.
    const gccCities = [
      'Dubai', 'Abu Dhabi', 'United Arab Emirates',
      'Riyadh', 'Jeddah', 'Doha',
    ];

    final joobleRuns = gccCities
        .map((city) => _joobleSearch(
              query: effectiveQuery,
              location: city,
              skills: skills,
            ))
        .toList();

    // Dropped Adzuna (GB-only, irrelevant for GCC), The Muse (returns
    // 5-year-old listings that fail our freshness filter), and
    // Arbeitnow (EU-only). Remotive / Jobicy / RemoteOK cover remote
    // listings the user can still apply to from anywhere.
    final results = await Future.wait<List<Job>>([
      ...joobleRuns,
      _remotiveSearch(query: effectiveQuery, skills: skills),
      _jobicySearch(query: effectiveQuery, skills: skills),
      _remoteOkSearch(query: effectiveQuery, skills: skills),
    ]);

    // Deduplicate by id, drop stale listings.
    final seen = <String>{};
    final merged = <Job>[];
    for (final list in results) {
      for (final j in list) {
        if (!_isFresh(j.postedLabel)) continue;
        if (seen.add(j.id)) merged.add(j);
      }
    }

    debugPrint(
        '[JobService] merged ${merged.length} fresh jobs from ${results.where((l) => l.isNotEmpty).length} sources');

    // Sort by match desc.
    merged.sort((a, b) => b.matchScore.compareTo(a.matchScore));
    return merged.take(pageSize).toList();
  }

  /// True if the job's posted-label is within the freshness window.
  /// Reads the relative string we produce in [_relativeDate] — so "1d",
  /// "3w", "2mo", "1y". Anything older than _maxJobAgeDays is stale.
  static bool _isFresh(String label) {
    if (label.isEmpty || label == 'Recent' || label == 'Just now') return true;
    final lower = label.toLowerCase();
    final m =
        RegExp(r'^(\d+)(mo|[dhwy])').firstMatch(lower);
    if (m == null) return true; // unknown shape — keep it
    final n = int.tryParse(m.group(1)!) ?? 0;
    final unit = m.group(2)!;
    final days = switch (unit) {
      'h' => 0,
      'd' => n,
      'w' => n * 7,
      'mo' => n * 30,
      'y' => n * 365,
      _ => 0,
    };
    return days <= _maxJobAgeDays;
  }

  // ── Jooble ──────────────────────────────────────────────────
  Future<List<Job>> _joobleSearch({
    required String query,
    required String location,
    required Set<String> skills,
  }) async {
    final key = EnvService.joobleApiKey;
    if (key.isEmpty) return const [];
    try {
      final res = await http
          .post(
            Uri.parse('$_joobleBase$key'),
            headers: {'Content-Type': 'application/json'},
            body:
                jsonEncode({'keywords': query, 'location': location}),
          )
          .timeout(const Duration(seconds: 20));
      if (res.statusCode != 200) return const [];
      final decoded = jsonDecode(res.body) as Map<String, dynamic>;
      final list = (decoded['jobs'] as List?) ?? const [];
      return list
          .whereType<Map<String, dynamic>>()
          .take(20)
          .map((j) => _mapJoobleJob(j, skills))
          .toList();
    } catch (e) {
      debugPrint('[JobService] Jooble failed: $e');
      return const [];
    }
  }

  Job _mapJoobleJob(Map<String, dynamic> j, Set<String> skills) {
    final title = (j['title'] ?? '').toString();
    final company = (j['company'] ?? '').toString();
    final loc = (j['location'] ?? '').toString();
    final rawDesc = (j['description'] ?? '').toString();
    final rawSnippet = (j['snippet'] ?? '').toString();
    // Jooble returns truncated snippets ("…data imports, …Support testing…").
    // Prefer full description when available; trim the literal "..." markers
    // off either end so the body reads cleanly.
    final desc = _trimEllipses(
      _stripHtml(rawDesc.isNotEmpty ? rawDesc : rawSnippet),
    );
    return _buildJob(
      idSource: 'jooble',
      externalId: (j['id'] ?? j['link'] ?? '').toString(),
      title: title,
      company: company,
      location: loc,
      description: desc,
      source: 'Jooble',
      postedRaw: (j['updated'] ?? '').toString(),
      type: (j['type'] ?? '').toString(),
      salary: (j['salary'] ?? '').toString(),
      applyUrl: (j['link'] ?? '').toString(),
      skills: skills,
    );
  }

  // ── Remotive (no key) ───────────────────────────────────────
  Future<List<Job>> _remotiveSearch({
    required String query,
    required Set<String> skills,
  }) async {
    try {
      final category = _remotiveCategoryFor(query);
      final uri = Uri.parse(_remotiveBase).replace(queryParameters: {
        'limit': '20',
        if (category.isNotEmpty) 'category': category,
      });
      final res = await http.get(uri).timeout(const Duration(seconds: 20));
      if (res.statusCode != 200) return const [];
      final decoded = jsonDecode(res.body) as Map<String, dynamic>;
      final list = (decoded['jobs'] as List?) ?? const [];
      return list
          .whereType<Map<String, dynamic>>()
          .take(20)
          .map((j) => _mapRemotiveJob(j, skills))
          .toList();
    } catch (e) {
      debugPrint('[JobService] Remotive failed: $e');
      return const [];
    }
  }

  Job _mapRemotiveJob(Map<String, dynamic> j, Set<String> skills) {
    return _buildJob(
      idSource: 'remotive',
      externalId: (j['id'] ?? j['url'] ?? '').toString(),
      title: (j['title'] ?? '').toString(),
      company: (j['company_name'] ?? '').toString(),
      location: (j['candidate_required_location'] ?? 'Remote').toString(),
      description: _stripHtml((j['description'] ?? '').toString()),
      source: 'Remotive',
      postedRaw: (j['publication_date'] ?? '').toString(),
      type: (j['job_type'] ?? '').toString(),
      salary: (j['salary'] ?? '').toString(),
      applyUrl: (j['url'] ?? '').toString(),
      skills: skills,
      remote: true,
    );
  }

  // ── Jobicy (no key, recent remote) ──────────────────────────
  Future<List<Job>> _jobicySearch({
    required String query,
    required Set<String> skills,
  }) async {
    try {
      final uri = Uri.parse(_jobicyBase).replace(queryParameters: {
        'count': '30',
        if (query.isNotEmpty) 'tag': query.split(' ').first,
      });
      final res = await http.get(uri).timeout(const Duration(seconds: 20));
      if (res.statusCode != 200) return const [];
      final decoded = jsonDecode(res.body) as Map<String, dynamic>;
      final list = (decoded['jobs'] as List?) ?? const [];
      return list
          .whereType<Map<String, dynamic>>()
          .take(25)
          .map((j) => _mapJobicyJob(j, skills))
          .toList();
    } catch (e) {
      debugPrint('[JobService] Jobicy failed: $e');
      return const [];
    }
  }

  Job _mapJobicyJob(Map<String, dynamic> j, Set<String> skills) {
    final salaryMin = (j['annualSalaryMin'] as num?)?.round();
    final salaryMax = (j['annualSalaryMax'] as num?)?.round();
    return _buildJob(
      idSource: 'jobicy',
      externalId: (j['id'] ?? j['url'] ?? '').toString(),
      title: (j['jobTitle'] ?? '').toString(),
      company: (j['companyName'] ?? '').toString(),
      location:
          (j['jobGeo'] ?? j['jobIndustry'] ?? 'Remote').toString(),
      description: _stripHtml((j['jobDescription'] ?? '').toString()),
      source: 'Jobicy',
      postedRaw: (j['pubDate'] ?? '').toString(),
      type: (j['jobType'] as List?)?.join(' ') ??
          (j['jobType'] ?? '').toString(),
      salary: (salaryMin == null && salaryMax == null)
          ? ''
          : _formatSalary(salaryMin, salaryMax,
              currency: (j['salaryCurrency'] ?? 'USD').toString()),
      applyUrl: (j['url'] ?? '').toString(),
      skills: skills,
      remote: true,
    );
  }

  // ── RemoteOK (no key, tech-focused) ─────────────────────────
  Future<List<Job>> _remoteOkSearch({
    required String query,
    required Set<String> skills,
  }) async {
    try {
      final res = await http.get(
        Uri.parse(_remoteOkBase),
        headers: {
          // RemoteOK refuses requests without a UA.
          'User-Agent': 'SmartJob/1.0 (https://smartjob.app)',
          'Accept': 'application/json',
        },
      ).timeout(const Duration(seconds: 20));
      if (res.statusCode != 200) return const [];
      final decoded = jsonDecode(res.body);
      if (decoded is! List) return const [];
      // First element is a metadata object — skip it.
      final entries = decoded
          .skip(1)
          .whereType<Map<String, dynamic>>()
          .toList();
      final q = query.toLowerCase();
      final filtered = entries.where((j) {
        if (q.isEmpty) return true;
        final hay =
            '${j['position'] ?? ''} ${j['tags'] ?? ''} ${j['description'] ?? ''}'
                .toLowerCase();
        return hay.contains(q);
      }).take(25);
      return filtered.map((j) => _mapRemoteOkJob(j, skills)).toList();
    } catch (e) {
      debugPrint('[JobService] RemoteOK failed: $e');
      return const [];
    }
  }

  Job _mapRemoteOkJob(Map<String, dynamic> j, Set<String> skills) {
    final salary = (j['salary_min'] != null || j['salary_max'] != null)
        ? _formatSalary(
            (j['salary_min'] as num?)?.round(),
            (j['salary_max'] as num?)?.round(),
            currency: 'USD',
          )
        : '';
    return _buildJob(
      idSource: 'remoteok',
      externalId: (j['id'] ?? j['slug'] ?? j['url'] ?? '').toString(),
      title: (j['position'] ?? j['title'] ?? '').toString(),
      company: (j['company'] ?? '').toString(),
      location: (j['location'] ?? 'Remote').toString(),
      description: _stripHtml((j['description'] ?? '').toString()),
      source: 'RemoteOK',
      postedRaw: (j['date'] ?? '').toString(),
      type: '',
      salary: salary,
      applyUrl: (j['url'] ?? j['apply_url'] ?? '').toString(),
      skills: skills,
      remote: true,
    );
  }

  static String _remotiveCategoryFor(String q) {
    final s = q.toLowerCase();
    if (s.contains('design') || s.contains('ux')) return 'design';
    if (s.contains('data') || s.contains('ml')) return 'data';
    if (s.contains('marketing')) return 'marketing';
    if (s.contains('qa') || s.contains('test')) return 'qa';
    return 'software-dev';
  }

  /// Recompute [job.matchScore] and [job.matchedSkills] against the
  /// current [CvStore.current] without re-fetching from the network.
  /// Uses the same weights as [_buildJob] so a job's score after a CV
  /// edit matches what a fresh search would produce.
  Job rescore(Job job) {
    final cvSkills = CvStore.current.skills
        .map(_normSkill)
        .where((s) => s.isNotEmpty)
        .toSet();
    final matched = _matchedSkills(
      cvSkills: cvSkills,
      jobTitle: job.title,
      jobDescription: job.description,
      jobSkills: job.skills,
    );
    var score = _matchScore(
      cvSkills: cvSkills,
      matchedSkills: matched,
      jobTitle: job.title,
      cvTitleHint: CvStore.current.professionalSummary,
    );
    if (_isGccLocation(job.location)) {
      score = (score + 0.2).clamp(0.0, 1.0);
    }
    return job.copyWith(matchScore: score, matchedSkills: matched);
  }

  // ── Unified mapping + match scoring ─────────────────────────
  Job _buildJob({
    required String idSource,
    required String externalId,
    required String title,
    required String company,
    required String location,
    required String description,
    required String source,
    required String postedRaw,
    required String type,
    required String salary,
    required String applyUrl,
    required Set<String> skills,
    bool remote = false,
  }) {
    final jobSkills = _extractSkills(description);
    final matched = _matchedSkills(
      cvSkills: skills,
      jobTitle: title,
      jobDescription: description,
      jobSkills: jobSkills,
    );
    var score = _matchScore(
      cvSkills: skills,
      matchedSkills: matched,
      jobTitle: title,
      cvTitleHint: CvStore.current.professionalSummary,
    );

    // Boost GCC-based listings so the user sees local jobs first. Remote
    // jobs globally still show up but rank below a GCC role of similar skill fit.
    if (_isGccLocation(location)) {
      score = (score + 0.2).clamp(0.0, 1.0);
    }

    return Job(
      id: '$idSource-$externalId',
      title: title.isEmpty ? 'Untitled' : title,
      companyName: company.isEmpty ? 'Company' : company,
      logoLabel: _logoLabel(company.isEmpty ? title : company),
      source: source,
      postedLabel: _relativeDate(postedRaw),
      location: location,
      salary: salary.isEmpty ? 'Salary N/A' : salary,
      jobType: _jobTypeFrom(type),
      workMode: remote ? 'remote' : _workModeFrom('$title $location $description'),
      matchScore: score,
      isSaved: false,
      hasEasyApply: false,
      skills: jobSkills,
      description: description,
      matchedSkills: matched,
      applyUrl: applyUrl,
      postedAt: _parseDate(postedRaw),
    );
  }

  static DateTime? _parseDate(String raw) {
    if (raw.isEmpty) return null;
    final iso = DateTime.tryParse(raw);
    if (iso != null) return iso;
    final n = int.tryParse(raw);
    if (n == null) return null;
    return n > 10000000000
        ? DateTime.fromMillisecondsSinceEpoch(n)
        : DateTime.fromMillisecondsSinceEpoch(n * 1000);
  }

  /// Compute matched skills using normalized tokens + word-boundary
  /// substring matches (so "py" doesn't match "python" but "python"
  /// matches "Pythonic", "Python 3.11", etc.).
  static List<String> _matchedSkills({
    required Set<String> cvSkills,
    required String jobTitle,
    required String jobDescription,
    required List<String> jobSkills,
  }) {
    if (cvSkills.isEmpty) return const [];
    final titleHay = jobTitle.toLowerCase();
    final descHay = jobDescription.toLowerCase();
    final extraHay = jobSkills.map((s) => s.toLowerCase()).join(' ');
    final matched = <String>[];
    for (final s in cvSkills) {
      if (s.length < 2) continue;
      final re = RegExp(r'(?<![a-z0-9])' + RegExp.escape(s) + r'(?![a-z0-9])',
          caseSensitive: false);
      if (re.hasMatch(titleHay) ||
          re.hasMatch(descHay) ||
          re.hasMatch(extraHay)) {
        matched.add(s);
      }
    }
    return matched;
  }

  /// Score a job 0.0–1.0. Pure skill overlap undersells roles in related
  /// fields, so we also look at the title for strong positive signals
  /// (role keywords: engineer, developer, intern, analyst, designer,
  /// marketing) and a few CV summary keywords.
  static double _matchScore({
    required Set<String> cvSkills,
    required List<String> matchedSkills,
    required String jobTitle,
    required String cvTitleHint,
  }) {
    final titleLow = jobTitle.toLowerCase();
    final hintLow = cvTitleHint.toLowerCase();

    double score = 0;

    // 55%: fraction of CV skills mentioned. Cap at 8 so a 3-skill CV
    // can't trivially hit 100% on a passing mention and a 30-skill CV
    // isn't punished when a job lists only 6.
    if (cvSkills.isNotEmpty) {
      const target = 8;
      final cap = cvSkills.length < target ? cvSkills.length : target;
      final hits = matchedSkills.length < cap ? matchedSkills.length : cap;
      score += 0.55 * (hits / cap);
    }

    // 25%: title contains a role keyword that looks like what the CV
    // says the user does.
    const roleHints = {
      'engineer', 'developer', 'software', 'intern', 'analyst',
      'designer', 'data', 'ml', 'ai', 'scientist', 'marketing',
      'sales', 'manager', 'product', 'security', 'devops', 'cloud',
      'frontend', 'backend', 'full stack', 'fullstack', 'mobile',
      'qa', 'tester', 'writer', 'content', 'support',
    };
    final titleHintMatches = roleHints
        .where((h) => titleLow.contains(h))
        .length;
    final cvHintMatches = roleHints
        .where((h) => hintLow.contains(h))
        .length;
    if (cvHintMatches > 0 && titleHintMatches > 0) {
      score += 0.25;
    } else if (titleHintMatches > 0) {
      score += 0.1;
    }

    // 10%: baseline so real jobs don't read as "0% match" when CV skills
    // aren't present. Students applying broadly still see a mid-tier
    // score instead of a scare-red 10%.
    score += 0.10;

    return score.clamp(0.1, 1.0);
  }

  static const _gccMarkers = [
    'uae', 'united arab emirates', 'dubai', 'abu dhabi', 'sharjah',
    'ajman', 'ras al khaimah', 'fujairah',
    'saudi arabia', 'ksa', 'riyadh', 'jeddah', 'dammam', 'mecca', 'medina',
    'qatar', 'doha',
    'kuwait',
    'bahrain', 'manama',
    'oman', 'muscat',
  ];

  static bool _isGccLocation(String location) {
    if (location.isEmpty) return false;
    final s = location.toLowerCase();
    return _gccMarkers.any((m) => s.contains(m));
  }

  /// Strip the leading/trailing `...` (or `…`) Jooble glues onto its
  /// truncated snippet output, plus any whitespace around them.
  static String _trimEllipses(String s) {
    var t = s.trim();
    final leading = RegExp(r'^(\.{3,}|…)\s*');
    final trailing = RegExp(r'\s*(\.{3,}|…)\s*$');
    t = t.replaceFirst(leading, '');
    t = t.replaceFirst(trailing, '');
    return t.trim();
  }

  // ── Helpers ─────────────────────────────────────────────────
  static String _normSkill(String s) => s
      .toLowerCase()
      .replaceAll(RegExp(r'[\(\)\[\]\{\}"“”]'), '')
      .trim();

  /// Convert a job-board HTML blob into readable plain text. Job APIs
  /// (Remotive, Jobicy, RemoteOK, Jooble) all return HTML with `<p>`,
  /// `<ul><li>`, `<br>`, and headings — naively stripping tags glues
  /// the next paragraph onto the prior one (e.g. "platformsCollaborate
  /// closely..."). This preserves paragraph + list structure so the
  /// detail screen reads cleanly.
  static String _stripHtml(String s) {
    if (s.isEmpty) return '';
    var t = s;

    // Block-level closers/openers → newline.
    t = t.replaceAll(RegExp(r'</\s*(p|div|section|article|header|footer|h[1-6]|tr|table)\s*>',
            caseSensitive: false), '\n\n');
    t = t.replaceAll(
        RegExp(r'<\s*(br|hr)\s*/?\s*>', caseSensitive: false), '\n');
    // List items → bullet on a new line.
    t = t.replaceAll(
        RegExp(r'<\s*li[^>]*>', caseSensitive: false), '\n• ');
    t = t.replaceAll(
        RegExp(r'</\s*li\s*>', caseSensitive: false), '');
    // Surrounding ul/ol get stripped but leave a blank line.
    t = t.replaceAll(
        RegExp(r'</\s*(ul|ol)\s*>', caseSensitive: false), '\n');
    // Drop everything else.
    t = t.replaceAll(RegExp(r'<[^>]+>'), '');

    // Decode the handful of entities that actually show up.
    const entities = {
      '&nbsp;': ' ',
      '&amp;': '&',
      '&lt;': '<',
      '&gt;': '>',
      '&quot;': '"',
      '&apos;': "'",
      '&#39;': "'",
      '&rsquo;': "’",
      '&lsquo;': "‘",
      '&rdquo;': "”",
      '&ldquo;': "“",
      '&hellip;': '…',
      '&mdash;': '—',
      '&ndash;': '–',
      '&bull;': '•',
    };
    entities.forEach((k, v) => t = t.replaceAll(k, v));
    // Numeric entities (&#1234; or &#x1F4A9;).
    t = t.replaceAllMapped(RegExp(r'&#(\d+);'), (m) {
      final code = int.tryParse(m.group(1)!);
      return code == null ? m.group(0)! : String.fromCharCode(code);
    });
    t = t.replaceAllMapped(RegExp(r'&#x([0-9a-fA-F]+);'), (m) {
      final code = int.tryParse(m.group(1)!, radix: 16);
      return code == null ? m.group(0)! : String.fromCharCode(code);
    });

    // Normalize whitespace: collapse runs of spaces/tabs, then runs of
    // blank lines → single blank line. Trim per line so bullets line up.
    t = t.replaceAll(RegExp(r'[ \t]+'), ' ');
    t = t
        .split('\n')
        .map((line) => line.trim())
        .join('\n')
        .replaceAll(RegExp(r'\n{3,}'), '\n\n')
        .trim();

    return t;
  }

  static String _logoLabel(String name) {
    final parts = name.trim().split(RegExp(r'\s+'));
    if (parts.isEmpty || parts.first.isEmpty) return '?';
    if (parts.length == 1) return parts.first.substring(0, 1).toUpperCase();
    return (parts[0][0] + parts[1][0]).toUpperCase();
  }

  static String _jobTypeFrom(String raw) {
    final s = raw.toLowerCase();
    if (s.contains('intern')) return 'internship';
    if (s.contains('part')) return 'partTime';
    return 'fullTime';
  }

  static String _workModeFrom(String haystack) {
    final s = haystack.toLowerCase();
    if (s.contains('remote')) return 'remote';
    if (s.contains('hybrid')) return 'hybrid';
    return 'onsite';
  }

  static String _relativeDate(String raw) {
    if (raw.isEmpty) return 'Recent';
    // Some APIs return unix seconds (RemoteOK 'date'), others ISO strings.
    DateTime? dt = DateTime.tryParse(raw);
    dt ??= () {
      final n = int.tryParse(raw);
      if (n == null) return null;
      // Heuristic: seconds if 10 digits, ms if 13.
      return n > 10000000000
          ? DateTime.fromMillisecondsSinceEpoch(n)
          : DateTime.fromMillisecondsSinceEpoch(n * 1000);
    }();
    if (dt == null) return 'Recent';
    final d = DateTime.now().difference(dt);
    if (d.inDays >= 365) return '${(d.inDays / 365).floor()}y ago';
    if (d.inDays >= 30) return '${(d.inDays / 30).floor()}mo ago';
    if (d.inDays >= 7) return '${(d.inDays / 7).floor()}w ago';
    if (d.inDays >= 1) return '${d.inDays}d ago';
    if (d.inHours >= 1) return '${d.inHours}h ago';
    return 'Just now';
  }

  static String _formatSalary(int? min, int? max, {String currency = 'GBP'}) {
    if (min == null && max == null) return 'Salary N/A';
    final sym = currency == 'GBP'
        ? '£'
        : currency == 'USD'
            ? '\$'
            : currency == 'EUR'
                ? '€'
                : '$currency ';
    String k(int n) => n >= 1000 ? '${(n / 1000).toStringAsFixed(0)}k' : '$n';
    if (min != null && max != null && min != max) {
      return '$sym${k(min)}–${k(max)} / yr';
    }
    return '$sym${k((max ?? min)!)} / yr';
  }

  static const _knownSkills = <String>[
    'Flutter', 'Dart', 'React', 'React Native', 'Node.js', 'Python', 'Java',
    'Kotlin', 'Swift', 'TypeScript', 'JavaScript', 'SQL', 'PostgreSQL',
    'MySQL', 'MongoDB', 'Firebase', 'AWS', 'Azure', 'GCP', 'Docker',
    'Kubernetes', 'Git', 'REST', 'GraphQL', 'Figma', 'UI/UX', 'Agile',
    'Scrum', 'CI/CD', 'Tailwind', 'Next.js', 'Vue', 'Angular', 'C++', 'C#',
    'Go', 'Rust', 'HTML', 'CSS', 'Excel', 'Power BI', 'Tableau',
    'Machine Learning', 'Deep Learning', 'NLP', 'LLM', 'LangChain',
    'OpenAI', 'Gemini', 'Hugging Face', 'Data Analysis', 'SEO',
    'Marketing', 'Sales',
  ];

  static List<String> _extractSkills(String description) {
    if (description.isEmpty) return const [];
    final hay = description.toLowerCase();
    return _knownSkills
        .where((s) => hay.contains(s.toLowerCase()))
        .take(8)
        .toList();
  }
}
