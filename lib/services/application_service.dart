import 'package:flutter/foundation.dart';
import 'package:smart_job/domain/models/application.dart';
import 'package:smart_job/domain/models/job.dart';
import 'package:smart_job/services/supabase_service.dart';

/// In-memory broadcaster + Supabase-backed CRUD for applications +
/// saved jobs. Screens listen to [stream] so the Applications tab and
/// Home bookmarks stay in sync without a heavyweight state library.
class ApplicationService {
  ApplicationService._();
  static final ApplicationService instance = ApplicationService._();

  /// All rows the current user owns (both applied and saved). Populated
  /// by [refresh] and mutated by [applyTo]/[toggleSave].
  final List<Map<String, dynamic>> _rows = [];

  /// Widgets can listen with ValueListenableBuilder for live updates.
  final ValueNotifier<int> revision = ValueNotifier<int>(0);

  List<Map<String, dynamic>> get rows => List.unmodifiable(_rows);

  List<Application> get applications => _rows
      .where((r) => r['status'] != 'saved')
      .map(_applicationFromRow)
      .toList();

  List<Job> get savedJobs => _rows
      .where((r) => r['status'] == 'saved')
      .map(_jobFromRow)
      .toList();

  /// True if the user has a non-saved row for this job id.
  bool hasApplied(String jobId) => _rows
      .any((r) => r['job_id'] == jobId && r['status'] != 'saved');

  /// Reconstruct the full [Job] behind an application id so callers can
  /// navigate to the job details route from the Applications tab.
  Job? jobForApplicationId(String applicationId) {
    final row = _rows.firstWhere(
      (r) => r['id']?.toString() == applicationId,
      orElse: () => const {},
    );
    if (row.isEmpty) return null;
    return _jobFromRow(row);
  }

  /// True if the user has saved this job id.
  bool isSaved(String jobId) =>
      _rows.any((r) => r['job_id'] == jobId && r['status'] == 'saved');

  Future<void> refresh() async {
    if (!SupabaseService.instance.isSignedIn) {
      _rows.clear();
      revision.value++;
      return;
    }
    try {
      final uid = SupabaseService.instance.userIdOrThrow;
      final res = await SupabaseService.instance.client
          .from('applications')
          .select()
          .eq('user_id', uid)
          .order('updated_at', ascending: false);
      _rows
        ..clear()
        ..addAll(List<Map<String, dynamic>>.from(res));
      revision.value++;
    } catch (e) {
      debugPrint('[ApplicationService] refresh failed: $e');
    }
  }

  /// Apply to [job]. Upserts on (user_id, job_id) so tapping Apply on a
  /// previously-saved job promotes the row from 'saved' to 'pending'.
  Future<void> applyTo(Job job) async {
    await SupabaseService.instance.ensureSignedIn();
    final uid = SupabaseService.instance.userIdOrThrow;
    final payload = _payloadFromJob(job, uid, status: 'pending');
    try {
      await SupabaseService.instance.client
          .from('applications')
          .upsert(payload, onConflict: 'user_id,job_id');
      await refresh();
    } catch (e) {
      debugPrint('[ApplicationService] applyTo failed: $e');
      rethrow;
    }
  }

  /// Toggle saved state. If the job isn't tracked yet, inserts with
  /// status='saved'. If it's saved, deletes the row. If it's already
  /// applied (pending/etc), leaves it alone — you can't unsave an
  /// application.
  Future<void> toggleSave(Job job) async {
    await SupabaseService.instance.ensureSignedIn();
    final uid = SupabaseService.instance.userIdOrThrow;

    final existing = _rows.firstWhere(
      (r) => r['job_id'] == job.id,
      orElse: () => const {},
    );

    try {
      if (existing.isEmpty) {
        // Upsert (not insert) so a stale local cache + an existing row
        // in Supabase doesn't trip the (user_id, job_id) unique
        // constraint with a Postgres 23505 error in the user's face.
        final payload = _payloadFromJob(job, uid, status: 'saved');
        await SupabaseService.instance.client
            .from('applications')
            .upsert(payload, onConflict: 'user_id,job_id');
      } else if (existing['status'] == 'saved') {
        await SupabaseService.instance.client
            .from('applications')
            .delete()
            .eq('user_id', uid)
            .eq('job_id', job.id);
      }
      // If status is pending/interview/accepted/rejected, do nothing.
      await refresh();
    } catch (e) {
      debugPrint('[ApplicationService] toggleSave failed: $e');
      rethrow;
    }
  }

  // ── Row <-> model mapping ───────────────────────────────────
  static Map<String, dynamic> _payloadFromJob(
    Job job,
    String userId, {
    required String status,
  }) =>
      {
        'user_id': userId,
        'job_id': job.id,
        'job_title': job.title,
        'company': job.companyName,
        'logo_label': job.logoLabel,
        'location': job.location,
        'status': status,
        'match_score': job.matchScore,
        'apply_url': job.applyUrl,
        'job_snapshot': job.toJson(),
        'updated_at': DateTime.now().toUtc().toIso8601String(),
      };

  static Application _applicationFromRow(Map<String, dynamic> r) => Application(
        id: r['id']?.toString() ?? '',
        jobTitle: r['job_title']?.toString() ?? '',
        company: r['company']?.toString() ?? '',
        logoLabel: r['logo_label']?.toString() ?? '',
        status: r['status']?.toString() ?? 'pending',
        appliedAt: _relative(r['applied_at']?.toString() ?? ''),
        matchScore: (r['match_score'] as num?)?.toDouble() ?? 0.0,
      );

  static Job _jobFromRow(Map<String, dynamic> r) {
    final snap = (r['job_snapshot'] as Map?)?.cast<String, dynamic>() ?? {};
    if (snap.isNotEmpty) {
      return Job.fromJson(snap).copyWith(isSaved: true);
    }
    // Fallback when snapshot wasn't captured (should not happen).
    return Job(
      id: r['job_id']?.toString() ?? '',
      title: r['job_title']?.toString() ?? '',
      companyName: r['company']?.toString() ?? '',
      logoLabel: r['logo_label']?.toString() ?? '',
      source: 'Saved',
      postedLabel: '',
      location: r['location']?.toString() ?? '',
      salary: '',
      jobType: 'fullTime',
      workMode: 'onsite',
      matchScore: (r['match_score'] as num?)?.toDouble() ?? 0.0,
      isSaved: true,
      hasEasyApply: false,
      skills: const [],
      description: '',
      matchedSkills: const [],
      applyUrl: r['apply_url']?.toString() ?? '',
    );
  }

  static String _relative(String iso) {
    final dt = DateTime.tryParse(iso);
    if (dt == null) return 'Recently';
    final d = DateTime.now().difference(dt);
    if (d.inDays >= 30) return '${(d.inDays / 30).floor()}mo ago';
    if (d.inDays >= 7) return '${(d.inDays / 7).floor()}w ago';
    if (d.inDays >= 1) return '${d.inDays}d ago';
    if (d.inHours >= 1) return '${d.inHours}h ago';
    return 'Just now';
  }
}
