import 'dart:ui' as ui;

import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';
import 'package:smart_job/domain/models/cv_data.dart';
import 'package:smart_job/presentation/screens/cv_template_editor_screen.dart';

/// Generates and shares a PDF rendering of the current CV using the
/// selected template and accent color. Every template uses MultiPage so
/// content that spans more than one A4 automatically breaks; the Modern
/// template uses pw.Partitions for its two-column layout.
class PdfExportService {
  PdfExportService._();
  static final PdfExportService instance = PdfExportService._();

  Future<void> downloadCv({
    required CvData data,
    required CvTemplateKind template,
    required ui.Color accentColor,
    required ui.Color fontColor,
  }) async {
    // ignore: deprecated_member_use
    final accent = PdfColor.fromInt(accentColor.value);
    // ignore: deprecated_member_use
    final body = PdfColor.fromInt(fontColor.value);
    final pdf = await _buildDocument(
      data: data,
      template: template,
      accent: accent,
      body: body,
    );
    final bytes = await pdf.save();
    final slug = data.fullName.trim().isEmpty
        ? 'cv'
        : data.fullName.trim().replaceAll(RegExp(r'\s+'), '_').toLowerCase();
    await Printing.sharePdf(bytes: bytes, filename: '$slug.pdf');
  }

  Future<pw.Document> _buildDocument({
    required CvData data,
    required CvTemplateKind template,
    required PdfColor accent,
    required PdfColor body,
  }) async {
    final doc = pw.Document();
    final theme = await _unicodeTheme();

    switch (template) {
      case CvTemplateKind.classic:
        doc.addPage(pw.MultiPage(
          theme: theme,
          pageFormat: PdfPageFormat.a4,
          margin: const pw.EdgeInsets.all(40),
          build: (ctx) => _classic(data, accent, body),
        ));
        break;
      case CvTemplateKind.modern:
        // Two-column layouts don't work inside MultiPage's reflow model —
        // use a single page with pw.Partitions for the sidebar + main.
        doc.addPage(pw.Page(
          theme: theme,
          pageFormat: PdfPageFormat.a4,
          margin: pw.EdgeInsets.zero,
          build: (ctx) => pw.Partitions(
            children: [
              pw.Partition(
                width: 180,
                child: pw.Container(
                  color: accent,
                  padding: const pw.EdgeInsets.all(22),
                  child: _modernSidebar(data),
                ),
              ),
              pw.Partition(
                child: pw.Padding(
                  padding: const pw.EdgeInsets.all(28),
                  child: pw.Column(
                    crossAxisAlignment: pw.CrossAxisAlignment.start,
                    children: _modernMain(data, accent, body),
                  ),
                ),
              ),
            ],
          ),
        ));
        break;
      case CvTemplateKind.minimal:
        doc.addPage(pw.MultiPage(
          theme: theme,
          pageFormat: PdfPageFormat.a4,
          margin: const pw.EdgeInsets.all(48),
          build: (ctx) => _minimal(data, accent, body),
        ));
        break;
      case CvTemplateKind.professional:
        doc.addPage(pw.MultiPage(
          theme: theme,
          pageFormat: PdfPageFormat.a4,
          margin: pw.EdgeInsets.zero,
          header: (ctx) => _professionalBanner(data, accent),
          build: (ctx) => _professionalBody(data, accent, body),
        ));
        break;
    }
    return doc;
  }

  /// Inter has full Unicode coverage for Latin, punctuation, middle-dot,
  /// and em-dash — unlike the built-in Helvetica which the pdf package
  /// strips of its AFM metrics.
  Future<pw.ThemeData> _unicodeTheme() async {
    final regular = await PdfGoogleFonts.interRegular();
    final bold = await PdfGoogleFonts.interBold();
    final italic = await PdfGoogleFonts.interItalic();
    return pw.ThemeData.withFont(
      base: regular,
      bold: bold,
      italic: italic,
    );
  }

  // ── helpers ───────────────────────────────────────────────────────
  /// Middle-dot is fine with Inter — use it as the standard separator.
  static const _sep = ' · ';

  String _contactLine(CvData d) => [
        d.email,
        d.phone,
        d.linkedIn,
        d.githubPortfolio,
      ].where((s) => s.isNotEmpty).join(_sep);

  String _dateRange(String a, String b) =>
      [a, b].where((s) => s.isNotEmpty).join(' – ');

  // ── Classic ───────────────────────────────────────────────────────
  List<pw.Widget> _classic(CvData d, PdfColor accent, PdfColor body) {
    return [
      pw.Text(d.fullName.isEmpty ? 'Your CV' : d.fullName,
          style: pw.TextStyle(
              fontSize: 22, fontWeight: pw.FontWeight.bold, color: body)),
      if (_contactLine(d).isNotEmpty)
        pw.Padding(
          padding: const pw.EdgeInsets.only(top: 2),
          child: pw.Text(_contactLine(d),
              style: pw.TextStyle(fontSize: 10, color: body)),
        ),
      pw.Divider(color: accent, thickness: 1.2, height: 18),
      if (d.professionalSummary.isNotEmpty)
        _sectionClassic('Summary', accent, [
          pw.Text(d.professionalSummary,
              style: pw.TextStyle(color: body, fontSize: 10)),
        ]),
      if (d.experience.isNotEmpty)
        _sectionClassic('Experience', accent,
            d.experience.map((e) => _experienceBlock(e, body)).toList()),
      if (d.education.isNotEmpty)
        _sectionClassic('Education', accent,
            d.education.map((e) => _educationBlock(e, body)).toList()),
      if (d.projects.isNotEmpty)
        _sectionClassic('Projects', accent,
            d.projects.map((p) => _projectBlock(p, body)).toList()),
      if (d.skills.isNotEmpty)
        _sectionClassic('Skills', accent, [
          pw.Text(d.skills.join(', '),
              style: pw.TextStyle(color: body, fontSize: 10)),
        ]),
      if (d.volunteer.isNotEmpty)
        _sectionClassic('Volunteer', accent,
            d.volunteer.map((v) => _volunteerBlock(v, body)).toList()),
    ];
  }

  pw.Widget _sectionClassic(
      String title, PdfColor accent, List<pw.Widget> children) {
    return pw.Padding(
      padding: const pw.EdgeInsets.only(top: 10),
      child: pw.Column(
        crossAxisAlignment: pw.CrossAxisAlignment.start,
        children: [
          pw.Text(title.toUpperCase(),
              style: pw.TextStyle(
                  color: accent,
                  fontSize: 11,
                  letterSpacing: 1.2,
                  fontWeight: pw.FontWeight.bold)),
          pw.SizedBox(height: 4),
          ...children,
        ],
      ),
    );
  }

  // ── Modern (sidebar + main via Partitions) ────────────────────────
  pw.Widget _modernSidebar(CvData d) {
    return pw.Column(
      crossAxisAlignment: pw.CrossAxisAlignment.start,
      children: [
        pw.Text(d.fullName.isEmpty ? 'Your CV' : d.fullName,
            style: pw.TextStyle(
                fontSize: 18,
                fontWeight: pw.FontWeight.bold,
                color: PdfColors.white)),
        pw.SizedBox(height: 14),
        if (d.email.isNotEmpty ||
            d.phone.isNotEmpty ||
            d.linkedIn.isNotEmpty ||
            d.githubPortfolio.isNotEmpty) ...[
          _sidebarHeading('Contact'),
          if (d.email.isNotEmpty) _sidebarLine(d.email),
          if (d.phone.isNotEmpty) _sidebarLine(d.phone),
          if (d.linkedIn.isNotEmpty) _sidebarLine(d.linkedIn),
          if (d.githubPortfolio.isNotEmpty) _sidebarLine(d.githubPortfolio),
          pw.SizedBox(height: 14),
        ],
        if (d.skills.isNotEmpty) ...[
          _sidebarHeading('Skills'),
          pw.Text(d.skills.join(', '),
              style: const pw.TextStyle(
                  color: PdfColors.white, fontSize: 9, lineSpacing: 2)),
        ],
      ],
    );
  }

  List<pw.Widget> _modernMain(CvData d, PdfColor accent, PdfColor body) {
    return [
      if (d.professionalSummary.isNotEmpty) ...[
        _mainHeading('Summary', accent),
        pw.Text(d.professionalSummary,
            style: pw.TextStyle(color: body, fontSize: 10)),
        pw.SizedBox(height: 10),
      ],
      if (d.experience.isNotEmpty) ...[
        _mainHeading('Experience', accent),
        ...d.experience.map((e) => _experienceBlock(e, body)),
        pw.SizedBox(height: 8),
      ],
      if (d.education.isNotEmpty) ...[
        _mainHeading('Education', accent),
        ...d.education.map((e) => _educationBlock(e, body)),
        pw.SizedBox(height: 8),
      ],
      if (d.projects.isNotEmpty) ...[
        _mainHeading('Projects', accent),
        ...d.projects.map((p) => _projectBlock(p, body)),
      ],
    ];
  }

  pw.Widget _sidebarHeading(String t) => pw.Padding(
        padding: const pw.EdgeInsets.only(top: 6, bottom: 4),
        child: pw.Text(t.toUpperCase(),
            style: pw.TextStyle(
                color: PdfColors.white,
                fontSize: 10,
                letterSpacing: 1.1,
                fontWeight: pw.FontWeight.bold)),
      );

  pw.Widget _sidebarLine(String s) => pw.Padding(
        padding: const pw.EdgeInsets.only(bottom: 2),
        child: pw.Text(s,
            style: const pw.TextStyle(
                color: PdfColors.white, fontSize: 9, lineSpacing: 1)),
      );

  pw.Widget _mainHeading(String t, PdfColor accent) => pw.Padding(
        padding: const pw.EdgeInsets.only(top: 6, bottom: 6),
        child: pw.Text(t.toUpperCase(),
            style: pw.TextStyle(
                color: accent,
                fontSize: 12,
                letterSpacing: 1.1,
                fontWeight: pw.FontWeight.bold)),
      );

  // ── Minimal ───────────────────────────────────────────────────────
  List<pw.Widget> _minimal(CvData d, PdfColor accent, PdfColor body) {
    return [
      pw.Text(d.fullName.isEmpty ? 'Your CV' : d.fullName,
          style: pw.TextStyle(
              fontSize: 22,
              fontWeight: pw.FontWeight.normal,
              letterSpacing: 1.5,
              color: body)),
      pw.SizedBox(height: 2),
      if (_contactLine(d).isNotEmpty)
        pw.Text(_contactLine(d),
            style: pw.TextStyle(color: body, fontSize: 10)),
      pw.SizedBox(height: 14),
      if (d.professionalSummary.isNotEmpty)
        _sectionMinimal('Summary', accent, [
          pw.Text(d.professionalSummary,
              style: pw.TextStyle(color: body, fontSize: 10)),
        ]),
      if (d.experience.isNotEmpty)
        _sectionMinimal('Experience', accent,
            d.experience.map((e) => _experienceBlock(e, body)).toList()),
      if (d.education.isNotEmpty)
        _sectionMinimal('Education', accent,
            d.education.map((e) => _educationBlock(e, body)).toList()),
      if (d.projects.isNotEmpty)
        _sectionMinimal('Projects', accent,
            d.projects.map((p) => _projectBlock(p, body)).toList()),
      if (d.skills.isNotEmpty)
        _sectionMinimal('Skills', accent, [
          pw.Text(d.skills.join(', '),
              style: pw.TextStyle(color: body, fontSize: 10)),
        ]),
    ];
  }

  pw.Widget _sectionMinimal(
      String title, PdfColor accent, List<pw.Widget> children) {
    return pw.Padding(
      padding: const pw.EdgeInsets.only(top: 14),
      child: pw.Column(
        crossAxisAlignment: pw.CrossAxisAlignment.start,
        children: [
          pw.Text(title.toLowerCase(),
              style: pw.TextStyle(
                  color: accent, fontSize: 10, letterSpacing: 2.0)),
          pw.SizedBox(height: 6),
          ...children,
        ],
      ),
    );
  }

  // ── Professional (banner header + flowing body) ───────────────────
  pw.Widget _professionalBanner(CvData d, PdfColor accent) {
    return pw.Container(
      width: double.infinity,
      padding: const pw.EdgeInsets.fromLTRB(40, 36, 40, 24),
      color: accent,
      child: pw.Column(
        crossAxisAlignment: pw.CrossAxisAlignment.start,
        children: [
          pw.Text(d.fullName.isEmpty ? 'Your CV' : d.fullName,
              style: pw.TextStyle(
                  fontSize: 26,
                  fontWeight: pw.FontWeight.bold,
                  color: PdfColors.white)),
          if (_contactLine(d).isNotEmpty)
            pw.Padding(
              padding: const pw.EdgeInsets.only(top: 4),
              child: pw.Text(_contactLine(d),
                  style: const pw.TextStyle(
                      fontSize: 11, color: PdfColors.white)),
            ),
        ],
      ),
    );
  }

  List<pw.Widget> _professionalBody(
      CvData d, PdfColor accent, PdfColor body) {
    return [
      pw.Padding(
        padding: const pw.EdgeInsets.fromLTRB(40, 20, 40, 40),
        child: pw.Column(
          crossAxisAlignment: pw.CrossAxisAlignment.start,
          children: [
            if (d.professionalSummary.isNotEmpty) ...[
              _mainHeading('Summary', accent),
              pw.Text(d.professionalSummary,
                  style: pw.TextStyle(color: body, fontSize: 10)),
              pw.SizedBox(height: 10),
            ],
            if (d.experience.isNotEmpty) ...[
              _mainHeading('Experience', accent),
              ...d.experience.map((e) => _experienceBlock(e, body)),
            ],
            if (d.education.isNotEmpty) ...[
              _mainHeading('Education', accent),
              ...d.education.map((e) => _educationBlock(e, body)),
            ],
            if (d.projects.isNotEmpty) ...[
              _mainHeading('Projects', accent),
              ...d.projects.map((p) => _projectBlock(p, body)),
            ],
            if (d.skills.isNotEmpty) ...[
              _mainHeading('Skills', accent),
              pw.Wrap(
                spacing: 14,
                runSpacing: 4,
                children: d.skills
                    .map((s) => pw.Row(
                          mainAxisSize: pw.MainAxisSize.min,
                          children: [
                            pw.Container(
                              width: 4,
                              height: 4,
                              decoration: pw.BoxDecoration(
                                color: accent,
                                shape: pw.BoxShape.circle,
                              ),
                            ),
                            pw.SizedBox(width: 6),
                            pw.Text(s,
                                style: pw.TextStyle(
                                    color: body, fontSize: 10)),
                          ],
                        ))
                    .toList(),
              ),
            ],
          ],
        ),
      ),
    ];
  }

  // ── Shared blocks ─────────────────────────────────────────────────
  pw.Widget _experienceBlock(ExperienceEntry e, PdfColor body) {
    final range = _dateRange(
        e.startDate, e.isPresent ? 'Present' : e.endDate);
    return pw.Padding(
      padding: const pw.EdgeInsets.only(bottom: 8),
      child: pw.Column(
        crossAxisAlignment: pw.CrossAxisAlignment.start,
        children: [
          pw.Row(
            mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
            crossAxisAlignment: pw.CrossAxisAlignment.start,
            children: [
              pw.Expanded(
                child: pw.Text(
                    [e.jobTitle, e.companyName]
                        .where((s) => s.isNotEmpty)
                        .join(_sep),
                    style: pw.TextStyle(
                        color: body,
                        fontSize: 10,
                        fontWeight: pw.FontWeight.bold)),
              ),
              if (range.isNotEmpty)
                pw.Text(range,
                    style: pw.TextStyle(color: body, fontSize: 9)),
            ],
          ),
          if (e.description.isNotEmpty)
            pw.Padding(
              padding: const pw.EdgeInsets.only(top: 2),
              child: pw.Text(e.description,
                  style: pw.TextStyle(color: body, fontSize: 10)),
            ),
        ],
      ),
    );
  }

  pw.Widget _educationBlock(EducationEntry e, PdfColor body) {
    final range = _dateRange(e.startYear, e.endYear);
    return pw.Padding(
      padding: const pw.EdgeInsets.only(bottom: 6),
      child: pw.Column(
        crossAxisAlignment: pw.CrossAxisAlignment.start,
        children: [
          pw.Row(
            mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
            crossAxisAlignment: pw.CrossAxisAlignment.start,
            children: [
              pw.Expanded(
                child: pw.Text(
                    [e.degree, e.institution]
                        .where((s) => s.isNotEmpty)
                        .join(_sep),
                    style: pw.TextStyle(
                        color: body,
                        fontSize: 10,
                        fontWeight: pw.FontWeight.bold)),
              ),
              if (range.isNotEmpty)
                pw.Text(range,
                    style: pw.TextStyle(color: body, fontSize: 9)),
            ],
          ),
          if (e.gpa.isNotEmpty)
            pw.Text('GPA: ${e.gpa}',
                style: pw.TextStyle(color: body, fontSize: 10)),
          if (e.relevantCoursework.isNotEmpty)
            pw.Text(e.relevantCoursework,
                style: pw.TextStyle(color: body, fontSize: 9)),
        ],
      ),
    );
  }

  pw.Widget _projectBlock(ProjectEntry p, PdfColor body) {
    final title =
        [p.name, p.techStack].where((s) => s.isNotEmpty).join(_sep);
    return pw.Padding(
      padding: const pw.EdgeInsets.only(bottom: 6),
      child: pw.Column(
        crossAxisAlignment: pw.CrossAxisAlignment.start,
        children: [
          pw.Text(title,
              style: pw.TextStyle(
                  color: body,
                  fontSize: 10,
                  fontWeight: pw.FontWeight.bold)),
          if (p.description.isNotEmpty)
            pw.Text(p.description,
                style: pw.TextStyle(color: body, fontSize: 10)),
        ],
      ),
    );
  }

  pw.Widget _volunteerBlock(VolunteerEntry v, PdfColor body) {
    return pw.Padding(
      padding: const pw.EdgeInsets.only(bottom: 6),
      child: pw.Column(
        crossAxisAlignment: pw.CrossAxisAlignment.start,
        children: [
          pw.Row(
            mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
            crossAxisAlignment: pw.CrossAxisAlignment.start,
            children: [
              pw.Expanded(
                child: pw.Text(
                    [v.role, v.organization]
                        .where((s) => s.isNotEmpty)
                        .join(_sep),
                    style: pw.TextStyle(
                        color: body,
                        fontSize: 10,
                        fontWeight: pw.FontWeight.bold)),
              ),
              if (v.dates.isNotEmpty)
                pw.Text(v.dates,
                    style: pw.TextStyle(color: body, fontSize: 9)),
            ],
          ),
          if (v.description.isNotEmpty)
            pw.Text(v.description,
                style: pw.TextStyle(color: body, fontSize: 10)),
        ],
      ),
    );
  }
}
