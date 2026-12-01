import 'package:flutter/material.dart';

import '../l10n/app_localizations.dart';
import '../theme/app_theme.dart';

/// 색상·채도·밝기 막대나 색 코드(#RRGGBB)로 색을 고른다. 취소하면 null.
Future<Color?> showColorDialog(BuildContext context, Color initial) =>
    showDialog<Color>(context: context, builder: (context) => _ColorDialog(initial: initial));

class _ColorDialog extends StatefulWidget {
  const _ColorDialog({required this.initial});

  final Color initial;

  @override
  State<_ColorDialog> createState() => _ColorDialogState();
}

class _ColorDialogState extends State<_ColorDialog> {
  late HSVColor _color = HSVColor.fromColor(widget.initial);
  late final _hex = TextEditingController(text: _format(widget.initial));

  static String _format(Color color) => (color.toARGB32() & 0xFFFFFF).toRadixString(16).padLeft(6, '0').toUpperCase();

  @override
  void dispose() {
    _hex.dispose();
    super.dispose();
  }

  void _setFromSlider(HSVColor color) => setState(() {
        _color = color;
        _hex.text = _format(color.toColor());
      });

  void _setFromHex(String text) {
    final digits = text.replaceFirst('#', '').trim();
    final value = digits.length == 6 ? int.tryParse(digits, radix: 16) : null;
    if (value != null) setState(() => _color = HSVColor.fromColor(Color(0xFF000000 | value)));
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    Widget slider(String label, double value, double max, ValueChanged<double> onChanged) => Row(
          children: [
            SizedBox(width: 72, child: Text(label)),
            Expanded(child: Slider(value: value, max: max, onChanged: onChanged)),
          ],
        );
    return AlertDialog(
      title: Text(l10n.colorDialogTitle),
      content: SizedBox(
        width: 320,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                height: 40,
                decoration: BoxDecoration(
                  color: _color.toColor(),
                  borderRadius: BorderRadius.circular(AppRadius.button - 2),
                  border: Border.all(color: Theme.of(context).colorScheme.outline),
                ),
              ),
              const SizedBox(height: AppSpacing.md),
              slider(l10n.colorHue, _color.hue, 360, (v) => _setFromSlider(_color.withHue(v))),
              slider(l10n.colorSaturation, _color.saturation, 1, (v) => _setFromSlider(_color.withSaturation(v))),
              slider(l10n.colorBrightness, _color.value, 1, (v) => _setFromSlider(_color.withValue(v))),
              TextField(
                controller: _hex,
                decoration: InputDecoration(labelText: l10n.colorHex, prefixText: '#'),
                maxLength: 7,
                onChanged: _setFromHex,
                onSubmitted: (_) => Navigator.of(context).pop(_color.toColor()),
              ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.of(context).pop(), child: Text(l10n.commonCancel)),
        FilledButton(onPressed: () => Navigator.of(context).pop(_color.toColor()), child: Text(l10n.commonOk)),
      ],
    );
  }
}
