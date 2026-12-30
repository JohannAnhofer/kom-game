import 'package:card_core/card_core.dart' show tr;
import 'package:collection/collection.dart';
import 'package:material_ui/material_ui.dart';

import '../television.dart';
import '../theme.dart';

/// Eine Auswahl aus wenigen Möglichkeiten unter ihrer Beschriftung.
class ChoiceRow<T> extends StatelessWidget {
  const ChoiceRow({
    super.key,
    required this.label,
    required this.values,
    required this.text,
    required this.selected,
    required this.onChanged,
    this.perRow,
  });

  final String label;
  final List<T> values;
  final String Function(T) text;
  final T selected;
  final ValueChanged<T> onChanged;

  /// So viele stehen höchstens nebeneinander, sonst alle.
  final int? perRow;

  @override
  Widget build(BuildContext context) => _Choices(
    label: label,
    values: values,
    text: text,
    perRow: perRow,
    multiple: false,
    selected: {selected},
    onTap: onChanged,
  );
}

/// Dasselbe, aber es dürfen mehrere gewählt sein. Eine bleibt immer.
class MultiChoiceRow<T> extends StatelessWidget {
  const MultiChoiceRow({
    super.key,
    required this.label,
    required this.values,
    required this.text,
    required this.selected,
    required this.onChanged,
    this.hint,
    this.perRow,
  });

  final String label;
  final String? hint;
  final List<T> values;
  final String Function(T) text;
  final Set<T> selected;
  final ValueChanged<Set<T>> onChanged;
  final int? perRow;

  @override
  Widget build(BuildContext context) => _Choices(
    label: label,
    hint: hint,
    values: values,
    text: text,
    perRow: perRow,
    multiple: true,
    selected: selected,
    onTap: (v) {
      final next = {...selected};
      if (!next.remove(v)) next.add(v);
      if (next.isNotEmpty) onChanged(next);
    },
  );
}

class _Choices<T> extends StatelessWidget {
  const _Choices({
    required this.label,
    this.hint,
    required this.values,
    required this.text,
    required this.perRow,
    required this.multiple,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final String? hint;
  final List<T> values;
  final String Function(T) text;
  final int? perRow;
  final bool multiple;
  final Set<T> selected;

  /// Meldet, welche angetippt wurde. Bei einer einfachen Auswahl nur, wenn sie
  /// nicht schon gewählt ist.
  final ValueChanged<T> onTap;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 8),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(label, style: const TextStyle(fontSize: 16)),
        if (hint case final hint?)
          Text(
            hint,
            style: TextStyle(
              fontSize: 14,
              color: KomColors.paper.withValues(alpha: 0.75),
            ),
          ),
        for (final row in values.slices(perRow ?? values.length)) ...[
          const SizedBox(height: 6),
          isTelevision ? _buttons(row) : _segments(row),
        ],
      ],
    ),
  );

  /// Auf dem Fernseher einzelne Tasten: Dort muss man von Weitem sehen, welche
  /// die Fernbedienung gerade trifft.
  Widget _buttons(List<T> row) => Row(
    spacing: 8,
    children: [
      for (final v in row)
        Expanded(
          child: Semantics(
            selected: selected.contains(v),
            child: _button(
              chosen: selected.contains(v),
              onPressed: () {
                if (multiple || !selected.contains(v)) onTap(v);
              },
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(text(v), maxLines: 1),
              ),
            ),
          ),
        ),
    ],
  );

  /// Immer dieselbe Art Taste, damit sie beim Drücken gewählt bleibt.
  static Widget _button({
    required bool chosen,
    required VoidCallback onPressed,
    required Widget child,
  }) => OutlinedButton(
    style: ButtonStyle(
      padding: const WidgetStatePropertyAll(
        EdgeInsets.symmetric(horizontal: 6),
      ),
      minimumSize: const WidgetStatePropertyAll(Size(0, 44)),
      backgroundColor: chosen
          ? const WidgetStatePropertyAll(KomColors.brass)
          : null,
      foregroundColor: chosen
          ? const WidgetStatePropertyAll(KomColors.ink)
          : null,
    ),
    onPressed: onPressed,
    child: child,
  );

  Widget _segments(List<T> row) {
    final chosen = selected.intersection(row.toSet());
    return SegmentedButton<T>(
      showSelectedIcon: false,
      multiSelectionEnabled: multiple,
      emptySelectionAllowed: true,
      style: const ButtonStyle(
        padding: WidgetStatePropertyAll(EdgeInsets.symmetric(horizontal: 4)),
        minimumSize: WidgetStatePropertyAll(Size(0, 46)),
        shape: WidgetStatePropertyAll(
          RoundedRectangleBorder(
            borderRadius: BorderRadius.all(Radius.circular(10)),
          ),
        ),
      ),
      segments: [
        for (final v in row)
          ButtonSegment(
            value: v,
            label: FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(text(v), maxLines: 1),
            ),
          ),
      ],
      selected: chosen,
      onSelectionChanged: (now) {
        final added = now.difference(chosen);
        if (added.isNotEmpty) {
          onTap(added.single);
        } else if (multiple) {
          onTap(chosen.difference(now).single);
        }
      },
    );
  }
}

/// Zahl mit Minus- und Plustaste.
class StepperRow extends StatelessWidget {
  const StepperRow({
    super.key,
    required this.label,
    required this.value,
    required this.min,
    required this.max,
    required this.onChanged,
    this.hint,
  });

  final String label;
  final String? hint;
  final int value;
  final int min;
  final int max;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 4),
    child: Row(
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(label, style: const TextStyle(fontSize: 16)),
              if (hint != null)
                Text(
                  hint!,
                  style: TextStyle(
                    fontSize: 14,
                    color: KomColors.paper.withValues(alpha: 0.75),
                  ),
                ),
            ],
          ),
        ),
        IconButton(
          tooltip: tr('$label: weniger', '$label: fewer'),
          onPressed: value > min ? () => onChanged(value - 1) : null,
          icon: const Icon(Icons.remove),
        ),
        SizedBox(
          width: 28,
          child: Text(
            '$value',
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
          ),
        ),
        IconButton(
          tooltip: tr('$label: mehr', '$label: more'),
          onPressed: value < max ? () => onChanged(value + 1) : null,
          icon: const Icon(Icons.add),
        ),
      ],
    ),
  );
}

/// Schalter mit kurzer Erklärung.
class SwitchRow extends StatelessWidget {
  const SwitchRow({
    super.key,
    required this.label,
    required this.hint,
    required this.value,
    required this.onChanged,
  });

  final String label;
  final String hint;
  final bool value;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) => SwitchListTile(
    contentPadding: EdgeInsets.zero,
    title: Text(label, style: const TextStyle(fontSize: 16)),
    subtitle: Text(hint, style: const TextStyle(fontSize: 14)),
    value: value,
    onChanged: onChanged,
  );
}
