import 'package:flutter/material.dart';
import 'package:lucide_icons/lucide_icons.dart';
import 'package:smart_job/domain/models/cv_data.dart';
import 'package:smart_job/domain/models/cv_data_json.dart';
import 'package:smart_job/navigation/app_router.dart';
import 'package:smart_job/services/cv_upload_service.dart';
import 'package:smart_job/services/supabase_service.dart';
import 'package:smart_job/theme/app_colors.dart';
import 'package:smart_job/theme/app_text_styles.dart';

/// Dark-themed paragraph-input screen. The user describes themself in free
/// text, taps "Generate CV with AI", and is pushed to the structured CV
/// Fields Form where they refine what the model produced.
class AiCvBuilderScreen extends StatefulWidget {
  final CvData? seed;
  const AiCvBuilderScreen({super.key, this.seed});

  @override
  State<AiCvBuilderScreen> createState() => _AiCvBuilderScreenState();
}

class _AiCvBuilderScreenState extends State<AiCvBuilderScreen> {
  final _paragraph = TextEditingController();
  bool _generating = false;

  @override
  void dispose() {
    _paragraph.dispose();
    super.dispose();
  }

  Future<void> _generate() async {
    final messenger = ScaffoldMessenger.of(context);
    final text = _paragraph.text.trim();
    if (text.isEmpty) {
      messenger.showSnackBar(const SnackBar(
          content: Text('Please write a paragraph first.')));
      return;
    }
    setState(() => _generating = true);
    try {
      await SupabaseService.instance.ensureSignedIn();
      final parsed =
          await CvUploadService.instance.parseCvText(text);

      String s(dynamic v) => v == null ? '' : v.toString();
      List<Map<String, dynamic>> list(dynamic v) =>
          (v as List?)
              ?.map((e) => Map<String, dynamic>.from(e as Map))
              .toList() ??
          const [];

      final seed = widget.seed ?? CvData.sample;
      final generated = CvData(
        firstName: s(parsed['first_name']).isEmpty
            ? seed.firstName
            : s(parsed['first_name']),
        lastName: s(parsed['last_name']).isEmpty
            ? seed.lastName
            : s(parsed['last_name']),
        email: s(parsed['email']).isEmpty ? seed.email : s(parsed['email']),
        phone: s(parsed['phone']).isEmpty ? seed.phone : s(parsed['phone']),
        linkedIn: s(parsed['linkedin']),
        githubPortfolio: s(parsed['github_portfolio']),
        professionalSummary: s(parsed['professional_summary']),
        skills:
            (parsed['skills'] as List?)?.map((e) => e.toString()).toList() ??
                const [],
        experience: list(parsed['experience'])
            .map(ExperienceEntryJson.fromJson)
            .toList(),
        education: list(parsed['education'])
            .map(EducationEntryJson.fromJson)
            .toList(),
        projects: list(parsed['projects'])
            .map(ProjectEntryJson.fromJson)
            .toList(),
        volunteer: list(parsed['volunteer'])
            .map(VolunteerEntryJson.fromJson)
            .toList(),
      );

      // Persist the AI draft so the Fields Form + dashboard both see it.
      try {
        await SupabaseService.instance.upsertCvData(generated.toRow());
      } catch (_) {}
      CvStore.current = generated;

      if (!mounted) return;
      Navigator.of(context).pushNamed(
        Routes.cvFieldsForm,
        arguments: CvFieldsFormArgs(initial: generated),
      );
    } catch (e) {
      if (!mounted) return;
      messenger.showSnackBar(SnackBar(
          content: Text('AI generation failed: $e')));
    } finally {
      if (mounted) setState(() => _generating = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final onBg = scheme.onSurface;
    final panelBg = scheme.onSurface.withOpacity(0.06);
    final sub = scheme.onSurface.withOpacity(0.65);

    return Scaffold(
      backgroundColor: scheme.surface,
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(22, 14, 22, 22),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  GestureDetector(
                    onTap: () => Navigator.of(context).pop(),
                    child: Container(
                      width: 38,
                      height: 38,
                      decoration: BoxDecoration(
                        color: panelBg,
                        borderRadius: BorderRadius.circular(14),
                      ),
                      child: Icon(LucideIcons.chevronLeft,
                          size: 18, color: onBg),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Container(
                    padding: const EdgeInsets.symmetric(
                        horizontal: 12, vertical: 6),
                    decoration: BoxDecoration(
                      color: AppColors.sand.withOpacity(0.18),
                      borderRadius: BorderRadius.circular(999),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(LucideIcons.sparkles,
                            size: 12, color: AppColors.sand),
                        const SizedBox(width: 6),
                        Text('AI CV Builder',
                            style: TextStyle(
                              fontFamily: 'Inter',
                              color: AppColors.sand,
                              fontSize: 11,
                              fontWeight: FontWeight.w700,
                            )),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 20),
              Text('Tell us about yourself',
                  style: AppTextStyles.displayMd.copyWith(color: onBg)),
              const SizedBox(height: 6),
              Text(
                "Write a few sentences about your background, skills, and what you're looking for. The AI will draft a structured CV you can refine on the next screen.",
                style: AppTextStyles.body.copyWith(color: sub),
              ),
              const SizedBox(height: 18),
              Expanded(
                child: TextField(
                  controller: _paragraph,
                  maxLines: null,
                  expands: true,
                  textAlignVertical: TextAlignVertical.top,
                  decoration: const InputDecoration(
                    hintText:
                        "I'm a final-year CS student at Sheikh University, focused on Flutter. I've shipped 3 production apps to 2k+ users, led a makerspace website rebuild, and I'm looking for a mobile-engineering internship…",
                  ),
                ),
              ),
              const SizedBox(height: 18),
              SizedBox(
                height: 50,
                child: ElevatedButton.icon(
                  onPressed: _generating ? null : _generate,
                  icon: _generating
                      ? const SizedBox(
                          width: 16,
                          height: 16,
                          child: CircularProgressIndicator(
                              strokeWidth: 2, color: Colors.white),
                        )
                      : const Icon(LucideIcons.sparkles,
                          size: 16, color: Colors.white),
                  label: Text(
                      _generating
                          ? 'Generating…'
                          : 'Generate CV with AI',
                      style: AppTextStyles.label.copyWith(
                          fontSize: 14,
                          fontWeight: FontWeight.w700,
                          color: Colors.white)),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.teal,
                    disabledBackgroundColor:
                        AppColors.teal.withOpacity(0.6),
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(22)),
                    elevation: 0,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
