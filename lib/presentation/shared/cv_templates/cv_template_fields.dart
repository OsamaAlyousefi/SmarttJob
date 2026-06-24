import 'package:flutter/material.dart';
import 'package:smart_job/domain/models/cv_data.dart';

/// Stable section ids used for reorder + empty-skip logic in templates.
const kCvSectionIds = <String>[
  'contact',
  'summary',
  'skills',
  'experience',
  'education',
  'projects',
  'volunteer',
];

/// Takes the user's ordered list and a builder map, returns a list of
/// non-null widgets in that order (with unknown/duplicate ids filtered).
List<Widget> buildOrderedSections(
  List<String> order,
  Map<String, Widget? Function()> builders,
) {
  final seen = <String>{};
  final out = <Widget>[];
  for (final id in order) {
    if (seen.contains(id)) continue;
    seen.add(id);
    final builder = builders[id];
    if (builder == null) continue;
    final w = builder();
    if (w != null) out.add(w);
  }
  return out;
}

/// Shared reorderable column used by every template to render its main
/// content sections. Contact is rendered separately as the template's
/// header; the drag handles apply only to the sections passed in.
class TemplateReorderableColumn extends StatelessWidget {
  final CvData data;
  final CvTemplateEditCallbacks callbacks;

  /// Builders keyed by section id. A null return skips the section.
  /// Each builder receives the grip icon for its header row.
  final Map<String, Widget? Function(Widget dragHandle)> builders;

  /// Color of the drag-handle icon.
  final Color handleColor;

  const TemplateReorderableColumn({
    super.key,
    required this.data,
    required this.callbacks,
    required this.builders,
    this.handleColor = const Color(0xFF8A8A8A),
  });

  @override
  Widget build(BuildContext context) {
    // Render pairs of (id, widget) in the user's chosen order, filtering
    // out contact (handled as header) and any empty sections.
    final pairs = <MapEntry<String, Widget>>[];
    for (final id in data.sectionOrder) {
      if (id == 'contact') continue;
      final builder = builders[id];
      if (builder == null) continue;
      final index = pairs.length;
      final handle = ReorderableDragStartListener(
        index: index,
        child: Padding(
          padding: const EdgeInsets.only(right: 6),
          child: Icon(Icons.drag_indicator, size: 14, color: handleColor),
        ),
      );
      final w = builder(handle);
      if (w != null) pairs.add(MapEntry(id, w));
    }

    return ReorderableListView.builder(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      buildDefaultDragHandles: false,
      itemCount: pairs.length,
      onReorder: (oldIdx, newIdx) {
        final renderedIds = pairs.map((p) => p.key).toList();
        final adjusted = newIdx > oldIdx ? newIdx - 1 : newIdx;
        final moved = renderedIds.removeAt(oldIdx);
        renderedIds.insert(adjusted, moved);

        // Merge the new visible order back into the canonical sectionOrder
        // (keeping contact and hidden/empty ids in their relative slots).
        final next = <String>[];
        final iter = renderedIds.iterator;
        for (final id in data.sectionOrder) {
          if (pairs.any((p) => p.key == id)) {
            if (iter.moveNext()) next.add(iter.current);
          } else {
            next.add(id);
          }
        }
        callbacks.onSectionOrderChanged(next);
      },
      itemBuilder: (_, i) => Container(
        key: ValueKey('tpl-section-${pairs[i].key}'),
        padding: const EdgeInsets.only(bottom: 2),
        child: pairs[i].value,
      ),
    );
  }
}

class CvTemplateEditCallbacks {
  final ValueChanged<String> onFullNameChanged;
  final ValueChanged<String> onTaglineChanged;
  final ValueChanged<String> onSummaryChanged;
  final ValueChanged<List<String>> onSkillsChanged;
  final void Function(int index, ExperienceEntry updated) onExperienceChanged;
  final void Function(int index, EducationEntry updated) onEducationChanged;
  final void Function(int index, ProjectEntry updated) onProjectChanged;
  final ValueChanged<List<String>> onSectionOrderChanged;

  const CvTemplateEditCallbacks({
    required this.onFullNameChanged,
    required this.onTaglineChanged,
    required this.onSummaryChanged,
    required this.onSkillsChanged,
    required this.onExperienceChanged,
    required this.onEducationChanged,
    required this.onProjectChanged,
    required this.onSectionOrderChanged,
  });
}

/// Preset accent colors shown in the color picker. First entry is the
/// default (teal — matches the app's primary).
const List<Color> kCvAccentPresets = [
  Color(0xFF2F7A7E), // teal (primary)
  Color(0xFF1F3B5C), // navy blue
  Color(0xFF275E3A), // dark green
  Color(0xFF7B2C3F), // burgundy / maroon
  Color(0xFF5B3A8C), // purple
  Color(0xFFD4812A), // orange
  Color(0xFF0E1722), // black
  Color(0xFF4A5463), // slate gray
];

/// Preset body-font colors. Default is black for maximum readability.
const List<Color> kCvFontColorPresets = [
  Color(0xFF000000), // black (default)
  Color(0xFF2A2A2A), // dark gray
  Color(0xFF1F3B5C), // dark navy
  Color(0xFF3B2A1A), // dark brown
  Color(0xFF1E3A28), // dark green
];

/// A text field that mimics the surrounding CV text style until focused.
/// On focus it shows a subtle underline to signal editability.
class EditableCvField extends StatefulWidget {
  final String value;
  final TextStyle style;
  final String hint;
  final int? maxLines;
  final TextAlign textAlign;
  final ValueChanged<String> onChanged;

  const EditableCvField({
    super.key,
    required this.value,
    required this.style,
    required this.hint,
    required this.onChanged,
    this.maxLines = 1,
    this.textAlign = TextAlign.left,
  });

  @override
  State<EditableCvField> createState() => _EditableCvFieldState();
}

class _EditableCvFieldState extends State<EditableCvField> {
  late final TextEditingController _controller;
  final FocusNode _focus = FocusNode();

  @override
  void initState() {
    super.initState();
    _controller = TextEditingController(text: widget.value);
  }

  @override
  void didUpdateWidget(covariant EditableCvField old) {
    super.didUpdateWidget(old);
    // External value changed (e.g. template switch) while unfocused — sync in.
    if (!_focus.hasFocus && widget.value != _controller.text) {
      _controller.text = widget.value;
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    _focus.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return TextField(
      controller: _controller,
      focusNode: _focus,
      maxLines: widget.maxLines,
      minLines: 1,
      textAlign: widget.textAlign,
      style: widget.style,
      onChanged: widget.onChanged,
      cursorColor: widget.style.color,
      decoration: InputDecoration(
        isDense: true,
        filled: false,
        fillColor: Colors.transparent,
        hintText: widget.hint,
        hintStyle: widget.style.copyWith(
          color: (widget.style.color ?? Colors.black).withOpacity(0.35),
        ),
        contentPadding: EdgeInsets.zero,
        border: InputBorder.none,
        enabledBorder: InputBorder.none,
        disabledBorder: InputBorder.none,
        errorBorder: InputBorder.none,
        focusedErrorBorder: InputBorder.none,
        focusedBorder: UnderlineInputBorder(
          borderSide: BorderSide(
            color: (widget.style.color ?? Colors.black).withOpacity(0.6),
            width: 1.2,
          ),
        ),
      ),
    );
  }
}
