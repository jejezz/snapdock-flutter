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
