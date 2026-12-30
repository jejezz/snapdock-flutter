import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:snapdock/capture/capture_controller.dart';
import 'package:snapdock/capture/capture_service.dart';
import 'package:snapdock/capture/text_copy_message.dart';
import 'package:snapdock/dock/dock_view.dart';
import 'package:snapdock/dock/dock_window.dart';
import 'package:snapdock/l10n/app_localizations.dart';
import 'package:snapdock/theme/app_icons.dart';

void main() {
  late CaptureController controller;
  final shown = <String>[];

  Future<void> pumpDock(WidgetTester tester, {required bool collapsed}) async {
    controller = CaptureController(CaptureService(), storeDir: Directory.systemTemp);
    await tester.pumpWidget(MaterialApp(
      locale: const Locale('ko'),
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: DockView(
        controller: controller,
        size: DockSize.medium,
        onSizeChanged: () {},
        onExpand: () {},
        collapsed: collapsed,
        onToggleCollapsed: () {},
        onShowText: shown.add,
      ),
    ));
  }

  Finder icon(AppIconData data) => find.byWidgetPredicate((w) => w is AppIcon && w.icon == data);

  testWidgets('the dock shows the result for a moment', (tester) async {
    await pumpDock(tester, collapsed: false);
    controller.textCopied.value = TextCopyNotice(TextCopyStatus.notFound);
    await tester.pump();
    expect(find.text('글자를 찾지 못했어요'), findsOneWidget);
    await tester.pump(const Duration(seconds: 3));
    expect(find.text('글자를 찾지 못했어요'), findsNothing);
  });

  for (final collapsed in [false, true]) {
    testWidgets('the ${collapsed ? 'pill' : 'dock'} shows the copied text on one line', (tester) async {
      tester.view.physicalSize = DockWindow.sizeFor(count: 0, size: DockSize.medium, collapsed: collapsed);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await pumpDock(tester, collapsed: collapsed);
      controller.textCopied.value = TextCopyNotice(TextCopyStatus.copied, text: '첫 줄\n둘째 줄은 독보다 훨씬 길어서 끝이 잘려야 한다');
      await tester.pump();
      expect(find.text('첫 줄 둘째 줄은 독보다 훨씬 길어서 끝이 잘려야 한다'), findsOneWidget);
      expect(icon(AppIcons.check), findsOneWidget);
      shown.clear();
      await tester.tap(find.text('자세히'));
      expect(shown, ['첫 줄\n둘째 줄은 독보다 훨씬 길어서 끝이 잘려야 한다']);
      await tester.pump(const Duration(seconds: 7));
      expect(find.textContaining('첫 줄'), findsNothing);
      if (collapsed) expect(icon(AppIcons.camera), findsOneWidget);
    });
  }

  testWidgets('the window notice shows the message and the text', (tester) async {
    await tester.pumpWidget(MaterialApp(
      locale: const Locale('ko'),
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: Scaffold(body: TextCopySummary(notice: TextCopyNotice(TextCopyStatus.copied, text: '가\n나'))),
    ));
    expect(find.text('글자를 복사했어요'), findsOneWidget);
    expect(find.text('가\n나'), findsOneWidget);
  });

  test('a long text is shortened without breaking an emoji', () {
    final notice = TextCopyNotice(TextCopyStatus.copied, text: '😀' * 300);
    expect(notice.preview, '${'😀' * 200}…');
  });
}
