import 'dart:async';
import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:smart_job/services/env_service.dart';
import 'package:smart_job/services/pdf_text_service.dart';

/// Multi-provider AI service with automatic fallback:
///   Gemini → Cerebras (free, huge daily quota) → OpenRouter chain
/// Cerebras sits between Gemini and OpenRouter because it has a
/// generous free tier independent of OpenRouter's shared pool. Add
/// `CEREBRAS_API_KEY=...` to .env (get one at https://cloud.cerebras.ai
/// — no credit card required) to activate it; if the key is empty the
/// service silently skips Cerebras and goes straight to OpenRouter.
///
/// On Gemini 429 we parse the retry-delay from the response body and
/// wait that long for a single retry before failing over. OpenRouter
/// models are tried in order; on 429/5xx/timeout we move to the next.
/// All CV-related AI calls in the app must go through
/// [AiService.instance].
class AiService {
  AiService._();
  static final AiService instance = AiService._();

  // ── Models ────────────────────────────────────────────────────────
  static const _geminiModel = 'gemini-2.5-flash';
  static const _geminiBase =
      'https://generativelanguage.googleapis.com/v1beta/models';
  static const _openRouterUrl =
      'https://openrouter.ai/api/v1/chat/completions';
  static const _cerebrasUrl =
      'https://api.cerebras.ai/v1/chat/completions';

  /// Static fallback chain of Cerebras models, used only when the live
  /// `/v1/models` probe fails. The runtime probe in [_runCerebrasChain]
  /// normally replaces this with whatever the account actually has. IDs
  /// below are the verified catalog as of 2026-04-24.
  static const List<(String, String)> _cerebrasChain = [
    ('qwen-3-235b-a22b-instruct-2507', 'Cerebras Qwen 3 235B'),
    ('gpt-oss-120b', 'Cerebras GPT-OSS 120B'),
    ('zai-glm-4.7', 'Cerebras GLM 4.7'),
    ('llama3.1-8b', 'Cerebras Llama 3.1 8B'),
  ];

  /// Ordered fallback chain of free-tier OpenRouter models. Each entry is
  /// `(openrouter_model_id, human_readable_label)`. IDs verified against
  /// https://openrouter.ai/api/v1/models — if OpenRouter deprecates any
  /// of these, that endpoint (or https://openrouter.ai/models?max_price=0)
  /// is the source of truth for the latest free-tier slugs.
  ///
  /// The chain deliberately mixes providers (Meta, OpenAI-OSS, Google,
  /// Nous) so a single upstream outage never empties the chain.
  static const List<(String, String)> _openRouterChain = [
    (
      'meta-llama/llama-3.3-70b-instruct:free',
      'Llama 3.3 70B',
    ),
    (
      'openai/gpt-oss-120b:free',
      'GPT-OSS 120B',
    ),
    (
      'google/gemma-3-27b-it:free',
      'Gemma 3 27B',
    ),
    (
      'nousresearch/hermes-3-llama-3.1-405b:free',
      'Hermes 3 405B',
    ),
  ];

  String get _geminiKey => EnvService.geminiApiKey;
  String get _openRouterKey => EnvService.openRouterApiKey;
  String get _cerebrasKey => EnvService.cerebrasApiKey;

  /// User-configured OpenRouter model (e.g. `deepseek/deepseek-v4-flash`),
  /// empty if unset. When present it leads the OpenRouter chain.
  String get _openRouterModel => EnvService.openRouterModel.trim();

  /// The OpenRouter chain with the configured [_openRouterModel] (if any)
  /// promoted to the front, the built-in free-tier models following as
  /// fallback. Duplicates of the configured model are dropped.
  List<(String, String)> get _resolvedOpenRouterChain {
    final configured = _openRouterModel;
    if (configured.isEmpty) return _openRouterChain;
    final rest =
        _openRouterChain.where((m) => m.$1 != configured).toList();
    return [(configured, 'OpenRouter $configured'), ...rest];
  }

  String _lastProvider = 'none';
  String get lastProvider => _lastProvider;

  /// Cached list of Cerebras model IDs fetched live from `/v1/models`.
  /// Populated lazily on the first call to [_runCerebrasChain] so we
  /// never guess at slugs — the account's real catalog drives the chain.
  List<String>? _cerebrasLiveModels;

  /// One-shot diagnostic that hits Cerebras's `/v1/models` endpoint with
  /// the user's key and prints every model ID available to that account.
  /// Uses `print` (not `debugPrint`) so Flutter web's log throttle never
  /// swallows it. Also populates [_cerebrasLiveModels] so later chain
  /// calls use real slugs instead of guesses.
  Future<void> printCerebrasModels() async {
    if (_cerebrasKey.isEmpty) {
      // ignore: avoid_print
      print('[AiService] Cerebras key empty — skipping model probe.');
      return;
    }
    try {
      final res = await http.get(
        Uri.parse('https://api.cerebras.ai/v1/models'),
        headers: {'Authorization': 'Bearer $_cerebrasKey'},
      ).timeout(const Duration(seconds: 10));
      if (res.statusCode != 200) {
        // ignore: avoid_print
        print(
            '[AiService] Cerebras /v1/models HTTP ${res.statusCode}: ${res.body}');
        return;
      }
      final decoded = jsonDecode(res.body);
      final data = (decoded is Map<String, dynamic>)
          ? decoded['data']
          : null;
      if (data is List) {
        final ids = data
            .whereType<Map>()
            .map((m) => m['id']?.toString() ?? '')
            .where((s) => s.isNotEmpty)
            .toList();
        _cerebrasLiveModels = ids;
        // ignore: avoid_print
        print(
            '[AiService] Cerebras available models (${ids.length}): ${ids.join(', ')}');
      } else {
        // ignore: avoid_print
        print('[AiService] Cerebras /v1/models unexpected body: ${res.body}');
      }
    } catch (e) {
      // ignore: avoid_print
      print('[AiService] Cerebras /v1/models probe failed: $e');
    }
  }

  // ── Public API ────────────────────────────────────────────────────

  /// Text-only generation with automatic provider fallback.
  ///
  /// Order is Cerebras → Gemini → OpenRouter. Gemini's 20-req/day free
  /// tier gets exhausted by the CV flow alone, so trying Gemini first
  /// costs ~2s of 429 + retry on every call. Cerebras's large free pool
  /// succeeds most of the time, which keeps steady-state latency low.
  /// Gemini is only retained as a secondary fallback in case the user
  /// rotates keys or the Cerebras pool is briefly unavailable.
  Future<String> generate(String prompt, {bool jsonMode = false}) async {
    // 0. If the user pinned OpenRouter via AI_PROVIDER=openrouter, try it
    //    first so the configured OPENROUTER_MODEL actually gets used.
    //    Cerebras/Gemini remain as fallbacks if OpenRouter fails.
    if (EnvService.aiProvider == 'openrouter' && _openRouterKey.isNotEmpty) {
      try {
        return await _runOpenRouterChain(prompt, jsonMode: jsonMode);
      } catch (e) {
        debugPrint(
            '[AiService] OpenRouter (primary) failed: $e — falling back to Cerebras');
      }
    }

    // 1. Cerebras chain (primary — huge free quota, fast)
    try {
      return await _runCerebrasChain(prompt, jsonMode: jsonMode);
    } catch (e) {
      debugPrint(
          '[AiService] Cerebras chain failed: $e — falling back to Gemini');
    }

    // 2. Gemini (may be quota-exhausted on the free tier)
    try {
      final result = await _callGemini(prompt, jsonMode: jsonMode);
      if (result.isNotEmpty) {
        _lastProvider = 'Gemini';
        return result;
      }
    } catch (e) {
      debugPrint(
          '[AiService] Gemini failed: $e — falling back to OpenRouter chain');
    }

    // 3. OpenRouter chain (free-tier shared pool, often upstream-throttled)
    return _runOpenRouterChain(prompt, jsonMode: jsonMode);
  }

  /// Multimodal generation (PDF/DOCX + prompt). Gemini-only for the file
  /// itself — OpenRouter fallback degrades to text-only with the prompt.
  Future<String> generateWithFile({
    required String prompt,
    required Uint8List fileBytes,
    required String mimeType,
    bool jsonMode = false,
  }) async {
    try {
      final result = await _callGeminiWithFile(
        prompt: prompt,
        fileBytes: fileBytes,
        mimeType: mimeType,
        jsonMode: jsonMode,
      );
      if (result.isNotEmpty) {
        _lastProvider = 'Gemini';
        return result;
      }
    } catch (e) {
      debugPrint(
          '[AiService] Gemini (file) failed: $e — falling back to text-only OpenRouter chain');
    }

    // Gemini multimodal failed. Extract PDF text client-side so
    // text-only providers (Cerebras/OpenRouter) see the real CV content
    // instead of inventing generic data.
    String fileText = '';
    if (mimeType == 'application/pdf') {
      fileText = PdfTextService.extractText(fileBytes);
      // ignore: avoid_print
      print(
          '[AiService] PDF client-side text extracted: ${fileText.length} chars');
    }

    final degraded = fileText.isNotEmpty
        ? '$prompt\n\n=== FILE CONTENT (extracted client-side) ===\n$fileText'
        : '$prompt\n\n(Note: the original request included a binary file '
            'which this provider cannot read. Respond based on the prompt '
            'alone.)';

    try {
      return await _runCerebrasChain(degraded, jsonMode: jsonMode);
    } catch (e) {
      debugPrint(
          '[AiService] Cerebras chain (file fallback) failed: $e — trying OpenRouter');
    }
    return _runOpenRouterChain(degraded, jsonMode: jsonMode);
  }

  // ── Cerebras fallback chain ───────────────────────────────────────

  Future<String> _runCerebrasChain(String prompt,
      {required bool jsonMode}) async {
    if (_cerebrasKey.isEmpty) {
      throw Exception('CEREBRAS_API_KEY not set');
    }

    // Fetch the live model catalog on first use so we never guess slugs.
    // If the probe fails, fall back to the static chain below.
    if (_cerebrasLiveModels == null) {
      await printCerebrasModels();
    }

    final List<(String, String)> chain;
    final live = _cerebrasLiveModels;
    if (live != null && live.isNotEmpty) {
      // Cerebras's /v1/models lists every public slug but some 404 on
      // chat-completions because the account hasn't been granted access.
      // Filter out the prefixes we've verified are locked on this account.
      final accessible = live.where((id) {
        final s = id.toLowerCase();
        if (s.startsWith('zai-')) return false;
        if (s.startsWith('gpt-oss-')) return false;
        return true;
      }).toList();

      int rank(String id) {
        final s = id.toLowerCase();
        if (s.contains('235b')) return 0;
        if (s.contains('120b')) return 1;
        if (s.contains('70b')) return 2;
        if (s.contains('32b')) return 3;
        if (s.contains('17b')) return 4;
        if (s.contains('8b')) return 5;
        return 6;
      }

      final sorted = [...accessible]
        ..sort((a, b) => rank(a).compareTo(rank(b)));
      chain = sorted.map((id) => (id, 'Cerebras $id')).toList();
      // ignore: avoid_print
      print(
          '[AiService] Cerebras chain order: ${sorted.join(' > ')}');
    } else {
      chain = _cerebrasChain;
    }

    for (var i = 0; i < chain.length; i++) {
      final (modelId, label) = chain[i];
      try {
        final result = await _callCerebras(
          prompt,
          jsonMode: jsonMode,
          model: modelId,
        );
        if (result.isNotEmpty) {
          _lastProvider = label;
          // ignore: avoid_print
          print(
              '[AiService] $label succeeded (${result.length} chars)');
          return result;
        }
      } catch (e) {
        final isLast = i == chain.length - 1;
        debugPrint(
            '[AiService] $label failed: $e${isLast ? '' : ' — trying next Cerebras model'}');
        if (isLast) rethrow;
      }
    }
    throw Exception('Cerebras chain exhausted');
  }

  Future<String> _callCerebras(
    String prompt, {
    required bool jsonMode,
    required String model,
  }) async {
    final body = <String, dynamic>{
      'model': model,
      'messages': [
        if (jsonMode)
          {
            'role': 'system',
            'content':
                'You are a helpful assistant. Respond with valid JSON only — no prose, no markdown fences.',
          },
        {'role': 'user', 'content': prompt},
      ],
      if (jsonMode) 'response_format': {'type': 'json_object'},
    };
    final headers = {
      'Content-Type': 'application/json',
      'Authorization': 'Bearer $_cerebrasKey',
    };

    http.Response? res;
    for (var attempt = 0; attempt < 2; attempt++) {
      try {
        res = await http
            .post(Uri.parse(_cerebrasUrl),
                headers: headers, body: jsonEncode(body))
            .timeout(const Duration(seconds: 60));
        if (res.statusCode == 200) break;
        throw Exception('Cerebras HTTP ${res.statusCode}: ${res.body}');
      } on TimeoutException {
        if (attempt == 0) {
          debugPrint('[AiService] Cerebras/$model timeout — retrying in 2s...');
          await Future<void>.delayed(const Duration(seconds: 2));
          continue;
        }
        rethrow;
      }
    }

    if (res == null || res.statusCode != 200) {
      throw Exception('Cerebras/$model failed: HTTP ${res?.statusCode}');
    }
    final decoded = jsonDecode(res.body) as Map<String, dynamic>;
    final choices = decoded['choices'] as List<dynamic>?;
    if (choices == null || choices.isEmpty) {
      throw Exception('Cerebras/$model returned no choices: ${res.body}');
    }
    final message = (choices.first as Map<String, dynamic>)['message']
        as Map<String, dynamic>?;
    final content = message?['content'] as String?;
    if (content == null || content.isEmpty) {
      throw Exception('Cerebras/$model returned empty content: ${res.body}');
    }
    return content;
  }

  // ── OpenRouter fallback chain ─────────────────────────────────────

  Future<String> _runOpenRouterChain(String prompt,
      {required bool jsonMode}) async {
    if (_openRouterKey.isEmpty) {
      throw Exception('Both AI providers failed. Please try again.');
    }

    final chain = _resolvedOpenRouterChain;
    for (var i = 0; i < chain.length; i++) {
      final (modelId, label) = chain[i];
      try {
        final result = await _callOpenRouter(
          prompt,
          jsonMode: jsonMode,
          model: modelId,
        );
        if (result.isNotEmpty) {
          _lastProvider = label;
          return result;
        }
      } catch (e) {
        final isLast = i == chain.length - 1;
        debugPrint(
            '[AiService] OpenRouter/$label failed: $e${isLast ? '' : ' — trying next model'}');
        if (isLast) break;
      }
    }

    throw Exception(
        'All AI providers are rate-limited right now. Please try again in a minute.');
  }

  // ── Gemini ────────────────────────────────────────────────────────
  /// Gemini can be slow on its first call. Give each attempt 60s. On 429,
  /// parse the server's retry delay and wait that duration once before
  /// giving up so the OpenRouter chain can take over.
  Future<String> _callGemini(String prompt, {required bool jsonMode}) async {
    if (_geminiKey.isEmpty) {
      throw Exception('GEMINI_API_KEY is empty');
    }
    final uri = Uri.parse(
        '$_geminiBase/$_geminiModel:generateContent?key=$_geminiKey');
    final body = <String, dynamic>{
      'contents': [
        {
          'parts': [
            {'text': prompt},
          ],
        },
      ],
      if (jsonMode)
        'generationConfig': {'responseMimeType': 'application/json'},
    };
    return _geminiPostWithRetry(uri, body);
  }

  Future<String> _callGeminiWithFile({
    required String prompt,
    required Uint8List fileBytes,
    required String mimeType,
    required bool jsonMode,
  }) async {
    if (_geminiKey.isEmpty) {
      throw Exception('GEMINI_API_KEY is empty');
    }
    final uri = Uri.parse(
        '$_geminiBase/$_geminiModel:generateContent?key=$_geminiKey');
    final body = <String, dynamic>{
      'contents': [
        {
          'parts': [
            {'text': prompt},
            {
              'inline_data': {
                'mime_type': mimeType,
                'data': base64Encode(fileBytes),
              },
            },
          ],
        },
      ],
      if (jsonMode)
        'generationConfig': {'responseMimeType': 'application/json'},
    };
    return _geminiPostWithRetry(uri, body);
  }

  Future<String> _geminiPostWithRetry(
      Uri uri, Map<String, dynamic> body) async {
    for (var attempt = 0; attempt < 2; attempt++) {
      try {
        final res = await http
            .post(
              uri,
              headers: const {'Content-Type': 'application/json'},
              body: jsonEncode(body),
            )
            .timeout(const Duration(seconds: 60));
        if (res.statusCode == 200) {
          return _extractGeminiText(res.body);
        }

        // 429: try to parse the server's retryDelay and wait for it.
        if (res.statusCode == 429 && attempt == 0) {
          final wait = _parseGeminiRetryDelay(res.body);
          if (wait != null &&
              wait.inSeconds > 0 &&
              wait.inSeconds <= 60) {
            debugPrint(
                '[AiService] Gemini 429 — server asked for ${wait.inSeconds}s, retrying...');
            await Future<void>.delayed(wait);
            continue;
          }
          // No delay hint or one too long to wait — bail to OpenRouter.
          throw Exception('Gemini HTTP 429: ${res.body}');
        }

        // Retry once on 5xx.
        if (res.statusCode >= 500 && attempt == 0) {
          debugPrint(
              '[AiService] Gemini ${res.statusCode} — retrying in 2s...');
          await Future<void>.delayed(const Duration(seconds: 2));
          continue;
        }
        throw Exception('Gemini HTTP ${res.statusCode}: ${res.body}');
      } on TimeoutException {
        if (attempt == 0) {
          debugPrint('[AiService] Gemini timeout — retrying in 2s...');
          await Future<void>.delayed(const Duration(seconds: 2));
          continue;
        }
        rethrow;
      }
    }
    throw Exception('Gemini failed after retries');
  }

  /// Pulls `retryDelay` (e.g. "30.051656404s" or "30s") out of the
  /// Gemini 429 response's RetryInfo detail. Returns null if absent.
  Duration? _parseGeminiRetryDelay(String rawBody) {
    try {
      final decoded = jsonDecode(rawBody);
      if (decoded is! Map<String, dynamic>) return null;
      final error = decoded['error'];
      if (error is! Map<String, dynamic>) return null;
      final details = error['details'];
      if (details is! List) return null;
      for (final d in details) {
        if (d is Map<String, dynamic> && d['retryDelay'] is String) {
          final raw = (d['retryDelay'] as String).trim();
          // Strip trailing 's', allow decimals.
          final numeric = raw.endsWith('s')
              ? raw.substring(0, raw.length - 1)
              : raw;
          final secs = double.tryParse(numeric);
          if (secs == null) continue;
          return Duration(milliseconds: (secs * 1000).round());
        }
      }
    } catch (_) {}
    return null;
  }

  String _extractGeminiText(String rawBody) {
    final decoded = jsonDecode(rawBody) as Map<String, dynamic>;
    final candidates = decoded['candidates'] as List<dynamic>?;
    if (candidates == null || candidates.isEmpty) {
      throw Exception('Gemini returned no candidates: $rawBody');
    }
    final content =
        (candidates.first as Map<String, dynamic>)['content']
            as Map<String, dynamic>?;
    final parts = content?['parts'] as List<dynamic>?;
    if (parts == null || parts.isEmpty) {
      throw Exception('Gemini returned no parts: $rawBody');
    }
    final text = (parts.first as Map<String, dynamic>)['text'] as String?;
    if (text == null || text.isEmpty) {
      throw Exception('Gemini returned empty text: $rawBody');
    }
    return text;
  }

  // ── OpenRouter / single-model call ─────────────────────────────────
  Future<String> _callOpenRouter(
    String prompt, {
    required bool jsonMode,
    required String model,
  }) async {
    if (_openRouterKey.isEmpty) {
      throw Exception('OPENROUTER_API_KEY is empty');
    }
    final body = <String, dynamic>{
      'model': model,
      'messages': [
        if (jsonMode)
          {
            'role': 'system',
            'content':
                'You are a helpful assistant. Respond with valid JSON only — no prose, no markdown fences.',
          },
        {'role': 'user', 'content': prompt},
      ],
      if (jsonMode) 'response_format': {'type': 'json_object'},
    };
    final uri = Uri.parse(_openRouterUrl);
    final headers = {
      'Content-Type': 'application/json',
      'Authorization': 'Bearer $_openRouterKey',
      'HTTP-Referer': EnvService.openRouterSiteUrl.isNotEmpty
          ? EnvService.openRouterSiteUrl
          : 'https://smartjob.app',
      'X-Title': 'SmartJob',
    };

    http.Response? res;
    for (var attempt = 0; attempt < 2; attempt++) {
      try {
        res = await http
            .post(uri, headers: headers, body: jsonEncode(body))
            .timeout(const Duration(seconds: 60));
        if (res.statusCode == 200) break;
        // On 429 / 404 / any non-200 we do NOT retry the same model — the
        // outer chain will move on. Single retry is reserved for timeouts.
        throw Exception('OpenRouter HTTP ${res.statusCode}: ${res.body}');
      } on TimeoutException {
        if (attempt == 0) {
          debugPrint(
              '[AiService] OpenRouter/$model timeout — retrying in 2s...');
          await Future<void>.delayed(const Duration(seconds: 2));
          continue;
        }
        rethrow;
      }
    }

    if (res == null || res.statusCode != 200) {
      throw Exception(
          'OpenRouter/$model failed: HTTP ${res?.statusCode}');
    }
    final decoded = jsonDecode(res.body) as Map<String, dynamic>;
    final choices = decoded['choices'] as List<dynamic>?;
    if (choices == null || choices.isEmpty) {
      throw Exception('OpenRouter/$model returned no choices: ${res.body}');
    }
    final message =
        (choices.first as Map<String, dynamic>)['message']
            as Map<String, dynamic>?;
    final content = message?['content'] as String?;
    if (content == null || content.isEmpty) {
      throw Exception(
          'OpenRouter/$model returned empty content: ${res.body}');
    }
    return content;
  }
}

/// Strip markdown fences that providers sometimes emit even in JSON mode.
String stripJsonFences(String raw) {
  var s = raw.trim();
  if (s.startsWith('```')) {
    final firstNewline = s.indexOf('\n');
    if (firstNewline != -1) s = s.substring(firstNewline + 1);
    if (s.endsWith('```')) s = s.substring(0, s.length - 3);
  }
  return s.trim();
}

/// Try to repair JSON that was truncated mid-output (common when an AI
/// hits its max-tokens cap). Closes any open string with `"`, then
/// closes hanging brackets/braces in stack order. Returns the original
/// string when no repair is needed or the input doesn't even start
/// with `{` / `[`.
String repairTruncatedJson(String raw) {
  final s = raw.trim();
  if (s.isEmpty) return s;
  final first = s.codeUnitAt(0);
  if (first != 0x7B /* { */ && first != 0x5B /* [ */) return s;

  final stack = <int>[]; // 0x7B = {, 0x5B = [
  var inString = false;
  var escape = false;
  for (var i = 0; i < s.length; i++) {
    final c = s.codeUnitAt(i);
    if (escape) {
      escape = false;
      continue;
    }
    if (c == 0x5C /* \ */) {
      if (inString) escape = true;
      continue;
    }
    if (c == 0x22 /* " */) {
      inString = !inString;
      continue;
    }
    if (inString) continue;
    if (c == 0x7B || c == 0x5B) {
      stack.add(c);
    } else if (c == 0x7D /* } */) {
      if (stack.isNotEmpty && stack.last == 0x7B) stack.removeLast();
    } else if (c == 0x5D /* ] */) {
      if (stack.isNotEmpty && stack.last == 0x5B) stack.removeLast();
    }
  }
  if (!inString && stack.isEmpty) return s;

  final buf = StringBuffer(s);
  if (inString) buf.write('"');
  // Drop any dangling comma immediately before our auto-closers.
  var out = buf.toString().replaceFirst(RegExp(r',\s*$'), '');
  final close = StringBuffer();
  for (var i = stack.length - 1; i >= 0; i--) {
    close.write(stack[i] == 0x7B ? '}' : ']');
  }
  return '$out$close';
}
