// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for English (`en`).
class AppLocalizationsEn extends AppLocalizations {
  AppLocalizationsEn([String locale = 'en']) : super(locale);

  @override
  String get aboutTooltip => 'About';

  @override
  String aboutVersion(String version, String build) {
    return 'Version $version (build $build)';
  }

  @override
  String get aboutOpenSourceLicenses => 'Open Source Licenses';

  @override
  String get aboutRepository => 'GitHub';

  @override
  String get commonClose => 'Close';

  @override
  String aboutMenuItem(String appName) {
    return 'About $appName';
  }

  @override
  String get themeSystem => 'Follow System';

  @override
  String get themeLight => 'Light';

  @override
  String get themeDark => 'Dark';

  @override
  String get languageSystem => 'System / 시스템 설정 따르기';

  @override
  String get languageSystemShort => 'System';

  @override
  String get aboutTagline =>
      'Screenshots and 10-second clips, docked within reach';

  @override
  String get aboutDescription =>
      'Capture a region, a circle, or a window, or record up to 10 seconds as GIF or MP4. Every capture lands in an always-on-top dock of small thumbnails you can copy or drag out.';

  @override
  String get homeEmptyTitle => 'Take your first capture';

  @override
  String get homeEmptyAction => 'Capture';

  @override
  String get updateCheckMenuItem => 'Check for Updates';

  @override
  String get updateChecking => 'Checking for updates…';

  @override
  String get updateAvailableTitle => 'A new version is available';

  @override
  String updateAvailableBody(String appName, String current, String latest) {
    return '$appName $latest is available. You have $current.';
  }

  @override
  String get updateReleaseNotes => 'What\'s new';

  @override
  String updateMoreChanges(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'and $count more',
      one: 'and 1 more',
    );
    return '$_temp0';
  }

  @override
  String get updateViewReleaseNotes => 'Release notes';

  @override
  String get updateNow => 'Update now';

  @override
  String get updateLater => 'Later';

  @override
  String get updateSkipVersion => 'Skip this version';

  @override
  String get updateDownloading => 'Downloading…';

  @override
  String get updateVerifying => 'Verifying the file…';

  @override
  String updateDownloadProgress(String received, String total) {
    return '$received / $total';
  }

  @override
  String get updateCancel => 'Cancel';

  @override
  String get updateFailedTitle => 'Couldn\'t update';

  @override
  String get updateCheckFailedTitle => 'Couldn\'t check for updates';

  @override
  String get updateErrorNetwork =>
      'Couldn\'t reach the update server. Check your internet connection and try again.';

  @override
  String get updateErrorChecksum =>
      'The downloaded file didn\'t pass verification, so it was not installed. Please try again later.';

  @override
  String get updateErrorInstall => 'Couldn\'t start the installation.';

  @override
  String get updateErrorGeneric =>
      'The update server sent an unexpected response. Please try again later.';

  @override
  String get updateUpToDateTitle => 'You\'re up to date';

  @override
  String updateUpToDateBody(String version) {
    return 'You\'re using version $version.';
  }

  @override
  String get updateUnavailableTitle => 'Install it manually';

  @override
  String updateUnavailableBody(String latest) {
    return 'Version $latest is available, but the app can\'t install it automatically. Please download it from the release page.';
  }

  @override
  String get updateOpenReleasePage => 'Open release page';

  @override
  String get updateBrowserDownloadTitle => 'Downloading in your browser';

  @override
  String updateBrowserDownloadBody(String appName) {
    return 'Your browser is downloading the new version. Open the DMG and drag $appName to the Applications folder. If it\'s running, quit it first and replace the old copy.';
  }

  @override
  String get updateMacosOpenedTitle => 'The installer window is open';

  @override
  String updateMacosOpenedBody(String appName) {
    return 'In the window that opened, drag $appName to the Applications folder. If it\'s running, quit it first and replace the old copy.';
  }

  @override
  String get updateWindowsInstallTitle => 'The installer is open';

  @override
  String updateWindowsInstallBody(String appName) {
    return '$appName must quit before it can be updated. Follow the installer\'s instructions.';
  }

  @override
  String updateQuitApp(String appName) {
    return 'Quit $appName';
  }

  @override
  String get updateLinuxInstallTitle => 'Ready to install';

  @override
  String updateLinuxInstallBody(String appName) {
    return '$appName will quit and install the update, then start again automatically.';
  }

  @override
  String get updateQuitAndInstall => 'Quit and install';

  @override
  String get updateBusyTitle => 'Can\'t update right now';

  @override
  String get updateBusyBody =>
      'A task is in progress. Please try again when it has finished.';

  @override
  String captureHotkeyHint(String keys) {
    return 'Shortcut $keys';
  }

  @override
  String get capturePermissionTitle => 'Screen recording permission needed';

  @override
  String get capturePermissionBody =>
      'Allow Snapdock in System Settings, then restart the app.';

  @override
  String get capturePermissionOpen => 'Open settings';

  @override
  String get thumbCopy => 'Copy';

  @override
  String get thumbCopied => 'Copied';

  @override
  String get thumbReadText => 'Read text (OCR)';

  @override
  String get thumbCopyText => 'Copy the read text';

  @override
  String get thumbShowText => 'View the read text';

  @override
  String get textReading => 'Reading text…';

  @override
  String get textCopied => 'Text copied';

  @override
  String get textDetails => 'Details';

  @override
  String get textDetailsTitle => 'Text from the image';

  @override
  String get textNotFound => 'No text found';

  @override
  String get textKoreanMissing => 'Add Korean in Windows language settings';

  @override
  String get textFailed => 'Couldn\'t read the text';

  @override
  String get thumbRemove => 'Remove';

  @override
  String get thumbSaved => 'Saved';

  @override
  String get dockShrinkTooltip => 'Shrink to dock';

  @override
  String get dockExpandTooltip => 'Expand to window';

  @override
  String get dockSizeTooltip => 'Thumbnail size';

  @override
  String get dockCaptureTooltip => 'Capture';

  @override
  String get dockClearTooltip => 'Clear all';

  @override
  String get thumbSave => 'Save';

  @override
  String get openPicturesFolder => 'Open Pictures folder';

  @override
  String get openMoviesFolder => 'Open Movies folder';

  @override
  String get openFolderTooltip => 'Open save folder';

  @override
  String get settingsTooltip => 'Settings';

  @override
  String get settingsTitle => 'Settings';

  @override
  String get settingsSectionDisplay => 'Display';

  @override
  String get settingsSectionLanguage => 'Language';

  @override
  String get settingsBrightness => 'Theme';

  @override
  String get settingsPalette => 'Color theme';

  @override
  String get settingsPaletteSaturn => 'Saturn';

  @override
  String get settingsPaletteTeal => 'Teal';

  @override
  String get settingsPaletteAmber => 'Amber';

  @override
  String get settingsPaletteRose => 'Rose';

  @override
  String get settingsPaletteSlate => 'Slate';

  @override
  String get settingsPaletteHighContrast => 'High contrast';

  @override
  String get settingsFontSize => 'Text size';

  @override
  String get fontScaleSmall => 'Small';

  @override
  String get fontScaleNormal => 'Normal';

  @override
  String get fontScaleLarge => 'Large';

  @override
  String get settingsLanguage => 'Language';

  @override
  String get settingsRecordingSection => 'Recording';

  @override
  String get settingsRecordingLength => 'Maximum recording length';

  @override
  String settingsSecondsValue(int seconds) {
    return '$seconds s';
  }

  @override
  String get settingsGifNote => 'Longer GIFs make larger files.';

  @override
  String get settingsFoldersSection => 'Save locations';

  @override
  String get settingsMetadataSection => 'Screenshot info';

  @override
  String get settingsEmbedMetadata => 'Embed capture info in PNG';

  @override
  String get settingsEmbedMetadataNote =>
      'Writes the capture time, Snapdock version, OS version and capture type into the PNG file. Location and window titles are never included. It goes along when you save the file or drag it into another app.';

  @override
  String get settingsImageFolder => 'Images (PNG, GIF)';

  @override
  String get settingsVideoFolder => 'Videos (MP4)';

  @override
  String get settingsImageFolderDefault => 'Default · Snapdock in Pictures';

  @override
  String get settingsVideoFolderDefault => 'Default · Snapdock in Movies';

  @override
  String get settingsChooseFolder => 'Choose folder';

  @override
  String get settingsResetFolder => 'Default';

  @override
  String get settingsHideInTray => 'Hide in tray when closed';

  @override
  String get settingsHideInTrayNote =>
      'Closing the window keeps Snapdock running so the shortcuts still work. When it starts at login, it starts without a window.';

  @override
  String get trayOpenWindow => 'Open window';

  @override
  String get trayOpenDock => 'Open dock';

  @override
  String get trayCapture => 'Start capture';

  @override
  String get trayHide => 'Hide in tray';

  @override
  String get trayQuit => 'Quit';

  @override
  String get settingsShortcutsSection => 'Shortcuts';

  @override
  String get settingsShortcutCapture => 'Start capture';

  @override
  String get settingsShortcutDock => 'Switch dock mode';

  @override
  String get settingsShortcutDockNote =>
      'If Snapdock is hidden in the tray, this brings it up as the dock; if it is visible, it switches between the dock and the regular window. Shortcuts work while you use other apps.';

  @override
  String get settingsGeneralSection => 'General';

  @override
  String get settingsLaunchAtStartup => 'Start when I sign in';

  @override
  String get settingsLaunchAtStartupFailed =>
      'Couldn\'t change the startup setting.';

  @override
  String get dockCollapseTooltip => 'Collapse';

  @override
  String get clearAllButton => 'Clear all';

  @override
  String get clearAllTitle => 'Clear all captures?';

  @override
  String get clearAllBody =>
      'They are removed from the dock only. Files you saved stay where they are.';

  @override
  String get clearAllConfirm => 'Clear all';

  @override
  String get commonCancel => 'Cancel';

  @override
  String get shapeRect => 'Rectangle';

  @override
  String get shapeCircle => 'Circle';

  @override
  String get shapeWindow => 'Window';

  @override
  String get homeDockIntro =>
      'Shrink to the dock and Snapdock becomes a small bar that stays on top of your windows and collects your captures. Click a thumbnail to copy it, or drag it into any app.';

  @override
  String get thumbEdit => 'Edit…';

  @override
  String get thumbRevert => 'Revert to original';

  @override
  String get editorTitle => 'Edit';

  @override
  String get editorDone => 'Done';

  @override
  String get editorBack => 'Back';

  @override
  String get editorUndo => 'Undo';

  @override
  String get editorRedo => 'Redo';

  @override
  String get editorRotateLeft => 'Rotate left';

  @override
  String get editorRotateRight => 'Rotate right';

  @override
  String get editorFlipHorizontal => 'Flip horizontally';

  @override
  String get editorFlipVertical => 'Flip vertically';

  @override
  String get editorDiscardTitle => 'Discard changes?';

  @override
  String get editorDiscardBody => 'Edits you haven\'t finished will be lost.';

  @override
  String get editorDiscardConfirm => 'Discard';

  @override
  String get settingsCopyOnDone => 'Copy to clipboard when you finish editing';

  @override
  String get editorToolSelect => 'Select';

  @override
  String get editorToolRect => 'Rectangle';

  @override
  String get editorToolEllipse => 'Ellipse';

  @override
  String get editorToolArrow => 'Arrow';

  @override
  String get editorToolLine => 'Line';

  @override
  String get editorToolPen => 'Pen';

  @override
  String get editorStrokeWidth => 'Width';

  @override
  String get editorWidthThin => 'Thin';

  @override
  String get editorWidthMedium => 'Medium';

  @override
  String get editorWidthThick => 'Thick';

  @override
  String get editorFill => 'Fill';

  @override
  String get editorFillNone => 'None';

  @override
  String get editorFillTranslucent => 'Tint';

  @override
  String get editorFillSolid => 'Solid';

  @override
  String get colorRed => 'Red';

  @override
  String get colorOrange => 'Orange';

  @override
  String get colorYellow => 'Yellow';

  @override
  String get colorGreen => 'Green';

  @override
  String get colorBlue => 'Blue';

  @override
  String get colorPurple => 'Purple';

  @override
  String get colorBlack => 'Black';

  @override
  String get colorWhite => 'White';

  @override
  String get colorCustom => 'Custom color';

  @override
  String get editorPickColor => 'Other color…';

  @override
  String get colorDialogTitle => 'Pick a color';

  @override
  String get colorHue => 'Hue';

  @override
  String get colorSaturation => 'Saturation';

  @override
  String get colorBrightness => 'Brightness';

  @override
  String get colorHex => 'Hex code';

  @override
  String get commonOk => 'OK';

  @override
  String get editorToolCrop => 'Crop';

  @override
  String get editorResize => 'Resize';

  @override
  String get editorCropApply => 'Apply';

  @override
  String get editorCropHint =>
      'Drag to choose an area · Enter applies · Esc cancels';

  @override
  String get resizeWidth => 'Width';

  @override
  String get resizeHeight => 'Height';

  @override
  String get resizeLockAspect => 'Keep proportions';

  @override
  String get resizeError => 'Enter a number from 1 to 10000';

  @override
  String resizeBase(int width, int height) {
    return '100% = $width × $height';
  }

  @override
  String get editorZoomIn => 'Zoom in';

  @override
  String get editorZoomOut => 'Zoom out';

  @override
  String get editorZoomActual => 'Actual size (100%)';

  @override
  String get editorZoomFit => 'Fit';

  @override
  String get editorZoomFitTooltip => 'Fit to window';

  @override
  String get thumbPlay => 'Play';

  @override
  String get playerVideo => 'Video';

  @override
  String get playerPlay => 'Play';

  @override
  String get playerPause => 'Pause';

  @override
  String get playerPrevFrame => 'Previous frame';

  @override
  String get playerNextFrame => 'Next frame';

  @override
  String get playerLoop => 'Loop';

  @override
  String get playerOpenFailed =>
      'Couldn\'t open it. This PC may not be able to play the file.';

  @override
  String get playerSpeed => 'Playback speed';

  @override
  String get editorToolHighlighter => 'Highlighter';

  @override
  String get editorToolNumber => 'Number';

  @override
  String get editorSize => 'Size';

  @override
  String get editorSizeSmall => 'Small';

  @override
  String get editorSizeLarge => 'Large';

  @override
  String get editorToolText => 'Text';

  @override
  String get editorBackground => 'Background';

  @override
  String get editorFind => 'Find text';

  @override
  String get editorFindHint => 'Text to find';

  @override
  String editorFindCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count matches',
      one: '1 match',
    );
    return '$_temp0';
  }

  @override
  String get editorFindNone => 'No matches';

  @override
  String get editorFindClose => 'Close find';

  @override
  String get editorToolMosaic => 'Pixelate';

  @override
  String get editorToolBlur => 'Blur';

  @override
  String get editorStrength => 'Strength';

  @override
  String get editorStrengthLow => 'Light';

  @override
  String get editorStrengthHigh => 'Strong';

  @override
  String get editorAddCopy => 'Add as copy';

  @override
  String get playerFrameToImage => 'Frame as image';

  @override
  String get playerFrameAdded => 'Added as an image';

  @override
  String get playerFrameFailed => 'Couldn\'t grab this frame';
}
