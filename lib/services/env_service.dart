import 'package:flutter_dotenv/flutter_dotenv.dart';

class EnvService {
  EnvService._();

  static String get supabaseUrl {
    final v = dotenv.maybeGet('SUPABASE_URL') ?? '';
    assert(v.isNotEmpty, 'SUPABASE_URL missing from .env');
    return v;
  }

  static String get supabaseAnonKey {
    final v = dotenv.maybeGet('SUPABASE_ANON_KEY') ?? '';
    assert(v.isNotEmpty, 'SUPABASE_ANON_KEY missing from .env');
    return v;
  }

  static String get geminiApiKey {
    final v = dotenv.maybeGet('GEMINI_API_KEY') ?? '';
    assert(v.isNotEmpty, 'GEMINI_API_KEY missing from .env');
    return v;
  }

  static String get openRouterApiKey =>
      dotenv.maybeGet('OPENROUTER_API_KEY') ?? '';

  /// Optional override for the OpenRouter model. When set (e.g.
  /// `deepseek/deepseek-v4-flash`) it is tried first in the OpenRouter
  /// chain; empty falls back to the built-in free-tier chain.
  static String get openRouterModel =>
      dotenv.maybeGet('OPENROUTER_MODEL') ?? '';

  /// Optional URL sent as the OpenRouter `HTTP-Referer` header. Empty
  /// falls back to the app's default referer.
  static String get openRouterSiteUrl =>
      dotenv.maybeGet('OPENROUTER_SITE_URL') ?? '';

  /// Preferred AI provider. When set to `openrouter`, the OpenRouter
  /// chain (with [openRouterModel] first) is tried before Cerebras and
  /// Gemini. Any other value keeps the default Cerebras → Gemini →
  /// OpenRouter order.
  static String get aiProvider =>
      (dotenv.maybeGet('AI_PROVIDER') ?? '').trim().toLowerCase();

  /// Cerebras free tier — grab a key at https://cloud.cerebras.ai
  /// (no credit card required, generous daily quota on Llama 3.3 70B).
  /// Empty = feature disabled, service silently skips Cerebras in the
  /// fallback chain.
  static String get cerebrasApiKey =>
      dotenv.maybeGet('CEREBRAS_API_KEY') ?? '';

  // ── Job search providers ────────────────────────────────────
  static String get adzunaAppId => dotenv.maybeGet('ADZUNA_APP_ID') ?? '';
  static String get adzunaAppKey => dotenv.maybeGet('ADZUNA_APP_KEY') ?? '';
  static String get joobleApiKey => dotenv.maybeGet('JOOBLE_API_KEY') ?? '';
}
