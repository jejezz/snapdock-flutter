import 'dart:io' show Platform;
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../l10n/app_localizations.dart';
import '../theme/app_theme.dart';
import '../window/focus_tint.dart';
import 'edit_document.dart';
import 'edit_render.dart';
import 'editor_controller.dart';

/// 편집기 화면: 머리줄(뒤로·실행 취소·복사·저장·완료), 도구 막대, 캔버스.
class EditorView extends StatefulWidget {
  const EditorView({
    super.key,
    required this.editor,
    required this.onDone,
    required this.onCancel,
    required this.onCopy,
    required this.onSave,
  });

  final EditorController editor;

  /// 항목에 반영하고 닫는다.
  final Future<void> Function() onDone;

  /// 반영하지 않고 닫는다. 바뀐 것이 있으면 이 화면이 먼저 확인한다.
  final Future<void> Function() onCancel;

  /// 지금 보이는 결과를 복사한다.
  final Future<void> Function() onCopy;

  /// 지금 보이는 결과를 저장 폴더에 쓴다. 실패하면 false.
  final Future<bool> Function() onSave;

  @override
  State<EditorView> createState() => _EditorViewState();
}

class _EditorViewState extends State<EditorView> {
  bool _confirming = false;

  EditorController get editor => widget.editor;

  Future<void> _copy() async {
    await widget.onCopy();
    if (mounted) _notify(AppLocalizations.of(context).thumbCopied);
  }

  Future<void> _save() async {
    final saved = await widget.onSave();
    if (saved && mounted) _notify(AppLocalizations.of(context).thumbSaved);
  }

  void _notify(String message) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message), duration: const Duration(milliseconds: 1500), behavior: SnackBarBehavior.floating, width: 200));
  }

  Future<void> _cancel() async {
    if (_confirming) return;
    if (editor.dirty) {
      _confirming = true;
      final l10n = AppLocalizations.of(context);
      final discard = await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          title: Text(l10n.editorDiscardTitle),
          content: Text(l10n.editorDiscardBody),
          actions: [
            TextButton(onPressed: () => Navigator.of(context).pop(false), child: Text(l10n.commonCancel)),
            FilledButton(onPressed: () => Navigator.of(context).pop(true), child: Text(l10n.editorDiscardConfirm)),
          ],
        ),
      );
      _confirming = false;
      if (discard != true) return;
    }
    await widget.onCancel();
  }

  Map<ShortcutActivator, VoidCallback> _shortcuts() {
    final mac = Platform.isMacOS;
    SingleActivator command(LogicalKeyboardKey key, {bool shift = false}) =>
        SingleActivator(key, meta: mac, control: !mac, shift: shift);
    return {
      command(LogicalKeyboardKey.keyC): _copy,
      command(LogicalKeyboardKey.keyS): _save,
      command(LogicalKeyboardKey.keyZ): editor.undo,
      command(LogicalKeyboardKey.keyZ, shift: true): editor.redo,
      if (!mac) command(LogicalKeyboardKey.keyY): editor.redo,
      const SingleActivator(LogicalKeyboardKey.enter, includeRepeats: false): widget.onDone,
      const SingleActivator(LogicalKeyboardKey.numpadEnter, includeRepeats: false): widget.onDone,
      const SingleActivator(LogicalKeyboardKey.escape, includeRepeats: false): _cancel,
    };
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final mod = Platform.isMacOS ? '⌘' : 'Ctrl+';
    return CallbackShortcuts(
      bindings: _shortcuts(),
      child: Focus(
        autofocus: true,
        child: ListenableBuilder(
          listenable: editor,
          builder: (context, _) {
            final size = editor.outputSize;
            return Scaffold(
              appBar: AppBar(
                flexibleSpace: const FocusTint(),
                leading: IconButton(tooltip: '${l10n.editorBack} (Esc)', icon: const Icon(Icons.arrow_back_rounded), onPressed: _cancel),
                title: Row(
                  children: [
                    Text(l10n.editorTitle),
                    const SizedBox(width: AppSpacing.md),
                    Text(
                      '${size.width.round()} × ${size.height.round()}',
                      style: theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.onSurfaceVariant),
                    ),
                  ],
                ),
                actions: [
                  IconButton(
                    tooltip: '${l10n.editorUndo} (${mod}Z)',
                    icon: const Icon(Icons.undo_rounded),
                    onPressed: editor.canUndo ? editor.undo : null,
                  ),
                  IconButton(
                    tooltip: '${l10n.editorRedo} (${Platform.isMacOS ? '⇧⌘Z' : 'Ctrl+Y'})',
                    icon: const Icon(Icons.redo_rounded),
                    onPressed: editor.canRedo ? editor.redo : null,
                  ),
                  const SizedBox(width: AppSpacing.md),
                  OutlinedButton.icon(onPressed: _copy, icon: const Icon(Icons.copy_rounded), label: Text(l10n.thumbCopy)),
                  const SizedBox(width: AppSpacing.sm),
                  OutlinedButton.icon(onPressed: _save, icon: const Icon(Icons.download_rounded), label: Text(l10n.thumbSave)),
                  const SizedBox(width: AppSpacing.sm),
                  FilledButton(onPressed: widget.onDone, child: Text(l10n.editorDone)),
                  const SizedBox(width: AppSpacing.md),
                ],
              ),
              body: Column(
                children: [
                  _ToolBar(editor: editor),
                  const Divider(height: 1),
                  Expanded(child: _Canvas(editor: editor)),
                ],
              ),
            );
          },
        ),
      ),
    );
  }
}

class _ToolBar extends StatelessWidget {
  const _ToolBar({required this.editor});

  final EditorController editor;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    Widget button(String tooltip, IconData icon, VoidCallback? onPressed, {int quarterTurns = 0}) => IconButton(
          tooltip: tooltip,
          icon: RotatedBox(quarterTurns: quarterTurns, child: Icon(icon)),
          onPressed: onPressed,
        );
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg, vertical: AppSpacing.xs),
      child: Row(
        children: [
          button(l10n.editorRotateLeft, Icons.rotate_90_degrees_ccw_rounded, editor.rotateLeft),
          button(l10n.editorRotateRight, Icons.rotate_90_degrees_cw_rounded, editor.rotateRight),
          button(l10n.editorFlipHorizontal, Icons.flip_rounded, editor.flipHorizontally),
          button(l10n.editorFlipVertical, Icons.flip_rounded, editor.flipVertically, quarterTurns: 1),
          const Spacer(),
          TextButton.icon(
            onPressed: editor.document.isEmpty ? null : editor.revert,
            icon: const Icon(Icons.restore_rounded),
            label: Text(l10n.thumbRevert),
          ),
        ],
      ),
    );
  }
}

/// 결과를 화면에 맞춰 가운데에 보여 준다. 실제 픽셀보다 크게 늘리지는 않는다.
class _Canvas extends StatelessWidget {
  const _Canvas({required this.editor});

  final EditorController editor;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final pixelRatio = MediaQuery.devicePixelRatioOf(context);
    return ColoredBox(
      color: scheme.surfaceContainerHighest,
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.lg),
        child: LayoutBuilder(
          builder: (context, box) {
            final size = editor.outputSize;
            final scale = math.min(1 / pixelRatio, math.min(box.maxWidth / size.width, box.maxHeight / size.height));
            return Center(
              child: CustomPaint(
                size: size * scale,
                painter: _DocumentPainter(
                  source: editor.source,
                  document: editor.document,
                  scale: scale,
                  checkerLight: scheme.surface,
                  checkerDark: scheme.outlineVariant,
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}

class _DocumentPainter extends CustomPainter {
  const _DocumentPainter({
    required this.source,
    required this.document,
    required this.scale,
    required this.checkerLight,
    required this.checkerDark,
  });

  static const _square = 8.0;

  final ui.Image source;
  final EditDocument document;
  final double scale;
  final Color checkerLight;
  final Color checkerDark;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.clipRect(Offset.zero & size);
    // 투명한 부분(원형 캡처의 바깥)이 보이도록 체크무늬를 깐다.
    canvas.drawRect(Offset.zero & size, Paint()..color = checkerLight);
    final dark = Paint()..color = checkerDark;
    for (var row = 0; row * _square < size.height; row++) {
      for (var column = row % 2; column * _square < size.width; column += 2) {
        canvas.drawRect(Rect.fromLTWH(column * _square, row * _square, _square, _square), dark);
      }
    }
    canvas.scale(scale);
    paintDocument(canvas, source, document, filterQuality: FilterQuality.medium);
  }

  @override
  bool shouldRepaint(_DocumentPainter old) =>
      old.source != source ||
      old.document != document ||
      old.scale != scale ||
      old.checkerLight != checkerLight ||
      old.checkerDark != checkerDark;
}
