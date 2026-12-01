import 'package:exim_lab/localization/app_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';

const calcNavy = Color(0xFF06286B);
const calcBlue = Color(0xFF0B4FDB);
const calcGold = Color(0xFFFFC400);
const calcGreen = Color(0xFF1BA672);

/// ₹ with Indian digit grouping; paise only when there are any.
String formatRupees(double value, {bool alwaysPaise = false}) {
  final whole = !alwaysPaise && (value - value.roundToDouble()).abs() < 0.005;
  return NumberFormat.currency(
    locale: 'en_IN',
    symbol: '₹',
    decimalDigits: whole ? 0 : 2,
  ).format(value);
}

/// Digits with at most one decimal point.
final decimalInput = TextInputFormatter.withFunction(
  (old, next) => RegExp(r'^\d*\.?\d*$').hasMatch(next.text) ? next : old,
);

InputDecoration calcDecoration(BuildContext context, {String? hint}) {
  final cs = Theme.of(context).colorScheme;
  OutlineInputBorder border(Color color) => OutlineInputBorder(
    borderRadius: BorderRadius.circular(10),
    borderSide: BorderSide(color: color),
  );
  return InputDecoration(
    hintText: hint,
    isDense: true,
    filled: true,
    fillColor: cs.surface,
    contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
    border: border(cs.outline.withValues(alpha: 0.5)),
    enabledBorder: border(cs.outline.withValues(alpha: 0.5)),
    focusedBorder: border(calcBlue),
    disabledBorder: border(cs.outline.withValues(alpha: 0.2)),
    errorBorder: border(cs.error),
    focusedErrorBorder: border(cs.error),
  );
}

/// The numbered 1–5 progress strip.
class CalcStepper extends StatelessWidget {
  final int current;
  final ValueChanged<int> onTap;

  static const labelKeys = [
    'xc_step_details',
    'xc_step_factory',
    'xc_step_icd',
    'xc_step_port',
    'xc_step_results',
  ];

  const CalcStepper({super.key, required this.current, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    final cs = Theme.of(context).colorScheme;

    return Padding(
      padding: const EdgeInsets.fromLTRB(8, 12, 8, 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: List.generate(labelKeys.length, (i) {
          final done = i < current;
          final active = i == current;
          final color = done
              ? calcGreen
              : active
              ? calcBlue
              : cs.outline;
          return Expanded(
            // Only completed steps can be revisited.
            child: InkWell(
              onTap: done ? () => onTap(i) : null,
              child: Column(
                children: [
                  Row(
                    children: [
                      Expanded(child: _line(i == 0, i <= current, cs)),
                      CircleAvatar(
                        radius: 13,
                        backgroundColor: color,
                        child: done
                            ? const Icon(
                                Icons.check,
                                size: 16,
                                color: Colors.white,
                              )
                            : Text(
                                '${i + 1}',
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 12,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                      ),
                      Expanded(
                        child: _line(
                          i == labelKeys.length - 1,
                          i < current,
                          cs,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Text(
                    t.translate(labelKeys[i]),
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 10.5,
                      fontWeight: active ? FontWeight.w800 : FontWeight.w500,
                      color: active ? calcBlue : cs.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            ),
          );
        }),
      ),
    );
  }

  Widget _line(bool hidden, bool reached, ColorScheme cs) => Container(
    height: 2,
    color: hidden
        ? Colors.transparent
        : reached
        ? calcGreen
        : cs.outlineVariant,
  );
}

class CalcSectionHeader extends StatelessWidget {
  final IconData icon;
  final String title;
  final String subtitle;

  const CalcSectionHeader({
    super.key,
    required this.icon,
    required this.title,
    required this.subtitle,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      margin: const EdgeInsets.only(bottom: 16),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: calcBlue.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Row(
        children: [
          Icon(icon, size: 38, color: calcBlue),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: theme.textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w800,
                  ),
                ),
                Text(subtitle, style: theme.textTheme.bodySmall),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// One charge: label on the left, amount box on the right.
class CalcChargeRow extends StatelessWidget {
  final String label;
  final TextEditingController controller;
  final VoidCallback onChanged;

  /// Shown under the label when this charge is left out of the price.
  final String? excludedNote;

  const CalcChargeRow({
    super.key,
    required this.label,
    required this.controller,
    required this.onChanged,
    this.excludedNote,
  });

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final excluded = excludedNote != null;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 5),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  style: TextStyle(
                    fontSize: 14,
                    color: excluded ? cs.onSurfaceVariant : cs.onSurface,
                  ),
                ),
                if (excluded)
                  Text(
                    excludedNote!,
                    style: TextStyle(fontSize: 11, color: cs.error),
                  ),
              ],
            ),
          ),
          const SizedBox(width: 12),
          SizedBox(
            width: 120,
            child: TextField(
              controller: controller,
              enabled: !excluded,
              textAlign: TextAlign.right,
              keyboardType: const TextInputType.numberWithOptions(
                decimal: true,
              ),
              textInputAction: TextInputAction.next,
              inputFormatters: [decimalInput],
              onChanged: (_) => onChanged(),
              decoration: calcDecoration(context, hint: '0').copyWith(
                fillColor: excluded ? cs.surfaceContainerHighest : null,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// A label / amount strip, used for step totals and the results list.
class CalcAmountRow extends StatelessWidget {
  final String label;
  final String amount;
  final Color? color;
  final bool strong;

  const CalcAmountRow({
    super.key,
    required this.label,
    required this.amount,
    this.color,
    this.strong = false,
  });

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final style = TextStyle(
      fontSize: strong ? 17 : 14,
      fontWeight: strong ? FontWeight.w800 : FontWeight.w600,
      color: cs.onSurface,
    );
    return Container(
      margin: const EdgeInsets.only(top: 8),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
      decoration: BoxDecoration(
        color: color ?? cs.surface,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: cs.outlineVariant.withValues(alpha: 0.5)),
      ),
      child: Row(
        children: [
          Expanded(child: Text(label, style: style)),
          const SizedBox(width: 12),
          Text(amount, style: style),
        ],
      ),
    );
  }
}
