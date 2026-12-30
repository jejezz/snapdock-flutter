import 'dart:io' show Platform;

import 'package:flutter/material.dart';

import '../l10n/app_localizations.dart';
import '../theme/app_icons.dart';
import '../theme/app_theme.dart';
import 'annotation.dart';
import 'color_dialog.dart';
import 'editor_controller.dart';
import 'resize_dialog.dart';

/// 도구 단축키의 글자. 화면의 설명과 실제 단축키가 같은 곳을 본다.
const toolShortcuts = {
  EditTool.select: 'V',
  EditTool.rect: 'R',
  EditTool.ellipse: 'O',
  EditTool.arrow: 'A',
  EditTool.line: 'L',
  EditTool.pen: 'P',
  EditTool.highlighter: 'H',
  EditTool.number: 'N',
  EditTool.text: 'T',
  EditTool.mosaic: 'M',
  EditTool.blur: 'B',
};

const cropShortcut = 'C';

/// 도구 막대: 선택 | 도형 | 변형, 오른쪽 끝에 원본으로 되돌리기.
class EditorToolBar extends StatelessWidget {
  const EditorToolBar({super.key, required this.editor, this.finding = false, this.onFind});

  final EditorController editor;

  /// 찾기 줄이 열려 있는가.
  final bool finding;

  /// 찾기 줄을 열고 닫는다. 없으면 단추를 두지 않는다.
  final VoidCallback? onFind;

  Future<void> _resize(BuildContext context) async {
    editor.cancelCrop();
    final size = await showResizeDialog(context, current: editor.outputSize, base: editor.unscaledSize);
    if (size != null) editor.resize(size.width, size.height);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final scheme = Theme.of(context).colorScheme;
    ButtonStyle? pressed(bool on) => on ? IconButton.styleFrom(backgroundColor: scheme.primary, foregroundColor: scheme.onPrimary) : null;

    Widget tool(EditTool tool, String label, AppIconData icon) {
      final on = editor.tool == tool && !editor.cropping;
      return IconButton(
        tooltip: '$label (${toolShortcuts[tool]})',
        isSelected: on,
        style: pressed(on),
        icon: AppIcon(icon),
        onPressed: () => editor.setTool(tool),
      );
    }
    Widget action(String tooltip, AppIconData icon, VoidCallback onPressed) => IconButton(
          tooltip: tooltip,
          icon: AppIcon(icon),
          onPressed: onPressed,
        );
    const divider = SizedBox(height: 24, child: VerticalDivider(width: AppSpacing.lg));

    final compact = MediaQuery.sizeOf(context).width < 1100;
    final bar = Padding(
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg, vertical: AppSpacing.xs),
      child: Row(
        children: [
          tool(EditTool.select, l10n.editorToolSelect, AppIcons.select),
          divider,
          tool(EditTool.rect, l10n.editorToolRect, AppIcons.shapeRect),
          tool(EditTool.ellipse, l10n.editorToolEllipse, AppIcons.shapeEllipse),
          tool(EditTool.arrow, l10n.editorToolArrow, AppIcons.shapeArrow),
          tool(EditTool.line, l10n.editorToolLine, AppIcons.shapeLine),
          tool(EditTool.pen, l10n.editorToolPen, AppIcons.shapePen),
          tool(EditTool.highlighter, l10n.editorToolHighlighter, AppIcons.shapeHighlighter),
          tool(EditTool.number, l10n.editorToolNumber, AppIcons.shapeNumber),
          tool(EditTool.text, l10n.editorToolText, AppIcons.shapeText),
          tool(EditTool.mosaic, l10n.editorToolMosaic, AppIcons.shapeMosaic),
          tool(EditTool.blur, l10n.editorToolBlur, AppIcons.shapeBlur),
          divider,
          IconButton(
            tooltip: '${l10n.editorToolCrop} ($cropShortcut)',
            isSelected: editor.cropping,
            style: pressed(editor.cropping),
            icon: const AppIcon(AppIcons.crop),
            onPressed: editor.cropping ? editor.cancelCrop : editor.startCrop,
          ),
          action(l10n.editorRotateLeft, AppIcons.rotateLeft, editor.rotateLeft),
          action(l10n.editorRotateRight, AppIcons.rotateRight, editor.rotateRight),
          action(l10n.editorFlipHorizontal, AppIcons.flipHorizontal, editor.flipHorizontally),
          action(l10n.editorFlipVertical, AppIcons.flipVertical, editor.flipVertically),
          action(l10n.editorResize, AppIcons.resize, () => _resize(context)),
          if (onFind != null) ...[
            divider,
            IconButton(
              tooltip: '${l10n.editorFind} (${Platform.isMacOS ? '⌘F' : 'Ctrl+F'})',
              isSelected: finding,
              style: pressed(finding),
              icon: const AppIcon(AppIcons.search),
              onPressed: onFind,
            ),
          ],
          const Spacer(),
          // 도구가 늘어 좁은 창(최소 960px)에서는 글자를 빼고 아이콘만 둔다.
          if (compact)
            IconButton(
              tooltip: l10n.thumbRevert,
              icon: const AppIcon(AppIcons.revert),
              onPressed: editor.document.isEmpty ? null : editor.revert,
            )
          else
            TextButton.icon(
              onPressed: editor.document.isEmpty ? null : editor.revert,
              icon: const AppIcon(AppIcons.revert),
              label: Text(l10n.thumbRevert),
            ),
        ],
      ),
    );
    if (!compact) return bar;
    // 좁은 창에서는 단추 사이를 조금 좁혀 한 줄에 담는다.
    return IconButtonTheme(
      data: IconButtonThemeData(
        style: const ButtonStyle(visualDensity: VisualDensity(horizontal: -1)).merge(IconButtonTheme.of(context).style),
      ),
      child: bar,
    );
  }
}

/// 속성 막대: 지금 도구(또는 고른 도형)의 색·굵기·채우기. 보일 것이 없어도 높이는 지킨다.
class EditorStyleBar extends StatelessWidget {
  const EditorStyleBar({super.key, required this.editor});

  static const height = 44.0;

  static List<(Color, String)> palette(AppLocalizations l10n) => [
        (ShapeStyle.defaultColor, l10n.colorRed),
        (const Color(0xFFEF9F27), l10n.colorOrange),
        (const Color(0xFFF2D335), l10n.colorYellow),
        (const Color(0xFF639922), l10n.colorGreen),
        (const Color(0xFF378ADD), l10n.colorBlue),
        (const Color(0xFF7F77DD), l10n.colorPurple),
        (const Color(0xFF000000), l10n.colorBlack),
        (const Color(0xFFFFFFFF), l10n.colorWhite),
      ];

  final EditorController editor;

  Future<void> _pickColor(BuildContext context) async {
    final color = await showColorDialog(context, editor.activeStyle.color);
    if (color != null) editor.setCustomColor(color);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    if (editor.cropping) {
      return SizedBox(
        height: height,
        width: double.infinity,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
          child: Align(
            alignment: Alignment.centerLeft,
            child: Text(l10n.editorCropHint, style: Theme.of(context).textTheme.bodySmall),
          ),
        ),
      );
    }
    final kind = editor.activeKind;
    if (kind == null) return const SizedBox(height: height);
    final style = editor.activeStyle;
    final labelStyle = Theme.of(context).textTheme.bodySmall;
    final colors = palette(l10n);
    final custom = editor.customColor;
    const divider = SizedBox(height: 24, child: VerticalDivider(width: AppSpacing.xl));
    const compact = ButtonStyle(visualDensity: VisualDensity(horizontal: -3, vertical: -3));

    return SizedBox(
      height: height,
      width: double.infinity, // 내용이 짧아도 왼쪽부터 놓는다.
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
        child: Row(
          children: [
            // 모자이크·흐리게는 그림을 가공할 뿐이라 색이 없다.
            if (kind.hasColor) ...[
              for (final (color, name) in colors)
                _Swatch(color: color, name: name, selected: style.color == color, onTap: () => editor.setColor(color)),
              if (custom != null && !colors.any((c) => c.$1 == custom))
                _Swatch(color: custom, name: l10n.colorCustom, selected: style.color == custom, onTap: () => editor.setColor(custom)),
              IconButton(
                tooltip: l10n.editorPickColor,
                visualDensity: VisualDensity.compact,
                icon: const AppIcon(AppIcons.add),
                onPressed: () => _pickColor(context),
              ),
              divider,
            ],
            // 번호 스티커와 글자는 굵기가 아니라 크기를, 모자이크·흐리게는 강도를 고른다.
            Text(
              !kind.hasColor
                  ? l10n.editorStrength
                  : EditorController.sizesByStep(kind)
                      ? l10n.editorSize
                      : l10n.editorStrokeWidth,
              style: labelStyle,
            ),
            const SizedBox(width: AppSpacing.sm),
            SegmentedButton<StrokeSize>(
              showSelectedIcon: false,
              style: compact,
              segments: [
                ButtonSegment(
                  value: StrokeSize.thin,
                  label: Text(!kind.hasColor
                      ? l10n.editorStrengthLow
                      : EditorController.sizesByStep(kind)
                          ? l10n.editorSizeSmall
                          : l10n.editorWidthThin),
                ),
                ButtonSegment(value: StrokeSize.medium, label: Text(l10n.editorWidthMedium)),
                ButtonSegment(
                  value: StrokeSize.thick,
                  label: Text(!kind.hasColor
                      ? l10n.editorStrengthHigh
                      : EditorController.sizesByStep(kind)
                          ? l10n.editorSizeLarge
                          : l10n.editorWidthThick),
                ),
              ],
              selected: {style.width},
              onSelectionChanged: (s) => editor.setStrokeSize(s.single),
            ),
            if (kind.fillable) ...[
              divider,
              // 글자에서는 채우기가 배경 상자다.
              Text(kind == ShapeKind.text ? l10n.editorBackground : l10n.editorFill, style: labelStyle),
              const SizedBox(width: AppSpacing.sm),
              SegmentedButton<FillStyle>(
                showSelectedIcon: false,
                style: compact,
                segments: [
                  ButtonSegment(value: FillStyle.none, label: Text(l10n.editorFillNone)),
                  ButtonSegment(value: FillStyle.translucent, label: Text(l10n.editorFillTranslucent)),
                  ButtonSegment(value: FillStyle.solid, label: Text(l10n.editorFillSolid)),
                ],
                selected: {style.fill},
                onSelectionChanged: (s) => editor.setFill(s.single),
              ),
            ],
            if (editor.selected != null) ...[
              divider,
              IconButton(
                tooltip: '${l10n.thumbRemove} (Delete)',
                visualDensity: VisualDensity.compact,
                icon: const AppIcon(AppIcons.delete),
                onPressed: editor.deleteSelected,
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _Swatch extends StatelessWidget {
  const _Swatch({required this.color, required this.name, required this.selected, required this.onTap});

  final Color color;
  final String name;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Tooltip(
      message: name,
      child: Semantics(
        button: true,
        selected: selected,
        label: name,
        child: InkResponse(
          onTap: onTap,
          radius: 16,
          child: Container(
            width: 26,
            height: 26,
            margin: const EdgeInsets.symmetric(horizontal: 2),
            padding: const EdgeInsets.all(3),
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              border: Border.all(color: selected ? scheme.primary : Colors.transparent, width: 2),
            ),
            child: DecoratedBox(
              decoration: BoxDecoration(color: color, shape: BoxShape.circle, border: Border.all(color: scheme.outline)),
            ),
          ),
        ),
      ),
    );
  }
}
