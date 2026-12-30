import 'package:flutter/material.dart';

import '../l10n/app_localizations.dart';
import 'capture_controller.dart';

/// 글자 복사 결과의 안내 문구. 독과 홈 화면이 함께 쓴다.
String textCopyMessage(AppLocalizations l10n, TextCopyStatus status) => switch (status) {
      TextCopyStatus.reading => l10n.textReading,
      TextCopyStatus.copied => l10n.textCopied,
      TextCopyStatus.notFound => l10n.textNotFound,
      TextCopyStatus.koreanMissing => l10n.textKoreanMissing,
      TextCopyStatus.failed => l10n.textFailed,
    };

/// 펼친 창의 알림 내용: 안내 문구와, 복사했으면 그 글의 앞 세 줄.
class TextCopySummary extends StatelessWidget {
  const TextCopySummary({super.key, required this.notice});

  final TextCopyNotice notice;

  @override
  Widget build(BuildContext context) {
    final message = Text(textCopyMessage(AppLocalizations.of(context), notice.status));
    if (notice.preview.isEmpty) return message;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        message,
        const SizedBox(height: 4),
        Opacity(opacity: 0.8, child: Text(notice.preview, maxLines: 3, overflow: TextOverflow.ellipsis)),
      ],
    );
  }
}
