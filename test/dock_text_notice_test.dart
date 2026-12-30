import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:snapdock/capture/capture_controller.dart';
import 'package:snapdock/capture/capture_service.dart';
import 'package:snapdock/dock/dock_view.dart';
import 'package:snapdock/dock/dock_window.dart';
import 'package:snapdock/l10n/app_localizations.dart';
import 'package:snapdock/theme/app_icons.dart';

void main() {
  late CaptureController controller;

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

  testWidgets('the pill shows a check', (tester) async {
    await pumpDock(tester, collapsed: true);
    controller.textCopied.value = TextCopyNotice(TextCopyStatus.copied);
    await tester.pump();
    expect(icon(AppIcons.check), findsOneWidget);
    await tester.pump(const Duration(seconds: 3));
    expect(icon(AppIcons.camera), findsOneWidget);
  });
}
