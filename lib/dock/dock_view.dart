import 'dart:async';

import 'package:flutter/material.dart';
import 'package:window_manager/window_manager.dart';

import '../capture/capture_controller.dart';
import '../capture/capture_service.dart';
import '../capture/text_copy_message.dart';
import '../l10n/app_localizations.dart';
import '../theme/app_icons.dart';
import '../theme/app_theme.dart';
import '../update/update_scope.dart';
import 'capture_thumb.dart';
import 'dock_window.dart';

/// 항상 위에 떠 있는 작은 독. 손잡이를 잡고 끌면 창이 움직인다.
class DockView extends StatefulWidget {
  const DockView({
    super.key,
    required this.controller,
    required this.size,
    required this.onSizeChanged,
    required this.onExpand,
    required this.collapsed,
    required this.onToggleCollapsed,
    this.onShowText,
  });

  final CaptureController controller;
  final DockSize size;
  final VoidCallback onSizeChanged;
  final VoidCallback onExpand;

  /// 알약 모양으로 접은 상태.
  final bool collapsed;
  final VoidCallback onToggleCollapsed;

  /// 방금 복사한 글 전체를 보여 준다 (알림의 "자세히").
  final ValueChanged<String>? onShowText;

  @override
  State<DockView> createState() => _DockViewState();
}

class _DockViewState extends State<DockView> {
  /// 창 밖으로 나가지 못하는 툴팁 대신, 독 아래 한 줄에 올려 둔 것의 설명을 보여 준다.
  final _hint = ValueNotifier<String?>(null);

  /// 글자 복사 결과. 잠깐 설명 줄(접었을 때는 알약 안)에 보여 준다.
  final _notice = ValueNotifier<TextCopyNotice?>(null);
  Timer? _noticeTimer;

  void _onTextCopied() {
    _notice.value = controller.textCopied.value;
    _noticeTimer?.cancel();
    final duration = _notice.value?.duration;
    if (duration != null) _noticeTimer = Timer(duration, () => _notice.value = null);
  }

  @override
  void initState() {
    super.initState();
    controller.textCopied.addListener(_onTextCopied);
  }

  CaptureController get controller => widget.controller;
  DockSize get size => widget.size;

  /// 손잡이 20 + 간격 6 + 단추 6개(28) — 독 Row가 필요로 하는 최소 폭.
  static const _minRowWidth = 20.0 + 6 + 28 * 6;

  void _setHint(String? value) => _hint.value = value;

  @override
  void dispose() {
    controller.textCopied.removeListener(_onTextCopied);
    _noticeTimer?.cancel();
    _notice.dispose();
    _hint.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (widget.collapsed) return _UpdateBadgeOverlay(child: _buildPill(context));
    return _UpdateBadgeOverlay(child: _buildExpanded(context));
  }

  Widget _buildExpanded(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final scheme = Theme.of(context).colorScheme;
    return Scaffold(
      backgroundColor: scheme.surface,
      body: ListenableBuilder(
        listenable: controller,
        builder: (context, _) => Padding(
          padding: const EdgeInsets.fromLTRB(6, 6, 6, 4),
          child: Column(
            children: [
              Expanded(
                // 창 크기가 바뀌는 중간 프레임에서 잠깐 최소 폭보다 좁아져도 오버플로 오류가 나지 않게,
                // 최소 폭을 보장하고 넘치는 부분은 자른다.
                child: LayoutBuilder(
                  builder: (context, box) => ClipRect(
                    child: OverflowBox(
                      alignment: Alignment.centerLeft,
                      minWidth: 0,
                      maxWidth: box.maxWidth < _minRowWidth ? _minRowWidth : box.maxWidth,
                      child: SizedBox(
                        width: box.maxWidth < _minRowWidth ? _minRowWidth : box.maxWidth,
                        height: box.maxHeight,
                        child: Row(
                  children: [
                    DragToMoveArea(
                      child: SizedBox(
                        width: 20,
                        height: double.infinity,
                        child: AppIcon(
                          AppIcons.dragHandle,
                          size: 16,
                          color: scheme.onSurfaceVariant,
                        ),
                      ),
                    ),
                    const SizedBox(width: 6),
                    Expanded(
                      child: ListView.separated(
                        scrollDirection: Axis.horizontal,
                        clipBehavior: Clip.hardEdge,
                        itemCount: controller.items.length,
                        separatorBuilder: (_, _) => const SizedBox(width: 6),
                        itemBuilder: (context, i) => Align(
                          alignment: Alignment.center,
                          child: CaptureEntrance(
                            key: ValueKey(controller.items[i].id),
                            item: controller.items[i],
                            child: CaptureThumb(
                              controller: controller,
                              item: controller.items[i],
                              width: size.width,
                              onHint: _setHint,
                            ),
                          ),
                        ),
                      ),
                    ),
                    _DockButton(
                      icon: AppIcons.pictures,
                      label: l10n.openPicturesFolder,
                      onHint: _setHint,
                      onPressed: () =>
                          controller.openSaveFolder(SaveFolder.pictures),
                    ),
                    _DockButton(
                      icon: AppIcons.movies,
                      label: l10n.openMoviesFolder,
                      onHint: _setHint,
                      onPressed: () =>
                          controller.openSaveFolder(SaveFolder.movies),
                    ),
                    _DockButton(
                      icon: AppIcons.resize,
                      label: l10n.dockSizeTooltip,
                      onHint: _setHint,
                      onPressed: widget.onSizeChanged,
                    ),
                    _DockButton(
                      icon: AppIcons.capture,
                      label: l10n.dockCaptureTooltip,
                      onHint: _setHint,
                      onPressed: controller.busy ? null : controller.capture,
                    ),
                    _DockButton(
                      icon: AppIcons.chevronRight,
                      label: l10n.dockCollapseTooltip,
                      onHint: _setHint,
                      onPressed: widget.onToggleCollapsed,
                    ),
                    _DockButton(
                      icon: AppIcons.expand,
                      label: l10n.dockExpandTooltip,
                      onHint: _setHint,
                      onPressed: widget.onExpand,
                    ),
                  ],
                ),
                      ),
                    ),
                  ),
                ),
              ),
              SizedBox(
                height: DockWindow.hintHeight,
                child: ListenableBuilder(
                  listenable: Listenable.merge([_hint, _notice]),
                  builder: (context, _) => Align(
                    alignment: Alignment.centerLeft,
                    child: Padding(
                      padding: const EdgeInsets.only(left: 26),
                      child: switch (_notice.value) {
                        final notice? when notice.preview.isNotEmpty => _CopiedText(notice: notice, onDetails: widget.onShowText),
                        final notice => Text(
                          notice != null
                              ? textCopyMessage(l10n, notice.status)
                              : _hint.value ?? l10n.captureHotkeyHint(captureShortcutLabel),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 11,
                            color: scheme.onSurfaceVariant,
                          ),
                        ),
                      },
                    ),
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

extension on _DockViewState {
  /// 접은 독: 손잡이, 카메라, 개수, 펼치기 화살표만 남는 알약. 어디를 눌러도 펼친다.
  Widget _buildPill(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Scaffold(
      backgroundColor: scheme.surface,
      body: ListenableBuilder(
        listenable: controller,
        builder: (context, _) => Padding(
          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
          child: Row(
            children: [
              DragToMoveArea(
                child: SizedBox(
                  width: 20,
                  height: double.infinity,
                  child: AppIcon(
                    AppIcons.dragHandle,
                    size: 16,
                    color: scheme.onSurfaceVariant,
                  ),
                ),
              ),
              Expanded(
                child: InkWell(
                  borderRadius: BorderRadius.circular(AppRadius.chip),
                  onTap: widget.onToggleCollapsed,
                  child: ValueListenableBuilder<TextCopyNotice?>(
                    valueListenable: _notice,
                    // 복사한 글이 있으면 잠깐 알약 전체를 그 글에 내준다.
                    builder: (context, notice, content) =>
                        notice != null && notice.preview.isNotEmpty ? _CopiedText(notice: notice, onDetails: widget.onShowText) : content!,
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        ValueListenableBuilder<TextCopyNotice?>(
                          valueListenable: _notice,
                          builder: (context, notice, _) => AppIcon(
                            switch (notice?.status) {
                              null => AppIcons.camera,
                              TextCopyStatus.copied => AppIcons.check,
                              _ => AppIcons.info,
                            },
                            size: 18,
                          ),
                        ),
                        const SizedBox(width: 6),
                        Text(
                          '${controller.items.length}',
                          style: const TextStyle(fontWeight: FontWeight.w700),
                        ),
                        const SizedBox(width: 4),
                        AppIcon(
                          AppIcons.chevronLeft,
                          size: 18,
                          color: scheme.onSurfaceVariant,
                        ),
                      ],
                    ),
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

/// 독과 알약에서 방금 복사한 글: 체크와 글의 앞부분 한 줄. 자리가 좁아 문구 대신 체크로 복사를 알린다.
class _CopiedText extends StatelessWidget {
  const _CopiedText({required this.notice, required this.onDetails});

  final TextCopyNotice notice;

  /// 글 전체를 보여 준다. null이면 단추가 없다.
  final ValueChanged<String>? onDetails;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Semantics(
      label: AppLocalizations.of(context).textCopied,
      child: Row(
        children: [
          AppIcon(AppIcons.check, size: 13, color: scheme.primary),
          const SizedBox(width: 4),
          Expanded(
            child: Text(
              notice.previewLine,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(fontSize: 11, color: scheme.onSurface),
            ),
          ),
          if (onDetails case final onDetails?)
            InkWell(
              borderRadius: BorderRadius.circular(AppRadius.chip),
              onTap: () => onDetails(notice.text),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 4),
                child: Text(
                  AppLocalizations.of(context).textDetails,
                  style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: scheme.primary),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _DockButton extends StatelessWidget {
  const _DockButton({
    required this.icon,
    required this.label,
    required this.onHint,
    required this.onPressed,
  });

  final AppIconData icon;
  final String label;
  final ValueChanged<String?> onHint;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    return MouseRegion(
      onEnter: (_) => onHint(label),
      onExit: (_) => onHint(null),
      child: SizedBox(
        width: 28,
        child: IconButton(
          padding: EdgeInsets.zero,
          iconSize: 18,
          icon: AppIcon(icon),
          onPressed: onPressed,
          style: IconButton.styleFrom(
            minimumSize: const Size(28, 28),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(AppRadius.button - 2),
            ),
          ),
        ),
      ),
    );
  }
}

/// 새 버전이 있으면 독(펼친 모양·알약 모두) 오른쪽 위에 점을 띄운다. 독은 창이 작아서 업데이트
/// 다이얼로그를 그대로 띄우면 안 어울리므로(스크린샷 참고) 여기서는 뱃지로만 알리고, 실제 설치
/// 흐름은 펼친 창의 정보 창 "업데이트 확인"에서 진행한다 (설정화면 공통 문제: 미니 독 강제 표시).
class _UpdateBadgeOverlay extends StatelessWidget {
  const _UpdateBadgeOverlay({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final service = UpdateScope.maybeOf(context);
    if (service == null) return child;
    return Stack(
      children: [
        child,
        Positioned(
          top: 2,
          right: 2,
          child: ValueListenableBuilder<bool>(
            valueListenable: service.available,
            builder: (context, available, _) => available
                ? IgnorePointer(
                    child: Container(
                      width: 8,
                      height: 8,
                      decoration: BoxDecoration(
                        color: Theme.of(context).colorScheme.error,
                        shape: BoxShape.circle,
                        border: Border.all(color: Theme.of(context).colorScheme.surface, width: 1),
                      ),
                    ),
                  )
                : const SizedBox.shrink(),
          ),
        ),
      ],
    );
  }
}
