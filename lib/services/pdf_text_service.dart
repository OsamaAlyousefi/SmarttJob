import 'package:flutter/foundation.dart';
import 'package:syncfusion_flutter_pdf/pdf.dart';

/// Pure-Dart PDF text extractor used as a fallback when multimodal AI
/// is unavailable. Lets text-only providers (Cerebras/OpenRouter) see
/// the real CV content instead of inventing generic data.
class PdfTextService {
  PdfTextService._();

  static String extractText(Uint8List bytes) {
    try {
      final doc = PdfDocument(inputBytes: bytes);
      final buffer = StringBuffer();
      final extractor = PdfTextExtractor(doc);
      for (var i = 0; i < doc.pages.count; i++) {
        buffer.writeln(extractor.extractText(startPageIndex: i, endPageIndex: i));
        buffer.writeln();
      }
      doc.dispose();
      return buffer.toString().trim();
    } catch (e) {
      debugPrint('[PdfTextService] extract failed: $e');
      return '';
    }
  }
}
