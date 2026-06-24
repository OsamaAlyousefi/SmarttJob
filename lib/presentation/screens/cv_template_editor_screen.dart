import 'dart:async';

import 'package:flutter/material.dart';
import 'package:lucide_icons/lucide_icons.dart';
import 'package:smart_job/domain/models/cv_data.dart';
import 'package:smart_job/domain/models/cv_data_json.dart';
import 'package:smart_job/navigation/app_router.dart';
import 'package:smart_job/services/cv_analysis_service.dart';
import 'package:smart_job/services/supabase_service.dart';
import 'package:smart_job/presentation/shared/cv_templates/cv_template_classic.dart';
import 'package:smart_job/presentation/shared/cv_templates/cv_template_fields.dart';
import 'package:smart_job/presentation/shared/cv_templates/cv_template_minimal.dart';
import 'package:smart_job/presentation/shared/cv_templates/cv_template_modern.dart';
import 'package:smart_job/presentation/shared/cv_templates/cv_template_professional.dart';
import 'package:smart_job/presentation/shared/widgets/smart_job_ui.dart';
import 'package:smart_job/theme/app_colors.dart';
import 'package:smart_job/theme/app_text_styles.dart';

enum CvTemplateKind { classic, modern, minimal, professional }

class _TemplateOption {
  final CvTemplateKind kind;
  final String label;
  final String blurb;
  const _TemplateOption(this.kind, this.label, this.blurb);
}

const _templates = [
  _TemplateOption(CvTemplateKind.classic, 'Classic', 'Serif · rules · accent'),
  _TemplateOption(CvTemplateKind.modern, 'Modern', 'Accent sidebar · pills'),
  _TemplateOption(CvTemplateKind.minimal, 'Minimal', 'Airy · thin type'),
  _TemplateOption(
      CvTemplateKind.professional, 'Professional', 'Accent banner'),
];

class CvTemplateEditorScreen extends StatefulWidget {
  final CvData initial;
  final CvTemplateKind initialTemplate;
  final bool popOnSave;
  const CvTemplateEditorScreen({
    super.key,
    required this.initial,
    this.initialTemplate = CvTemplateKind.classic,
    this.popOnSave = false,
  });

  @override
  State<CvTemplateEditorScreen> createState() => _CvTemplateEditorScreenState();
}

class _CvTemplateEditorScreenState extends State<CvTemplateEditorScreen> {
  late CvData _data;
  late CvTemplateKind _template;
  late Color _accent;
  Color _fontColor = const Color(0xFF000000);

  @override
  void initState() {
    super.initState();
    _data = widget.initial;
    _template = widget.initialTemplate;
    _accent = CvStore.accentColor;
    _fontColor = CvStore.fontColor;
  }

  CvTemplateEditCallbacks get _callbacks => CvTemplateEditCallbacks(
        onFullNameChanged: (v) {
          final parts = v.trim().split(RegExp(r'\s+'));
          setState(() => _data = _data.copyWith(
                firstName: parts.isNotEmpty ? parts.first : '',
                lastName:
                    parts.length > 1 ? parts.sublist(1).join(' ') : '',
              ));
        },
        // Tagline in templates maps onto contact info (email · phone).
        onTaglineChanged: (v) {
          final parts = v.split('·').map((s) => s.trim()).toList();
          setState(() => _data = _data.copyWith(
                email: parts.isNotEmpty ? parts.first : '',
                phone: parts.length > 1 ? parts.sublist(1).join('·') : '',
              ));
        },
        onSummaryChanged: (v) =>
            setState(() => _data = _data.copyWith(professionalSummary: v)),
        onSkillsChanged: (v) =>
            setState(() => _data = _data.copyWith(skills: v)),
        onExperienceChanged: (i, u) => setState(() {
          final list = [..._data.experience];
          list[i] = u;
          _data = _data.copyWith(experience: list);
        }),
        onEducationChanged: (i, u) => setState(() {
          final list = [..._data.education];
          list[i] = u;
          _data = _data.copyWith(education: list);
        }),
        onProjectChanged: (i, u) => setState(() {
          final list = [..._data.projects];
          list[i] = u;
          _data = _data.copyWith(projects: list);
        }),
        onSectionOrderChanged: (next) =>
            setState(() => _data = _data.copyWith(sectionOrder: next)),
      );

  Widget _renderTemplate() {
    switch (_template) {
      case CvTemplateKind.classic:
        return CvTemplateClassic(
            data: _data,
            callbacks: _callbacks,
            accentColor: _accent,
            fontColor: _fontColor);
      case CvTemplateKind.modern:
        return CvTemplateModern(
            data: _data,
            callbacks: _callbacks,
            accentColor: _accent,
            fontColor: _fontColor);
      case CvTemplateKind.minimal:
        return CvTemplateMinimal(
            data: _data,
            callbacks: _callbacks,
            accentColor: _accent,
            fontColor: _fontColor);
      case CvTemplateKind.professional:
        return CvTemplateProfessional(
            data: _data,
            callbacks: _callbacks,
            accentColor: _accent,
            fontColor: _fontColor);
    }
  }

  Future<void> _save() async {
    // Persist the authoritative CV + chosen template to Supabase, then
    // clear the stack and land on Home.
    CvStore.current = _data;
    CvStore.selectedTemplate = _template;
    CvStore.accentColor = _accent;
    CvStore.fontColor = _fontColor;

    final messenger = ScaffoldMessenger.of(context);
    final hex = '#${(_accent.value & 0xFFFFFF).toRadixString(16).padLeft(6, '0').toUpperCase()}';
    try {
      await SupabaseService.instance.ensureSignedIn();
      await SupabaseService.instance.upsertCvData(
        _data.toRow(
          selectedTemplate: _template.name,
          accentColorHex: hex,
        ),
      );
    } catch (e) {
      messenger.showSnackBar(SnackBar(content: Text('Save failed: $e')));
      return;
    }
    // Kick off analysis in the background so the dashboard has fresh scores
    // next time the user opens the CV tab.
    unawaited(_runBackgroundAnalysis());
    if (!mounted) return;
    if (widget.popOnSave) {
      // Came from the CV Viewer's "Edit CV" button — pop back so the
      // viewer can rebuild with the updated CvStore.
      Navigator.of(context).pop(true);
    } else {
      // First-time creation flow (onboarding → AI builder → fields form
      // → template editor) — clear the stack and land on Home.
      Navigator.of(context).pushNamedAndRemoveUntil(
        Routes.shell,
        (_) => false,
      );
    }
  }

  Future<void> _runBackgroundAnalysis() async {
    try {
      final cvText = _asPlainText(_data);
      if (cvText.trim().isEmpty) return;
      await CvAnalysisService.instance.analyzeAndStore(cvText: cvText);
    } catch (_) {
      // Non-fatal — user is already on Home.
    }
  }

  static String _asPlainText(CvData d) {
    final b = StringBuffer();
    b.writeln(d.fullName);
    if (d.tagline.isNotEmpty) b.writeln(d.tagline);
    if (d.professionalSummary.isNotEmpty) {
      b.writeln('\nSummary\n${d.professionalSummary}');
    }
    if (d.experience.isNotEmpty) {
      b.writeln('\nExperience');
      for (final e in d.experience) {
        b.writeln(
            '- ${e.jobTitle} · ${e.companyName} (${e.startDate} — ${e.isPresent ? 'Present' : e.endDate})');
        if (e.description.isNotEmpty) b.writeln('  ${e.description}');
      }
    }
    if (d.education.isNotEmpty) {
      b.writeln('\nEducation');
      for (final e in d.education) {
        b.writeln('- ${e.degree} · ${e.institution} (${e.startYear} — ${e.endYear})');
        if (e.gpa.isNotEmpty) b.writeln('  GPA: ${e.gpa}');
      }
    }
    if (d.skills.isNotEmpty) b.writeln('\nSkills\n${d.skills.join(', ')}');
    if (d.projects.isNotEmpty) {
      b.writeln('\nProjects');
      for (final p in d.projects) {
        b.writeln('- ${p.name} · ${p.techStack}\n  ${p.description}');
      }
    }
    return b.toString();
  }

  @override
  Widget build(BuildContext context) {
    final isWide = MediaQuery.of(context).size.width >= 900;
    return Scaffold(
      // scaffold background driven by ThemeData
      body: SafeArea(
        child: Column(
          children: [
            _Header(onBack: () => Navigator.of(context).pop()),
            Expanded(
              child: isWide ? _wideLayout() : _narrowLayout(),
            ),
            _ActionBar(onSave: _save),
          ],
        ),
      ),
    );
  }

  Widget _wideLayout() {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SizedBox(
          width: 300,
          child: _LeftPanel(
            selected: _template,
            onSelect: (k) => setState(() => _template = k),
            selectedAccent: _accent,
            onAccentChanged: (c) => setState(() => _accent = c),
            selectedFont: _fontColor,
            onFontChanged: (c) => setState(() => _fontColor = c),
          ),
        ),
        Expanded(child: _previewArea()),
      ],
    );
  }

  Widget _narrowLayout() {
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
      children: [
        _TemplateRow(
          selected: _template,
          onSelect: (k) => setState(() => _template = k),
        ),
        const SizedBox(height: 12),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 4),
          child: Text('TEMPLATE COLOR',
              style: AppTextStyles.label.copyWith(
                  color: AppColors.subtext,
                  fontSize: 11,
                  letterSpacing: 1.2)),
        ),
        const SizedBox(height: 8),
        _ColorPickerRow(
          selected: _accent,
          onChanged: (c) => setState(() => _accent = c),
          presets: kCvAccentPresets,
        ),
        const SizedBox(height: 12),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 4),
          child: Text('FONT COLOR',
              style: AppTextStyles.label.copyWith(
                  color: AppColors.subtext,
                  fontSize: 11,
                  letterSpacing: 1.2)),
        ),
        const SizedBox(height: 8),
        _ColorPickerRow(
          selected: _fontColor,
          onChanged: (c) => setState(() => _fontColor = c),
          presets: kCvFontColorPresets,
        ),
        const SizedBox(height: 14),
        _previewArea(inner: true),
      ],
    );
  }

  Widget _previewArea({bool inner = false}) {
    final preview = Container(
      margin: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: AppColors.stroke),
        boxShadow: const [
          BoxShadow(
            color: Color(0x14000000),
            blurRadius: 24,
            offset: Offset(0, 8),
          ),
        ],
      ),
      clipBehavior: Clip.antiAlias,
      child: _renderTemplate(),
    );
    if (inner) return preview;
    return Container(
      color: const Color(0xFFEBE4D8),
      child: SingleChildScrollView(child: preview),
    );
  }
}

class _Header extends StatelessWidget {
  final VoidCallback onBack;
  const _Header({required this.onBack});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 8),
      child: Row(
        children: [
          GestureDetector(
            onTap: onBack,
            child: Container(
              width: 38,
              height: 38,
              decoration: BoxDecoration(
                color: AppColors.surface,
                border: Border.all(color: AppColors.stroke),
                borderRadius: BorderRadius.circular(14),
              ),
              child: const Icon(LucideIcons.chevronLeft, size: 18),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Edit CV', style: AppTextStyles.displaySm),
                Text('Pick a template and tweak your content',
                    style: AppTextStyles.bodySm
                        .copyWith(color: AppColors.subtext)),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _LeftPanel extends StatelessWidget {
  final CvTemplateKind selected;
  final ValueChanged<CvTemplateKind> onSelect;
  final Color selectedAccent;
  final ValueChanged<Color> onAccentChanged;
  final Color selectedFont;
  final ValueChanged<Color> onFontChanged;
  const _LeftPanel({
    required this.selected,
    required this.onSelect,
    required this.selectedAccent,
    required this.onAccentChanged,
    required this.selectedFont,
    required this.onFontChanged,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.fromLTRB(16, 0, 0, 0),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppColors.surface,
        border: Border.all(color: AppColors.stroke),
        borderRadius: BorderRadius.circular(22),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('TEMPLATES',
              style: AppTextStyles.label.copyWith(
                  color: AppColors.subtext, fontSize: 11, letterSpacing: 1.2)),
          const SizedBox(height: 10),
          Expanded(
            child: ListView.separated(
              itemCount: _templates.length,
              separatorBuilder: (_, __) => const SizedBox(height: 10),
              itemBuilder: (_, i) {
                final t = _templates[i];
                return SizedBox(
                  height: 140,
                  child: _TemplateCard(
                    option: t,
                    selected: t.kind == selected,
                    onTap: () => onSelect(t.kind),
                  ),
                );
              },
            ),
          ),
          const SizedBox(height: 14),
          Text('TEMPLATE COLOR',
              style: AppTextStyles.label.copyWith(
                  color: AppColors.subtext, fontSize: 11, letterSpacing: 1.2)),
          const SizedBox(height: 8),
          _ColorPickerRow(
            selected: selectedAccent,
            onChanged: onAccentChanged,
            presets: kCvAccentPresets,
          ),
          const SizedBox(height: 14),
          Text('FONT COLOR',
              style: AppTextStyles.label.copyWith(
                  color: AppColors.subtext, fontSize: 11, letterSpacing: 1.2)),
          const SizedBox(height: 8),
          _ColorPickerRow(
            selected: selectedFont,
            onChanged: onFontChanged,
            presets: kCvFontColorPresets,
          ),
        ],
      ),
    );
  }
}

class _ColorPickerRow extends StatelessWidget {
  final Color selected;
  final ValueChanged<Color> onChanged;
  final List<Color> presets;
  const _ColorPickerRow({
    required this.selected,
    required this.onChanged,
    required this.presets,
  });

  @override
  Widget build(BuildContext context) {
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: presets.map((c) {
        final isSelected = c.value == selected.value;
        return GestureDetector(
          onTap: () => onChanged(c),
          child: Container(
            width: 28,
            height: 28,
            decoration: BoxDecoration(
              color: c,
              shape: BoxShape.circle,
              border: Border.all(
                color: isSelected ? Colors.white : Colors.transparent,
                width: 2,
              ),
              boxShadow: [
                BoxShadow(
                  color: isSelected
                      ? c.withOpacity(0.55)
                      : const Color(0x22000000),
                  blurRadius: isSelected ? 8 : 2,
                  spreadRadius: isSelected ? 1 : 0,
                ),
              ],
            ),
            child: isSelected
                ? const Icon(Icons.check, size: 14, color: Colors.white)
                : null,
          ),
        );
      }).toList(),
    );
  }
}

class _TemplateRow extends StatelessWidget {
  final CvTemplateKind selected;
  final ValueChanged<CvTemplateKind> onSelect;
  const _TemplateRow({required this.selected, required this.onSelect});

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 120,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        itemCount: _templates.length,
        separatorBuilder: (_, __) => const SizedBox(width: 10),
        itemBuilder: (_, i) {
          final t = _templates[i];
          return SizedBox(
            width: 160,
            child: _TemplateCard(
              option: t,
              selected: t.kind == selected,
              onTap: () => onSelect(t.kind),
            ),
          );
        },
      ),
    );
  }
}

class _TemplateCard extends StatelessWidget {
  final _TemplateOption option;
  final bool selected;
  final VoidCallback onTap;
  const _TemplateCard({
    required this.option,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 160),
        padding: const EdgeInsets.all(10),
        decoration: BoxDecoration(
          color: selected ? AppColors.midnight : AppColors.surface,
          border: Border.all(
            color: selected ? AppColors.midnight : AppColors.stroke,
            width: selected ? 2 : 1,
          ),
          borderRadius: BorderRadius.circular(18),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Expanded(
              child: ClipRRect(
                borderRadius: BorderRadius.circular(10),
                child: _TemplateThumb(kind: option.kind),
              ),
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                Expanded(
                  child: Text(option.label,
                      style: AppTextStyles.label.copyWith(
                          fontWeight: FontWeight.w800,
                          fontSize: 12,
                          color: selected
                              ? Colors.white
                              : AppColors.textPrimary)),
                ),
                if (selected)
                  const Icon(LucideIcons.checkCircle,
                      size: 14, color: Colors.white),
              ],
            ),
            Text(option.blurb,
                style: AppTextStyles.bodySm.copyWith(
                    fontSize: 10.5,
                    color:
                        selected ? Colors.white70 : AppColors.subtext)),
          ],
        ),
      ),
    );
  }
}

class _TemplateThumb extends StatelessWidget {
  final CvTemplateKind kind;
  const _TemplateThumb({required this.kind});

  @override
  Widget build(BuildContext context) {
    switch (kind) {
      case CvTemplateKind.classic:
        return _classicThumb();
      case CvTemplateKind.modern:
        return _darkSidebarThumb(
            sidebarColor: const Color(0xFF14243A),
            accent: AppColors.teal);
      case CvTemplateKind.minimal:
        return _minimalThumb();
      case CvTemplateKind.professional:
        return _bannerThumb();
    }
  }

  Widget _classicThumb() {
    const ink = Colors.black;
    return Container(
      color: Colors.white,
      padding: const EdgeInsets.all(8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(height: 6, width: 44, color: ink),
          const SizedBox(height: 3),
          Container(
              height: 2, width: 58, color: ink.withOpacity(0.5)),
          const SizedBox(height: 6),
          Container(height: 1, color: ink),
          const SizedBox(height: 4),
          for (var i = 0; i < 3; i++)
            Padding(
              padding: const EdgeInsets.only(bottom: 2),
              child:
                  Container(height: 2, color: ink.withOpacity(0.25)),
            ),
          const SizedBox(height: 2),
          Container(height: 1, color: ink),
        ],
      ),
    );
  }

  Widget _minimalThumb() {
    return Container(
      color: Colors.white,
      padding: const EdgeInsets.all(10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(height: 4, width: 48, color: const Color(0xFFB0B0B0)),
          const SizedBox(height: 2),
          Container(height: 1.5, width: 34, color: const Color(0xFFC8C8C8)),
          const SizedBox(height: 10),
          Container(height: 1, width: 18, color: const Color(0xFF8A8A8A)),
          const SizedBox(height: 4),
          for (var i = 0; i < 2; i++)
            Padding(
              padding: const EdgeInsets.only(bottom: 3),
              child:
                  Container(height: 1.5, color: const Color(0xFFDCDCDC)),
            ),
        ],
      ),
    );
  }

  Widget _bannerThumb() {
    return Container(
      color: Colors.white,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(
            height: 22,
            color: AppColors.teal,
            padding: const EdgeInsets.all(5),
            alignment: Alignment.centerLeft,
            child: Container(width: 42, height: 6, color: Colors.white),
          ),
          Padding(
            padding: const EdgeInsets.all(6),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(height: 3, width: 26, color: AppColors.teal),
                const SizedBox(height: 5),
                for (var i = 0; i < 3; i++)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 2),
                    child: Container(
                        height: 2, color: const Color(0xFFDCCFBE)),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _darkSidebarThumb(
      {required Color sidebarColor, required Color accent}) {
    return Row(
      children: [
        Container(
          width: 36,
          color: sidebarColor,
          padding: const EdgeInsets.all(4),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(height: 3, color: Colors.white.withOpacity(0.9)),
              const SizedBox(height: 3),
              Container(height: 1.5, color: Colors.white.withOpacity(0.45)),
              const SizedBox(height: 6),
              Wrap(
                spacing: 2,
                runSpacing: 2,
                children: List.generate(
                    3,
                    (_) => Container(
                          width: 8,
                          height: 4,
                          decoration: BoxDecoration(
                            color: Colors.white.withOpacity(0.25),
                            borderRadius: BorderRadius.circular(999),
                          ),
                        )),
              ),
            ],
          ),
        ),
        Expanded(
          child: Container(
            color: Colors.white,
            padding: const EdgeInsets.all(6),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(height: 3, width: 30, color: accent),
                const SizedBox(height: 4),
                for (var i = 0; i < 3; i++)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 2),
                    child: Container(
                        height: 2, color: const Color(0xFFDCCFBE)),
                  ),
              ],
            ),
          ),
        ),
      ],
    );
  }

}

class _ActionBar extends StatelessWidget {
  final VoidCallback onSave;
  const _ActionBar({required this.onSave});

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 10, 16, 14),
        child: SmartJobPrimaryButton(
            label: 'Save & set as CV', onTap: onSave),
      ),
    );
  }
}

class CvEditResult {
  final CvData data;
  final CvTemplateKind template;
  const CvEditResult({required this.data, required this.template});
}
