import 'package:flutter/material.dart';

import '../l10n/app_localizations.dart';
import '../theme/app_icons.dart';
import '../theme/app_theme.dart';
import 'editor_controller.dart';
import 'editor_find.dart';

/// 찾기 줄: 입력 칸과 찾은 개수. 찾은 자리는 캔버스가 상자로 보여 준다.
class EditorFindBar extends StatelessWidget {
  const EditorFindBar({
    super.key,
    required this.editor,
    required this.find,
    required this.controller,
    required this.focusNode,
    required this.onLeave,
    required this.onClose,
  });

  final EditorController editor;
  final EditorFind find;
  final TextEditingController controller;
  final FocusNode focusNode;

  /// 입력 칸 밖을 눌렀다. 단축키가 다시 듣도록 초점을 편집기로 돌린다.
  final VoidCallback onLeave;
  final VoidCallback onClose;

  String _message(AppLocalizations l10n, int count) => switch (find.status) {
        FindStatus.reading => l10n.textReading,
        FindStatus.failed => l10n.textFailed,
        FindStatus.idle => '',
        FindStatus.ready when count > 0 => l10n.editorFindCount(count),
        FindStatus.ready when find.koreanMissing => l10n.textKoreanMissing,
        FindStatus.ready when !find.hasText => l10n.textNotFound,
        FindStatus.ready => find.query.trim().isEmpty ? '' : l10n.editorFindNone,
      };

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final matches = find.matches(editor.document.cropRect(editor.sourceSize));
    return Padding(
      padding: const EdgeInsets.fromLTRB(AppSpacing.lg, 0, AppSpacing.lg, AppSpacing.sm),
      child: Row(
        children: [
          SizedBox(
            width: 240,
            child: TextField(
              controller: controller,
              focusNode: focusNode,
              autofocus: true,
              decoration: InputDecoration(isDense: true, hintText: l10n.editorFindHint),
              onChanged: find.setQuery,
              // Enter를 눌러도 칸에 머문다.
              onEditingComplete: () {},
              onTapOutside: (_) => onLeave(),
            ),
          ),
          const SizedBox(width: AppSpacing.md),
          Expanded(
            child: Text(
              _message(l10n, matches.length),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: Theme.of(context).textTheme.bodySmall,
            ),
          ),
          const SizedBox(width: AppSpacing.sm),
          IconButton(tooltip: '${l10n.editorFindClose} (Esc)', icon: const AppIcon(AppIcons.close), onPressed: onClose),
        ],
      ),
    );
  }
}
