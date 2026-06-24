import 'package:flutter/material.dart';
import 'package:lucide_icons/lucide_icons.dart';
import 'package:smart_job/domain/models/cv_data.dart';
import 'package:smart_job/domain/models/cv_data_json.dart';
import 'package:smart_job/navigation/app_router.dart';
import 'package:smart_job/presentation/shared/widgets/smart_job_ui.dart';
import 'package:smart_job/services/supabase_service.dart';
import 'package:smart_job/theme/app_colors.dart';
import 'package:smart_job/theme/app_text_styles.dart';

class CvFieldsFormScreen extends StatefulWidget {
  final CvData initial;
  const CvFieldsFormScreen({super.key, required this.initial});

  @override
  State<CvFieldsFormScreen> createState() => _CvFieldsFormScreenState();
}

class _CvFieldsFormScreenState extends State<CvFieldsFormScreen> {
  late CvData _data;

  late final TextEditingController _firstName;
  late final TextEditingController _lastName;
  late final TextEditingController _phone;
  late final TextEditingController _email;
  late final TextEditingController _linkedIn;
  late final TextEditingController _github;
  late final TextEditingController _summary;

  @override
  void initState() {
    super.initState();
    _data = widget.initial;
    _firstName = TextEditingController(text: _data.firstName);
    _lastName = TextEditingController(text: _data.lastName);
    _phone = TextEditingController(text: _data.phone);
    _email = TextEditingController(text: _data.email);
    _linkedIn = TextEditingController(text: _data.linkedIn);
    _github = TextEditingController(text: _data.githubPortfolio);
    _summary = TextEditingController(text: _data.professionalSummary);

    // Seed only the required sections with one empty entry when missing.
    // Projects and Volunteer stay empty until the user taps their Add button.
    if (_data.experience.isEmpty) {
      _data = _data.copyWith(experience: const [ExperienceEntry()]);
    }
    if (_data.education.isEmpty) {
      _data = _data.copyWith(education: const [EducationEntry()]);
    }
  }

  @override
  void dispose() {
    for (final c in [
      _firstName,
      _lastName,
      _phone,
      _email,
      _linkedIn,
      _github,
      _summary,
    ]) {
      c.dispose();
    }
    super.dispose();
  }

  CvData _collect() {
    return _data.copyWith(
      firstName: _firstName.text.trim(),
      lastName: _lastName.text.trim(),
      phone: _phone.text.trim(),
      email: _email.text.trim(),
      linkedIn: _linkedIn.text.trim(),
      githubPortfolio: _github.text.trim(),
      professionalSummary: _summary.text,
    );
  }

  /// "Save and create CV" — persists to CvStore and replaces this screen
  /// with the Template Editor. We use pushReplacementNamed (not push) so
  /// the editor is not layered on top of the Fields Form — preventing
  /// the `_history.isNotEmpty` assertion when the editor later clears
  /// the stack with pushNamedAndRemoveUntil.
  Future<void> _save() async {
    final collected = _collect();
    CvStore.current = collected;
    try {
      await SupabaseService.instance.ensureSignedIn();
      await SupabaseService.instance.upsertCvData(collected.toRow());
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Could not save: $e')));
    }
    if (!mounted) return;
    Navigator.of(context).pushReplacementNamed(
      Routes.cvTemplateEditor,
      arguments: CvTemplateEditorArgs(initial: collected),
    );
  }

  void _back() {
    Navigator.of(context).pop();
  }

  // ── Skills (flat chip list) ────────────────────────────────────
  void _addSkillsFromString(String raw) {
    final tokens = raw
        .split(',')
        .map((s) => s.trim())
        .where((s) => s.isNotEmpty)
        .toList();
    if (tokens.isEmpty) return;
    final next = [..._data.skills];
    for (final t in tokens) {
      if (!next.any(
          (existing) => existing.toLowerCase() == t.toLowerCase())) {
        next.add(t);
      }
    }
    setState(() => _data = _data.copyWith(skills: next));
  }

  void _removeSkill(int i) {
    final next = [..._data.skills]..removeAt(i);
    setState(() => _data = _data.copyWith(skills: next));
  }

  // ── Experience list handlers ───────────────────────────────────
  void _addExperience() {
    setState(() => _data = _data.copyWith(
        experience: [..._data.experience, const ExperienceEntry()]));
  }

  void _removeExperience(int i) {
    final list = [..._data.experience]..removeAt(i);
    setState(() => _data = _data.copyWith(experience: list));
  }

  void _updateExperience(int i, ExperienceEntry updated) {
    final list = [..._data.experience];
    list[i] = updated;
    setState(() => _data = _data.copyWith(experience: list));
  }

  // ── Education list handlers ────────────────────────────────────
  void _addEducation() {
    setState(() => _data = _data.copyWith(
        education: [..._data.education, const EducationEntry()]));
  }

  void _removeEducation(int i) {
    final list = [..._data.education]..removeAt(i);
    setState(() => _data = _data.copyWith(education: list));
  }

  void _updateEducation(int i, EducationEntry updated) {
    final list = [..._data.education];
    list[i] = updated;
    setState(() => _data = _data.copyWith(education: list));
  }

  // ── Project list handlers ──────────────────────────────────────
  void _addProject() {
    setState(() => _data = _data.copyWith(
        projects: [..._data.projects, const ProjectEntry()]));
  }

  void _removeProject(int i) {
    final list = [..._data.projects]..removeAt(i);
    setState(() => _data = _data.copyWith(projects: list));
  }

  void _updateProject(int i, ProjectEntry updated) {
    final list = [..._data.projects];
    list[i] = updated;
    setState(() => _data = _data.copyWith(projects: list));
  }

  // ── Volunteer list handlers ────────────────────────────────────
  void _addVolunteer() {
    setState(() => _data = _data.copyWith(
        volunteer: [..._data.volunteer, const VolunteerEntry()]));
  }

  void _removeVolunteer(int i) {
    final list = [..._data.volunteer]..removeAt(i);
    setState(() => _data = _data.copyWith(volunteer: list));
  }

  void _updateVolunteer(int i, VolunteerEntry updated) {
    final list = [..._data.volunteer];
    list[i] = updated;
    setState(() => _data = _data.copyWith(volunteer: list));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      // scaffold background driven by ThemeData
      body: SmartJobBackground(
        child: SafeArea(
          child: Column(
            children: [
              _header(),
              Expanded(
                child: ListView(
                  padding: const EdgeInsets.fromLTRB(18, 8, 18, 16),
                  children: [
                    _SectionHeader(
                        title: 'Contact Information',
                        number: 1),
                    Row(
                      children: [
                        Expanded(
                          child: _LabeledField(
                            label: 'First Name',
                            controller: _firstName,
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: _LabeledField(
                            label: 'Last Name',
                            controller: _lastName,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    _LabeledField(
                      label: 'Phone',
                      controller: _phone,
                      keyboardType: TextInputType.phone,
                    ),
                    const SizedBox(height: 10),
                    _LabeledField(
                      label: 'Email',
                      controller: _email,
                      keyboardType: TextInputType.emailAddress,
                    ),
                    const SizedBox(height: 10),
                    _LabeledField(
                      label: 'LinkedIn URL',
                      controller: _linkedIn,
                      keyboardType: TextInputType.url,
                    ),
                    const SizedBox(height: 10),
                    _LabeledField(
                      label: 'GitHub / Portfolio URL',
                      controller: _github,
                      keyboardType: TextInputType.url,
                    ),

                    _SectionHeader(
                        title: 'Professional Summary',
                        number: 2),
                    _LabeledField(
                      label: 'Summary',
                      controller: _summary,
                      maxLines: 5,
                      minLines: 3,
                      helperText:
                          "Short intro covering your role, key skills, and what you've built or done.",
                    ),

                    _SectionHeader(title: 'Skills', number: 3),
                    _SkillsEditor(
                      skills: _data.skills,
                      onAdd: _addSkillsFromString,
                      onRemove: _removeSkill,
                    ),

                    _SectionHeader(title: 'Experience', number: 4),
                    ...List.generate(
                        _data.experience.length,
                        (i) => _ExperienceCard(
                              entry: _data.experience[i],
                              index: i,
                              onChange: (u) => _updateExperience(i, u),
                              onRemove: _data.experience.length > 1
                                  ? () => _removeExperience(i)
                                  : null,
                            )),
                    _AddEntryButton(
                      label: '+ Add Experience',
                      onTap: _addExperience,
                    ),

                    _SectionHeader(title: 'Education', number: 5),
                    ...List.generate(
                        _data.education.length,
                        (i) => _EducationCard(
                              entry: _data.education[i],
                              index: i,
                              onChange: (u) => _updateEducation(i, u),
                              onRemove: _data.education.length > 1
                                  ? () => _removeEducation(i)
                                  : null,
                            )),
                    _AddEntryButton(
                      label: '+ Add Education',
                      onTap: _addEducation,
                    ),

                    _SectionHeader(
                        title: 'Projects (Optional)', number: 6),
                    ...List.generate(
                        _data.projects.length,
                        (i) => _ProjectCard(
                              entry: _data.projects[i],
                              index: i,
                              onChange: (u) => _updateProject(i, u),
                              onRemove: () => _removeProject(i),
                            )),
                    _AddEntryButton(
                      label: '+ Add Project',
                      onTap: _addProject,
                    ),

                    _SectionHeader(
                        title: 'Volunteer Experience (Optional)',
                        number: 7),
                    ...List.generate(
                        _data.volunteer.length,
                        (i) => _VolunteerCard(
                              entry: _data.volunteer[i],
                              index: i,
                              onChange: (u) => _updateVolunteer(i, u),
                              onRemove: () => _removeVolunteer(i),
                            )),
                    _AddEntryButton(
                      label: '+ Add Volunteer Experience',
                      onTap: _addVolunteer,
                    ),
                    const SizedBox(height: 20),
                  ],
                ),
              ),
              _actionBar(),
            ],
          ),
        ),
      ),
    );
  }

  Widget _header() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(18, 14, 18, 8),
      child: Row(
        children: [
          GestureDetector(
            onTap: _back,
            child: Container(
              width: 38,
              height: 38,
              decoration: BoxDecoration(
                color: Theme.of(context).colorScheme.surface,
                border: Border.all(
                    color: Theme.of(context).colorScheme.outline),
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
                Text('Review your CV',
                    style: AppTextStyles.displaySm),
                Text('Refine what the AI generated before saving',
                    style: AppTextStyles.bodySm
                        .copyWith(color: AppColors.subtext)),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _actionBar() {
    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 10, 16, 14),
        child: SmartJobPrimaryButton(
          label: 'Save and create CV',
          onTap: _save,
        ),
      ),
    );
  }
}

// ── Section header ─────────────────────────────────────────────
class _SectionHeader extends StatelessWidget {
  final String title;
  final int number;
  const _SectionHeader({required this.title, required this.number});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: 22, bottom: 10),
      child: Row(
        children: [
          Container(
            width: 22,
            height: 22,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: AppColors.midnight,
              borderRadius: BorderRadius.circular(8),
            ),
            child: Text('$number',
                style: const TextStyle(
                    color: Colors.white,
                    fontFamily: 'Sora',
                    fontWeight: FontWeight.w800,
                    fontSize: 12)),
          ),
          const SizedBox(width: 10),
          Text(title, style: AppTextStyles.headline),
        ],
      ),
    );
  }
}

// ── Labeled text field ─────────────────────────────────────────
class _LabeledField extends StatelessWidget {
  final String label;
  final TextEditingController controller;
  final TextInputType? keyboardType;
  final int maxLines;
  final int? minLines;
  final String? helperText;
  const _LabeledField({
    required this.label,
    required this.controller,
    this.keyboardType,
    this.maxLines = 1,
    this.minLines,
    this.helperText,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label,
            style: Theme.of(context).textTheme.labelMedium),
        const SizedBox(height: 6),
        TextField(
          controller: controller,
          keyboardType: keyboardType,
          maxLines: maxLines,
          minLines: minLines,
        ),
        if (helperText != null)
          Padding(
            padding: const EdgeInsets.only(top: 4, left: 4),
            child: Text(helperText!,
                style: Theme.of(context).textTheme.bodySmall),
          ),
      ],
    );
  }
}

// ── Dynamic-entry card shell ───────────────────────────────────
class _EntryShell extends StatelessWidget {
  final int index;
  final String entryLabel;
  final VoidCallback? onRemove;
  final Widget child;
  const _EntryShell({
    required this.index,
    required this.entryLabel,
    required this.child,
    this.onRemove,
  });

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 14),
      decoration: BoxDecoration(
        color: cs.surface,
        border: Border.all(color: cs.outline),
        borderRadius: BorderRadius.circular(18),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Text('$entryLabel #${index + 1}',
                  style: AppTextStyles.label.copyWith(
                      color: AppColors.subtext,
                      fontSize: 11,
                      letterSpacing: 1.1)),
              const Spacer(),
              if (onRemove != null)
                GestureDetector(
                  onTap: onRemove,
                  child: Icon(LucideIcons.trash2,
                      size: 16, color: AppColors.coral),
                ),
            ],
          ),
          const SizedBox(height: 8),
          child,
        ],
      ),
    );
  }
}

// ── Experience card ────────────────────────────────────────────
class _ExperienceCard extends StatelessWidget {
  final ExperienceEntry entry;
  final int index;
  final ValueChanged<ExperienceEntry> onChange;
  final VoidCallback? onRemove;
  const _ExperienceCard({
    required this.entry,
    required this.index,
    required this.onChange,
    this.onRemove,
  });

  static const _types = ['Internship', 'Freelance', 'Part-time', 'Full-time'];

  @override
  Widget build(BuildContext context) {
    return _EntryShell(
      index: index,
      entryLabel: 'Experience',
      onRemove: onRemove,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _InlineField(
            label: 'Job Title',
            value: entry.jobTitle,
            onChanged: (v) => onChange(entry.copyWith(jobTitle: v)),
          ),
          const SizedBox(height: 10),
          _InlineField(
            label: 'Company Name',
            value: entry.companyName,
            onChanged: (v) => onChange(entry.copyWith(companyName: v)),
          ),
          const SizedBox(height: 10),
          _LabeledDropdown<String>(
            label: 'Type',
            value: _types.contains(entry.type) ? entry.type : _types.last,
            items: _types,
            onChanged: (v) => onChange(entry.copyWith(type: v ?? _types.last)),
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: _InlineField(
                  label: 'Start Date',
                  value: entry.startDate,
                  onChanged: (v) =>
                      onChange(entry.copyWith(startDate: v)),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _InlineField(
                  label: 'End Date',
                  value: entry.endDate,
                  enabled: !entry.isPresent,
                  onChanged: (v) =>
                      onChange(entry.copyWith(endDate: v)),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          InkWell(
            onTap: () => onChange(entry.copyWith(
                isPresent: !entry.isPresent,
                endDate: !entry.isPresent ? '' : entry.endDate)),
            child: Row(
              children: [
                Icon(
                  entry.isPresent
                      ? LucideIcons.checkSquare
                      : LucideIcons.square,
                  size: 16,
                  color: entry.isPresent
                      ? AppColors.teal
                      : AppColors.subtext,
                ),
                const SizedBox(width: 6),
                Text('Currently in this role',
                    style: AppTextStyles.bodySm
                        .copyWith(color: AppColors.subtext)),
              ],
            ),
          ),
          const SizedBox(height: 10),
          _InlineField(
            label: 'Description / Bullet Points',
            value: entry.description,
            onChanged: (v) => onChange(entry.copyWith(description: v)),
            maxLines: 5,
            minLines: 3,
            helperText:
                'Describe what you did using action verbs. Use blank lines to separate bullet points.',
          ),
        ],
      ),
    );
  }
}

// ── Education card ─────────────────────────────────────────────
class _EducationCard extends StatelessWidget {
  final EducationEntry entry;
  final int index;
  final ValueChanged<EducationEntry> onChange;
  final VoidCallback? onRemove;
  const _EducationCard({
    required this.entry,
    required this.index,
    required this.onChange,
    this.onRemove,
  });

  @override
  Widget build(BuildContext context) {
    return _EntryShell(
      index: index,
      entryLabel: 'Education',
      onRemove: onRemove,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _InlineField(
            label: 'Degree',
            value: entry.degree,
            hintText: 'B.Sc. Computer Science',
            onChanged: (v) => onChange(entry.copyWith(degree: v)),
          ),
          const SizedBox(height: 10),
          _InlineField(
            label: 'University / Institution',
            value: entry.institution,
            onChanged: (v) => onChange(entry.copyWith(institution: v)),
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: _InlineField(
                  label: 'Start Year',
                  value: entry.startYear,
                  keyboardType: TextInputType.number,
                  onChanged: (v) =>
                      onChange(entry.copyWith(startYear: v)),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _InlineField(
                  label: 'End Year',
                  value: entry.endYear,
                  keyboardType: TextInputType.number,
                  onChanged: (v) =>
                      onChange(entry.copyWith(endYear: v)),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          _InlineField(
            label: 'GPA (optional)',
            value: entry.gpa,
            onChanged: (v) => onChange(entry.copyWith(gpa: v)),
            helperText: 'Optional but recommended if above 3.0',
          ),
          const SizedBox(height: 10),
          _InlineField(
            label: 'Relevant Coursework (optional)',
            value: entry.relevantCoursework,
            onChanged: (v) =>
                onChange(entry.copyWith(relevantCoursework: v)),
            helperText:
                'Only list coursework relevant to your target roles, separated by commas',
          ),
        ],
      ),
    );
  }
}

// ── Project card ───────────────────────────────────────────────
class _ProjectCard extends StatelessWidget {
  final ProjectEntry entry;
  final int index;
  final ValueChanged<ProjectEntry> onChange;
  final VoidCallback? onRemove;
  const _ProjectCard({
    required this.entry,
    required this.index,
    required this.onChange,
    this.onRemove,
  });

  @override
  Widget build(BuildContext context) {
    return _EntryShell(
      index: index,
      entryLabel: 'Project',
      onRemove: onRemove,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _InlineField(
            label: 'Project Name',
            value: entry.name,
            onChanged: (v) => onChange(entry.copyWith(name: v)),
          ),
          const SizedBox(height: 10),
          _InlineField(
            label: 'Tech Stack',
            value: entry.techStack,
            onChanged: (v) => onChange(entry.copyWith(techStack: v)),
            helperText: 'Comma separated — e.g., Flutter, Firebase, Hive',
          ),
          const SizedBox(height: 10),
          _InlineField(
            label: 'Description / Bullet Points',
            value: entry.description,
            maxLines: 5,
            minLines: 3,
            onChanged: (v) => onChange(entry.copyWith(description: v)),
            helperText:
                'Use action + result format. E.g., "Built a real-time chat feature using WebSockets, reducing message latency by 40%."',
          ),
        ],
      ),
    );
  }
}

// ── Volunteer card ─────────────────────────────────────────────
class _VolunteerCard extends StatelessWidget {
  final VolunteerEntry entry;
  final int index;
  final ValueChanged<VolunteerEntry> onChange;
  final VoidCallback? onRemove;
  const _VolunteerCard({
    required this.entry,
    required this.index,
    required this.onChange,
    this.onRemove,
  });

  @override
  Widget build(BuildContext context) {
    return _EntryShell(
      index: index,
      entryLabel: 'Volunteer',
      onRemove: onRemove,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _InlineField(
            label: 'Role / Title',
            value: entry.role,
            onChanged: (v) => onChange(entry.copyWith(role: v)),
          ),
          const SizedBox(height: 10),
          _InlineField(
            label: 'Organization',
            value: entry.organization,
            onChanged: (v) => onChange(entry.copyWith(organization: v)),
          ),
          const SizedBox(height: 10),
          _InlineField(
            label: 'Dates',
            value: entry.dates,
            onChanged: (v) => onChange(entry.copyWith(dates: v)),
          ),
          const SizedBox(height: 10),
          _InlineField(
            label: 'Description',
            value: entry.description,
            maxLines: 4,
            minLines: 2,
            onChanged: (v) => onChange(entry.copyWith(description: v)),
            helperText:
                'Only include if it demonstrates skills or leadership relevant to your career.',
          ),
        ],
      ),
    );
  }
}

// ── Inline editable field (controller owned internally) ────────
class _InlineField extends StatefulWidget {
  final String label;
  final String value;
  final ValueChanged<String> onChanged;
  final TextInputType? keyboardType;
  final int maxLines;
  final int? minLines;
  final String? helperText;
  final String? hintText;
  final bool enabled;
  const _InlineField({
    required this.label,
    required this.value,
    required this.onChanged,
    this.keyboardType,
    this.maxLines = 1,
    this.minLines,
    this.helperText,
    this.hintText,
    this.enabled = true,
  });

  @override
  State<_InlineField> createState() => _InlineFieldState();
}

class _InlineFieldState extends State<_InlineField> {
  late final TextEditingController _ctrl;
  final _focus = FocusNode();

  @override
  void initState() {
    super.initState();
    _ctrl = TextEditingController(text: widget.value);
  }

  @override
  void didUpdateWidget(covariant _InlineField old) {
    super.didUpdateWidget(old);
    if (!_focus.hasFocus && widget.value != _ctrl.text) {
      _ctrl.text = widget.value;
    }
  }

  @override
  void dispose() {
    _ctrl.dispose();
    _focus.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(widget.label,
            style: Theme.of(context).textTheme.labelMedium),
        const SizedBox(height: 6),
        Opacity(
          opacity: widget.enabled ? 1 : 0.5,
          child: TextField(
            controller: _ctrl,
            focusNode: _focus,
            keyboardType: widget.keyboardType,
            maxLines: widget.maxLines,
            minLines: widget.minLines,
            enabled: widget.enabled,
            onChanged: widget.onChanged,
            decoration: InputDecoration(hintText: widget.hintText),
          ),
        ),
        if (widget.helperText != null)
          Padding(
            padding: const EdgeInsets.only(top: 4, left: 4),
            child: Text(widget.helperText!,
                style: Theme.of(context).textTheme.bodySmall),
          ),
      ],
    );
  }
}

// ── Labeled dropdown (for Experience.type) ─────────────────────
class _LabeledDropdown<T> extends StatelessWidget {
  final String label;
  final T value;
  final List<T> items;
  final ValueChanged<T?> onChanged;
  const _LabeledDropdown({
    required this.label,
    required this.value,
    required this.items,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: Theme.of(context).textTheme.labelMedium),
        const SizedBox(height: 6),
        // Using DropdownButtonFormField so it inherits the global
        // InputDecorationTheme (fill, border, radius, padding).
        DropdownButtonFormField<T>(
          value: value,
          isExpanded: true,
          icon: const Icon(LucideIcons.chevronDown, size: 16),
          onChanged: onChanged,
          items: items
              .map((e) => DropdownMenuItem<T>(
                    value: e,
                    child: Text(e.toString()),
                  ))
              .toList(),
        ),
      ],
    );
  }
}

// ── Skills editor: flat chip list + add-skill input ─────────────
class _SkillsEditor extends StatefulWidget {
  final List<String> skills;
  final ValueChanged<String> onAdd;
  final ValueChanged<int> onRemove;
  const _SkillsEditor({
    required this.skills,
    required this.onAdd,
    required this.onRemove,
  });

  @override
  State<_SkillsEditor> createState() => _SkillsEditorState();
}

class _SkillsEditorState extends State<_SkillsEditor> {
  final _ctrl = TextEditingController();
  final _focus = FocusNode();
  bool _editing = false;

  @override
  void dispose() {
    _ctrl.dispose();
    _focus.dispose();
    super.dispose();
  }

  void _openEditor() {
    setState(() => _editing = true);
    WidgetsBinding.instance
        .addPostFrameCallback((_) => _focus.requestFocus());
  }

  void _submit() {
    final raw = _ctrl.text;
    if (raw.trim().isEmpty) {
      setState(() => _editing = false);
      return;
    }
    widget.onAdd(raw);
    _ctrl.clear();
    WidgetsBinding.instance
        .addPostFrameCallback((_) => _focus.requestFocus());
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (widget.skills.isNotEmpty)
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: List.generate(widget.skills.length, (i) {
              final skill = widget.skills[i];
              return Container(
                padding:
                    const EdgeInsets.fromLTRB(12, 6, 6, 6),
                decoration: BoxDecoration(
                  color: AppColors.teal.withOpacity(0.12),
                  border:
                      Border.all(color: AppColors.teal.withOpacity(0.35)),
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(skill,
                        style: AppTextStyles.label.copyWith(
                            color: AppColors.teal,
                            fontSize: 12,
                            fontWeight: FontWeight.w700)),
                    const SizedBox(width: 4),
                    GestureDetector(
                      onTap: () => widget.onRemove(i),
                      child: Container(
                        width: 20,
                        height: 20,
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          color: AppColors.teal.withOpacity(0.18),
                          shape: BoxShape.circle,
                        ),
                        child: Icon(LucideIcons.x,
                            size: 12, color: AppColors.teal),
                      ),
                    ),
                  ],
                ),
              );
            }),
          )
        else
          Container(
            padding: const EdgeInsets.symmetric(
                vertical: 10, horizontal: 12),
            decoration: BoxDecoration(
              color: Theme.of(context).colorScheme.surfaceContainer,
              borderRadius: BorderRadius.circular(14),
            ),
            child: Text('No skills yet — add your first skill below.',
                style: AppTextStyles.bodySm.copyWith(
                    color: Theme.of(context).colorScheme.onSurfaceVariant)),
          ),
        const SizedBox(height: 12),
        if (_editing)
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12),
            decoration: BoxDecoration(
              color: Theme.of(context).colorScheme.surfaceContainer,
              border: Border.all(
                  color: Theme.of(context).colorScheme.outline),
              borderRadius: BorderRadius.circular(14),
            ),
            child: Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _ctrl,
                    focusNode: _focus,
                    textInputAction: TextInputAction.done,
                    onSubmitted: (_) => _submit(),
                    style: AppTextStyles.body,
                    cursorColor: AppColors.teal,
                    decoration: InputDecoration(
                      hintText: 'e.g. Flutter (or comma-separated list)',
                      hintStyle: AppTextStyles.body
                          .copyWith(color: AppColors.subtext),
                      border: InputBorder.none,
                      contentPadding:
                          const EdgeInsets.symmetric(vertical: 12),
                      isCollapsed: true,
                    ),
                  ),
                ),
                GestureDetector(
                  onTap: _submit,
                  child: Container(
                    width: 32,
                    height: 32,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: AppColors.teal,
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(LucideIcons.plus,
                        size: 16, color: Colors.white),
                  ),
                ),
              ],
            ),
          )
        else
          GestureDetector(
            onTap: _openEditor,
            child: Container(
              padding: const EdgeInsets.symmetric(vertical: 10),
              decoration: BoxDecoration(
                color: Theme.of(context).colorScheme.surface,
                border: Border.all(
                    color: Theme.of(context).colorScheme.outline),
                borderRadius: BorderRadius.circular(14),
              ),
              alignment: Alignment.center,
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(LucideIcons.plus,
                      size: 14, color: AppColors.teal),
                  const SizedBox(width: 6),
                  Text('Add skill',
                      style: AppTextStyles.label.copyWith(
                          color: AppColors.teal,
                          fontSize: 12,
                          fontWeight: FontWeight.w800)),
                ],
              ),
            ),
          ),
        const SizedBox(height: 4),
        Text(
          'Press Enter or + to add. Paste a comma-separated list to add many at once.',
          style: AppTextStyles.bodySm
              .copyWith(color: AppColors.subtext, fontSize: 11),
        ),
      ],
    );
  }
}

// ── Add-entry ghost button ─────────────────────────────────────
class _AddEntryButton extends StatelessWidget {
  final String label;
  final VoidCallback onTap;
  const _AddEntryButton({required this.label, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 12),
        decoration: BoxDecoration(
          color: cs.surface,
          border: Border.all(
              color: cs.outline, style: BorderStyle.solid, width: 1),
          borderRadius: BorderRadius.circular(16),
        ),
        alignment: Alignment.center,
        child: Text(label,
            style: AppTextStyles.label.copyWith(
              color: AppColors.teal,
              fontWeight: FontWeight.w800,
              fontSize: 12,
            )),
      ),
    );
  }
}
