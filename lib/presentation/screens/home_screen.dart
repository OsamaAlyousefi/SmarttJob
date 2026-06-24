import 'package:country_picker/country_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:lucide_icons/lucide_icons.dart';
import 'package:smart_job/presentation/shared/widgets/smart_job_ui.dart';
import 'package:smart_job/domain/models/job.dart';
import 'package:smart_job/domain/models/profile.dart';
import 'package:smart_job/services/application_service.dart';

const _kAllJobTypes = {'internship', 'fullTime', 'partTime'};

// Country aliases used when matching a user-selected country against the
// free-text `Job.location` field (e.g. "Dubai, UAE" or "Riyadh, KSA").
// Keys must be lowercase.
const Map<String, List<String>> _kCountryAliases = {
  'united arab emirates': [
    'uae',
    'dubai',
    'abu dhabi',
    'sharjah',
    'ajman',
    'ras al khaimah',
    'fujairah',
    'umm al quwain',
  ],
  'saudi arabia': ['ksa', 'riyadh', 'jeddah', 'dammam', 'mecca', 'medina'],
  'united kingdom': [
    'uk',
    'england',
    'london',
    'manchester',
    'birmingham',
    'scotland',
    'wales',
  ],
  'united states': [
    'usa',
    'us',
    'new york',
    'san francisco',
    'los angeles',
    'chicago',
    'remote (us)',
  ],
  'south korea': ['korea', 'seoul'],
};

bool _locationMatchesCountry(String location, String country) {
  final loc = location.toLowerCase();
  final filter = country.toLowerCase();
  if (loc.contains(filter)) return true;
  final aliases = _kCountryAliases[filter] ?? const <String>[];
  return aliases.any((a) => loc.contains(a));
}

class JobFilters {
  final String? country;
  final String? city;
  final String jobTitleQuery;
  final int? minSalary; // AED per month; null = no lower bound
  final int? maxSalary; // AED per month; null = no upper bound
  final Set<String> jobTypes; // fullTime, partTime, internship
  final Set<String> workModes; // all, remote, hybrid, onsite

  const JobFilters({
    this.country,
    this.city,
    this.jobTitleQuery = '',
    this.minSalary,
    this.maxSalary,
    this.jobTypes = const {},
    this.workModes = const {'all'},
  });

  JobFilters copyWith({
    Object? country = _unset,
    Object? city = _unset,
    String? jobTitleQuery,
    Object? minSalary = _unset,
    Object? maxSalary = _unset,
    Set<String>? jobTypes,
    Set<String>? workModes,
  }) {
    return JobFilters(
      country: country == _unset ? this.country : country as String?,
      city: city == _unset ? this.city : city as String?,
      jobTitleQuery: jobTitleQuery ?? this.jobTitleQuery,
      minSalary: minSalary == _unset ? this.minSalary : minSalary as int?,
      maxSalary: maxSalary == _unset ? this.maxSalary : maxSalary as int?,
      jobTypes: jobTypes ?? this.jobTypes,
      workModes: workModes ?? this.workModes,
    );
  }

  static const _unset = Object();
}

// Parse a job's salary string (e.g. "AED 3k–4k / mo") into a monthly AED range.
// Returns null if no numbers found; otherwise (min, max) in AED.
(int, int)? _parseSalaryRange(String salary) {
  final digitGroups = RegExp(r'(\d+(?:\.\d+)?)').allMatches(salary);
  if (digitGroups.isEmpty) return null;
  final hasK = salary.toLowerCase().contains('k');
  final nums = digitGroups
      .map((m) => (double.tryParse(m.group(1)!) ?? 0) * (hasK ? 1000 : 1))
      .map((n) => n.round())
      .toList();
  nums.sort();
  return (nums.first, nums.last);
}

class HomeScreen extends StatefulWidget {
  final List<Job> jobs;
  final Profile profile;
  final bool loading;
  final Future<void> Function()? onRefresh;
  final Future<void> Function(String query)? onSearch;
  const HomeScreen({
    super.key,
    required this.jobs,
    required this.profile,
    this.loading = false,
    this.onRefresh,
    this.onSearch,
  });

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  final _search = TextEditingController();
  bool _byMatch = true;
  JobFilters _filters = const JobFilters();

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  List<Job> get _filtered {
    var arr = widget.jobs.where((j) {
      final q = _search.text.toLowerCase();
      if (q.isNotEmpty) {
        final hay =
            '${j.title} ${j.companyName} ${j.skills.join(' ')}'.toLowerCase();
        if (!hay.contains(q)) return false;
      }

      if (_filters.workModes.isNotEmpty &&
          !_filters.workModes.contains('all') &&
          !_filters.workModes.contains(j.workMode)) {
        return false;
      }

      if (_filters.jobTypes.isNotEmpty &&
          !_filters.jobTypes.contains(j.jobType)) {
        return false;
      }

      if (_filters.jobTitleQuery.isNotEmpty &&
          !j.title
              .toLowerCase()
              .contains(_filters.jobTitleQuery.toLowerCase())) {
        return false;
      }

      if (_filters.country != null &&
          !_locationMatchesCountry(j.location, _filters.country!)) {
        return false;
      }

      if (_filters.city != null &&
          !j.location.toLowerCase().contains(_filters.city!.toLowerCase())) {
        return false;
      }

      if (_filters.minSalary != null || _filters.maxSalary != null) {
        final parsed = _parseSalaryRange(j.salary);
        if (parsed == null) return false;
        final (jobMin, jobMax) = parsed;
        if (_filters.minSalary != null && jobMax < _filters.minSalary!) {
          return false;
        }
        if (_filters.maxSalary != null && jobMin > _filters.maxSalary!) {
          return false;
        }
      }

      return true;
    }).toList();
    if (_byMatch) {
      arr.sort((a, b) => b.matchScore.compareTo(a.matchScore));
    } else {
      // Most Recent: newest first. Jobs with no posted date sink to the bottom.
      arr.sort((a, b) {
        final ad = a.postedAt;
        final bd = b.postedAt;
        if (ad == null && bd == null) return 0;
        if (ad == null) return 1;
        if (bd == null) return -1;
        return bd.compareTo(ad);
      });
    }
    return arr;
  }

  Future<void> _openFilters() async {
    final result = await showModalBottomSheet<JobFilters>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => _FiltersSheet(initial: _filters),
    );
    if (result != null) {
      setState(() => _filters = result);
    }
  }

  Future<void> _toggleSave(Job j) async {
    try {
      await ApplicationService.instance.toggleSave(j);
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: const Text("Couldn't save this job. Please try again."),
        backgroundColor: Theme.of(context).colorScheme.error,
        behavior: SnackBarBehavior.floating,
      ));
    }
  }

  @override
  Widget build(BuildContext context) {
    final filtered = _filtered;
    final onRefresh = widget.onRefresh ?? () async {};
    return Scaffold(
      // scaffold background driven by ThemeData
      body: SmartJobBackground(
        child: SafeArea(
          child: RefreshIndicator(
            onRefresh: onRefresh,
            child: ListView(
              padding: const EdgeInsets.fromLTRB(18, 8, 18, 24),
              physics: const AlwaysScrollableScrollPhysics(),
              children: [
                _Header(profile: widget.profile, onFilters: _openFilters),
                const SizedBox(height: 16),
                SmartJobFieldInput(
                  icon: LucideIcons.search,
                  hint: 'Search roles, companies, skills',
                  controller: _search,
                  textInputAction: TextInputAction.search,
                  onChanged: (_) => setState(() {}),
                  onSubmitted: (q) {
                    if (widget.onSearch != null) widget.onSearch!(q);
                  },
                ),
                const SizedBox(height: 12),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Flexible(
                      child: Text('For you · ${filtered.length} jobs',
                          style: Theme.of(context).textTheme.titleMedium,
                          overflow: TextOverflow.ellipsis),
                    ),
                    const SizedBox(width: 8),
                    _SortToggle(
                      byMatch: _byMatch,
                      onChanged: (v) => setState(() => _byMatch = v),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                if (widget.loading && widget.jobs.isEmpty)
                  const Padding(
                    padding: EdgeInsets.symmetric(vertical: 48),
                    child: Center(child: CircularProgressIndicator()),
                  )
                else if (filtered.isEmpty)
                  SmartJobEmptyState(
                    icon: LucideIcons.searchX,
                    title: 'No jobs match your filters',
                    message: 'Try widening your location or removing filters.',
                    action: SmartJobOutlineButton(
                      label: 'Clear filters',
                      onTap: () => setState(() {
                        _filters = const JobFilters();
                        _search.clear();
                      }),
                    ),
                  )
                else
                  ...filtered.map((j) => Padding(
                        padding: const EdgeInsets.only(bottom: 14),
                        child: JobCard(
                          job: j,
                          onTap: () {
                            Navigator.of(context)
                                .pushNamed('/job-detail', arguments: j);
                          },
                          onToggleSave: () => _toggleSave(j),
                        ),
                      )),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _Header extends StatelessWidget {
  final Profile profile;
  final VoidCallback onFilters;
  const _Header({required this.profile, required this.onFilters});

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final txt = Theme.of(context).textTheme;
    return Row(
      children: [
        SmartJobAvatar(
          label: profile.photoLabel,
          size: 44,
          imageUrl: profile.avatarUrl.isEmpty ? null : profile.avatarUrl,
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                profile.firstName.isEmpty
                    ? 'Welcome 👋'
                    : 'Hi, ${profile.firstName} 👋',
                style: txt.headlineSmall,
              ),
              Text("Let's find your next role", style: txt.bodyMedium),
            ],
          ),
        ),
        InkWell(
          onTap: onFilters,
          borderRadius: BorderRadius.circular(8),
          child: Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              color: cs.primaryContainer,
              borderRadius: BorderRadius.circular(8),
            ),
            child: Icon(LucideIcons.sliders, size: 18, color: cs.primary),
          ),
        ),
      ],
    );
  }
}

class _SortToggle extends StatelessWidget {
  final bool byMatch;
  final ValueChanged<bool> onChanged;
  const _SortToggle({required this.byMatch, required this.onChanged});

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(
        color: cs.surfaceContainer,
        borderRadius: BorderRadius.circular(8),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          _toggleBtn(
            context: context,
            label: 'Best Match',
            icon: LucideIcons.sparkles,
            selected: byMatch,
            onTap: () => onChanged(true),
          ),
          _toggleBtn(
            context: context,
            label: 'Most Recent',
            icon: LucideIcons.clock,
            selected: !byMatch,
            onTap: () => onChanged(false),
          ),
        ],
      ),
    );
  }

  Widget _toggleBtn({
    required BuildContext context,
    required String label,
    required IconData icon,
    required bool selected,
    required VoidCallback onTap,
  }) {
    final cs = Theme.of(context).colorScheme;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(6),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 160),
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        decoration: BoxDecoration(
          color: selected ? cs.surface : Colors.transparent,
          border: Border.all(
              color: selected ? cs.outline : Colors.transparent, width: 1),
          borderRadius: BorderRadius.circular(6),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon,
                size: 13,
                color: selected ? cs.onSurface : cs.onSurfaceVariant),
            const SizedBox(width: 5),
            Text(label,
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: selected ? cs.onSurface : cs.onSurfaceVariant,
                )),
          ],
        ),
      ),
    );
  }
}

// ── Job Card ─────────────────────────────────────────────────
class JobCard extends StatelessWidget {
  final Job job;
  final VoidCallback onTap;
  final VoidCallback onToggleSave;
  const JobCard({
    super.key,
    required this.job,
    required this.onTap,
    required this.onToggleSave,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: SmartJobPanel(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                SmartJobAvatar(label: job.logoLabel, size: 48),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(job.title,
                          style: Theme.of(context).textTheme.titleMedium,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis),
                      const SizedBox(height: 2),
                      Text('${job.companyName} · ${job.postedLabel}',
                          style: Theme.of(context).textTheme.bodySmall),
                    ],
                  ),
                ),
                SmartJobSaveButton(saved: job.isSaved, onTap: onToggleSave),
              ],
            ),
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                SmartJobInfoChip(icon: LucideIcons.mapPin, label: job.location),
                SmartJobInfoChip(
                    icon: LucideIcons.banknote, label: job.salary),
                SmartJobInfoChip(
                  label: job.workMode == 'remote'
                      ? 'Remote'
                      : job.workMode == 'hybrid'
                          ? 'Hybrid'
                          : 'On-site',
                ),
              ],
            ),
            const SizedBox(height: 12),
            SmartJobMatchIndicator(
              score: job.matchScore,
              matchedSkills: job.matchedSkills,
            ),
          ],
        ),
      ),
    );
  }
}

// ── Filters bottom sheet ────────────────────────────────────
class _FiltersSheet extends StatefulWidget {
  final JobFilters initial;
  const _FiltersSheet({required this.initial});

  @override
  State<_FiltersSheet> createState() => _FiltersSheetState();
}

class _FiltersSheetState extends State<_FiltersSheet> {
  late JobFilters _draft;
  late final TextEditingController _titleCtrl;
  late final TextEditingController _minSalaryCtrl;
  late final TextEditingController _maxSalaryCtrl;
  late final TextEditingController _cityCtrl;

  @override
  void initState() {
    super.initState();
    _draft = widget.initial;
    _titleCtrl = TextEditingController(text: _draft.jobTitleQuery);
    _minSalaryCtrl = TextEditingController(
        text: _draft.minSalary?.toString() ?? '');
    _maxSalaryCtrl = TextEditingController(
        text: _draft.maxSalary?.toString() ?? '');
    _cityCtrl = TextEditingController(text: _draft.city ?? '');
  }

  @override
  void dispose() {
    _titleCtrl.dispose();
    _minSalaryCtrl.dispose();
    _maxSalaryCtrl.dispose();
    _cityCtrl.dispose();
    super.dispose();
  }

  void _toggle(Set<String> current, String key, {bool exclusive = false}) {
    setState(() {
      final next = Set<String>.from(current);
      if (exclusive) {
        next
          ..clear()
          ..add(key);
      } else {
        if (next.contains(key)) {
          next.remove(key);
        } else {
          next.add(key);
        }
      }
      if (current == _draft.workModes) {
        _draft = _draft.copyWith(workModes: next);
      } else {
        _draft = _draft.copyWith(jobTypes: next);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    return DraggableScrollableSheet(
      initialChildSize: 0.88,
      maxChildSize: 0.95,
      minChildSize: 0.5,
      expand: false,
      builder: (ctx, controller) {
        final cs = Theme.of(ctx).colorScheme;
        final txt = Theme.of(ctx).textTheme;
        return Container(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 18),
          decoration: BoxDecoration(
            color: cs.surface,
            borderRadius:
                const BorderRadius.vertical(top: Radius.circular(20)),
            border: Border.all(color: cs.outline),
          ),
          child: Column(
            children: [
              Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: cs.outlineVariant,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
              const SizedBox(height: 14),
              Row(
                children: [
                  Expanded(
                    child: Text('Filters', style: txt.titleLarge),
                  ),
                  TextButton(
                    onPressed: () => setState(() {
                      _draft = const JobFilters();
                      _titleCtrl.clear();
                      _minSalaryCtrl.clear();
                      _maxSalaryCtrl.clear();
                      _cityCtrl.clear();
                    }),
                    child: const Text('Clear all'),
                  ),
                ],
              ),
            const SizedBox(height: 8),
            Expanded(
              child: ListView(
                controller: controller,
                children: [
                  _SectionLabel(text: 'COUNTRY'),
                  const SizedBox(height: 8),
                  GestureDetector(
                    onTap: () {
                      showCountryPicker(
                        context: context,
                        showPhoneCode: false,
                        countryListTheme: CountryListThemeData(
                          borderRadius: BorderRadius.circular(14),
                          inputDecoration: InputDecoration(
                            hintText: 'Search country...',
                            prefixIcon: const Icon(Icons.search),
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(10),
                            ),
                          ),
                        ),
                        onSelect: (Country country) {
                          setState(() {
                            _draft = _draft.copyWith(
                                country: country.name, city: null);
                            _cityCtrl.clear();
                          });
                        },
                      );
                    },
                    child: AbsorbPointer(
                      child: TextFormField(
                        key: ValueKey(_draft.country ?? ''),
                        initialValue: _draft.country ?? '',
                        decoration: InputDecoration(
                          hintText: _draft.country ?? 'Select country',
                          suffixIcon: const Icon(Icons.arrow_drop_down),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),
                  _SectionLabel(text: 'CITY'),
                  const SizedBox(height: 8),
                  TextFormField(
                    controller: _cityCtrl,
                    enabled: _draft.country != null,
                    decoration: InputDecoration(
                      hintText: _draft.country == null
                          ? 'Select country first'
                          : 'Type a city name',
                    ),
                    onChanged: (v) {
                      final trimmed = v.trim();
                      setState(() => _draft = _draft.copyWith(
                          city: trimmed.isEmpty ? null : trimmed));
                    },
                  ),
                  const SizedBox(height: 16),
                  _SectionLabel(text: 'JOB TITLE'),
                  const SizedBox(height: 8),
                  SmartJobFieldInput(
                    icon: LucideIcons.search,
                    hint: 'e.g. Flutter Developer',
                    controller: _titleCtrl,
                    onChanged: (v) => setState(
                        () => _draft = _draft.copyWith(jobTitleQuery: v)),
                  ),
                  const SizedBox(height: 16),
                  _SectionLabel(text: 'SALARY RANGE (AED / mo)'),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      Expanded(
                        child: _SalaryField(
                          label: 'Min Salary',
                          controller: _minSalaryCtrl,
                          onChanged: (v) => setState(() => _draft =
                              _draft.copyWith(minSalary: int.tryParse(v))),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: _SalaryField(
                          label: 'Max Salary',
                          controller: _maxSalaryCtrl,
                          onChanged: (v) => setState(() => _draft =
                              _draft.copyWith(maxSalary: int.tryParse(v))),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  _SectionLabel(text: 'JOB TYPE'),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      _ChipOption(
                        label: 'All',
                        selected: _draft.jobTypes
                            .containsAll(_kAllJobTypes),
                        onTap: () {
                          final allSelected = _draft.jobTypes
                              .containsAll(_kAllJobTypes);
                          setState(() => _draft = _draft.copyWith(
                              jobTypes: allSelected
                                  ? <String>{}
                                  : Set<String>.from(_kAllJobTypes)));
                        },
                      ),
                      _ChipOption(
                        label: 'Internship',
                        selected: _draft.jobTypes.contains('internship'),
                        onTap: () => _toggle(_draft.jobTypes, 'internship'),
                      ),
                      _ChipOption(
                        label: 'Full-time',
                        selected: _draft.jobTypes.contains('fullTime'),
                        onTap: () => _toggle(_draft.jobTypes, 'fullTime'),
                      ),
                      _ChipOption(
                        label: 'Part-time',
                        selected: _draft.jobTypes.contains('partTime'),
                        onTap: () => _toggle(_draft.jobTypes, 'partTime'),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  _SectionLabel(text: 'WORK MODE'),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      _ChipOption(
                        label: 'All',
                        selected: _draft.workModes.contains('all'),
                        onTap: () => _toggle(_draft.workModes, 'all',
                            exclusive: true),
                      ),
                      _ChipOption(
                        label: 'Remote',
                        selected: _draft.workModes.contains('remote'),
                        onTap: () {
                          final next = Set<String>.from(_draft.workModes)
                            ..remove('all');
                          if (next.contains('remote')) {
                            next.remove('remote');
                          } else {
                            next.add('remote');
                          }
                          setState(() => _draft = _draft.copyWith(
                              workModes: next.isEmpty ? {'all'} : next));
                        },
                      ),
                      _ChipOption(
                        label: 'Hybrid',
                        selected: _draft.workModes.contains('hybrid'),
                        onTap: () {
                          final next = Set<String>.from(_draft.workModes)
                            ..remove('all');
                          if (next.contains('hybrid')) {
                            next.remove('hybrid');
                          } else {
                            next.add('hybrid');
                          }
                          setState(() => _draft = _draft.copyWith(
                              workModes: next.isEmpty ? {'all'} : next));
                        },
                      ),
                      _ChipOption(
                        label: 'On-site',
                        selected: _draft.workModes.contains('onsite'),
                        onTap: () {
                          final next = Set<String>.from(_draft.workModes)
                            ..remove('all');
                          if (next.contains('onsite')) {
                            next.remove('onsite');
                          } else {
                            next.add('onsite');
                          }
                          setState(() => _draft = _draft.copyWith(
                              workModes: next.isEmpty ? {'all'} : next));
                        },
                      ),
                    ],
                  ),
                  const SizedBox(height: 20),
                ],
              ),
            ),
            SmartJobPrimaryButton(
              label: 'Apply filters',
              onTap: () => Navigator.of(context).pop(_draft),
            ),
          ],
        ),
        );
      },
    );
  }
}

class _SectionLabel extends StatelessWidget {
  final String text;
  const _SectionLabel({required this.text});

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final txt = Theme.of(context).textTheme;
    return Text(text,
        style: txt.labelSmall
            ?.copyWith(color: cs.onSurfaceVariant, letterSpacing: 0.6));
  }
}

class _SalaryField extends StatelessWidget {
  final String label;
  final TextEditingController controller;
  final ValueChanged<String> onChanged;
  const _SalaryField({
    required this.label,
    required this.controller,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    return TextFormField(
      controller: controller,
      onChanged: onChanged,
      keyboardType: TextInputType.number,
      inputFormatters: [FilteringTextInputFormatter.digitsOnly],
      decoration: InputDecoration(
        hintText: label,
        prefixIcon: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12),
          child: Text(
            'AED',
            style: Theme.of(context)
                .textTheme
                .labelMedium
                ?.copyWith(color: Theme.of(context).colorScheme.onSurfaceVariant),
          ),
        ),
        prefixIconConstraints:
            const BoxConstraints(minWidth: 0, minHeight: 0),
      ),
    );
  }
}

class _ChipOption extends StatelessWidget {
  final String label;
  final bool selected;
  final VoidCallback onTap;
  const _ChipOption({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Material(
      color: selected ? cs.primary : cs.surface,
      borderRadius: BorderRadius.circular(8),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(8),
        child: Ink(
          decoration: BoxDecoration(
            color: selected ? cs.primary : cs.surface,
            border: Border.all(color: selected ? cs.primary : cs.outline),
            borderRadius: BorderRadius.circular(8),
          ),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
          child: Text(
            label,
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w700,
              color: selected ? cs.onPrimary : cs.onSurface,
            ),
          ),
        ),
      ),
    );
  }
}
