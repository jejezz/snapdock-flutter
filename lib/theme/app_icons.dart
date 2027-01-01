import 'package:flutter/material.dart';

/// 앱 안의 UI 아이콘은 모두 Phosphor Icons의 Duotone 세트다
/// (application-release-templates `conventions/icons.md`). 앱 아이콘과 트레이 아이콘은 따로다.
///
/// 규약이 적어 둔 `phosphor_flutter` 2.1.0은 `IconData`를 상속해서 지금 Flutter(final class)에서
/// 컴파일되지 않는다. 그래서 그 패키지의 글꼴(`assets/fonts/phosphor_duotone.ttf`)과 라이선스만 가져와
/// 여기에서 쓴다. 아이콘을 더할 때는 패키지의 `phosphor_icons_duotone.dart`에 있는 두 코드를 옮긴다.
@immutable
class AppIconData {
  const AppIconData(this.primary, this.secondary);

  /// 진하게 그리는 선.
  final IconData primary;

  /// 뒤에 옅게 까는 면.
  final IconData secondary;
}

abstract final class AppIcons {
  static const _family = 'PhosphorDuotone';

  /// `check`
  static const check = AppIconData(
    IconData(0xe183, fontFamily: _family),
    IconData(0xe182, fontFamily: _family),
  );

  /// `x`
  static const close = AppIconData(
    IconData(0xe4f7, fontFamily: _family),
    IconData(0xe4f6, fontFamily: _family),
  );

  /// `plus`
  static const add = AppIconData(
    IconData(0xe3d5, fontFamily: _family),
    IconData(0xe3d4, fontFamily: _family),
  );

  /// `arrowLeft`
  static const back = AppIconData(
    IconData(0xe059, fontFamily: _family),
    IconData(0xe058, fontFamily: _family),
  );

  /// `caretLeft`
  static const chevronLeft = AppIconData(
    IconData(0xe139, fontFamily: _family),
    IconData(0xe138, fontFamily: _family),
  );

  /// `caretRight`
  static const chevronRight = AppIconData(
    IconData(0xe13b, fontFamily: _family),
    IconData(0xe13a, fontFamily: _family),
  );

  /// `copy`
  static const copy = AppIconData(
    IconData(0xe1cb, fontFamily: _family),
    IconData(0xe1ca, fontFamily: _family),
  );

  /// `downloadSimple`
  static const save = AppIconData(
    IconData(0xe20d, fontFamily: _family),
    IconData(0xe20c, fontFamily: _family),
  );

  /// `trash`
  static const delete = AppIconData(
    IconData(0xe4a7, fontFamily: _family),
    IconData(0xe4a6, fontFamily: _family),
  );

  /// `broom` · 모두 지우기
  static const clearAll = AppIconData(
    IconData(0xec55, fontFamily: _family),
    IconData(0xec54, fontFamily: _family),
  );

  /// `pencilSimple`
  static const edit = AppIconData(
    IconData(0xe3b5, fontFamily: _family),
    IconData(0xe3b4, fontFamily: _family),
  );

  /// `arrowUUpLeft`
  static const undo = AppIconData(
    IconData(0xe08b, fontFamily: _family),
    IconData(0xe08a, fontFamily: _family),
  );

  /// `arrowUUpRight`
  static const redo = AppIconData(
    IconData(0xe08d, fontFamily: _family),
    IconData(0xe08c, fontFamily: _family),
  );

  /// `clockCounterClockwise` · 원본으로 되돌리기
  static const revert = AppIconData(
    IconData(0xe1a1, fontFamily: _family),
    IconData(0xe1a0, fontFamily: _family),
  );

  /// `cursor` · 선택 도구
  static const select = AppIconData(
    IconData(0xe1dd, fontFamily: _family),
    IconData(0xe1dc, fontFamily: _family),
  );

  /// `square`
  static const shapeRect = AppIconData(
    IconData(0xe45f, fontFamily: _family),
    IconData(0xe45e, fontFamily: _family),
  );

  /// `circle`
  static const shapeEllipse = AppIconData(
    IconData(0xe18b, fontFamily: _family),
    IconData(0xe18a, fontFamily: _family),
  );

  /// `appWindow`
  static const shapeWindow = AppIconData(
    IconData(0xe5db, fontFamily: _family),
    IconData(0xe5da, fontFamily: _family),
  );

  /// `arrowUpRight`
  static const shapeArrow = AppIconData(
    IconData(0xe093, fontFamily: _family),
    IconData(0xe092, fontFamily: _family),
  );

  /// `lineSegment`
  static const shapeLine = AppIconData(
    IconData(0xe6d3, fontFamily: _family),
    IconData(0xe6d2, fontFamily: _family),
  );

  /// `scribble`
  static const shapePen = AppIconData(
    IconData(0xe807, fontFamily: _family),
    IconData(0xe806, fontFamily: _family),
  );

  /// `arrowCounterClockwise`
  static const rotateLeft = AppIconData(
    IconData(0xe039, fontFamily: _family),
    IconData(0xe038, fontFamily: _family),
  );

  /// `arrowClockwise`
  static const rotateRight = AppIconData(
    IconData(0xe037, fontFamily: _family),
    IconData(0xe036, fontFamily: _family),
  );

  /// `flipHorizontal`
  static const flipHorizontal = AppIconData(
    IconData(0xed6b, fontFamily: _family),
    IconData(0xed6a, fontFamily: _family),
  );

  /// `flipVertical`
  static const flipVertical = AppIconData(
    IconData(0xed6d, fontFamily: _family),
    IconData(0xed6c, fontFamily: _family),
  );

  /// `crop`
  static const crop = AppIconData(
    IconData(0xe1d5, fontFamily: _family),
    IconData(0xe1d4, fontFamily: _family),
  );

  /// `magnifyingGlass` · 글자 찾기
  static const search = AppIconData(
    IconData(0xe30d, fontFamily: _family),
    IconData(0xe30c, fontFamily: _family),
  );

  /// `minus` · 축소
  static const zoomOut = AppIconData(
    IconData(0xe32b, fontFamily: _family),
    IconData(0xe32a, fontFamily: _family),
  );

  /// `play`
  static const play = AppIconData(
    IconData(0xe3d1, fontFamily: _family),
    IconData(0xe3d0, fontFamily: _family),
  );

  /// `pause`
  static const pause = AppIconData(
    IconData(0xe39f, fontFamily: _family),
    IconData(0xe39e, fontFamily: _family),
  );

  /// `skipBack`
  static const prevFrame = AppIconData(
    IconData(0xe5a5, fontFamily: _family),
    IconData(0xe5a4, fontFamily: _family),
  );

  /// `skipForward`
  static const nextFrame = AppIconData(
    IconData(0xe5a7, fontFamily: _family),
    IconData(0xe5a6, fontFamily: _family),
  );

  /// `repeat`
  static const loop = AppIconData(
    IconData(0xe3f9, fontFamily: _family),
    IconData(0xe3f6, fontFamily: _family),
  );

  /// `caretDown`
  static const caretDown = AppIconData(
    IconData(0xe137, fontFamily: _family),
    IconData(0xe136, fontFamily: _family),
  );

  /// `highlighter`
  static const shapeHighlighter = AppIconData(
    IconData(0xec77, fontFamily: _family),
    IconData(0xec76, fontFamily: _family),
  );

  /// `numberCircleOne`
  static const shapeNumber = AppIconData(
    IconData(0xe36b, fontFamily: _family),
    IconData(0xe36a, fontFamily: _family),
  );

  /// `textT`
  static const shapeText = AppIconData(
    IconData(0xe48b, fontFamily: _family),
    IconData(0xe48a, fontFamily: _family),
  );

  /// `gridFour`
  static const shapeMosaic = AppIconData(
    IconData(0xe297, fontFamily: _family),
    IconData(0xe296, fontFamily: _family),
  );

  /// `drop`
  static const shapeBlur = AppIconData(
    IconData(0xe211, fontFamily: _family),
    IconData(0xe210, fontFamily: _family),
  );

  /// `filePlus` · 사본으로 추가
  static const addCopy = AppIconData(
    IconData(0xe237, fontFamily: _family),
    IconData(0xe236, fontFamily: _family),
  );

  /// `camera`
  static const camera = AppIconData(
    IconData(0xe10f, fontFamily: _family),
    IconData(0xe10e, fontFamily: _family),
  );

  /// `frameCorners` · 영역을 골라 캡처
  static const capture = AppIconData(
    IconData(0xe627, fontFamily: _family),
    IconData(0xe626, fontFamily: _family),
  );

  /// `dotsSixVertical`
  static const dragHandle = AppIconData(
    IconData(0xeae3, fontFamily: _family),
    IconData(0xeae2, fontFamily: _family),
  );

  /// `arrowsInSimple` · 독으로 줄이기
  static const shrink = AppIconData(
    IconData(0xe09f, fontFamily: _family),
    IconData(0xe09e, fontFamily: _family),
  );

  /// `arrowsOutSimple` · 창으로 펼치기
  static const expand = AppIconData(
    IconData(0xe0a7, fontFamily: _family),
    IconData(0xe0a6, fontFamily: _family),
  );

  /// `resize` · 썸네일 크기, 이미지 크기 조절
  static const resize = AppIconData(
    IconData(0xed6f, fontFamily: _family),
    IconData(0xed6e, fontFamily: _family),
  );

  /// `images`
  static const pictures = AppIconData(
    IconData(0xe837, fontFamily: _family),
    IconData(0xe836, fontFamily: _family),
  );

  /// `filmStrip`
  static const movies = AppIconData(
    IconData(0xe793, fontFamily: _family),
    IconData(0xe792, fontFamily: _family),
  );

  /// `folder`
  static const folder = AppIconData(
    IconData(0xe24b, fontFamily: _family),
    IconData(0xe24a, fontFamily: _family),
  );

  /// `folderOpen`
  static const folderOpen = AppIconData(
    IconData(0xe257, fontFamily: _family),
    IconData(0xe256, fontFamily: _family),
  );

  /// `gear`
  static const settings = AppIconData(
    IconData(0xe271, fontFamily: _family),
    IconData(0xe270, fontFamily: _family),
  );

  /// `info`
  static const info = AppIconData(
    IconData(0xe2cf, fontFamily: _family),
    IconData(0xe2ce, fontFamily: _family),
  );

  /// `shieldWarning`
  static const permission = AppIconData(
    IconData(0xe414, fontFamily: _family),
    IconData(0xe412, fontFamily: _family),
  );

  /// `palette`
  static const palette = AppIconData(
    IconData(0xe6c9, fontFamily: _family),
    IconData(0xe6c8, fontFamily: _family),
  );

  /// `globe`
  static const language = AppIconData(
    IconData(0xe289, fontFamily: _family),
    IconData(0xe288, fontFamily: _family),
  );

  /// `slidersHorizontal`
  static const general = AppIconData(
    IconData(0xe435, fontFamily: _family),
    IconData(0xe434, fontFamily: _family),
  );

  /// `keyboard`
  static const shortcuts = AppIconData(
    IconData(0xe2d9, fontFamily: _family),
    IconData(0xe2d8, fontFamily: _family),
  );

  /// `videoCamera`
  static const recording = AppIconData(
    IconData(0xe4db, fontFamily: _family),
    IconData(0xe4da, fontFamily: _family),
  );

  /// `monitor`
  static const themeSystem = AppIconData(
    IconData(0xe32f, fontFamily: _family),
    IconData(0xe32e, fontFamily: _family),
  );

  /// `sun`
  static const themeLight = AppIconData(
    IconData(0xe473, fontFamily: _family),
    IconData(0xe472, fontFamily: _family),
  );

  /// `moon`
  static const themeDark = AppIconData(
    IconData(0xe331, fontFamily: _family),
    IconData(0xe330, fontFamily: _family),
  );

  /// `circleHalf`
  static const highContrast = AppIconData(
    IconData(0xe18d, fontFamily: _family),
    IconData(0xe18c, fontFamily: _family),
  );
}

/// Duotone 아이콘 하나. 크기와 색은 `Icon`처럼 주변 테마를 따른다.
class AppIcon extends StatelessWidget {
  const AppIcon(this.icon, {super.key, this.size, this.color, this.semanticLabel});

  static const secondaryOpacity = 0.2;

  final AppIconData icon;
  final double? size;
  final Color? color;
  final String? semanticLabel;

  @override
  Widget build(BuildContext context) {
    return Stack(
      alignment: Alignment.center,
      children: [
        Opacity(opacity: secondaryOpacity, child: Icon(icon.secondary, size: size, color: color)),
        Icon(icon.primary, size: size, color: color, semanticLabel: semanticLabel),
      ],
    );
  }
}
