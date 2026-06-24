import 'dart:convert';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart';
import 'package:smart_job/domain/models/cv_data.dart';
import 'package:smart_job/domain/models/cv_data_json.dart';
import 'package:smart_job/services/ai_service.dart';
import 'package:smart_job/services/supabase_service.dart';

class CvUploadException implements Exception {
  final String message;
  CvUploadException(this.message);
  @override
  String toString() => 'CvUploadException: $message';
}

class CvUploadResult {
  final String cvDataId;
  final CvData data;
  final String rawText;
  final String? fileUrl;
  CvUploadResult({
    required this.cvDataId,
    required this.data,
    required this.rawText,
    this.fileUrl,
  });
}

/// Orchestrates the full CV upload pipeline end-to-end:
///   1. Pick PDF/DOCX from device
///   2. Upload binary to Supabase Storage `cvs/{userId}/{ts}.ext`
///   3. Extract raw text via AiService (Gemini multimodal primary)
///   4. Parse raw text into structured JSON via AiService
///   5. Persist to `cv_data` via SupabaseService
///   6. Mirror the URL/text onto the profiles row
class CvUploadService {
  CvUploadService._();
  static final CvUploadService instance = CvUploadService._();

  Future<({Uint8List bytes, String name, String mimeType})?> pickCvFile() async {
    final result = await FilePicker.platform.pickFiles(
      type: FileType.custom,
      allowedExtensions: const ['pdf', 'docx'],
      allowMultiple: false,
      withData: true,
    );
    if (result == null || result.files.isEmpty) return null;
    final file = result.files.first;
    final bytes = file.bytes;
    if (bytes == null) {
      throw CvUploadException(
          'Could not read the selected file. Try again.');
    }
    if (bytes.lengthInBytes > 10 * 1024 * 1024) {
      throw CvUploadException(
          'File too large (${(bytes.lengthInBytes / 1048576).toStringAsFixed(1)} MB). Max is 10 MB.');
    }
    final ext = (file.extension ?? '').toLowerCase();
    if (ext != 'pdf' && ext != 'docx') {
      throw CvUploadException(
          'Invalid file format. Please upload a PDF or DOCX file.');
    }
    final mime = ext == 'pdf'
        ? 'application/pdf'
        : 'application/vnd.openxmlformats-officedocument.wordprocessingml.document';
    return (bytes: bytes, name: file.name, mimeType: mime);
  }

  Future<CvUploadResult> processFile({
    required Uint8List bytes,
    required String fileName,
    required String mimeType,
  }) async {
    await SupabaseService.instance.ensureSignedIn();

    // 1. Upload binary.
    String? signedUrl;
    try {
      signedUrl = await SupabaseService.instance
          .uploadCvFile(bytes: bytes, fileName: fileName);
    } catch (e) {
      debugPrint('[CvUploadService] storage upload failed: $e');
    }

    // 2. Extract raw text (Gemini multimodal; fallback degrades to no-file).
    const extractPrompt =
        'Extract ALL text from this CV/resume document. Preserve the '
        'structure — separate sections clearly. Return the raw text with '
        'section headers intact. Do not summarize or modify any content.';
    final rawText = await AiService.instance.generateWithFile(
      prompt: extractPrompt,
      fileBytes: bytes,
      mimeType: mimeType,
    );

    // 3. Parse raw text into structured CV JSON.
    final parsed = await parseCvText(rawText);

    // 4. Build domain model.
    final cvData = _cvDataFromJson(parsed);

    // 5. Persist to cv_data.
    final row =
        await SupabaseService.instance.upsertCvData(cvData.toRow());

    // 6. Mirror URL + raw text onto profiles.
    await SupabaseService.instance.updateProfileCvFields(
      cvUrl: signedUrl,
      cvText: rawText,
    );

    return CvUploadResult(
      cvDataId: row['id'] as String,
      data: cvData,
      rawText: rawText,
      fileUrl: signedUrl,
    );
  }

  /// Prompt used by both the AI CV Builder and the upload pipeline to turn
  /// raw text into structured CV JSON.
  Future<Map<String, dynamic>> parseCvText(String cvText) async {
    final prompt = '''
You are an expert CV analyst. A user has written a paragraph about their background or provided raw CV text. Your job is to deeply analyze every word, extract hidden meaning, infer skills from context, and fill in structured CV fields.

For example, if someone says "I worked at a startup building mobile apps", you should infer: Flutter/React Native (mobile frameworks), Git (version control), Agile (startup methodology), REST APIs (app backend), etc.

Extract and return a JSON object with this EXACT structure:
{
  "first_name": "",
  "last_name": "",
  "email": "",
  "phone": "",
  "linkedin": "",
  "github_portfolio": "",
  "professional_summary": "",
  "skills": [],
  "experience": [
    {"job_title": "", "company_name": "", "type": "Full-time|Part-time|Internship|Freelance", "start_date": "", "end_date": "", "is_present": false, "description": ""}
  ],
  "education": [
    {"degree": "", "institution": "", "start_year": "", "end_year": "", "gpa": "", "relevant_coursework": ""}
  ],
  "projects": [
    {"name": "", "tech_stack": "", "description": ""}
  ],
  "volunteer": [
    {"role": "", "organization": "", "dates": "", "description": ""}
  ]
}

Be thorough. Read between the lines. If the user mentions they "helped build a website", infer HTML, CSS, JavaScript, responsive design. If they mention "database work", infer SQL, PostgreSQL/MySQL. If they mention "university project", create a projects entry.

Use empty strings/arrays when truly unknown. Dates should be short human-readable strings like "Jan 2023".

Return ONLY the JSON — no prose, no code fences.

Input:
---
$cvText
---
''';
    final raw =
        await AiService.instance.generate(prompt, jsonMode: true);
    return _safeJsonDecode(raw);
  }

  CvData _cvDataFromJson(Map<String, dynamic> parsed) {
    String s(dynamic v) => v == null ? '' : v.toString();
    List<Map<String, dynamic>> list(dynamic v) =>
        (v as List?)?.map((e) => Map<String, dynamic>.from(e as Map)).toList() ??
        const [];

    return CvData(
      firstName: s(parsed['first_name']),
      lastName: s(parsed['last_name']),
      email: s(parsed['email']),
      phone: s(parsed['phone']),
      linkedIn: s(parsed['linkedin']),
      githubPortfolio: s(parsed['github_portfolio']),
      professionalSummary: s(parsed['professional_summary']),
      skills: (parsed['skills'] as List?)?.map(s).toList() ?? const [],
      experience:
          list(parsed['experience']).map(ExperienceEntryJson.fromJson).toList(),
      education:
          list(parsed['education']).map(EducationEntryJson.fromJson).toList(),
      projects:
          list(parsed['projects']).map(ProjectEntryJson.fromJson).toList(),
      volunteer:
          list(parsed['volunteer']).map(VolunteerEntryJson.fromJson).toList(),
    );
  }

  static Map<String, dynamic> _safeJsonDecode(String s) {
    final t = stripJsonFences(s);
    final decoded = jsonDecode(t);
    if (decoded is! Map<String, dynamic>) {
      throw CvUploadException('AI returned non-object JSON');
    }
    return decoded;
  }
}
