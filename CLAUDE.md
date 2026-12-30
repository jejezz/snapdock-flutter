# Snapdock

conventions-v1 — jejezz/application-release-templates (`conventions/README.md` step 10)

- 아이콘은 검은 정사각형 카드 + 흰 캡처 프레임 + 오른쪽 아래 고양이 발자국 도장(트레이 아이콘은 `generate_tray_icons.py`가 따로 만든다)이다(2026-12-18, 규약 icons.md의 "도장 방식"). `python3 tool/icon/make_snapdock_icon.py`가 만든다. 판은 크림색 단색, Windows·Linux는 판 없이 모양만. 도장은 모든 앱이 같은 크기(마스터 1024px에서 388px)다. 손으로 고치지 않는다. `generate_icons.py`는 공통 파일 사본이라 건드리지 않는다. 고양이 원본·`cat.json`은 쓰지 않는다.

## 무엇을 하는 앱인가

스크린샷과 최대 10초 화면 녹화(GIF, MP4)를 찍고, 결과를 항상 위에 떠 있는 작은 썸네일 독에 모아 두는 데스크톱 캡처 앱. macOS와 Windows를 지원한다(Flutter).

## 기능 범위

- 스크린샷: 클립보드 복사, 선택한 창, 사각형·원형 영역(원형은 바깥이 투명한 PNG).
- 녹화: 영역·창·화면 전체, 최대 10초(상수 하나로 둔다), GIF 또는 MP4. 앱 단위 녹화는 1차 범위 밖.
- 캡처는 항목마다 따로 저장한다. 독 썸네일을 클릭하면 복사, 끌면 다른 앱에 붙여넣기, 우클릭 메뉴에서 저장·삭제.
- 독은 항상 위, 접으면 알약 모양. 썸네일 크기는 S 32px, M 44px(기본), L 64px.
- 독과 녹화 알약은 캡처 대상에서 제외한다(화면에 찍히면 안 된다).

## GUI 결정 사항

- 선택 오버레이: 바깥 45% 어둡게, 흰색 1.5px 테두리, 앵커 8개(10px 흰색 사각형, 파란 테두리), 크기 배지는 선택 영역 왼쪽 위(`300 × 150`), 툴바는 선택 영역 아래.
- 원형 모드의 앵커는 바깥 사각형 기준.
- 툴바 순서: 사각형, 원형, 창 선택 | 영상, GIF | 복사, 저장, 닫기.
- 종류별 썸네일 색: 사진 파랑, 영상 보라, GIF 초록, 영상·GIF는 모서리 배지.
- 캡처 순간 영역이 0.15초 번쩍이고 썸네일이 독으로 들어간다. 복사 완료는 썸네일에 체크.

## 구현 메모

- 캡처·녹화는 플랫폼 네이티브 코드로 한다. macOS는 ScreenCaptureKit. 스크린샷 API(`SCScreenshotManager`)가 14부터라서 배포 대상을 macOS 14.0으로 올렸다, Windows는 Windows.Graphics.Capture. Flutter 쪽은 MethodChannel로 호출한다.
- macOS는 "화면 기록" 권한이 필요하다. 디버그 빌드는 `.dev` 번들 ID를 써서 릴리스와 권한을 공유하지 않는다.
- 영역 선택 오버레이는 전체 화면 투명 네이티브 창으로 만든다.

## UI 아이콘

- 앱 안 아이콘은 모두 **Phosphor Duotone**(application-release-templates `conventions/icons.md`). `lib/theme/app_icons.dart`의 `AppIcon(AppIcons.…)`만 쓰고 `Icons.…`는 쓰지 않는다.
- 규약의 `phosphor_flutter`(2.1.0)는 `IconData`를 상속해 지금 Flutter에서 컴파일되지 않는다. 패키지 대신 그 글꼴(`assets/fonts/phosphor_duotone.ttf`)과 라이선스(`assets/licenses/phosphor.txt`)를 넣었다.
- 네이티브 캡처 오버레이의 툴바 아이콘(GDI, SF Symbols), 앱 아이콘, 트레이 아이콘은 해당하지 않는다.
- Windows에서 화면을 확인했다(2026-12-01).

## Windows

개발은 Windows에서 이어진다. 네이티브 캡처(채널 `art.zoomon.snapdock/capture`)를 `windows/runner/capture_*.cpp`, `screen_recorder.cpp`에 구현했다(멀티 모니터를 뺀 모든 기능을 Windows에서 확인함). 해야 할 일, 채널 규격, 확인 목록은 [`docs/WINDOWS.md`](docs/WINDOWS.md)에 있다.

- **Windows는 기본으로 Impeller를 끈다(Skia).** 환경변수 `DAYLIGHT_IMPELLER=1`(또는 `true`/`on`/`yes`)이면 켠다. 모든 Daylight 앱이 같은 변수를 쓴다(`windows/runner/main.cpp`, `set_impeller_switch`).
- **Windows 독 ↔ 창 전환은 창을 숨겼다가 새 화면이 그려진 뒤 보여 준다**(`_HomeScreenState._switchMode`, jacksbean-flutter와 같은 방식). 중간 모습이 보여 깜박이던 것을 막는다.

## 구현 현황

- 되는 것(macOS): 전역 단축키 ⌥⇧S → 마우스가 있는 디스플레이를 얼린 화면 위에서 영역 선택(8개 앵커, 이동, 크기 배지, 사각형/원형 전환) → 복사 또는 저장(~/Pictures/Snapdock) → 독에 항목 추가. 독 모드는 항상 위 작은 창이며 썸네일 클릭 시 복사, 올리면 ✕, 우클릭 메뉴, S/M/L 크기 순환.
- 창 선택(마우스 아래 창을 강조하고 클릭하면 가려진 부분까지 그 창만 캡처)과 화면 전체(툴바 단추)도 된다.
- 영상·GIF 녹화(macOS): 영역이나 창을 고른 뒤 툴바의 영상/GIF 단추. 최대 길이는 설정에서 3~60초(기본 10초, `CaptureConfig.maxRecordingSeconds`, `ScreenRecorder.swift`), 화면 위쪽 알약에 카운트다운과 정지 단추, 단축키를 한 번 더 눌러도 멈춘다. MP4는 H.264, GIF는 15fps로 녹화한 MP4를 10fps·가로 720px 이하로 변환한다. 파일은 임시 폴더에 두고 저장하면 저장 폴더로 복사한다.
- 글씨읽기(OCR): 영역이나 창을 고른 뒤 툴바의 "글씨읽기(OCR)", 또는 사진 썸네일의 우클릭 메뉴. OS 내장 인식기(macOS Vision, Windows.Media.Ocr)로 읽어 클립보드에 복사하고, 그림과 글을 한 항목으로 남긴다(`CaptureItem.text`, 편집하면 비운다). 펼친 창은 그림 밑에 글 두 줄과 복사 단추, 독은 모서리의 T 배지와 설명 줄로 보여 준다. 글 전체는 `lib/viewer/copied_text_view.dart`(읽기 전용). 클립보드 텍스트를 자동으로 모으지는 않는다(이유와 규격은 [`docs/OCR.md`](docs/OCR.md)).
- 펼친 창 앱 바의 맨 왼쪽 단추가 "독으로 줄이기"이고(독 모드가 가장 쓸모 있어서), 캡처가 0개인 첫 화면에는 독 모드를 소개하는 짧은 설명과 같은 이름의 단추가 있다.
- 펼친 창의 목록 위쪽 오른쪽에 "모두 지우기" 단추가 있다(확인 창을 한 번 거친다. 독과 목록에서만 지워지고 사용자 폴더에 저장한 파일은 그대로).
- 설정 창(앱 바의 톱니, 정보 아이콘 바로 왼쪽): 왼쪽 구역 목록 + 오른쪽 내용(application-release-templates `conventions/settings.md`). 화면(테마·색 구성 6종·글자 크기 `text_scale`)과 언어는 앱 바 팝업이 아니라 이 창에서 고른다(`AppSettings`, 키 `theme_mode`·`theme_palette`·`text_scale`·`app_locale`). 앱 고유 구역: 일반, 단축키, 녹화 길이, 이미지(PNG·GIF) 저장 폴더, 영상(MP4) 저장 폴더, 스크린샷 정보. `lib/settings/capture_settings.dart`가 shared_preferences에 저장하고 시작할 때와 바뀔 때마다 채널 `configure`로 네이티브에 보낸다. 폴더가 비어 있으면 기본값 ~/Pictures/Snapdock, ~/Movies/Snapdock.
- 독 완성도(macOS에서 확인 완료): 썸네일을 창 밖으로 끌면 OS 드래그로 넘어가 PNG/MP4/GIF 파일이 나간다(flutter_drag_out v0.5.0). 캡처는 앱 지원 폴더 `captures/`에 파일로 두고 `index.json`에 적어 앱을 다시 켜도 돌아온다(최대 30개, 넘치면 오래된 것부터). 독은 접어서 알약(손잡이·카메라·개수)으로 둘 수 있고 접힘 상태도 기억한다. 캡처 순간 영역이 0.16초 번쩍이고 썸네일은 커지며 들어온다.
- 아직 없는 것: 썸네일이 캡처 영역에서 독으로 날아가는 효과(지금은 독 안에서 커지며 나타나기만 한다), 단축키 설정, Windows 멀티 모니터 확인(`docs/WINDOWS.md`).
- 편집기의 글자 찾기(⌘F / Ctrl+F): 이미지 속 글자를 찾아 자리를 화면에 상자로 보여 준다(결과에는 들어가지 않는다)(`lib/editor/editor_find.dart`, [`docs/EDITOR.md`](docs/EDITOR.md)).
- 이미지 편집기([`docs/EDITOR.md`](docs/EDITOR.md)): 캡처 툴바의 편집 단추, 썸네일 두 번 클릭·우클릭 메뉴로 연다. 90° 회전·좌우·상하 반전, 실행 취소, 저장 없이 Ctrl+C(⌘C) 복사, 완료(설정에 따라 클립보드에도 복사), 원본으로 되돌리기. 사각형·원·화살표·직선·펜·형광펜·번호 스티커·텍스트·모자이크·흐리게를 그리고 다시 고를 수 있다(도형은 원본 좌표로 `index.json`에 저장). "사본으로 추가"는 원본 항목을 두고 편집 결과를 새 항목으로 더한다. 자르기, 크기 조절, 확대·축소(`editor_viewport.dart`)도 된다. 같은 창을 바꿔 쓰고 닫으면 독·목록·트레이 중 들어온 곳으로 돌아간다(`lib/editor/`, `_HomeScreenState._openEditor`). Windows에서 확인했다(모자이크·흐리게·사본으로 추가는 확인 전). macOS는 아직 빌드하지 않았다.
- 플레이어(4-1, 4-2, `lib/player/`): GIF와 MP4를 두 번 클릭·▶·우클릭 "재생"으로 연다. 편집기와 같은 창 전환(`_HomeScreenState._open`, `ViewerContent`). GIF는 직접 풀고(`gif_playback.dart`), MP4는 `video_player`(Windows는 `video_player_win`, Media Foundation)로 재생한다(`video_playback.dart`). 재생 속도(0.5×·1×·2×)도 된다. "이 장면을 이미지로"는 지금 장면을 원본 크기 PNG 항목으로 더한다(GIF는 Dart, MP4는 채널 `frameAt`: Windows `capture_frame.cpp`, macOS `AVAssetImageGenerator`). 이 기능은 Windows 실기 확인 전이다. Windows에서 확인했다. macOS는 아직 빌드하지 않았다.
- 네이티브: `macos/Runner/CaptureOverlay.swift`(오버레이), `CaptureChannel.swift`(채널). Flutter: `lib/capture/`, `lib/dock/`.

- 독 모드: 마지막에 독으로 끝내면 독으로 시작하고 썸네일 크기(S/M/L)도 기억한다(shared_preferences). 독은 항상 커서가 있는 모니터의 위쪽 가운데(여백 12px)에서 시작하고, 썸네일이 늘면 가로 가운데를 지키며 자란다.

## README 스크린샷과 데모

- 스크린샷(`docs/screenshots/home.png`, `detail.png`)은 격리한 앱 사본에 가짜 캡처를 채워 `capture.sh`·`frame.py`로 만들었다. 원본은 `docs/screenshots/raw/`.
- 데모 GIF는 `tool/readme/demo.sh`가 만든다. Snapdock은 자기 독과 오버레이를 캡처에서 빼므로 직접 찍을 수 없어서, 디버그 빌드가 스스로 독의 사용(새 캡처 도착, 크기 전환, 알약 접기·펼치기)을 재생하는 동안 `screencapture`로 화면 위쪽 띠를 녹화한다(`lib/dev/demo_runner.dart`, 환경 변수 `SNAPDOCK_DEMO=1`). 릴리스 빌드에는 들어가지 않는다(`kDebugMode`, Swift `#if DEBUG`). 화면 속 캡처는 모두 `demo_assets.py`가 그린 샘플이다.
- 녹화 영역은 배경(`DemoBackdrop`)으로 덮어서 뒤의 사용자 화면이 찍히지 않게 하고, 배경이 있는 구간만 잘라 GIF로 만든다.

## 남은 일

- 글씨읽기(OCR)를 Windows에서 빌드하고 확인한다. 확인 목록은 [`docs/OCR.md`](docs/OCR.md).

- 앱 아이콘의 소품 글리프는 임시 그림(`assets/icon/source_glyph.png`). 고양이는 그대로 두고 Icons8 글리프로 교체한다.
- 멀티 모니터 확인은 macOS 개발 환경에 모니터가 하나뿐이라 미뤄 두었다. Windows에서 확인한다:
  - ⌥⇧S가 커서가 있는 모니터에서 오버레이를 연다.
  - 독이 커서가 있는 모니터의 위쪽 가운데에 뜬다.
  - 모니터마다 배율(Retina/비Retina)이 달라도 잘린 이미지 크기가 배지 숫자와 맞는다.
  - 녹화 영역이 보조 모니터에서도 고른 위치와 같다.
- 영역 녹화, 창 녹화, GIF 화질은 macOS에서 직접 확인했다(모니터 하나).

## 제목 표시줄과 앱 바

- 공통 규약 `conventions/title-bar.md` 적용(2026-12-30). OS가 그리는 제목 표시줄을 바로 아래 앱 바와 같은 색으로 잇고, 창 테두리는 구분선 색을 그 위에 섞어 그린다(`lib/window/title_bar_style.dart`, `windows/runner/title_bar.*`, `MainFlutterWindow.swift`의 `TitleBarStyle`). 제목은 숨기고 첫 화면 앱 바에 아이콘과 앱 이름을 둔다(`lib/window/app_bar_title.dart`). 틀 없는 독 창에는 칠하지 않고, 독에서 나오면 `DockWindow.onExited`가 다시 칠한다(`setTitleBarStyle`이 값을 되돌리므로). macOS는 **미확인**. `FocusTint`는 다시 넣지 않는다.
