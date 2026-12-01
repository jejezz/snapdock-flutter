import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../l10n/app_localizations.dart';
import '../theme/app_theme.dart';
import 'edit_document.dart';

/// 결과 크기를 픽셀이나 비율로 고른다. 취소하면 null.
///
/// [current]는 지금 크기, [base]는 크기를 바꾸지 않았을 때의 크기(100%).
Future<({int width, int height})?> showResizeDialog(BuildContext context, {required ui.Size current, required ui.Size base}) =>
    showDialog(context: context, builder: (context) => _ResizeDialog(current: current, base: base));

class _ResizeDialog extends StatefulWidget {
  const _ResizeDialog({required this.current, required this.base});

  final ui.Size current;
  final ui.Size base;

  @override
  State<_ResizeDialog> createState() => _ResizeDialogState();
}

class _ResizeDialogState extends State<_ResizeDialog> {
  static const _percents = [25, 50, 75, 100, 150, 200];

  late final _width = TextEditingController(text: '${widget.current.width.round()}');
  late final _height = TextEditingController(text: '${widget.current.height.round()}');
  late double _ratio = widget.current.width / widget.current.height;
  bool _locked = true;
  bool _invalid = false;

  @override
  void dispose() {
    _width.dispose();
    _height.dispose();
    super.dispose();
  }

  static int? _parse(TextEditingController field) {
    final value = int.tryParse(field.text);
    return value != null && value >= 1 && value <= EditDocument.maxSide ? value : null;
  }

  /// 비율을 지키는 동안 한쪽을 고치면 다른 쪽을 따라 맞춘다.
  void _edited(TextEditingController changed) {
    setState(() => _invalid = false);
    if (!_locked) return;
    final value = int.tryParse(changed.text);
    if (value == null) return;
    final other = changed == _width ? _height : _width;
    final next = changed == _width ? value / _ratio : value * _ratio;
    other.text = '${next.round().clamp(1, EditDocument.maxSide)}';
  }

  void _preset(int percent) => setState(() {
        _invalid = false;
        _width.text = '${(widget.base.width * percent / 100).round().clamp(1, EditDocument.maxSide)}';
        _height.text = '${(widget.base.height * percent / 100).round().clamp(1, EditDocument.maxSide)}';
        _ratio = widget.base.width / widget.base.height;
      });

  void _toggleLock(bool? locked) => setState(() {
        _locked = locked ?? false;
        // 다시 잠그면 지금 적힌 비율을 지킨다.
        final width = _parse(_width), height = _parse(_height);
        if (_locked && width != null && height != null) _ratio = width / height;
      });

  void _submit() {
    final width = _parse(_width), height = _parse(_height);
    if (width == null || height == null) {
      setState(() => _invalid = true);
      return;
    }
    Navigator.of(context).pop((width: width, height: height));
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    Widget field(TextEditingController controller, String label, {bool autofocus = false}) => Expanded(
          child: TextField(
            controller: controller,
            autofocus: autofocus,
            keyboardType: TextInputType.number,
            inputFormatters: [FilteringTextInputFormatter.digitsOnly, LengthLimitingTextInputFormatter(5)],
            decoration: InputDecoration(labelText: label, suffixText: 'px'),
            onChanged: (_) => _edited(controller),
            onSubmitted: (_) => _submit(),
          ),
        );
    return AlertDialog(
      title: Text(l10n.editorResize),
      content: SizedBox(
        width: 420,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const SizedBox(height: AppSpacing.sm),
              Row(
                children: [
                  field(_width, l10n.resizeWidth, autofocus: true),
                  const Padding(padding: EdgeInsets.symmetric(horizontal: AppSpacing.sm), child: Text('×')),
                  field(_height, l10n.resizeHeight),
                ],
              ),
              if (_invalid)
                Padding(
                  padding: const EdgeInsets.only(top: AppSpacing.sm),
                  child: Text(l10n.resizeError, style: theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.error)),
                ),
              CheckboxListTile(
                contentPadding: EdgeInsets.zero,
                controlAffinity: ListTileControlAffinity.leading,
                title: Text(l10n.resizeLockAspect),
                value: _locked,
                onChanged: _toggleLock,
              ),
              Wrap(
                spacing: AppSpacing.sm,
                runSpacing: AppSpacing.sm,
                children: [
                  for (final percent in _percents) ActionChip(label: Text('$percent%'), onPressed: () => _preset(percent)),
                ],
              ),
              const SizedBox(height: AppSpacing.sm),
              Text(l10n.resizeBase(widget.base.width.round(), widget.base.height.round()), style: theme.textTheme.bodySmall),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.of(context).pop(), child: Text(l10n.commonCancel)),
        FilledButton(onPressed: _submit, child: Text(l10n.commonOk)),
      ],
    );
  }
}
