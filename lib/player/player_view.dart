import 'dart:io' show Platform;
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../capture/capture_service.dart';
import '../l10n/app_localizations.dart';
import '../theme/app_icons.dart';
import '../theme/app_theme.dart';
import '../window/focus_tint.dart';
import 'playback.dart';

/// `1:05` 모양.
String formatPlaybackTime(Duration d) => '${d.inMinutes}:${(d.inSeconds % 60).toString().padLeft(2, '0')}';

/// 플레이어 화면: 머리줄(뒤로·복사·저장), 그림, 재생 막대.
class PlayerView extends StatefulWidget {
  const PlayerView({
    super.key,
    required this.playback,
    required this.onClose,
    required this.onCopy,
    required this.onSave,
    required this.onFrameToImage,
  });

  final Playback playback;
  final Future<void> Function() onClose;
  final Future<void> Function() onCopy;

  /// 저장 폴더에 쓴다. 실패하면 false.
  final Future<bool> Function() onSave;

  /// 지금 장면을 새 이미지 항목으로 더한다. 뽑지 못하면 false.
  final Future<bool> Function() onFrameToImage;

  @override
  State<PlayerView> createState() => _PlayerViewState();
}

class _PlayerViewState extends State<PlayerView> {
  Playback get playback => widget.playback;

  @override
  void initState() {
    super.initState();
    // 첫 화면이 나온 뒤 재생을 시작한다.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) playback.play();
    });
  }

  Future<void> _copy() async {
    await widget.onCopy();
    if (mounted) _notify(AppLocalizations.of(context).thumbCopied);
  }

  Future<void> _save() async {
    final saved = await widget.onSave();
    if (saved && mounted) _notify(AppLocalizations.of(context).thumbSaved);
  }

  /// 멈춘 뒤 지금 장면을 이미지로 더한다. 재생 중이면 멈추지 않고는 어느 장면인지 정할 수 없다.
  bool _grabbing = false;

  Future<void> _frameToImage() async {
    if (_grabbing) return;
    _grabbing = true;
    try {
      playback.pause();
      final added = await widget.onFrameToImage();
      if (!mounted) return;
      final l10n = AppLocalizations.of(context);
      _notify(added ? l10n.playerFrameAdded : l10n.playerFrameFailed);
    } finally {
      _grabbing = false;
    }
  }

  void _notify(String message) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message), duration: const Duration(milliseconds: 1500), behavior: SnackBarBehavior.floating, width: 200));
  }

  Map<ShortcutActivator, VoidCallback> _shortcuts() {
    final mac = Platform.isMacOS;
    SingleActivator command(LogicalKeyboardKey key) => SingleActivator(key, meta: mac, control: !mac);
    return {
      const SingleActivator(LogicalKeyboardKey.space, includeRepeats: false): playback.toggle,
      const SingleActivator(LogicalKeyboardKey.arrowLeft): () => playback.step(-1),
      const SingleActivator(LogicalKeyboardKey.arrowRight): () => playback.step(1),
      command(LogicalKeyboardKey.keyC): _copy,
      command(LogicalKeyboardKey.keyS): _save,
      const SingleActivator(LogicalKeyboardKey.keyI): _frameToImage,
      const SingleActivator(LogicalKeyboardKey.escape, includeRepeats: false): widget.onClose,
    };
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final gif = playback.item.kind == CaptureKind.gif;
    return CallbackShortcuts(
      bindings: _shortcuts(),
      child: Focus(
        autofocus: true,
        child: ListenableBuilder(
          listenable: playback,
          builder: (context, _) {
            final size = playback.size;
            return Scaffold(
              appBar: AppBar(
                flexibleSpace: const FocusTint(),
                leading: IconButton(tooltip: '${l10n.editorBack} (Esc)', icon: const AppIcon(AppIcons.back), onPressed: widget.onClose),
                title: Row(
                  children: [
                    Text(gif ? 'GIF' : l10n.playerVideo, style: TextStyle(color: gif ? _gifColor(theme) : null)),
                    const SizedBox(width: AppSpacing.md),
                    Text(
                      '${size.width.round()} × ${size.height.round()} · ${formatPlaybackTime(playback.duration)}',
                      style: theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.onSurfaceVariant),
                    ),
                  ],
                ),
                actions: [
                  OutlinedButton.icon(
                    onPressed: _frameToImage,
                    icon: const AppIcon(AppIcons.camera),
                    label: Text(l10n.playerFrameToImage),
                  ),
                  const SizedBox(width: AppSpacing.sm),
                  OutlinedButton.icon(onPressed: _copy, icon: const AppIcon(AppIcons.copy), label: Text(l10n.thumbCopy)),
                  const SizedBox(width: AppSpacing.sm),
                  OutlinedButton.icon(onPressed: _save, icon: const AppIcon(AppIcons.save), label: Text(l10n.thumbSave)),
                  const SizedBox(width: AppSpacing.md),
                ],
              ),
              body: Column(
                children: [
                  Expanded(child: _Stage(playback: playback)),
                  const Divider(height: 1),
                  _Controls(playback: playback),
                ],
              ),
            );
          },
        ),
      ),
    );
  }

  /// GIF 항목의 색(초록). 밝은 테마에서는 글자로 읽히게 진한 쪽을 쓴다.
  static Color _gifColor(ThemeData theme) => theme.brightness == Brightness.dark ? AppColors.success : AppColors.successTextLight;
}

/// 그림을 가운데에 맞춰 보여 준다. 실제 픽셀보다 크게 늘리지는 않는다. 누르면 재생·일시정지.
class _Stage extends StatelessWidget {
  const _Stage({required this.playback});

  static const _padding = AppSpacing.lg;

  final Playback playback;

  @override
  Widget build(BuildContext context) {
    final pixelRatio = MediaQuery.devicePixelRatioOf(context);
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: playback.toggle,
      child: ColoredBox(
        color: Theme.of(context).colorScheme.surfaceContainerHighest,
        child: LayoutBuilder(
          builder: (context, box) {
            final size = playback.size;
            final fit = math.min((box.maxWidth - _padding * 2) / size.width, (box.maxHeight - _padding * 2) / size.height);
            final scale = math.max(math.min(1 / pixelRatio, fit), 0.001);
            return Center(child: SizedBox.fromSize(size: size * scale, child: playback.buildPicture(context)));
          },
        ),
      ),
    );
  }
}

/// `1×`을 누르면 0.5×, 1×, 2×를 고른다.
String formatSpeed(double speed) => speed == speed.roundToDouble() ? '${speed.round()}×' : '$speed×';

class _SpeedMenu extends StatelessWidget {
  const _SpeedMenu({required this.playback});

  final Playback playback;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    return PopupMenuButton<double>(
      tooltip: l10n.playerSpeed,
      initialValue: playback.speed,
      onSelected: playback.setSpeed,
      // CheckedPopupMenuItem은 Material 체크 아이콘을 쓰므로, 같은 아이콘 세트의 체크를 직접 붙인다.
      itemBuilder: (_) => [
        for (final speed in Playback.speeds)
          PopupMenuItem(
            value: speed,
            child: Row(
              children: [
                SizedBox(width: 24, child: speed == playback.speed ? const AppIcon(AppIcons.check, size: 16) : null),
                Text(formatSpeed(speed)),
              ],
            ),
          ),
      ],
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: AppSpacing.sm, vertical: AppSpacing.sm),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(formatSpeed(playback.speed), style: theme.textTheme.titleSmall),
            const AppIcon(AppIcons.caretDown, size: 14),
          ],
        ),
      ),
    );
  }
}

class _Controls extends StatefulWidget {
  const _Controls({required this.playback});

  final Playback playback;

  @override
  State<_Controls> createState() => _ControlsState();
}

class _ControlsState extends State<_Controls> {
  /// 방향키는 프레임 이동에 쓰므로 탐색 막대는 초점을 갖지 않는다.
  final _sliderFocus = FocusNode(canRequestFocus: false, skipTraversal: true);

  /// 탐색 막대를 잡기 전에 재생 중이었는가.
  bool _resume = false;

  @override
  void dispose() {
    _sliderFocus.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final playback = widget.playback;
    const digits = TextStyle(fontFeatures: [FontFeature.tabularFigures()]);
    final total = playback.duration.inMilliseconds.toDouble();
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg, vertical: AppSpacing.xs),
      child: Row(
        children: [
          IconButton(
            tooltip: '${playback.playing ? l10n.playerPause : l10n.playerPlay} (Space)',
            style: IconButton.styleFrom(backgroundColor: scheme.primary, foregroundColor: scheme.onPrimary),
            icon: AppIcon(playback.playing ? AppIcons.pause : AppIcons.play),
            onPressed: playback.toggle,
          ),
          const SizedBox(width: AppSpacing.xs),
          IconButton(
            tooltip: '${l10n.playerPrevFrame} (←)',
            icon: const AppIcon(AppIcons.prevFrame),
            onPressed: () => playback.step(-1),
          ),
          IconButton(
            tooltip: '${l10n.playerNextFrame} (→)',
            icon: const AppIcon(AppIcons.nextFrame),
            onPressed: () => playback.step(1),
          ),
          const SizedBox(width: AppSpacing.sm),
          Text(formatPlaybackTime(playback.position), style: digits),
          Expanded(
            child: Slider(
              focusNode: _sliderFocus,
              max: math.max(total, 1),
              value: playback.position.inMilliseconds.toDouble().clamp(0, math.max(total, 1)),
              onChangeStart: (_) {
                _resume = playback.playing;
                playback.pause();
              },
              onChanged: (v) => playback.seek(Duration(milliseconds: v.round())),
              onChangeEnd: (_) {
                if (_resume) playback.play();
              },
            ),
          ),
          Text(formatPlaybackTime(playback.duration), style: digits),
          if (playback.frameLabel != null) ...[
            const SizedBox(width: AppSpacing.md),
            ConstrainedBox(
              constraints: const BoxConstraints(minWidth: 64),
              child: Text(playback.frameLabel!, textAlign: TextAlign.end, style: theme.textTheme.bodySmall?.merge(digits)),
            ),
          ],
          const SizedBox(width: AppSpacing.sm),
          _SpeedMenu(playback: playback),
          IconButton(
            tooltip: l10n.playerLoop,
            isSelected: playback.loop,
            style: playback.loop ? IconButton.styleFrom(backgroundColor: scheme.primary, foregroundColor: scheme.onPrimary) : null,
            icon: const AppIcon(AppIcons.loop),
            onPressed: playback.toggleLoop,
          ),
        ],
      ),
    );
  }
}
