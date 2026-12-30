// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for Korean (`ko`).
class AppLocalizationsKo extends AppLocalizations {
  AppLocalizationsKo([String locale = 'ko']) : super(locale);

  @override
  String get aboutTooltip => '정보';

  @override
  String aboutVersion(String version, String build) {
    return '버전 $version (빌드 $build)';
  }

  @override
  String get aboutOpenSourceLicenses => '오픈소스 라이선스';

  @override
  String get aboutRepository => 'GitHub';

  @override
  String get commonClose => '닫기';

  @override
  String aboutMenuItem(String appName) {
    return '$appName 정보';
  }

  @override
  String get themeSystem => '시스템';

  @override
  String get themeLight => '라이트';

  @override
  String get themeDark => '다크';

  @override
  String get languageSystem => '시스템 설정 따르기 / System';

  @override
  String get languageSystemShort => '시스템';

  @override
  String get aboutTagline => '스크린샷과 10초 영상, 독에 담아 바로 꺼내 쓰기';

  @override
  String get aboutDescription =>
      '사각형, 원형, 창 단위로 스크린샷을 찍고 최대 10초까지 GIF나 MP4로 녹화합니다. 캡처는 항상 위에 떠 있는 작은 썸네일 독에 쌓여 복사하거나 끌어다 쓸 수 있습니다.';

  @override
  String get homeEmptyTitle => '첫 캡처를 찍어 보세요';

  @override
  String get homeEmptyAction => '캡처';

  @override
  String get updateCheckMenuItem => '업데이트 확인';

  @override
  String get updateChecking => '업데이트를 확인하는 중…';

  @override
  String get updateAvailableTitle => '새 버전이 있습니다';

  @override
  String updateAvailableBody(String appName, String current, String latest) {
    return '$appName $latest 버전이 나왔습니다. (현재 $current)';
  }

  @override
  String get updateReleaseNotes => '변경 내용';

  @override
  String updateMoreChanges(int count) {
    return '외 $count건';
  }

  @override
  String get updateViewReleaseNotes => '릴리스 노트 보기';

  @override
  String get updateNow => '지금 업데이트';

  @override
  String get updateLater => '나중에';

  @override
  String get updateSkipVersion => '이 버전 건너뛰기';

  @override
  String get updateDownloading => '내려받는 중…';

  @override
  String get updateVerifying => '파일을 확인하는 중…';

  @override
  String updateDownloadProgress(String received, String total) {
    return '$received / $total';
  }

  @override
  String get updateCancel => '취소';

  @override
  String get updateFailedTitle => '업데이트하지 못했습니다';

  @override
  String get updateCheckFailedTitle => '업데이트를 확인하지 못했습니다';

  @override
  String get updateErrorNetwork =>
      '업데이트 서버에 연결하지 못했습니다. 인터넷 연결을 확인한 뒤 다시 시도해 주세요.';

  @override
  String get updateErrorChecksum =>
      '내려받은 파일이 올바르지 않아 설치하지 않았습니다. 잠시 뒤에 다시 시도해 주세요.';

  @override
  String get updateErrorInstall => '설치를 시작하지 못했습니다.';

  @override
  String get updateErrorGeneric =>
      '업데이트 서버에서 예상하지 못한 응답을 받았습니다. 잠시 뒤에 다시 시도해 주세요.';

  @override
  String get updateUpToDateTitle => '최신 버전입니다';

  @override
  String updateUpToDateBody(String version) {
    return '$version 버전을 사용 중입니다.';
  }

  @override
  String get updateUnavailableTitle => '직접 설치해 주세요';

  @override
  String updateUnavailableBody(String latest) {
    return '$latest 버전이 있지만 앱에서 자동으로 설치할 수 없습니다. 릴리스 페이지에서 받아 주세요.';
  }

  @override
  String get updateOpenReleasePage => '릴리스 페이지 열기';

  @override
  String get updateBrowserDownloadTitle => '브라우저에서 내려받습니다';

  @override
  String updateBrowserDownloadBody(String appName) {
    return '브라우저가 새 버전 내려받기를 시작합니다. 받은 DMG를 열어 $appName 을(를) Applications 폴더로 끌어다 놓아 주세요. 실행 중이면 종료한 뒤 덮어쓰세요.';
  }

  @override
  String get updateMacosOpenedTitle => '설치 창이 열렸습니다';

  @override
  String updateMacosOpenedBody(String appName) {
    return '열린 창에서 $appName 을(를) Applications 폴더로 끌어다 놓아 주세요. 실행 중이면 종료한 뒤 덮어쓰세요.';
  }

  @override
  String get updateWindowsInstallTitle => '설치 프로그램을 열었습니다';

  @override
  String updateWindowsInstallBody(String appName) {
    return '설치하려면 $appName 을(를) 종료해야 합니다. 설치 프로그램의 안내를 따라 주세요.';
  }

  @override
  String updateQuitApp(String appName) {
    return '$appName 종료';
  }

  @override
  String get updateLinuxInstallTitle => '설치를 준비했습니다';

  @override
  String updateLinuxInstallBody(String appName) {
    return '$appName 을(를) 종료하고 설치합니다. 설치가 끝나면 자동으로 다시 시작됩니다.';
  }

  @override
  String get updateQuitAndInstall => '종료하고 설치';

  @override
  String get updateBusyTitle => '지금은 업데이트할 수 없습니다';

  @override
  String get updateBusyBody => '작업이 진행 중입니다. 끝난 뒤에 다시 시도해 주세요.';

  @override
  String captureHotkeyHint(String keys) {
    return '단축키 $keys';
  }

  @override
  String get capturePermissionTitle => '화면 기록 권한이 필요합니다';

  @override
  String get capturePermissionBody => '시스템 설정에서 Snapdock을 허용한 뒤 앱을 다시 시작하세요.';

  @override
  String get capturePermissionOpen => '설정 열기';

  @override
  String get thumbCopy => '복사';

  @override
  String get thumbCopied => '복사됨';

  @override
  String get thumbReadText => '글씨읽기(OCR)';

  @override
  String get thumbCopyText => '읽은 글씨 복사';

  @override
  String get thumbShowText => '읽은 글씨 보기';

  @override
  String get textReading => '글자를 읽는 중…';

  @override
  String get textCopied => '글자를 복사했어요';

  @override
  String get textDetails => '자세히';

  @override
  String get textDetailsTitle => '읽은 글씨';

  @override
  String get textNotFound => '글자를 찾지 못했어요';

  @override
  String get textKoreanMissing => 'Windows 설정의 언어에서 한국어를 추가하세요';

  @override
  String get textFailed => '글자를 읽지 못했어요';

  @override
  String get thumbRemove => '삭제';

  @override
  String get thumbSaved => '저장됨';

  @override
  String get dockShrinkTooltip => '독으로 줄이기';

  @override
  String get dockExpandTooltip => '창으로 펼치기';

  @override
  String get dockSizeTooltip => '썸네일 크기';

  @override
  String get dockCaptureTooltip => '캡처';

  @override
  String get dockClearTooltip => '모두 지우기';

  @override
  String get thumbSave => '저장';

  @override
  String get openPicturesFolder => '사진 폴더 열기';

  @override
  String get openMoviesFolder => '동영상 폴더 열기';

  @override
  String get openFolderTooltip => '저장 폴더 열기';

  @override
  String get settingsTooltip => '설정';

  @override
  String get settingsTitle => '설정';

  @override
  String get settingsSectionDisplay => '화면';

  @override
  String get settingsSectionLanguage => '언어';

  @override
  String get settingsBrightness => '테마';

  @override
  String get settingsPalette => '색 구성';

  @override
  String get settingsPaletteSaturn => '새턴';

  @override
  String get settingsPaletteTeal => '틸';

  @override
  String get settingsPaletteAmber => '앰버';

  @override
  String get settingsPaletteRose => '로즈';

  @override
  String get settingsPaletteSlate => '슬레이트';

  @override
  String get settingsPaletteHighContrast => '고대비';

  @override
  String get settingsFontSize => '글자 크기';

  @override
  String get fontScaleSmall => '작게';

  @override
  String get fontScaleNormal => '보통';

  @override
  String get fontScaleLarge => '크게';

  @override
  String get settingsLanguage => '언어';

  @override
  String get settingsRecordingSection => '녹화';

  @override
  String get settingsRecordingLength => '최대 녹화 시간';

  @override
  String settingsSecondsValue(int seconds) {
    return '$seconds초';
  }

  @override
  String get settingsGifNote => 'GIF는 길수록 용량이 커집니다.';

  @override
  String get settingsFoldersSection => '저장 위치';

  @override
  String get settingsMetadataSection => '스크린샷 정보';

  @override
  String get settingsEmbedMetadata => 'PNG에 촬영 정보 넣기';

  @override
  String get settingsEmbedMetadataNote =>
      '캡처한 시각, Snapdock 버전, OS 버전, 캡처 종류를 PNG 파일 안에 적어 둡니다. 위치와 창 제목은 넣지 않습니다. 파일로 저장하거나 끌어서 붙여넣을 때 함께 나갑니다.';

  @override
  String get settingsImageFolder => '이미지 (PNG, GIF)';

  @override
  String get settingsVideoFolder => '영상 (MP4)';

  @override
  String get settingsImageFolderDefault => '기본 · 사진 폴더의 Snapdock';

  @override
  String get settingsVideoFolderDefault => '기본 · 동영상 폴더의 Snapdock';

  @override
  String get settingsChooseFolder => '폴더 선택';

  @override
  String get settingsResetFolder => '기본값';

  @override
  String get settingsHideInTray => '닫으면 트레이로 숨기기';

  @override
  String get settingsHideInTrayNote =>
      '창을 닫아도 앱이 계속 실행되어 단축키로 캡처할 수 있습니다. 시작 프로그램으로 켜면 창 없이 시작합니다.';

  @override
  String get trayOpenWindow => '창 열기';

  @override
  String get trayOpenDock => '독 열기';

  @override
  String get trayCapture => '캡처 시작';

  @override
  String get trayHide => '트레이로 숨기기';

  @override
  String get trayQuit => '종료';

  @override
  String get settingsShortcutsSection => '단축키';

  @override
  String get settingsShortcutCapture => '캡처 시작';

  @override
  String get settingsShortcutDock => '독 모드 전환';

  @override
  String get settingsShortcutDockNote =>
      '트레이에 숨어 있으면 독으로 꺼내고, 창이 보이면 독과 일반 창을 번갈아 바꿉니다. 단축키는 다른 앱을 쓰는 중에도 동작합니다.';

  @override
  String get settingsGeneralSection => '일반';

  @override
  String get settingsLaunchAtStartup => '컴퓨터를 켤 때 자동으로 시작';

  @override
  String get settingsLaunchAtStartupFailed => '시작 프로그램 설정을 바꾸지 못했습니다.';

  @override
  String get dockCollapseTooltip => '접기';

  @override
  String get clearAllButton => '모두 지우기';

  @override
  String get clearAllTitle => '캡처를 모두 지울까요?';

  @override
  String get clearAllBody => '독과 목록에서만 지워지고, 저장해 둔 파일은 그대로 남습니다.';

  @override
  String get clearAllConfirm => '모두 지우기';

  @override
  String get commonCancel => '취소';

  @override
  String get shapeRect => '사각형';

  @override
  String get shapeCircle => '원형';

  @override
  String get shapeWindow => '창';

  @override
  String get homeDockIntro =>
      '독으로 줄이면 창이 항상 위에 뜨는\n작은 막대가 되어 캡처가 쌓입니다.\n썸네일을 누르면 복사되고,\n다른 앱으로 끌어다 놓을 수도 있습니다.';

  @override
  String get thumbEdit => '편집…';

  @override
  String get thumbRevert => '원본으로 되돌리기';

  @override
  String get editorTitle => '편집';

  @override
  String get editorDone => '완료';

  @override
  String get editorBack => '뒤로';

  @override
  String get editorUndo => '실행 취소';

  @override
  String get editorRedo => '다시 실행';

  @override
  String get editorRotateLeft => '왼쪽으로 회전';

  @override
  String get editorRotateRight => '오른쪽으로 회전';

  @override
  String get editorFlipHorizontal => '좌우 반전';

  @override
  String get editorFlipVertical => '상하 반전';

  @override
  String get editorDiscardTitle => '변경을 버릴까요?';

  @override
  String get editorDiscardBody => '완료하지 않은 편집 내용이 사라집니다.';

  @override
  String get editorDiscardConfirm => '버리기';

  @override
  String get settingsCopyOnDone => '편집을 완료하면 클립보드에 복사';

  @override
  String get editorToolSelect => '선택';

  @override
  String get editorToolRect => '사각형';

  @override
  String get editorToolEllipse => '원';

  @override
  String get editorToolArrow => '화살표';

  @override
  String get editorToolLine => '직선';

  @override
  String get editorToolPen => '펜';

  @override
  String get editorStrokeWidth => '굵기';

  @override
  String get editorWidthThin => '얇게';

  @override
  String get editorWidthMedium => '보통';

  @override
  String get editorWidthThick => '굵게';

  @override
  String get editorFill => '채우기';

  @override
  String get editorFillNone => '없음';

  @override
  String get editorFillTranslucent => '반투명';

  @override
  String get editorFillSolid => '채움';

  @override
  String get colorRed => '빨강';

  @override
  String get colorOrange => '주황';

  @override
  String get colorYellow => '노랑';

  @override
  String get colorGreen => '초록';

  @override
  String get colorBlue => '파랑';

  @override
  String get colorPurple => '보라';

  @override
  String get colorBlack => '검정';

  @override
  String get colorWhite => '흰색';

  @override
  String get colorCustom => '고른 색';

  @override
  String get editorPickColor => '다른 색…';

  @override
  String get colorDialogTitle => '색 고르기';

  @override
  String get colorHue => '색상';

  @override
  String get colorSaturation => '채도';

  @override
  String get colorBrightness => '밝기';

  @override
  String get colorHex => '색 코드';

  @override
  String get commonOk => '확인';

  @override
  String get editorToolCrop => '자르기';

  @override
  String get editorResize => '크기 조절';

  @override
  String get editorCropApply => '적용';

  @override
  String get editorCropHint => '영역을 끌어 고르세요 · Enter 적용 · Esc 취소';

  @override
  String get resizeWidth => '너비';

  @override
  String get resizeHeight => '높이';

  @override
  String get resizeLockAspect => '비율 유지';

  @override
  String get resizeError => '1에서 10000 사이의 숫자를 넣으세요';

  @override
  String resizeBase(int width, int height) {
    return '100% = $width × $height';
  }

  @override
  String get editorZoomIn => '확대';

  @override
  String get editorZoomOut => '축소';

  @override
  String get editorZoomActual => '실제 크기(100%)';

  @override
  String get editorZoomFit => '맞춤';

  @override
  String get editorZoomFitTooltip => '화면에 맞추기';

  @override
  String get thumbPlay => '재생';

  @override
  String get playerVideo => '영상';

  @override
  String get playerPlay => '재생';

  @override
  String get playerPause => '일시정지';

  @override
  String get playerPrevFrame => '이전 프레임';

  @override
  String get playerNextFrame => '다음 프레임';

  @override
  String get playerLoop => '반복 재생';

  @override
  String get playerOpenFailed => '열 수 없습니다. 이 PC에서 재생할 수 없는 파일일 수 있습니다.';

  @override
  String get playerSpeed => '재생 속도';

  @override
  String get editorToolHighlighter => '형광펜';

  @override
  String get editorToolNumber => '번호';

  @override
  String get editorSize => '크기';

  @override
  String get editorSizeSmall => '작게';

  @override
  String get editorSizeLarge => '크게';

  @override
  String get editorToolText => '텍스트';

  @override
  String get editorBackground => '배경';

  @override
  String get editorFind => '글자 찾기';

  @override
  String get editorFindHint => '찾을 글자';

  @override
  String editorFindCount(int count) {
    return '$count곳';
  }

  @override
  String get editorFindNone => '맞는 곳이 없어요';

  @override
  String get editorFindClose => '찾기 닫기';

  @override
  String get editorToolMosaic => '모자이크';

  @override
  String get editorToolBlur => '흐리게';

  @override
  String get editorStrength => '강도';

  @override
  String get editorStrengthLow => '약하게';

  @override
  String get editorStrengthHigh => '강하게';

  @override
  String get editorAddCopy => '사본으로 추가';

  @override
  String get playerFrameToImage => '이 장면을 이미지로';

  @override
  String get playerFrameAdded => '이미지로 추가했어요';

  @override
  String get playerFrameFailed => '이 장면을 뽑지 못했어요';
}
