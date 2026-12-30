import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../capture/capture_controller.dart';
import '../capture/capture_service.dart';
import '../l10n/app_localizations.dart';
import '../theme/app_icons.dart';
import '../theme/app_theme.dart';
import 'viewer_content.dart';

/// 글자 복사로 방금 복사한 글. 캡처 항목이 아니라서 반영할 것도, 독에 남는 것도 없다.
class CopiedTextContent implements ViewerContent {
  CopiedTextContent(this.text);

  final String text;

  /// 항목 번호는 0 이상이라 어느 항목과도 겹치지 않는다.
  @override
  int get itemId => -1;

  @override
  Future<CaptureItem?> commit(CaptureController captures) async => null;

  @override
  void dispose() {}
}

/// 복사한 글 전체. 골라서 복사할 수는 있지만 고칠 수는 없다.
class CopiedTextView extends StatelessWidget {
  const CopiedTextView({super.key, required this.text, required this.onClose});

  final String text;
  final VoidCallback onClose;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return CallbackShortcuts(
      bindings: {const SingleActivator(LogicalKeyboardKey.escape, includeRepeats: false): onClose},
      child: Focus(
        autofocus: true,
        child: Scaffold(
          appBar: AppBar(
            leading: IconButton(tooltip: '${l10n.editorBack} (Esc)', icon: const AppIcon(AppIcons.back), onPressed: onClose),
            title: Text(l10n.textDetailsTitle),
          ),
          body: Scrollbar(
            child: SingleChildScrollView(
              primary: true,
              padding: const EdgeInsets.all(AppSpacing.lg),
              child: SizedBox(
                width: double.infinity,
                child: SelectableText(text, style: Theme.of(context).textTheme.bodyLarge),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
