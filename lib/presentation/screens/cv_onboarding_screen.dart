import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:lucide_icons/lucide_icons.dart';
import 'package:smart_job/navigation/app_router.dart';
import 'package:smart_job/presentation/shared/widgets/smart_job_ui.dart';
import 'package:smart_job/services/cv_analysis_service.dart';
import 'package:smart_job/services/cv_upload_service.dart';
import 'package:smart_job/theme/app_colors.dart';
import 'package:smart_job/theme/app_text_styles.dart';

/// Shown once after account creation. The user picks "Upload my CV" (which
/// expands an inline uploader on the same screen) or "Build CV with
/// SmartJob" (which pushes the AI CV Builder route).
class CvOnboardingScreen extends StatefulWidget {
  const CvOnboardingScreen({super.key});

  @override
  State<CvOnboardingScreen> createState() => _CvOnboardingScreenState();
}

class _CvOnboardingScreenState extends State<CvOnboardingScreen> {
  bool _showUploader = false;
  _UploadPayload? _picked;
  String? _uploadError;
  bool _pickBusy = false;
  bool _processing = false;

  Future<void> _pickFile() async {
    setState(() {
      _pickBusy = true;
      _uploadError = null;
    });
    try {
      final picked = await CvUploadService.instance.pickCvFile();
      if (!mounted) return;
      setState(() {
        _picked = picked == null
            ? null
            : _UploadPayload(
                bytes: picked.bytes,
                name: picked.name,
                mimeType: picked.mimeType,
              );
      });
    } on CvUploadException catch (e) {
      if (mounted) setState(() => _uploadError = e.message);
    } catch (e) {
      if (mounted) setState(() => _uploadError = 'Could not pick file: $e');
    } finally {
      if (mounted) setState(() => _pickBusy = false);
    }
  }

  Future<void> _continueUpload() async {
    final picked = _picked;
    if (picked == null) return;
    setState(() => _processing = true);
    final messenger = ScaffoldMessenger.of(context);
    try {
      final upload = await CvUploadService.instance.processFile(
        bytes: picked.bytes,
        fileName: picked.name,
        mimeType: picked.mimeType,
      );
      CvStore.current = upload.data;

      // Fire-and-forget analysis so navigation isn't blocked.
      CvAnalysisService.instance
          .analyzeAndStore(
            cvDataId: upload.cvDataId,
            cvText: upload.rawText,
          )
          .catchError((e) {
        messenger.showSnackBar(
            SnackBar(content: Text('Analysis failed: $e')));
        return <String, dynamic>{};
      });

      if (!mounted) return;
      OnboardingState.completed = true;
      Navigator.of(context)
          .pushNamedAndRemoveUntil(Routes.shell, (_) => false);
      Navigator.of(context).pushNamed(Routes.cvViewer, arguments: 'original');
    } catch (e) {
      if (mounted) {
        setState(() => _processing = false);
        messenger.showSnackBar(SnackBar(content: Text('Upload failed: $e')));
      }
    }
  }

  void _onBuild() {
    OnboardingState.completed = true;
    Navigator.of(context).pushNamed(Routes.aiCvBuilder);
  }

  void _handleBack() {
    if (Navigator.of(context).canPop()) {
      Navigator.of(context).pop();
    } else {
      // Onboarding was the root of the stack — go back to Login.
      Navigator.of(context).pushReplacementNamed(Routes.login);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      body: SmartJobBackground(
        child: SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(22, 12, 22, 22),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                IconButton(
                  icon: const Icon(Icons.arrow_back),
                  color: theme.colorScheme.onSurface,
                  onPressed: _handleBack,
                  tooltip: 'Back',
                ),
                const SizedBox(height: 10),
                Text("Let's set up your CV",
                    style: AppTextStyles.displayMd.copyWith(
                        color: AppColors.textPrimaryOf(context))),
                const SizedBox(height: 6),
                Text("Choose how you'd like to get started",
                    style: AppTextStyles.body
                        .copyWith(color: AppColors.subtextOf(context))),
                const SizedBox(height: 24),
                _OptionCard(
                  icon: LucideIcons.uploadCloud,
                  title: 'Upload my CV',
                  subtitle: 'Already have a CV? Upload it here',
                  selected: _showUploader,
                  onTap: () => setState(() {
                    _showUploader = !_showUploader;
                    if (!_showUploader) {
                      _picked = null;
                      _uploadError = null;
                    }
                  }),
                ),
                if (_showUploader)
                  Padding(
                    padding: const EdgeInsets.only(top: 12),
                    child: _InlineUploader(
                      picked: _picked,
                      error: _uploadError,
                      picking: _pickBusy,
                      processing: _processing,
                      onPick: _pickFile,
                      onContinue: _continueUpload,
                    ),
                  ),
                const SizedBox(height: 14),
                _OptionCard(
                  icon: LucideIcons.sparkles,
                  title: 'Build CV with SmartJob',
                  subtitle: 'Let AI create your CV from scratch',
                  selected: false,
                  onTap: _onBuild,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _UploadPayload {
  final Uint8List bytes;
  final String name;
  final String mimeType;
  _UploadPayload(
      {required this.bytes, required this.name, required this.mimeType});
}

class _OptionCard extends StatelessWidget {
  final IconData icon;
  final String title;
  final String subtitle;
  final bool selected;
  final VoidCallback onTap;
  const _OptionCard({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(
          color: theme.cardColor,
          border: Border.all(
              color: selected ? AppColors.teal : theme.dividerColor,
              width: selected ? 2 : 1),
          borderRadius: BorderRadius.circular(24),
        ),
        child: Row(
          children: [
            Container(
              width: 52,
              height: 52,
              decoration: BoxDecoration(
                color: theme.colorScheme.primary,
                borderRadius: BorderRadius.circular(18),
              ),
              child: Icon(icon, size: 24, color: theme.colorScheme.onPrimary),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title,
                      style: AppTextStyles.headline.copyWith(
                          fontSize: 16,
                          color: theme.colorScheme.onSurface)),
                  const SizedBox(height: 4),
                  Text(subtitle,
                      style: AppTextStyles.bodySm.copyWith(
                          color: AppColors.subtextOf(context))),
                ],
              ),
            ),
            Icon(selected ? LucideIcons.chevronUp : LucideIcons.chevronDown,
                color: AppColors.subtextOf(context)),
          ],
        ),
      ),
    );
  }
}

class _InlineUploader extends StatelessWidget {
  final _UploadPayload? picked;
  final String? error;
  final bool picking;
  final bool processing;
  final VoidCallback onPick;
  final VoidCallback onContinue;

  const _InlineUploader({
    required this.picked,
    required this.error,
    required this.picking,
    required this.processing,
    required this.onPick,
    required this.onContinue,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      padding: const EdgeInsets.fromLTRB(18, 16, 18, 16),
      decoration: BoxDecoration(
        color: theme.cardColor,
        border: Border.all(color: theme.dividerColor),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          DottedBorder(
            color: AppColors.teal.withOpacity(0.6),
            child: Padding(
              padding: const EdgeInsets.symmetric(
                  vertical: 28, horizontal: 12),
              child: Column(
                children: [
                  picking
                      ? const SizedBox(
                          width: 30,
                          height: 30,
                          child: CircularProgressIndicator(strokeWidth: 2.4),
                        )
                      : Icon(LucideIcons.uploadCloud,
                          size: 36, color: AppColors.teal),
                  const SizedBox(height: 10),
                  Text(
                    picked == null
                        ? 'Drop your CV here'
                        : 'Selected: ${picked!.name}',
                    textAlign: TextAlign.center,
                    style: AppTextStyles.body.copyWith(
                        color: picked == null
                            ? AppColors.subtextOf(context)
                            : theme.colorScheme.onSurface,
                        fontWeight: FontWeight.w600),
                  ),
                  const SizedBox(height: 4),
                  Text('Supported formats: PDF, DOC, DOCX',
                      style: AppTextStyles.bodySm.copyWith(
                          color: AppColors.subtextOf(context),
                          fontSize: 11)),
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),
          if (error != null) ...[
            Text(error!,
                style: AppTextStyles.bodySm
                    .copyWith(color: AppColors.coral, fontSize: 12)),
            const SizedBox(height: 10),
          ],
          SmartJobOutlineButton(
            label: picked == null ? 'Choose CV file' : 'Choose different file',
            onTap: picking || processing ? () {} : onPick,
          ),
          if (picked != null) ...[
            const SizedBox(height: 10),
            SmartJobPrimaryButton(
              label: processing
                  ? 'Uploading…'
                  : 'Upload CV and continue',
              onTap: processing ? () {} : onContinue,
            ),
          ],
        ],
      ),
    );
  }
}

/// Simple dashed-border wrapper so we don't pull in a dashed_border
/// package just for one visual accent.
class DottedBorder extends StatelessWidget {
  final Color color;
  final Widget child;
  const DottedBorder({super.key, required this.color, required this.child});

  @override
  Widget build(BuildContext context) {
    return CustomPaint(
      painter: _DashedPainter(color: color),
      child: child,
    );
  }
}

class _DashedPainter extends CustomPainter {
  final Color color;
  _DashedPainter({required this.color});

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..strokeWidth = 1.6
      ..style = PaintingStyle.stroke;
    final rrect = RRect.fromRectAndRadius(
        Offset.zero & size, const Radius.circular(16));
    final path = Path()..addRRect(rrect);
    const dashWidth = 6.0;
    const gap = 4.0;
    final metrics = path.computeMetrics();
    for (final metric in metrics) {
      double dist = 0;
      while (dist < metric.length) {
        final next =
            (dist + dashWidth).clamp(0.0, metric.length).toDouble();
        canvas.drawPath(metric.extractPath(dist, next), paint);
        dist = next + gap;
      }
    }
  }

  @override
  bool shouldRepaint(covariant _DashedPainter old) => old.color != color;
}
