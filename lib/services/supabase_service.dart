import 'package:flutter/foundation.dart';
import 'package:smart_job/services/env_service.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class SupabaseService {
  SupabaseService._();
  static final SupabaseService instance = SupabaseService._();

  static Future<void> init() async {
    await Supabase.initialize(
      url: EnvService.supabaseUrl,
      anonKey: EnvService.supabaseAnonKey,
    );
  }

  SupabaseClient get client => Supabase.instance.client;

  User? get currentUser => client.auth.currentUser;
  bool get isSignedIn => currentUser != null;

  /// Ensure we have an authenticated session. Uses anonymous sign-in as a
  /// fallback so CV upload always has a user_id. Email auth is preferred.
  Future<User> ensureSignedIn() async {
    final existing = client.auth.currentUser;
    if (existing != null) return existing;
    final res = await client.auth.signInAnonymously();
    final u = res.user;
    if (u == null) {
      throw StateError('Anonymous sign-in returned no user');
    }
    return u;
  }

  String get userIdOrThrow {
    final u = client.auth.currentUser;
    if (u == null) {
      throw StateError('No authenticated user');
    }
    return u.id;
  }

  // ── Auth ────────────────────────────────────────────────────
  Future<AuthResponse> signUpEmail({
    required String email,
    required String password,
    required String firstName,
    required String lastName,
  }) async {
    return client.auth.signUp(
      email: email,
      password: password,
      data: {
        'first_name': firstName,
        'last_name': lastName,
        'full_name': '$firstName $lastName'.trim(),
      },
    );
  }

  Future<AuthResponse> signInEmail({
    required String email,
    required String password,
  }) async {
    return client.auth
        .signInWithPassword(email: email, password: password)
        .timeout(const Duration(seconds: 25), onTimeout: () {
      throw Exception(
          'Login timed out. Check your internet connection and retry.');
    });
  }

  Future<void> signOut() async {
    try {
      await client.auth.signOut();
    } catch (e) {
      debugPrint('[SupabaseService] signOut error: $e');
    }
  }

  /// Launches the Supabase OAuth flow for Google. Supabase opens a browser
  /// tab (web) or Custom Tab (mobile), the user picks their Google account,
  /// and Supabase redirects back with a valid session. This method returns
  /// as soon as the flow is launched; listen to `auth.onAuthStateChange`
  /// for the completed session.
  ///
  /// SETUP REQUIRED: Supabase Dashboard → Authentication → Providers →
  /// Google:
  ///   1. Enable Google provider.
  ///   2. Add your Google OAuth Client ID and Secret (create them in
  ///      Google Cloud Console → APIs & Services → Credentials).
  ///   3. Set the authorized redirect URI to:
  ///      https://abwnoduhiznohuevtsss.supabase.co/auth/v1/callback
  Future<bool> signInWithGoogle() async {
    try {
      // Web: hand the session back to whatever origin the Flutter web
      //      app is running at (localhost:XXXX in dev, your prod host
      //      in prod). Supabase appends the OAuth fragment there and
      //      the supabase_flutter SDK picks it up automatically.
      // Mobile: use the deep-link scheme registered in
      //         AndroidManifest.xml / Info.plist. This MUST also be
      //         listed under "Additional Redirect URLs" in
      //         Supabase Dashboard → Authentication → URL Configuration.
      final redirect = kIsWeb
          ? Uri.base.origin
          : 'smartjob://login-callback';
      return await client.auth.signInWithOAuth(
        OAuthProvider.google,
        redirectTo: redirect,
      );
    } catch (e) {
      debugPrint('[SupabaseService] Google sign-in error: $e');
      rethrow;
    }
  }

  // ── Storage: cvs bucket ─────────────────────────────────────
  Future<String> uploadCvFile({
    required Uint8List bytes,
    required String fileName,
  }) async {
    final userId = userIdOrThrow;
    final ts = DateTime.now().millisecondsSinceEpoch;
    final ext = fileName.toLowerCase().endsWith('.docx') ? 'docx' : 'pdf';
    final objectPath = '$userId/$ts.$ext';

    await client.storage.from('cvs').uploadBinary(
          objectPath,
          bytes,
          fileOptions: FileOptions(
            contentType: ext == 'docx'
                ? 'application/vnd.openxmlformats-officedocument.wordprocessingml.document'
                : 'application/pdf',
            upsert: true,
          ),
        );

    // Signed URL valid for 30 days for download/share inside the app.
    final signed = await client.storage
        .from('cvs')
        .createSignedUrl(objectPath, 60 * 60 * 24 * 30);

    // Mirror into legacy cv_files bookkeeping (best-effort).
    try {
      await client
          .from('cv_files')
          .update({'is_active': false})
          .eq('user_id', userId);
      await client.from('cv_files').insert({
        'user_id': userId,
        'file_url': signed,
        'file_name': fileName,
        'is_active': true,
      });
    } catch (_) {}

    return signed;
  }

  // ── Storage: avatars bucket ─────────────────────────────────
  Future<String> uploadAvatar({
    required Uint8List bytes,
    required String fileName,
  }) async {
    final userId = userIdOrThrow;
    final ts = DateTime.now().millisecondsSinceEpoch;
    final lower = fileName.toLowerCase();
    final ext = lower.endsWith('.png')
        ? 'png'
        : lower.endsWith('.webp')
            ? 'webp'
            : 'jpg';
    final objectPath = '$userId/$ts.$ext';

    await client.storage.from('avatars').uploadBinary(
          objectPath,
          bytes,
          fileOptions: FileOptions(
            contentType: ext == 'png'
                ? 'image/png'
                : ext == 'webp'
                    ? 'image/webp'
                    : 'image/jpeg',
            upsert: true,
          ),
        );

    final publicUrl =
        client.storage.from('avatars').getPublicUrl(objectPath);
    // Cache-bust so UI refreshes immediately after a new upload.
    final url = '$publicUrl?t=$ts';

    try {
      await client.from('profiles').update({
        'avatar_url': url,
      }).eq('id', userId);
    } catch (e) {
      debugPrint('[SupabaseService] profiles avatar_url update skipped: $e');
    }
    return url;
  }

  // ── profiles: read ───────────────────────────────────────────
  Future<Map<String, dynamic>?> getProfile() async {
    final u = client.auth.currentUser;
    if (u == null) return null;
    try {
      return await client
          .from('profiles')
          .select()
          .eq('id', u.id)
          .maybeSingle()
          .timeout(const Duration(seconds: 10));
    } catch (e) {
      debugPrint('[SupabaseService] getProfile failed: $e');
      return null;
    }
  }

  // ── cv_data ─────────────────────────────────────────────────
  Future<Map<String, dynamic>> upsertCvData(
      Map<String, dynamic> row) async {
    final userId = userIdOrThrow;
    final payload = Map<String, dynamic>.from(row);
    payload['user_id'] = userId;
    payload['updated_at'] = DateTime.now().toUtc().toIso8601String();

    final saved = await client
        .from('cv_data')
        .upsert(payload, onConflict: 'user_id')
        .select()
        .single();
    return Map<String, dynamic>.from(saved as Map);
  }

  Future<Map<String, dynamic>?> getCvData() async {
    final userId = userIdOrThrow;
    return client
        .from('cv_data')
        .select()
        .eq('user_id', userId)
        .maybeSingle();
  }

  // Legacy name kept so older callers keep compiling.
  Future<Map<String, dynamic>?> fetchCvData() => getCvData();

  // ── cv_analysis ─────────────────────────────────────────────
  Future<Map<String, dynamic>> upsertCvAnalysis(
      Map<String, dynamic> analysis) async {
    final userId = userIdOrThrow;
    final payload = Map<String, dynamic>.from(analysis);
    payload['user_id'] = userId;
    payload['analyzed_at'] = DateTime.now().toUtc().toIso8601String();

    final saved = await client
        .from('cv_analysis')
        .upsert(payload, onConflict: 'user_id')
        .select()
        .single();
    return Map<String, dynamic>.from(saved as Map);
  }

  Future<Map<String, dynamic>?> getCvAnalysis() async {
    final userId = userIdOrThrow;
    return client
        .from('cv_analysis')
        .select()
        .eq('user_id', userId)
        .maybeSingle();
  }

  // Legacy alias.
  Future<Map<String, dynamic>?> fetchLatestAnalysis() => getCvAnalysis();

  /// Legacy signature — routes to the new upsert.
  Future<Map<String, dynamic>> insertCvAnalysis({
    required String cvDataId,
    required Map<String, dynamic> analysis,
  }) async {
    return upsertCvAnalysis(analysis);
  }

  // ── profiles ────────────────────────────────────────────────
  Future<void> updateProfileCvFields({
    String? cvUrl,
    String? cvText,
    num? cvScore,
    num? cvAtsScore,
  }) async {
    final userId = userIdOrThrow;
    final payload = <String, dynamic>{
      if (cvUrl != null) 'cv_url': cvUrl,
      if (cvText != null) 'cv_text': cvText,
      if (cvScore != null) 'cv_score': cvScore,
      if (cvAtsScore != null) 'cv_ats_score': cvAtsScore,
      'cv_last_analyzed_at': DateTime.now().toUtc().toIso8601String(),
    };
    if (payload.length == 1) return; // only the timestamp — nothing to write
    try {
      await client.from('profiles').update(payload).eq('id', userId);
    } catch (e) {
      debugPrint('[SupabaseService] updateProfileCvFields skipped: $e');
    }
  }

  // ── cv_suggestions ──────────────────────────────────────────
  Future<void> saveCvSuggestion({
    required String type,
    required String suggestion,
    required String priority,
  }) async {
    final userId = userIdOrThrow;
    try {
      await client.from('cv_suggestions').insert({
        'user_id': userId,
        'suggestion_type': type,
        'suggestion': suggestion,
        'priority': priority,
      });
    } catch (e) {
      debugPrint('[SupabaseService] saveCvSuggestion skipped: $e');
    }
  }

  Future<List<Map<String, dynamic>>> getCvSuggestions() async {
    final userId = userIdOrThrow;
    try {
      final rows = await client
          .from('cv_suggestions')
          .select()
          .eq('user_id', userId)
          .order('created_at', ascending: false);
      return List<Map<String, dynamic>>.from(
          (rows as List).map((r) => Map<String, dynamic>.from(r as Map)));
    } catch (e) {
      debugPrint('[SupabaseService] getCvSuggestions skipped: $e');
      return const [];
    }
  }
}
