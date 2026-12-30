import 'dart:io' show Platform;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../capture/recognized_text.dart';
import '../l10n/app_localizations.dart';
import '../theme/app_icons.dart';
import '../theme/app_theme.dart';
import 'editor_canvas.dart';
import 'editor_controller.dart';
import 'editor_find.dart';
import 'editor_find_bar.dart';
import 'editor_toolbar.dart';
import 'editor_viewport.dart';

/// 편집기 화면: 머리줄(뒤로·실행 취소·복사·저장·완료), 도구 막대, 속성 막대, 캔버스.
class EditorView extends StatefulWidget {
  const EditorView({
    super.key,
    required this.editor,
    required this.onDone,
    required this.onCancel,
    required this.onCopy,
    required this.onSave,
    this.onAddCopy,
    this.onRecognize,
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

  /// 결과를 새 항목으로 더하고 닫는다. 원본 항목은 편집 전 그대로 남는다. 없으면 단추를 두지 않는다.
  final Future<void> Function()? onAddCopy;

  /// 편집하지 않은 원본의 글자를 읽는다. 없으면 찾기 단추를 두지 않는다.
  final Future<RecognizedText> Function()? onRecognize;

  @override
  State<EditorView> createState() => _EditorViewState();
}

class _EditorViewState extends State<EditorView> {
  bool _confirming = false;

  /// 확대·축소와 위치. 편집기를 새로 열면 화면 맞춤에서 시작한다.
  final _viewport = EditorViewport();

  @override
  void dispose() {
    editor.removeListener(_refocusAfterText);
    _find?.dispose();
    _findText.dispose();
    _findFocus.dispose();
    _rootFocus.dispose();
    _viewport.dispose();
    super.dispose();
  }

  EditorController get editor => widget.editor;

  /// 글자 입력 칸이 사라지면 초점을 편집기로 돌려, 단축키가 다시 듣게 한다.
  final _rootFocus = FocusNode();

  late final EditorFind? _find = widget.onRecognize == null ? null : EditorFind(widget.onRecognize!);
  final _findText = TextEditingController();
  final _findFocus = FocusNode();

  void _openFind() {
    final find = _find;
    if (find == null) return;
    editor.commitText();
    editor.cancelCrop();
    find.open();
    _findText.selection = TextSelection(baseOffset: 0, extentOffset: _findText.text.length);
    _findFocus.requestFocus();
  }

  void _closeFind() {
    _find?.close();
    _rootFocus.requestFocus();
  }

  bool _wasEditingText = false;

  @override
  void initState() {
    super.initState();
    editor.addListener(_refocusAfterText);
  }

  void _refocusAfterText() {
    final editing = editor.editingText;
    if (_wasEditingText && !editing) WidgetsBinding.instance.addPostFrameCallback((_) => mounted ? _rootFocus.requestFocus() : null);
    _wasEditingText = editing;
  }

  static const _letters = {
    'V': LogicalKeyboardKey.keyV,
    'R': LogicalKeyboardKey.keyR,
    'O': LogicalKeyboardKey.keyO,
    'A': LogicalKeyboardKey.keyA,
    'L': LogicalKeyboardKey.keyL,
    'P': LogicalKeyboardKey.keyP,
    'H': LogicalKeyboardKey.keyH,
    'N': LogicalKeyboardKey.keyN,
    'T': LogicalKeyboardKey.keyT,
    'M': LogicalKeyboardKey.keyM,
    'B': LogicalKeyboardKey.keyB,
  };

  // 자르는 중에 내보내면 지금 고른 영역으로 자른 것을 내보낸다.
  Future<void> _done() async {
    editor.commitText();
    editor.applyCrop();
    await widget.onDone();
  }

  Future<void> _addCopy() async {
    editor.commitText();
    editor.applyCrop();
    await widget.onAddCopy!();
  }

  /// Enter: 자르는 중이면 자르기 적용, 아니면 완료.
  void _enter() {
    if (editor.cropping) {
      editor.applyCrop();
    } else {
      widget.onDone();
    }
  }

  Future<void> _copy() async {
    editor.commitText();
    editor.applyCrop();
    await widget.onCopy();
    if (mounted) _notify(AppLocalizations.of(context).thumbCopied);
  }

  Future<void> _save() async {
    editor.commitText();
    editor.applyCrop();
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

  /// Esc는 끌기 취소·선택 해제·도구 해제를 먼저 하고, 할 일이 없을 때 편집기를 닫는다.
  void _escape() {
    if (editor.escape()) return;
    if (_find?.isOpen ?? false) return _closeFind();
    _cancel();
  }

  Map<ShortcutActivator, VoidCallback> _shortcuts() {
    // 글자를 쓰는 중에는 글자 키(R, H, T…)와 Delete·Backspace·Ctrl+C가 입력으로 가야 하므로, 끝내는 키만 남긴다.
    // 단축키가 글자를 먼저 가로채면 그 글자는 칸에 입력되지 않는다.
    if (editor.editingText) {
      return {
        const SingleActivator(LogicalKeyboardKey.escape, includeRepeats: false): _escape,
        SingleActivator(LogicalKeyboardKey.enter, control: !Platform.isMacOS, meta: Platform.isMacOS, includeRepeats: false):
            editor.commitText,
      };
    }
    final mac = Platform.isMacOS;
    SingleActivator command(LogicalKeyboardKey key, {bool shift = false}) =>
        SingleActivator(key, meta: mac, control: !mac, shift: shift);
    // 찾기 칸에 쓰는 중에도 글자 키와 Enter가 도구나 완료로 가면 안 된다.
    if (_findFocus.hasFocus) {
      return {
        const SingleActivator(LogicalKeyboardKey.escape, includeRepeats: false): _closeFind,
        command(LogicalKeyboardKey.keyF): _openFind,
      };
    }
    return {
      if (_find != null) command(LogicalKeyboardKey.keyF): _openFind,
      command(LogicalKeyboardKey.keyC): _copy,
      command(LogicalKeyboardKey.keyS): _save,
      command(LogicalKeyboardKey.keyZ): editor.undo,
      command(LogicalKeyboardKey.keyZ, shift: true): editor.redo,
      if (!mac) command(LogicalKeyboardKey.keyY): editor.redo,
      const SingleActivator(LogicalKeyboardKey.enter, includeRepeats: false): _enter,
      const SingleActivator(LogicalKeyboardKey.numpadEnter, includeRepeats: false): _enter,
      const SingleActivator(LogicalKeyboardKey.keyC): editor.startCrop,
      for (final key in [LogicalKeyboardKey.digit0, LogicalKeyboardKey.numpad0]) command(key): _viewport.fit,
      for (final key in [LogicalKeyboardKey.digit1, LogicalKeyboardKey.numpad1]) command(key): _viewport.actualSize,
      // "+"는 자판에 따라 Shift가 필요하다.
      for (final key in [LogicalKeyboardKey.equal, LogicalKeyboardKey.add, LogicalKeyboardKey.numpadAdd]) ...{
        command(key): _viewport.zoomIn,
        command(key, shift: true): _viewport.zoomIn,
      },
      for (final key in [LogicalKeyboardKey.minus, LogicalKeyboardKey.numpadSubtract]) command(key): _viewport.zoomOut,
      // Space는 끌어 옮기기에 쓴다. 초점이 있는 단추가 눌리지 않게 여기서 받는다.
      const SingleActivator(LogicalKeyboardKey.space): () {},
      const SingleActivator(LogicalKeyboardKey.escape, includeRepeats: false): _escape,
      const SingleActivator(LogicalKeyboardKey.delete): editor.deleteSelected,
      const SingleActivator(LogicalKeyboardKey.backspace): editor.deleteSelected,
      for (final MapEntry(key: tool, value: letter) in toolShortcuts.entries)
        SingleActivator(_letters[letter]!): () => editor.setTool(tool),
    };
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final mod = Platform.isMacOS ? '⌘' : 'Ctrl+';
    return ListenableBuilder(
      listenable: Listenable.merge([editor, _find, _findFocus]),
      builder: (context, _) {
        final find = _find;
        final finding = find?.isOpen ?? false;
        final size = editor.outputSize;
        // 단축키는 편집 상태에 따라 달라지므로(글자를 쓰는 중에는 거의 다 꺼진다) 편집기가 바뀔 때마다 새로 건다.
        // 키는 초점이 있는 곳에서 위로 올라가므로 CallbackShortcuts는 초점 위쪽에 있어야 한다.
        return CallbackShortcuts(
          bindings: _shortcuts(),
          child: Focus(
            focusNode: _rootFocus,
            autofocus: true,
            child: Scaffold(
              appBar: AppBar(
                leading: IconButton(tooltip: '${l10n.editorBack} (Esc)', icon: const AppIcon(AppIcons.back), onPressed: _cancel),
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
                    icon: const AppIcon(AppIcons.undo),
                    onPressed: editor.canUndo ? editor.undo : null,
                  ),
                  IconButton(
                    tooltip: '${l10n.editorRedo} (${Platform.isMacOS ? '⇧⌘Z' : 'Ctrl+Y'})',
                    icon: const AppIcon(AppIcons.redo),
                    onPressed: editor.canRedo ? editor.redo : null,
                  ),
                  const SizedBox(width: AppSpacing.md),
                  OutlinedButton.icon(onPressed: _copy, icon: const AppIcon(AppIcons.copy), label: Text(l10n.thumbCopy)),
                  const SizedBox(width: AppSpacing.sm),
                  OutlinedButton.icon(onPressed: _save, icon: const AppIcon(AppIcons.save), label: Text(l10n.thumbSave)),
                  const SizedBox(width: AppSpacing.sm),
                  if (widget.onAddCopy != null) ...[
                    OutlinedButton.icon(onPressed: _addCopy, icon: const AppIcon(AppIcons.addCopy), label: Text(l10n.editorAddCopy)),
                    const SizedBox(width: AppSpacing.sm),
                  ],
                  FilledButton(onPressed: _done, child: Text(l10n.editorDone)),
                  const SizedBox(width: AppSpacing.md),
                ],
              ),
              body: Column(
                children: [
                  EditorToolBar(
                    editor: editor,
                    finding: finding,
                    onFind: find == null ? null : (finding ? _closeFind : _openFind),
                  ),
                  EditorStyleBar(editor: editor),
                  if (finding)
                    EditorFindBar(
                      editor: editor,
                      find: find!,
                      controller: _findText,
                      focusNode: _findFocus,
                      onLeave: _rootFocus.requestFocus,
                      onClose: _closeFind,
                    ),
                  const Divider(height: 1),
                  Expanded(
                    child: EditorCanvas(
                      editor: editor,
                      viewport: _viewport,
                      matches: find?.matches(editor.document.cropRect(editor.sourceSize)) ?? const [],
                      typing: _findFocus.hasFocus,
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}
