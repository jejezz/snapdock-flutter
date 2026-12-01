import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:snapdock/theme/app_icons.dart';
import 'package:snapdock/theme/app_theme.dart';

void main() {
  testWidgets('an icon draws the faint layer under the line, in the surrounding color', (tester) async {
    await tester.pumpWidget(const MaterialApp(
      home: IconTheme(data: IconThemeData(size: 32, color: Color(0xFF123456)), child: Center(child: AppIcon(AppIcons.copy))),
    ));
    final icons = tester.widgetList<Icon>(find.byType(Icon)).toList();
    expect(icons.map((i) => i.icon), [AppIcons.copy.secondary, AppIcons.copy.primary]);
    expect(tester.widget<Opacity>(find.byType(Opacity)).opacity, AppIcon.secondaryOpacity);
    expect(tester.getSize(find.byType(AppIcon)), const Size(32, 32));
  });

  testWidgets('back buttons Material adds by itself use the same set', (tester) async {
    await tester.pumpWidget(MaterialApp(
      theme: AppTheme.light(),
      home: const Scaffold(appBar: null, body: BackButton()),
    ));
    expect(find.byType(AppIcon), findsOneWidget);
  });

  test('the app uses no Material icons and ships the font with its license', () {
    final material = RegExp(r'(?<![A-Za-z])Icons\.[a-z]');
    final offenders = [
      for (final file in Directory('lib').listSync(recursive: true).whereType<File>())
        if (file.path.endsWith('.dart') && material.hasMatch(file.readAsStringSync())) file.path,
    ];
    expect(offenders, isEmpty);
    expect(File('assets/fonts/phosphor_duotone.ttf').existsSync(), isTrue);
    expect(File('assets/licenses/phosphor.txt').readAsStringSync(), contains('MIT License'));
  });
}
