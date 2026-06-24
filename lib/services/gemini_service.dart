import 'dart:convert';
import 'dart:typed_data';
import 'package:http/http.dart' as http;
import 'package:smart_job/services/env_service.dart';

class GeminiException implements Exception {
  final String message;
  GeminiException(this.message);
  @override
  String toString() => 'GeminiException: $message';
}

/// Thin HTTP wrapper around the Gemini REST API.
///
/// We use the REST endpoint directly (rather than the `google_generative_ai`
/// SDK) so we have full control over `inline_data` multimodal parts for
/// PDF text-extraction.
class GeminiService {
  GeminiService._();
  static final GeminiService instance = GeminiService._();

  static const String _model = 'gemini-2.5-flash';
  static const String _base =
      'https://generativelanguage.googleapis.com/v1beta/models';

  Uri _endpoint() => Uri.parse(
        '$_base/$_model:generateContent?key=${EnvService.geminiApiKey}',
      );

  /// Text-only prompt. If [forceJson] is true, instructs the model to return
  /// JSON (response is validated / decoded by the caller).
  Future<String> generateText(String prompt, {bool forceJson = false}) async {
    final body = <String, dynamic>{
      'contents': [
        {
          'parts': [
            {'text': prompt},
          ],
        },
      ],
      if (forceJson)
        'generationConfig': {'responseMimeType': 'application/json'},
    };

    return _post(body);
  }

  /// Multimodal prompt with an inline PDF/DOCX. Returns the model's text
  /// response. [mimeType] typically `application/pdf` or
  /// `application/vnd.openxmlformats-officedocument.wordprocessingml.document`.
  Future<String> generateWithFile({
    required String prompt,
    required Uint8List fileBytes,
    required String mimeType,
    bool forceJson = false,
  }) async {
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
      if (forceJson)
        'generationConfig': {'responseMimeType': 'application/json'},
    };

    return _post(body);
  }

  Future<String> _post(Map<String, dynamic> body) async {
    final response = await http
        .post(
          _endpoint(),
          headers: const {'Content-Type': 'application/json'},
          body: jsonEncode(body),
        )
        .timeout(const Duration(seconds: 90));

    if (response.statusCode != 200) {
      throw GeminiException(
          'HTTP ${response.statusCode}: ${response.body}');
    }

    final decoded = jsonDecode(response.body) as Map<String, dynamic>;
    final candidates = decoded['candidates'] as List<dynamic>?;
    if (candidates == null || candidates.isEmpty) {
      throw GeminiException('No candidates in response: ${response.body}');
    }
    final content = candidates.first['content'] as Map<String, dynamic>?;
    final parts = content?['parts'] as List<dynamic>?;
    if (parts == null || parts.isEmpty) {
      throw GeminiException('No parts in response: ${response.body}');
    }
    final text = parts.first['text'] as String?;
    if (text == null || text.isEmpty) {
      throw GeminiException('Empty text in response: ${response.body}');
    }
    return text;
  }
}
