import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:intl/intl.dart' as intl;

import 'app_localizations_en.dart';
import 'app_localizations_ko.dart';

// ignore_for_file: type=lint

/// Callers can lookup localized strings with an instance of AppLocalizations
/// returned by `AppLocalizations.of(context)`.
///
/// Applications need to include `AppLocalizations.delegate()` in their app's
/// `localizationDelegates` list, and the locales they support in the app's
/// `supportedLocales` list. For example:
///
/// ```dart
/// import 'l10n/app_localizations.dart';
///
/// return MaterialApp(
///   localizationsDelegates: AppLocalizations.localizationsDelegates,
///   supportedLocales: AppLocalizations.supportedLocales,
///   home: MyApplicationHome(),
/// );
/// ```
///
/// ## Update pubspec.yaml
///
/// Please make sure to update your pubspec.yaml to include the following
/// packages:
///
/// ```yaml
/// dependencies:
///   # Internationalization support.
///   flutter_localizations:
///     sdk: flutter
///   intl: any # Use the pinned version from flutter_localizations
///
///   # Rest of dependencies
/// ```
///
/// ## iOS Applications
///
/// iOS applications define key application metadata, including supported
/// locales, in an Info.plist file that is built into the application bundle.
/// To configure the locales supported by your app, you’ll need to edit this
/// file.
///
/// First, open your project’s ios/Runner.xcworkspace Xcode workspace file.
/// Then, in the Project Navigator, open the Info.plist file under the Runner
/// project’s Runner folder.
///
/// Next, select the Information Property List item, select Add Item from the
/// Editor menu, then select Localizations from the pop-up menu.
///
/// Select and expand the newly-created Localizations item then, for each
/// locale your application supports, add a new item and select the locale
/// you wish to add from the pop-up menu in the Value field. This list should
/// be consistent with the languages listed in the AppLocalizations.supportedLocales
/// property.
abstract class AppLocalizations {
  AppLocalizations(String locale)
    : localeName = intl.Intl.canonicalizedLocale(locale.toString());

  final String localeName;

  static AppLocalizations of(BuildContext context) {
    return Localizations.of<AppLocalizations>(context, AppLocalizations)!;
  }

  static const LocalizationsDelegate<AppLocalizations> delegate =
      _AppLocalizationsDelegate();

  /// A list of this localizations delegate along with the default localizations
  /// delegates.
  ///
  /// Returns a list of localizations delegates containing this delegate along with
  /// GlobalMaterialLocalizations.delegates.
  ///
  /// Additional delegates can be added by appending to this list in
  /// MaterialApp. This list does not have to be used at all if a custom list
  /// of delegates is preferred or required.
  static const List<LocalizationsDelegate<dynamic>> localizationsDelegates =
      <LocalizationsDelegate<dynamic>>[
        delegate,
        ...GlobalMaterialLocalizations.delegates,
      ];

  /// A list of this localizations delegate's supported locales.
  static const List<Locale> supportedLocales = <Locale>[
    Locale('en'),
    Locale('ko'),
  ];

  /// No description provided for @aboutTooltip.
  ///
  /// In ko, this message translates to:
  /// **'정보'**
  String get aboutTooltip;

  /// No description provided for @aboutVersion.
  ///
  /// In ko, this message translates to:
  /// **'버전 {version} (빌드 {build})'**
  String aboutVersion(String version, String build);

  /// No description provided for @aboutOpenSourceLicenses.
  ///
  /// In ko, this message translates to:
  /// **'오픈소스 라이선스'**
  String get aboutOpenSourceLicenses;

  /// No description provided for @aboutRepository.
  ///
  /// In ko, this message translates to:
  /// **'GitHub'**
  String get aboutRepository;

  /// No description provided for @commonClose.
  ///
  /// In ko, this message translates to:
  /// **'닫기'**
  String get commonClose;

  /// No description provided for @aboutMenuItem.
  ///
  /// In ko, this message translates to:
  /// **'{appName} 정보'**
  String aboutMenuItem(String appName);

  /// No description provided for @themeSystem.
  ///
  /// In ko, this message translates to:
  /// **'시스템'**
  String get themeSystem;

  /// No description provided for @themeLight.
  ///
  /// In ko, this message translates to:
  /// **'라이트'**
  String get themeLight;

  /// No description provided for @themeDark.
  ///
  /// In ko, this message translates to:
  /// **'다크'**
  String get themeDark;

  /// No description provided for @languageSystem.
  ///
  /// In ko, this message translates to:
  /// **'시스템 설정 따르기 / System'**
  String get languageSystem;

  /// No description provided for @languageSystemShort.
  ///
  /// In ko, this message translates to:
  /// **'시스템'**
  String get languageSystemShort;

  /// No description provided for @aboutTagline.
  ///
  /// In ko, this message translates to:
  /// **'스크린샷과 10초 영상, 독에 담아 바로 꺼내 쓰기'**
  String get aboutTagline;

  /// No description provided for @aboutDescription.
  ///
  /// In ko, this message translates to:
  /// **'사각형, 원형, 창 단위로 스크린샷을 찍고 최대 10초까지 GIF나 MP4로 녹화합니다. 캡처는 항상 위에 떠 있는 작은 썸네일 독에 쌓여 복사하거나 끌어다 쓸 수 있습니다.'**
  String get aboutDescription;

  /// No description provided for @homeEmptyTitle.
  ///
  /// In ko, this message translates to:
  /// **'첫 캡처를 찍어 보세요'**
  String get homeEmptyTitle;

  /// No description provided for @homeEmptyAction.
  ///
  /// In ko, this message translates to:
  /// **'캡처'**
  String get homeEmptyAction;

  /// No description provided for @updateCheckMenuItem.
  ///
  /// In ko, this message translates to:
  /// **'업데이트 확인'**
  String get updateCheckMenuItem;

  /// No description provided for @updateChecking.
  ///
  /// In ko, this message translates to:
  /// **'업데이트를 확인하는 중…'**
  String get updateChecking;

  /// No description provided for @updateAvailableTitle.
  ///
  /// In ko, this message translates to:
  /// **'새 버전이 있습니다'**
  String get updateAvailableTitle;

  /// No description provided for @updateAvailableBody.
  ///
  /// In ko, this message translates to:
  /// **'{appName} {latest} 버전이 나왔습니다. (현재 {current})'**
  String updateAvailableBody(String appName, String current, String latest);

  /// No description provided for @updateReleaseNotes.
  ///
  /// In ko, this message translates to:
  /// **'변경 내용'**
  String get updateReleaseNotes;

  /// 업데이트 알림의 변경 항목 아래. 개수 제한으로 뺀 항목이 있을 때.
  ///
  /// In ko, this message translates to:
  /// **'외 {count}건'**
  String updateMoreChanges(int count);

  /// No description provided for @updateViewReleaseNotes.
  ///
  /// In ko, this message translates to:
  /// **'릴리스 노트 보기'**
  String get updateViewReleaseNotes;

  /// No description provided for @updateNow.
  ///
  /// In ko, this message translates to:
  /// **'지금 업데이트'**
  String get updateNow;

  /// No description provided for @updateLater.
  ///
  /// In ko, this message translates to:
  /// **'나중에'**
  String get updateLater;

  /// No description provided for @updateSkipVersion.
  ///
  /// In ko, this message translates to:
  /// **'이 버전 건너뛰기'**
  String get updateSkipVersion;

  /// No description provided for @updateDownloading.
  ///
  /// In ko, this message translates to:
  /// **'내려받는 중…'**
  String get updateDownloading;

  /// No description provided for @updateVerifying.
  ///
  /// In ko, this message translates to:
  /// **'파일을 확인하는 중…'**
  String get updateVerifying;

  /// No description provided for @updateDownloadProgress.
  ///
  /// In ko, this message translates to:
  /// **'{received} / {total}'**
  String updateDownloadProgress(String received, String total);

  /// No description provided for @updateCancel.
  ///
  /// In ko, this message translates to:
  /// **'취소'**
  String get updateCancel;

  /// No description provided for @updateFailedTitle.
  ///
  /// In ko, this message translates to:
  /// **'업데이트하지 못했습니다'**
  String get updateFailedTitle;

  /// No description provided for @updateCheckFailedTitle.
  ///
  /// In ko, this message translates to:
  /// **'업데이트를 확인하지 못했습니다'**
  String get updateCheckFailedTitle;

  /// No description provided for @updateErrorNetwork.
  ///
  /// In ko, this message translates to:
  /// **'업데이트 서버에 연결하지 못했습니다. 인터넷 연결을 확인한 뒤 다시 시도해 주세요.'**
  String get updateErrorNetwork;

  /// No description provided for @updateErrorChecksum.
  ///
  /// In ko, this message translates to:
  /// **'내려받은 파일이 올바르지 않아 설치하지 않았습니다. 잠시 뒤에 다시 시도해 주세요.'**
  String get updateErrorChecksum;

  /// No description provided for @updateErrorInstall.
  ///
  /// In ko, this message translates to:
  /// **'설치를 시작하지 못했습니다.'**
  String get updateErrorInstall;

  /// No description provided for @updateErrorGeneric.
  ///
  /// In ko, this message translates to:
  /// **'업데이트 서버에서 예상하지 못한 응답을 받았습니다. 잠시 뒤에 다시 시도해 주세요.'**
  String get updateErrorGeneric;

  /// No description provided for @updateUpToDateTitle.
  ///
  /// In ko, this message translates to:
  /// **'최신 버전입니다'**
  String get updateUpToDateTitle;

  /// No description provided for @updateUpToDateBody.
  ///
  /// In ko, this message translates to:
  /// **'{version} 버전을 사용 중입니다.'**
  String updateUpToDateBody(String version);

  /// No description provided for @updateUnavailableTitle.
  ///
  /// In ko, this message translates to:
  /// **'직접 설치해 주세요'**
  String get updateUnavailableTitle;

  /// No description provided for @updateUnavailableBody.
  ///
  /// In ko, this message translates to:
  /// **'{latest} 버전이 있지만 앱에서 자동으로 설치할 수 없습니다. 릴리스 페이지에서 받아 주세요.'**
  String updateUnavailableBody(String latest);

  /// No description provided for @updateOpenReleasePage.
  ///
  /// In ko, this message translates to:
  /// **'릴리스 페이지 열기'**
  String get updateOpenReleasePage;

  /// No description provided for @updateBrowserDownloadTitle.
  ///
  /// In ko, this message translates to:
  /// **'브라우저에서 내려받습니다'**
  String get updateBrowserDownloadTitle;

  /// No description provided for @updateBrowserDownloadBody.
  ///
  /// In ko, this message translates to:
  /// **'브라우저가 새 버전 내려받기를 시작합니다. 받은 DMG를 열어 {appName} 을(를) Applications 폴더로 끌어다 놓아 주세요. 실행 중이면 종료한 뒤 덮어쓰세요.'**
  String updateBrowserDownloadBody(String appName);

  /// No description provided for @updateMacosOpenedTitle.
  ///
  /// In ko, this message translates to:
  /// **'설치 창이 열렸습니다'**
  String get updateMacosOpenedTitle;

  /// No description provided for @updateMacosOpenedBody.
  ///
  /// In ko, this message translates to:
  /// **'열린 창에서 {appName} 을(를) Applications 폴더로 끌어다 놓아 주세요. 실행 중이면 종료한 뒤 덮어쓰세요.'**
  String updateMacosOpenedBody(String appName);

  /// No description provided for @updateWindowsInstallTitle.
  ///
  /// In ko, this message translates to:
  /// **'설치 프로그램을 열었습니다'**
  String get updateWindowsInstallTitle;

  /// No description provided for @updateWindowsInstallBody.
  ///
  /// In ko, this message translates to:
  /// **'설치하려면 {appName} 을(를) 종료해야 합니다. 설치 프로그램의 안내를 따라 주세요.'**
  String updateWindowsInstallBody(String appName);

  /// No description provided for @updateQuitApp.
  ///
  /// In ko, this message translates to:
  /// **'{appName} 종료'**
  String updateQuitApp(String appName);

  /// No description provided for @updateLinuxInstallTitle.
  ///
  /// In ko, this message translates to:
  /// **'설치를 준비했습니다'**
  String get updateLinuxInstallTitle;

  /// No description provided for @updateLinuxInstallBody.
  ///
  /// In ko, this message translates to:
  /// **'{appName} 을(를) 종료하고 설치합니다. 설치가 끝나면 자동으로 다시 시작됩니다.'**
  String updateLinuxInstallBody(String appName);

  /// No description provided for @updateQuitAndInstall.
  ///
  /// In ko, this message translates to:
  /// **'종료하고 설치'**
  String get updateQuitAndInstall;

  /// No description provided for @updateBusyTitle.
  ///
  /// In ko, this message translates to:
  /// **'지금은 업데이트할 수 없습니다'**
  String get updateBusyTitle;

  /// No description provided for @updateBusyBody.
  ///
  /// In ko, this message translates to:
  /// **'작업이 진행 중입니다. 끝난 뒤에 다시 시도해 주세요.'**
  String get updateBusyBody;

  /// No description provided for @captureHotkeyHint.
  ///
  /// In ko, this message translates to:
  /// **'단축키 {keys}'**
  String captureHotkeyHint(String keys);

  /// No description provided for @capturePermissionTitle.
  ///
  /// In ko, this message translates to:
  /// **'화면 기록 권한이 필요합니다'**
  String get capturePermissionTitle;

  /// No description provided for @capturePermissionBody.
  ///
  /// In ko, this message translates to:
  /// **'시스템 설정에서 Snapdock을 허용한 뒤 앱을 다시 시작하세요.'**
  String get capturePermissionBody;

  /// No description provided for @capturePermissionOpen.
  ///
  /// In ko, this message translates to:
  /// **'설정 열기'**
  String get capturePermissionOpen;

  /// No description provided for @thumbCopy.
  ///
  /// In ko, this message translates to:
  /// **'복사'**
  String get thumbCopy;

  /// No description provided for @thumbCopied.
  ///
  /// In ko, this message translates to:
  /// **'복사됨'**
  String get thumbCopied;

  /// No description provided for @thumbReadText.
  ///
  /// In ko, this message translates to:
  /// **'글씨읽기(OCR)'**
  String get thumbReadText;

  /// No description provided for @thumbCopyText.
  ///
  /// In ko, this message translates to:
  /// **'읽은 글씨 복사'**
  String get thumbCopyText;

  /// No description provided for @thumbShowText.
  ///
  /// In ko, this message translates to:
  /// **'읽은 글씨 보기'**
  String get thumbShowText;

  /// No description provided for @textReading.
  ///
  /// In ko, this message translates to:
  /// **'글자를 읽는 중…'**
  String get textReading;

  /// No description provided for @textCopied.
  ///
  /// In ko, this message translates to:
  /// **'글자를 복사했어요'**
  String get textCopied;

  /// No description provided for @textDetails.
  ///
  /// In ko, this message translates to:
  /// **'자세히'**
  String get textDetails;

  /// No description provided for @textDetailsTitle.
  ///
  /// In ko, this message translates to:
  /// **'읽은 글씨'**
  String get textDetailsTitle;

  /// No description provided for @textNotFound.
  ///
  /// In ko, this message translates to:
  /// **'글자를 찾지 못했어요'**
  String get textNotFound;

  /// No description provided for @textKoreanMissing.
  ///
  /// In ko, this message translates to:
  /// **'Windows 설정의 언어에서 한국어를 추가하세요'**
  String get textKoreanMissing;

  /// No description provided for @textFailed.
  ///
  /// In ko, this message translates to:
  /// **'글자를 읽지 못했어요'**
  String get textFailed;

  /// No description provided for @thumbRemove.
  ///
  /// In ko, this message translates to:
  /// **'삭제'**
  String get thumbRemove;

  /// No description provided for @thumbSaved.
  ///
  /// In ko, this message translates to:
  /// **'저장됨'**
  String get thumbSaved;

  /// No description provided for @dockShrinkTooltip.
  ///
  /// In ko, this message translates to:
  /// **'독으로 줄이기'**
  String get dockShrinkTooltip;

  /// No description provided for @dockExpandTooltip.
  ///
  /// In ko, this message translates to:
  /// **'창으로 펼치기'**
  String get dockExpandTooltip;

  /// No description provided for @dockSizeTooltip.
  ///
  /// In ko, this message translates to:
  /// **'썸네일 크기'**
  String get dockSizeTooltip;

  /// No description provided for @dockCaptureTooltip.
  ///
  /// In ko, this message translates to:
  /// **'캡처'**
  String get dockCaptureTooltip;

  /// No description provided for @dockClearTooltip.
  ///
  /// In ko, this message translates to:
  /// **'모두 지우기'**
  String get dockClearTooltip;

  /// No description provided for @thumbSave.
  ///
  /// In ko, this message translates to:
  /// **'저장'**
  String get thumbSave;

  /// No description provided for @openPicturesFolder.
  ///
  /// In ko, this message translates to:
  /// **'사진 폴더 열기'**
  String get openPicturesFolder;

  /// No description provided for @openMoviesFolder.
  ///
  /// In ko, this message translates to:
  /// **'동영상 폴더 열기'**
  String get openMoviesFolder;

  /// No description provided for @openFolderTooltip.
  ///
  /// In ko, this message translates to:
  /// **'저장 폴더 열기'**
  String get openFolderTooltip;

  /// No description provided for @settingsTooltip.
  ///
  /// In ko, this message translates to:
  /// **'설정'**
  String get settingsTooltip;

  /// No description provided for @settingsTitle.
  ///
  /// In ko, this message translates to:
  /// **'설정'**
  String get settingsTitle;

  /// No description provided for @settingsSectionDisplay.
  ///
  /// In ko, this message translates to:
  /// **'화면'**
  String get settingsSectionDisplay;

  /// No description provided for @settingsSectionLanguage.
  ///
  /// In ko, this message translates to:
  /// **'언어'**
  String get settingsSectionLanguage;

  /// No description provided for @settingsBrightness.
  ///
  /// In ko, this message translates to:
  /// **'테마'**
  String get settingsBrightness;

  /// No description provided for @settingsPalette.
  ///
  /// In ko, this message translates to:
  /// **'색 구성'**
  String get settingsPalette;

  /// No description provided for @settingsPaletteSaturn.
  ///
  /// In ko, this message translates to:
  /// **'새턴'**
  String get settingsPaletteSaturn;

  /// No description provided for @settingsPaletteTeal.
  ///
  /// In ko, this message translates to:
  /// **'틸'**
  String get settingsPaletteTeal;

  /// No description provided for @settingsPaletteAmber.
  ///
  /// In ko, this message translates to:
  /// **'앰버'**
  String get settingsPaletteAmber;

  /// No description provided for @settingsPaletteRose.
  ///
  /// In ko, this message translates to:
  /// **'로즈'**
  String get settingsPaletteRose;

  /// No description provided for @settingsPaletteSlate.
  ///
  /// In ko, this message translates to:
  /// **'슬레이트'**
  String get settingsPaletteSlate;

  /// No description provided for @settingsPaletteHighContrast.
  ///
  /// In ko, this message translates to:
  /// **'고대비'**
  String get settingsPaletteHighContrast;

  /// No description provided for @settingsFontSize.
  ///
  /// In ko, this message translates to:
  /// **'글자 크기'**
  String get settingsFontSize;

  /// No description provided for @fontScaleSmall.
  ///
  /// In ko, this message translates to:
  /// **'작게'**
  String get fontScaleSmall;

  /// No description provided for @fontScaleNormal.
  ///
  /// In ko, this message translates to:
  /// **'보통'**
  String get fontScaleNormal;

  /// No description provided for @fontScaleLarge.
  ///
  /// In ko, this message translates to:
  /// **'크게'**
  String get fontScaleLarge;

  /// No description provided for @settingsLanguage.
  ///
  /// In ko, this message translates to:
  /// **'언어'**
  String get settingsLanguage;

  /// No description provided for @settingsRecordingSection.
  ///
  /// In ko, this message translates to:
  /// **'녹화'**
  String get settingsRecordingSection;

  /// No description provided for @settingsRecordingLength.
  ///
  /// In ko, this message translates to:
  /// **'최대 녹화 시간'**
  String get settingsRecordingLength;

  /// No description provided for @settingsSecondsValue.
  ///
  /// In ko, this message translates to:
  /// **'{seconds}초'**
  String settingsSecondsValue(int seconds);

  /// No description provided for @settingsGifNote.
  ///
  /// In ko, this message translates to:
  /// **'GIF는 길수록 용량이 커집니다.'**
  String get settingsGifNote;

  /// No description provided for @settingsFoldersSection.
  ///
  /// In ko, this message translates to:
  /// **'저장 위치'**
  String get settingsFoldersSection;

  /// No description provided for @settingsMetadataSection.
  ///
  /// In ko, this message translates to:
  /// **'스크린샷 정보'**
  String get settingsMetadataSection;

  /// No description provided for @settingsEmbedMetadata.
  ///
  /// In ko, this message translates to:
  /// **'PNG에 촬영 정보 넣기'**
  String get settingsEmbedMetadata;

  /// No description provided for @settingsEmbedMetadataNote.
  ///
  /// In ko, this message translates to:
  /// **'캡처한 시각, Snapdock 버전, OS 버전, 캡처 종류를 PNG 파일 안에 적어 둡니다. 위치와 창 제목은 넣지 않습니다. 파일로 저장하거나 끌어서 붙여넣을 때 함께 나갑니다.'**
  String get settingsEmbedMetadataNote;

  /// No description provided for @settingsImageFolder.
  ///
  /// In ko, this message translates to:
  /// **'이미지 (PNG, GIF)'**
  String get settingsImageFolder;

  /// No description provided for @settingsVideoFolder.
  ///
  /// In ko, this message translates to:
  /// **'영상 (MP4)'**
  String get settingsVideoFolder;

  /// No description provided for @settingsImageFolderDefault.
  ///
  /// In ko, this message translates to:
  /// **'기본 · 사진 폴더의 Snapdock'**
  String get settingsImageFolderDefault;

  /// No description provided for @settingsVideoFolderDefault.
  ///
  /// In ko, this message translates to:
  /// **'기본 · 동영상 폴더의 Snapdock'**
  String get settingsVideoFolderDefault;

  /// No description provided for @settingsChooseFolder.
  ///
  /// In ko, this message translates to:
  /// **'폴더 선택'**
  String get settingsChooseFolder;

  /// No description provided for @settingsResetFolder.
  ///
  /// In ko, this message translates to:
  /// **'기본값'**
  String get settingsResetFolder;

  /// No description provided for @settingsHideInTray.
  ///
  /// In ko, this message translates to:
  /// **'닫으면 트레이로 숨기기'**
  String get settingsHideInTray;

  /// No description provided for @settingsHideInTrayNote.
  ///
  /// In ko, this message translates to:
  /// **'창을 닫아도 앱이 계속 실행되어 단축키로 캡처할 수 있습니다. 시작 프로그램으로 켜면 창 없이 시작합니다.'**
  String get settingsHideInTrayNote;

  /// No description provided for @trayOpenWindow.
  ///
  /// In ko, this message translates to:
  /// **'창 열기'**
  String get trayOpenWindow;

  /// No description provided for @trayOpenDock.
  ///
  /// In ko, this message translates to:
  /// **'독 열기'**
  String get trayOpenDock;

  /// No description provided for @trayCapture.
  ///
  /// In ko, this message translates to:
  /// **'캡처 시작'**
  String get trayCapture;

  /// No description provided for @trayHide.
  ///
  /// In ko, this message translates to:
  /// **'트레이로 숨기기'**
  String get trayHide;

  /// No description provided for @trayQuit.
  ///
  /// In ko, this message translates to:
  /// **'종료'**
  String get trayQuit;

  /// No description provided for @settingsShortcutsSection.
  ///
  /// In ko, this message translates to:
  /// **'단축키'**
  String get settingsShortcutsSection;

  /// No description provided for @settingsShortcutCapture.
  ///
  /// In ko, this message translates to:
  /// **'캡처 시작'**
  String get settingsShortcutCapture;

  /// No description provided for @settingsShortcutDock.
  ///
  /// In ko, this message translates to:
  /// **'독 모드 전환'**
  String get settingsShortcutDock;

  /// No description provided for @settingsShortcutDockNote.
  ///
  /// In ko, this message translates to:
  /// **'트레이에 숨어 있으면 독으로 꺼내고, 창이 보이면 독과 일반 창을 번갈아 바꿉니다. 단축키는 다른 앱을 쓰는 중에도 동작합니다.'**
  String get settingsShortcutDockNote;

  /// No description provided for @settingsGeneralSection.
  ///
  /// In ko, this message translates to:
  /// **'일반'**
  String get settingsGeneralSection;

  /// No description provided for @settingsLaunchAtStartup.
  ///
  /// In ko, this message translates to:
  /// **'컴퓨터를 켤 때 자동으로 시작'**
  String get settingsLaunchAtStartup;

  /// No description provided for @settingsLaunchAtStartupFailed.
  ///
  /// In ko, this message translates to:
  /// **'시작 프로그램 설정을 바꾸지 못했습니다.'**
  String get settingsLaunchAtStartupFailed;

  /// No description provided for @dockCollapseTooltip.
  ///
  /// In ko, this message translates to:
  /// **'접기'**
  String get dockCollapseTooltip;

  /// No description provided for @clearAllButton.
  ///
  /// In ko, this message translates to:
  /// **'모두 지우기'**
  String get clearAllButton;

  /// No description provided for @clearAllTitle.
  ///
  /// In ko, this message translates to:
  /// **'캡처를 모두 지울까요?'**
  String get clearAllTitle;

  /// No description provided for @clearAllBody.
  ///
  /// In ko, this message translates to:
  /// **'독과 목록에서만 지워지고, 저장해 둔 파일은 그대로 남습니다.'**
  String get clearAllBody;

  /// No description provided for @clearAllConfirm.
  ///
  /// In ko, this message translates to:
  /// **'모두 지우기'**
  String get clearAllConfirm;

  /// No description provided for @commonCancel.
  ///
  /// In ko, this message translates to:
  /// **'취소'**
  String get commonCancel;

  /// No description provided for @shapeRect.
  ///
  /// In ko, this message translates to:
  /// **'사각형'**
  String get shapeRect;

  /// No description provided for @shapeCircle.
  ///
  /// In ko, this message translates to:
  /// **'원형'**
  String get shapeCircle;

  /// No description provided for @shapeWindow.
  ///
  /// In ko, this message translates to:
  /// **'창'**
  String get shapeWindow;

  /// No description provided for @homeDockIntro.
  ///
  /// In ko, this message translates to:
  /// **'독으로 줄이면 창이 항상 위에 뜨는\n작은 막대가 되어 캡처가 쌓입니다.\n썸네일을 누르면 복사되고,\n다른 앱으로 끌어다 놓을 수도 있습니다.'**
  String get homeDockIntro;

  /// No description provided for @thumbEdit.
  ///
  /// In ko, this message translates to:
  /// **'편집…'**
  String get thumbEdit;

  /// No description provided for @thumbRevert.
  ///
  /// In ko, this message translates to:
  /// **'원본으로 되돌리기'**
  String get thumbRevert;

  /// No description provided for @editorTitle.
  ///
  /// In ko, this message translates to:
  /// **'편집'**
  String get editorTitle;

  /// No description provided for @editorDone.
  ///
  /// In ko, this message translates to:
  /// **'완료'**
  String get editorDone;

  /// No description provided for @editorBack.
  ///
  /// In ko, this message translates to:
  /// **'뒤로'**
  String get editorBack;

  /// No description provided for @editorUndo.
  ///
  /// In ko, this message translates to:
  /// **'실행 취소'**
  String get editorUndo;

  /// No description provided for @editorRedo.
  ///
  /// In ko, this message translates to:
  /// **'다시 실행'**
  String get editorRedo;

  /// No description provided for @editorRotateLeft.
  ///
  /// In ko, this message translates to:
  /// **'왼쪽으로 회전'**
  String get editorRotateLeft;

  /// No description provided for @editorRotateRight.
  ///
  /// In ko, this message translates to:
  /// **'오른쪽으로 회전'**
  String get editorRotateRight;

  /// No description provided for @editorFlipHorizontal.
  ///
  /// In ko, this message translates to:
  /// **'좌우 반전'**
  String get editorFlipHorizontal;

  /// No description provided for @editorFlipVertical.
  ///
  /// In ko, this message translates to:
  /// **'상하 반전'**
  String get editorFlipVertical;

  /// No description provided for @editorDiscardTitle.
  ///
  /// In ko, this message translates to:
  /// **'변경을 버릴까요?'**
  String get editorDiscardTitle;

  /// No description provided for @editorDiscardBody.
  ///
  /// In ko, this message translates to:
  /// **'완료하지 않은 편집 내용이 사라집니다.'**
  String get editorDiscardBody;

  /// No description provided for @editorDiscardConfirm.
  ///
  /// In ko, this message translates to:
  /// **'버리기'**
  String get editorDiscardConfirm;

  /// No description provided for @settingsCopyOnDone.
  ///
  /// In ko, this message translates to:
  /// **'편집을 완료하면 클립보드에 복사'**
  String get settingsCopyOnDone;

  /// No description provided for @editorToolSelect.
  ///
  /// In ko, this message translates to:
  /// **'선택'**
  String get editorToolSelect;

  /// No description provided for @editorToolRect.
  ///
  /// In ko, this message translates to:
  /// **'사각형'**
  String get editorToolRect;

  /// No description provided for @editorToolEllipse.
  ///
  /// In ko, this message translates to:
  /// **'원'**
  String get editorToolEllipse;

  /// No description provided for @editorToolArrow.
  ///
  /// In ko, this message translates to:
  /// **'화살표'**
  String get editorToolArrow;

  /// No description provided for @editorToolLine.
  ///
  /// In ko, this message translates to:
  /// **'직선'**
  String get editorToolLine;

  /// No description provided for @editorToolPen.
  ///
  /// In ko, this message translates to:
  /// **'펜'**
  String get editorToolPen;

  /// No description provided for @editorStrokeWidth.
  ///
  /// In ko, this message translates to:
  /// **'굵기'**
  String get editorStrokeWidth;

  /// No description provided for @editorWidthThin.
  ///
  /// In ko, this message translates to:
  /// **'얇게'**
  String get editorWidthThin;

  /// No description provided for @editorWidthMedium.
  ///
  /// In ko, this message translates to:
  /// **'보통'**
  String get editorWidthMedium;

  /// No description provided for @editorWidthThick.
  ///
  /// In ko, this message translates to:
  /// **'굵게'**
  String get editorWidthThick;

  /// No description provided for @editorFill.
  ///
  /// In ko, this message translates to:
  /// **'채우기'**
  String get editorFill;

  /// No description provided for @editorFillNone.
  ///
  /// In ko, this message translates to:
  /// **'없음'**
  String get editorFillNone;

  /// No description provided for @editorFillTranslucent.
  ///
  /// In ko, this message translates to:
  /// **'반투명'**
  String get editorFillTranslucent;

  /// No description provided for @editorFillSolid.
  ///
  /// In ko, this message translates to:
  /// **'채움'**
  String get editorFillSolid;

  /// No description provided for @colorRed.
  ///
  /// In ko, this message translates to:
  /// **'빨강'**
  String get colorRed;

  /// No description provided for @colorOrange.
  ///
  /// In ko, this message translates to:
  /// **'주황'**
  String get colorOrange;

  /// No description provided for @colorYellow.
  ///
  /// In ko, this message translates to:
  /// **'노랑'**
  String get colorYellow;

  /// No description provided for @colorGreen.
  ///
  /// In ko, this message translates to:
  /// **'초록'**
  String get colorGreen;

  /// No description provided for @colorBlue.
  ///
  /// In ko, this message translates to:
  /// **'파랑'**
  String get colorBlue;

  /// No description provided for @colorPurple.
  ///
  /// In ko, this message translates to:
  /// **'보라'**
  String get colorPurple;

  /// No description provided for @colorBlack.
  ///
  /// In ko, this message translates to:
  /// **'검정'**
  String get colorBlack;

  /// No description provided for @colorWhite.
  ///
  /// In ko, this message translates to:
  /// **'흰색'**
  String get colorWhite;

  /// No description provided for @colorCustom.
  ///
  /// In ko, this message translates to:
  /// **'고른 색'**
  String get colorCustom;

  /// No description provided for @editorPickColor.
  ///
  /// In ko, this message translates to:
  /// **'다른 색…'**
  String get editorPickColor;

  /// No description provided for @colorDialogTitle.
  ///
  /// In ko, this message translates to:
  /// **'색 고르기'**
  String get colorDialogTitle;

  /// No description provided for @colorHue.
  ///
  /// In ko, this message translates to:
  /// **'색상'**
  String get colorHue;

  /// No description provided for @colorSaturation.
  ///
  /// In ko, this message translates to:
  /// **'채도'**
  String get colorSaturation;

  /// No description provided for @colorBrightness.
  ///
  /// In ko, this message translates to:
  /// **'밝기'**
  String get colorBrightness;

  /// No description provided for @colorHex.
  ///
  /// In ko, this message translates to:
  /// **'색 코드'**
  String get colorHex;

  /// No description provided for @commonOk.
  ///
  /// In ko, this message translates to:
  /// **'확인'**
  String get commonOk;

  /// No description provided for @editorToolCrop.
  ///
  /// In ko, this message translates to:
  /// **'자르기'**
  String get editorToolCrop;

  /// No description provided for @editorResize.
  ///
  /// In ko, this message translates to:
  /// **'크기 조절'**
  String get editorResize;

  /// No description provided for @editorCropApply.
  ///
  /// In ko, this message translates to:
  /// **'적용'**
  String get editorCropApply;

  /// No description provided for @editorCropHint.
  ///
  /// In ko, this message translates to:
  /// **'영역을 끌어 고르세요 · Enter 적용 · Esc 취소'**
  String get editorCropHint;

  /// No description provided for @resizeWidth.
  ///
  /// In ko, this message translates to:
  /// **'너비'**
  String get resizeWidth;

  /// No description provided for @resizeHeight.
  ///
  /// In ko, this message translates to:
  /// **'높이'**
  String get resizeHeight;

  /// No description provided for @resizeLockAspect.
  ///
  /// In ko, this message translates to:
  /// **'비율 유지'**
  String get resizeLockAspect;

  /// No description provided for @resizeError.
  ///
  /// In ko, this message translates to:
  /// **'1에서 10000 사이의 숫자를 넣으세요'**
  String get resizeError;

  /// No description provided for @resizeBase.
  ///
  /// In ko, this message translates to:
  /// **'100% = {width} × {height}'**
  String resizeBase(int width, int height);

  /// No description provided for @editorZoomIn.
  ///
  /// In ko, this message translates to:
  /// **'확대'**
  String get editorZoomIn;

  /// No description provided for @editorZoomOut.
  ///
  /// In ko, this message translates to:
  /// **'축소'**
  String get editorZoomOut;

  /// No description provided for @editorZoomActual.
  ///
  /// In ko, this message translates to:
  /// **'실제 크기(100%)'**
  String get editorZoomActual;

  /// No description provided for @editorZoomFit.
  ///
  /// In ko, this message translates to:
  /// **'맞춤'**
  String get editorZoomFit;

  /// No description provided for @editorZoomFitTooltip.
  ///
  /// In ko, this message translates to:
  /// **'화면에 맞추기'**
  String get editorZoomFitTooltip;

  /// No description provided for @thumbPlay.
  ///
  /// In ko, this message translates to:
  /// **'재생'**
  String get thumbPlay;

  /// No description provided for @playerVideo.
  ///
  /// In ko, this message translates to:
  /// **'영상'**
  String get playerVideo;

  /// No description provided for @playerPlay.
  ///
  /// In ko, this message translates to:
  /// **'재생'**
  String get playerPlay;

  /// No description provided for @playerPause.
  ///
  /// In ko, this message translates to:
  /// **'일시정지'**
  String get playerPause;

  /// No description provided for @playerPrevFrame.
  ///
  /// In ko, this message translates to:
  /// **'이전 프레임'**
  String get playerPrevFrame;

  /// No description provided for @playerNextFrame.
  ///
  /// In ko, this message translates to:
  /// **'다음 프레임'**
  String get playerNextFrame;

  /// No description provided for @playerLoop.
  ///
  /// In ko, this message translates to:
  /// **'반복 재생'**
  String get playerLoop;

  /// No description provided for @playerOpenFailed.
  ///
  /// In ko, this message translates to:
  /// **'열 수 없습니다. 이 PC에서 재생할 수 없는 파일일 수 있습니다.'**
  String get playerOpenFailed;

  /// No description provided for @playerSpeed.
  ///
  /// In ko, this message translates to:
  /// **'재생 속도'**
  String get playerSpeed;

  /// No description provided for @editorToolHighlighter.
  ///
  /// In ko, this message translates to:
  /// **'형광펜'**
  String get editorToolHighlighter;

  /// No description provided for @editorToolNumber.
  ///
  /// In ko, this message translates to:
  /// **'번호'**
  String get editorToolNumber;

  /// No description provided for @editorSize.
  ///
  /// In ko, this message translates to:
  /// **'크기'**
  String get editorSize;

  /// No description provided for @editorSizeSmall.
  ///
  /// In ko, this message translates to:
  /// **'작게'**
  String get editorSizeSmall;

  /// No description provided for @editorSizeLarge.
  ///
  /// In ko, this message translates to:
  /// **'크게'**
  String get editorSizeLarge;

  /// No description provided for @editorToolText.
  ///
  /// In ko, this message translates to:
  /// **'텍스트'**
  String get editorToolText;

  /// No description provided for @editorBackground.
  ///
  /// In ko, this message translates to:
  /// **'배경'**
  String get editorBackground;

  /// No description provided for @editorFind.
  ///
  /// In ko, this message translates to:
  /// **'글자 찾기'**
  String get editorFind;

  /// No description provided for @editorFindHint.
  ///
  /// In ko, this message translates to:
  /// **'찾을 글자'**
  String get editorFindHint;

  /// No description provided for @editorFindCount.
  ///
  /// In ko, this message translates to:
  /// **'{count}곳'**
  String editorFindCount(int count);

  /// No description provided for @editorFindNone.
  ///
  /// In ko, this message translates to:
  /// **'맞는 곳이 없어요'**
  String get editorFindNone;

  /// No description provided for @editorFindClose.
  ///
  /// In ko, this message translates to:
  /// **'찾기 닫기'**
  String get editorFindClose;

  /// No description provided for @editorToolMosaic.
  ///
  /// In ko, this message translates to:
  /// **'모자이크'**
  String get editorToolMosaic;

  /// No description provided for @editorToolBlur.
  ///
  /// In ko, this message translates to:
  /// **'흐리게'**
  String get editorToolBlur;

  /// No description provided for @editorStrength.
  ///
  /// In ko, this message translates to:
  /// **'강도'**
  String get editorStrength;

  /// No description provided for @editorStrengthLow.
  ///
  /// In ko, this message translates to:
  /// **'약하게'**
  String get editorStrengthLow;

  /// No description provided for @editorStrengthHigh.
  ///
  /// In ko, this message translates to:
  /// **'강하게'**
  String get editorStrengthHigh;

  /// No description provided for @editorAddCopy.
  ///
  /// In ko, this message translates to:
  /// **'사본으로 추가'**
  String get editorAddCopy;

  /// No description provided for @playerFrameToImage.
  ///
  /// In ko, this message translates to:
  /// **'이 장면을 이미지로'**
  String get playerFrameToImage;

  /// No description provided for @playerFrameAdded.
  ///
  /// In ko, this message translates to:
  /// **'이미지로 추가했어요'**
  String get playerFrameAdded;

  /// No description provided for @playerFrameFailed.
  ///
  /// In ko, this message translates to:
  /// **'이 장면을 뽑지 못했어요'**
  String get playerFrameFailed;
}

class _AppLocalizationsDelegate
    extends LocalizationsDelegate<AppLocalizations> {
  const _AppLocalizationsDelegate();

  @override
  Future<AppLocalizations> load(Locale locale) {
    return SynchronousFuture<AppLocalizations>(lookupAppLocalizations(locale));
  }

  @override
  bool isSupported(Locale locale) =>
      <String>['en', 'ko'].contains(locale.languageCode);

  @override
  bool shouldReload(_AppLocalizationsDelegate old) => false;
}

AppLocalizations lookupAppLocalizations(Locale locale) {
  // Lookup logic when only language code is specified.
  switch (locale.languageCode) {
    case 'en':
      return AppLocalizationsEn();
    case 'ko':
      return AppLocalizationsKo();
  }

  throw FlutterError(
    'AppLocalizations.delegate failed to load unsupported locale "$locale". This is likely '
    'an issue with the localizations generation tool. Please file an issue '
    'on GitHub with a reproducible sample app and the gen-l10n configuration '
    'that was used.',
  );
}
