cmake_minimum_required(VERSION 3.14)
project(runner LANGUAGES CXX)

# Define the application target. To change its name, change BINARY_NAME in the
# top-level CMakeLists.txt, not the value here, or `flutter run` will no longer
# work.
#
# Any new source files that you add to the application should be added here.
add_executable(${BINARY_NAME} WIN32
  "capture_channel.cpp"
  "capture_common.cpp"
  "capture_frame.cpp"
  "capture_overlay.cpp"
  "screen_recorder.cpp"
  "single_instance.cpp"
  "text_recognizer.cpp"
  "flutter_window.cpp"
  "main.cpp"
  "title_bar.cpp"
  "utils.cpp"
  "win32_window.cpp"
  "${FLUTTER_MANAGED_DIR}/generated_plugin_registrant.cc"
  "Runner.rc"
  "runner.exe.manifest"
)

# Apply the standard set of build settings. This can be removed for applications
# that need different build settings.
apply_standard_settings(${BINARY_NAME})

# 소스는 UTF-8(한글 문자열·주석)이고, 캡처 소스는 표준 설정의 /W4 /WX는 GDI+ 변환 경고에 걸려 낮춘다.
target_compile_options(${BINARY_NAME} PRIVATE "/utf-8")
set_source_files_properties(
  "capture_channel.cpp" "capture_common.cpp" "capture_frame.cpp" "capture_overlay.cpp" "screen_recorder.cpp"
  PROPERTIES COMPILE_OPTIONS "/W3;/WX-"
)
# C++/WinRT 헤더는 C++17에서 폐기된 <experimental/coroutine>을 끌어와 오류가 나므로 이 파일만 C++20으로 짓는다.
set_source_files_properties("text_recognizer.cpp" PROPERTIES COMPILE_OPTIONS "/std:c++20;/W3;/WX-")

# Add preprocessor definitions for the build version.
target_compile_definitions(${BINARY_NAME} PRIVATE "FLUTTER_VERSION=\"${FLUTTER_VERSION}\"")
target_compile_definitions(${BINARY_NAME} PRIVATE "FLUTTER_VERSION_MAJOR=${FLUTTER_VERSION_MAJOR}")
target_compile_definitions(${BINARY_NAME} PRIVATE "FLUTTER_VERSION_MINOR=${FLUTTER_VERSION_MINOR}")
target_compile_definitions(${BINARY_NAME} PRIVATE "FLUTTER_VERSION_PATCH=${FLUTTER_VERSION_PATCH}")
target_compile_definitions(${BINARY_NAME} PRIVATE "FLUTTER_VERSION_BUILD=${FLUTTER_VERSION_BUILD}")

# Disable Windows macros that collide with C++ standard library functions.
target_compile_definitions(${BINARY_NAME} PRIVATE "NOMINMAX")

# Add dependency libraries and include directories. Add any application-specific
# dependencies here.
target_link_libraries(${BINARY_NAME} PRIVATE flutter flutter_wrapper_app)
target_link_libraries(${BINARY_NAME} PRIVATE "dwmapi.lib" "uxtheme.lib")
# 네이티브 캡처: GDI+(PNG, 그리기), Media Foundation(MP4), shell32(폴더·클립보드).
target_link_libraries(${BINARY_NAME} PRIVATE "gdiplus.lib" "mfplat.lib" "mfreadwrite.lib" "mfuuid.lib" "shell32.lib" "ole32.lib")
# 글자 인식(Windows.Media.Ocr)의 WinRT 진입점.
target_link_libraries(${BINARY_NAME} PRIVATE "windowsapp.lib")
target_include_directories(${BINARY_NAME} PRIVATE "${CMAKE_SOURCE_DIR}")

# Run the Flutter tool portions of the build. This must not be removed.
add_dependencies(${BINARY_NAME} flutter_assemble)
