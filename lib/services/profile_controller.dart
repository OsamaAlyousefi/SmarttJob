import 'package:flutter/foundation.dart';
import 'package:smart_job/domain/models/profile.dart';
import 'package:smart_job/navigation/app_router.dart';
import 'package:smart_job/services/supabase_service.dart';

/// Source of truth for the signed-in user's profile: first/last name,
/// email, location, avatar URL. Hydrated from Supabase `profiles` row
/// and the CV store. Exposes a ValueNotifier so the header + profile
/// screen rebuild immediately after uploads / edits.
class ProfileController {
  ProfileController._();
  static final ProfileController instance = ProfileController._();

  final ValueNotifier<Profile> profile = ValueNotifier<Profile>(_empty);

  static const _empty = Profile(
    firstName: '',
    lastName: '',
    email: '',
    photoLabel: '',
    title: '',
    location: '',
    publicProfileEnabled: false,
  );

  /// Build a fresh Profile from whatever's loaded in CvStore + the
  /// current Supabase session + the `profiles` row. Safe to call often.
  Future<void> hydrate() async {
    if (!SupabaseService.instance.isSignedIn) {
      profile.value = _empty;
      return;
    }
    final session = SupabaseService.instance.currentUser;
    final meta = session?.userMetadata ?? const {};
    final cv = CvStore.current;
    final row = await SupabaseService.instance.getProfile();

    String s(dynamic v) => v?.toString() ?? '';

    // Auth metadata is set on signup and is uniquely tied to this
    // session's user — it wins over CvStore, which can hold residual
    // values from a previous session before the new user's cv_data row
    // arrives.
    final first = _firstNonEmpty([
      s(meta['first_name']),
      _splitFirst(s(row?['full_name'])),
      cv.firstName,
    ]);
    final last = _firstNonEmpty([
      s(meta['last_name']),
      _splitLast(s(row?['full_name'])),
      cv.lastName,
    ]);
    final email =
        _firstNonEmpty([session?.email ?? '', s(row?['email']), cv.email]);
    final title = _firstNonEmpty([s(row?['title']), cv.professionalSummary]);
    final location = s(row?['location']);
    final avatar = s(row?['avatar_url']);

    profile.value = Profile(
      firstName: first,
      lastName: last,
      email: email,
      photoLabel: _initials(first, last),
      title: title.isEmpty ? 'Looking for opportunities' : title,
      location: location,
      avatarUrl: avatar,
      publicProfileEnabled: true,
    );
  }

  Future<void> uploadAvatar({
    required Uint8List bytes,
    required String fileName,
  }) async {
    final url = await SupabaseService.instance.uploadAvatar(
      bytes: bytes,
      fileName: fileName,
    );
    profile.value = profile.value.copyWith(avatarUrl: url);
  }

  static String _firstNonEmpty(List<String> candidates) {
    for (final c in candidates) {
      final t = c.trim();
      if (t.isNotEmpty) return t;
    }
    return '';
  }

  static String _splitFirst(String fullName) {
    final parts = fullName.trim().split(RegExp(r'\s+'));
    return parts.isEmpty ? '' : parts.first;
  }

  static String _splitLast(String fullName) {
    final parts = fullName.trim().split(RegExp(r'\s+'));
    return parts.length < 2 ? '' : parts.sublist(1).join(' ');
  }

  static String _initials(String first, String last) {
    String take(String s) => s.isEmpty ? '' : s[0].toUpperCase();
    final combined = '${take(first)}${take(last)}';
    return combined.isEmpty ? '?' : combined;
  }
}
