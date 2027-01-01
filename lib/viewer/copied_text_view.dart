import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../capture/capture_controller.dart';
import '../capture/capture_service.dart';
import '../l10n/app_localizations.dart';
import '../theme/app_icons.dart';
import '../theme/app_theme.dart';
import 'viewer_content.dart';

/// 그림에서 읽은 글. 읽기만 하므로 항목에 반영할 것이 없다.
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
  const CopiedTextView({super.key, required this.text, required this.onCopy, required this.onClose});

  final String text;
  final Future<void> Function() onCopy;
  final VoidCallback onClose;

  Future<void> _copy(BuildContext context) async {
    await onCopy();
    if (!context.mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(AppLocalizations.of(context).textCopied), duration: const Duration(seconds: 2)));
  }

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
            actions: [
              OutlinedButton.icon(
                onPressed: () => _copy(context),
                icon: const AppIcon(AppIcons.copy),
                label: Text(l10n.thumbCopy),
              ),
              const SizedBox(width: AppSpacing.md),
            ],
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
