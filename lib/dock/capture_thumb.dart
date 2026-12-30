import 'dart:async';
import 'dart:io';

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter_drag_out/flutter_drag_out.dart';

import '../capture/capture_controller.dart';
import '../capture/capture_service.dart';
import '../l10n/app_localizations.dart';
import '../theme/app_icons.dart';
import '../theme/app_theme.dart';

/// 캡처 한 건의 썸네일. 누르면 클립보드에 복사하고, 올리면 ✕가 나타난다.
/// 비율은 4:3 고정이고 이미지는 안에 맞춰 넣는다 (원형 PNG의 투명한 모서리가 그대로 보인다).
class CaptureThumb extends StatefulWidget {
  const CaptureThumb({
    super.key,
    required this.controller,
    required this.item,
    required this.width,
    this.onHint,
    this.showOpenButton = false,
  });

  final CaptureController controller;
  final CaptureItem item;
  final double width;

  /// 주면 올려 둔 것의 설명을 툴팁 대신 이쪽으로 보낸다 (독처럼 툴팁이 창 밖으로 못 나가는 곳).
  final ValueChanged<String?>? onHint;

  /// 올렸을 때 왼쪽 위에 열기 단추(사진은 연필, GIF는 ▶)를 보일지. 독의 작은 썸네일에는 두지 않는다.
  /// 읽은 글자가 있으면 이때는 그림 밑에 글을, 아니면 모서리에 배지를 단다.
  final bool showOpenButton;

  @override
  State<CaptureThumb> createState() => _CaptureThumbState();
}

class _CaptureThumbState extends State<CaptureThumb> {
  bool _hover = false;
  bool _copied = false;
  Timer? _copiedTimer;

  /// 마지막으로 누른 때. 두 번 클릭을 직접 알아낸다 — `onDoubleTap`을 쓰면 한 번 클릭의 복사가 늦어진다.
  DateTime? _lastTap;

  /// 사진은 편집, GIF와 영상은 재생.
  bool get _isImage => widget.item.kind == CaptureKind.image;

  String _openLabel(AppLocalizations l10n) => _isImage ? l10n.thumbEdit : l10n.thumbPlay;

  @override
  void initState() {
    super.initState();
    widget.controller.copied.addListener(_onCopiedElsewhere);
  }

  void _onCopiedElsewhere() {
    if (widget.controller.copied.value?.itemId == widget.item.id) _flashCheck();
  }

  void _onTap() {
    final now = DateTime.now();
    final last = _lastTap;
    _lastTap = now;
    if (last != null && now.difference(last) < kDoubleTapTimeout) {
      _lastTap = null;
      widget.controller.requestOpen(widget.item);
    } else {
      _copy();
    }
  }

  @override
  void dispose() {
    widget.controller.copied.removeListener(_onCopiedElsewhere);
    _copiedTimer?.cancel();
    super.dispose();
  }

  Future<void> _copy() async {
    await widget.controller.copy(widget.item);
    _flashCheck();
  }

  Future<void> _save() async {
    await widget.controller.save(widget.item);
    _flashCheck();
  }

  void _flashCheck() {
    if (!mounted) return;
    setState(() => _copied = true);
    _copiedTimer?.cancel();
    _copiedTimer = Timer(const Duration(milliseconds: 600), () {
      if (mounted) setState(() => _copied = false);
    });
  }

  Future<void> _showMenu(Offset position) async {
    final l10n = AppLocalizations.of(context);
    final overlay =
        Overlay.of(context).context.findRenderObject()! as RenderBox;
    final choice = await showMenu<String>(
      context: context,
      position: RelativeRect.fromRect(
        position & const Size(1, 1),
        Offset.zero & overlay.size,
      ),
      items: [
        PopupMenuItem(value: 'copy', child: Text(l10n.thumbCopy)),
        if (_isImage) PopupMenuItem(value: 'text', child: Text(widget.item.text == null ? l10n.thumbReadText : l10n.thumbCopyText)),
        if (widget.item.text != null) PopupMenuItem(value: 'showText', child: Text(l10n.thumbShowText)),
        PopupMenuItem(value: 'open', child: Text(_openLabel(l10n))),
        PopupMenuItem(value: 'save', child: Text(l10n.thumbSave)),
        if (widget.item.isEdited) PopupMenuItem(value: 'revert', child: Text(l10n.thumbRevert)),
        PopupMenuItem(value: 'remove', child: Text(l10n.thumbRemove)),
      ],
    );
    switch (choice) {
      case 'copy':
        await _copy();
      case 'text':
        await widget.controller.copyText(widget.item);
      case 'showText':
        if (widget.item.text case final text?) widget.controller.requestText(text);
      case 'open':
        widget.controller.requestOpen(widget.item);
      case 'save':
        await _save();
      case 'revert':
        widget.controller.revertEdit(widget.item.id);
      case 'remove':
        widget.controller.remove(widget.item);
    }
  }

  /// 앱 안에서는 일반 [Draggable]이고, 포인터가 창 밖으로 나가는 순간 OS 드래그로 넘어가
  /// 파일(이미지는 PNG, 영상·GIF는 그 파일)이 다른 앱으로 끌려 나간다.
  @override
  Widget build(BuildContext context) {
    final tile = _buildTile(context);
    final viewSize = MediaQuery.sizeOf(context);
    final item = widget.item;
    final thumb = Draggable<CaptureItem>(
      data: item,
      onDragUpdate: (details) => FlutterDragOut.maybeStartOnExit(
        details.globalPosition,
        viewSize: viewSize,
        paths: () => File(item.path).existsSync() ? [item.path] : null,
      ),
      feedback: Material(
        color: Colors.transparent,
        child: Opacity(opacity: 0.85, child: SizedBox(width: widget.width, height: widget.width * 0.75, child: _preview())),
      ),
      childWhenDragging: Opacity(opacity: 0.35, child: tile),
      child: tile,
    );
    final text = item.text;
    if (text == null || !widget.showOpenButton) return thumb;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        thumb,
        const SizedBox(height: AppSpacing.xs),
        _TextCaption(
          width: widget.width,
          text: text,
          onShow: () => widget.controller.requestText(text),
          onCopy: () => widget.controller.copyText(item),
        ),
      ],
    );
  }

  Widget _preview() => Image.file(
        File(widget.item.previewPath),
        fit: BoxFit.contain,
        cacheWidth: (widget.width * 3).round(),
        filterQuality: FilterQuality.medium,
        gaplessPlayback: true,
      );

  Widget _buildTile(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final scheme = Theme.of(context).colorScheme;
    final height = widget.width * 0.75;
    final tint = switch (widget.item.kind) {
      CaptureKind.image => scheme.primary,
      CaptureKind.video => AppColors.accent,
      CaptureKind.gif => AppColors.success,
    };
    final text = widget.item.text;
    // 독에서는 그림 밑의 설명 줄이 읽은 글을 보여 준다.
    final hint = text == null ? l10n.thumbCopy : '${l10n.thumbCopy} · ${TextCopyNotice.oneLine(text)}';
    return MouseRegion(
      onEnter: (_) {
        setState(() => _hover = true);
        widget.onHint?.call(hint);
      },
      onExit: (_) {
        setState(() => _hover = false);
        widget.onHint?.call(null);
      },
      cursor: SystemMouseCursors.click,
      child: GestureDetector(
        onTap: _onTap,
        onSecondaryTapDown: (d) => _showMenu(d.globalPosition),
        child: SizedBox(
          width: widget.width,
          height: height,
          child: Stack(
            clipBehavior: Clip.none,
            children: [
              Positioned.fill(
                child: Container(
                  decoration: BoxDecoration(
                    color: tint.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(AppRadius.button - 2),
                    border: Border.all(
                      color: widget.item.kind == CaptureKind.image
                          ? scheme.outlineVariant
                          : tint.withValues(alpha: 0.6),
                    ),
                  ),
                  clipBehavior: Clip.antiAlias,
                  child: _preview(),
                ),
              ),
              if (widget.item.kind != CaptureKind.image)
                Positioned(
                  right: 2,
                  bottom: 2,
                  child: _KindBadge(item: widget.item),
                ),
              if (text != null && !widget.showOpenButton)
                Positioned(
                  right: 2,
                  bottom: 2,
                  child: MouseRegion(
                    onEnter: (_) => widget.onHint?.call(l10n.thumbShowText),
                    onExit: (_) => widget.onHint?.call(hint),
                    child: GestureDetector(
                      onTap: () => widget.controller.requestText(text),
                      child: const _CornerLabel('T'),
                    ),
                  ),
                ),
              if (_copied)
                Positioned.fill(
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      color: scheme.primary.withValues(alpha: 0.85),
                      borderRadius: BorderRadius.circular(AppRadius.button - 2),
                    ),
                    child: AppIcon(
                      AppIcons.check,
                      color: scheme.onPrimary,
                      size: (widget.width * 0.45).clamp(14, 28),
                    ),
                  ),
                ),
              if (_hover && widget.showOpenButton)
                Positioned(
                  top: -6,
                  left: -6,
                  child: _Badge(
                    icon: _isImage ? AppIcons.edit : AppIcons.play,
                    tooltip: _openLabel(l10n),
                    onTap: () => widget.controller.requestOpen(widget.item),
                  ),
                ),
              if (_hover)
                Positioned(
                  top: -6,
                  right: -6,
                  child: MouseRegion(
                    onEnter: (_) => widget.onHint?.call(l10n.thumbRemove),
                    onExit: (_) => widget.onHint?.call(
                      widget.onHint == null ? null : hint,
                    ),
                    child: _Badge(
                      icon: AppIcons.close,
                      onTap: () => widget.controller.remove(widget.item),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

/// 썸네일 모서리의 작은 둥근 단추 (✕, 연필).
class _Badge extends StatelessWidget {
  const _Badge({required this.icon, required this.onTap, this.tooltip});

  final AppIconData icon;
  final VoidCallback onTap;
  final String? tooltip;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final badge = GestureDetector(
      onTap: onTap,
      child: Container(
        width: 16,
        height: 16,
        decoration: BoxDecoration(
          color: scheme.surface,
          shape: BoxShape.circle,
          border: Border.all(color: scheme.outline),
        ),
        child: AppIcon(icon, size: 11, color: scheme.onSurface),
      ),
    );
    final message = tooltip;
    return message == null ? badge : Tooltip(message: message, child: badge);
  }
}

/// 방금 찍은 캡처가 독에 들어올 때 살짝 커지며 나타나게 한다. 오래된 항목은 그냥 보여 준다.
class CaptureEntrance extends StatelessWidget {
  const CaptureEntrance({super.key, required this.item, required this.child});

  final CaptureItem item;
  final Widget child;

  static const _fresh = Duration(seconds: 2);

  @override
  Widget build(BuildContext context) {
    if (DateTime.now().difference(item.createdAt) > _fresh) return child;
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: const Duration(milliseconds: 320),
      curve: Curves.easeOutBack,
      child: child,
      builder: (context, t, child) => Opacity(
        opacity: t.clamp(0, 1),
        child: Transform.scale(scale: 0.6 + 0.4 * t, child: child),
      ),
    );
  }
}

/// 영상은 길이(`0:07`), GIF는 `GIF`를 모서리에 단다.
class _KindBadge extends StatelessWidget {
  const _KindBadge({required this.item});

  final CaptureItem item;

  @override
  Widget build(BuildContext context) {
    return _CornerLabel(item.kind == CaptureKind.gif ? 'GIF' : _format(item.duration));
  }

  static String _format(Duration? d) {
    final seconds = ((d?.inMilliseconds ?? 0) / 1000).round();
    return '${seconds ~/ 60}:${(seconds % 60).toString().padLeft(2, '0')}';
  }
}

/// 썸네일 오른쪽 아래 모서리의 작은 글자.
class _CornerLabel extends StatelessWidget {
  const _CornerLabel(this.label);

  final String label;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 3, vertical: 1),
      decoration: BoxDecoration(
        color: Colors.black.withValues(alpha: 0.7),
        borderRadius: BorderRadius.circular(3),
      ),
      child: Text(
        label,
        style: const TextStyle(
          fontSize: 9,
          height: 1.1,
          color: Colors.white,
          fontFeatures: [FontFeature.tabularFigures()],
        ),
      ),
    );
  }
}

/// 펼친 창에서 그림 밑에 붙는 읽은 글자 두 줄. 누르면 전체를 보여 주고, 오른쪽 단추는 복사한다.
class _TextCaption extends StatelessWidget {
  const _TextCaption({required this.width, required this.text, required this.onShow, required this.onCopy});

  final double width;
  final String text;
  final VoidCallback onShow;
  final VoidCallback onCopy;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    return SizedBox(
      width: width,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: Tooltip(
              message: l10n.thumbShowText,
              child: InkWell(
                borderRadius: BorderRadius.circular(AppRadius.chip),
                onTap: onShow,
                child: Padding(
                  padding: const EdgeInsets.all(2),
                  child: Text(
                    TextCopyNotice.oneLine(text),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.onSurfaceVariant),
                  ),
                ),
              ),
            ),
          ),
          IconButton(
            tooltip: l10n.thumbCopyText,
            icon: const AppIcon(AppIcons.copy, size: 14),
            constraints: const BoxConstraints.tightFor(width: 24, height: 24),
            padding: EdgeInsets.zero,
            style: IconButton.styleFrom(tapTargetSize: MaterialTapTargetSize.shrinkWrap),
            onPressed: onCopy,
          ),
        ],
      ),
    );
  }
}
