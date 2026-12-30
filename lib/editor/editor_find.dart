import 'dart:ui';

import 'package:flutter/foundation.dart';

import '../capture/recognized_text.dart';

enum FindStatus { idle, reading, ready, failed }

/// 이미지 안의 글자를 찾는다. 글자는 찾기를 처음 열 때 한 번만 읽는다.
class EditorFind extends ChangeNotifier {
  EditorFind(this._recognize);

  /// 편집하지 않은 원본의 글자를 읽는다. 그래서 좌표가 도형처럼 원본 픽셀이다.
  final Future<RecognizedText> Function() _recognize;

  bool _open = false;
  String _query = '';
  FindStatus _status = FindStatus.idle;
  RecognizedText _text = const RecognizedText([]);
  bool _disposed = false;

  bool get isOpen => _open;
  String get query => _query;
  FindStatus get status => _status;
  bool get koreanMissing => _text.koreanMissing;
  bool get hasText => _text.lines.isNotEmpty;

  Future<void> open() async {
    _open = true;
    final read = _status == FindStatus.idle || _status == FindStatus.failed;
    if (read) _status = FindStatus.reading;
    notifyListeners();
    if (!read) return;
    try {
      _text = await _recognize();
      _status = FindStatus.ready;
    } catch (e) {
      debugPrint('Snapdock: could not recognize text: $e');
      _status = FindStatus.failed;
    }
    if (!_disposed) notifyListeners();
  }

  void close() {
    if (!_open) return;
    _open = false;
    notifyListeners();
  }

  void setQuery(String query) {
    if (query == _query) return;
    _query = query;
    notifyListeners();
  }

  /// 찾은 자리들. [visible](자르고 남은 영역) 밖은 빼고, 걸치면 안쪽만 남긴다. 닫혀 있으면 비어 있다.
  List<Rect> matches(Rect visible) {
    if (!_open) return const [];
    return [
      for (final r in findText(_text, _query))
        if (r.overlaps(visible)) r.intersect(visible),
    ];
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}

final _space = RegExp(r'\s+');

/// [text]에서 [query]가 있는 자리. 대소문자와 띄어쓰기는 가리지 않는다 (인식기가 한글 띄어쓰기를 자주 틀린다).
/// 위치는 낱말 단위라서 낱말의 일부만 맞아도 낱말 전체다. 여러 낱말에 걸치면 하나로 잇는다. 줄은 넘지 않는다.
List<Rect> findText(RecognizedText text, String query) {
  final needle = query.replaceAll(_space, '').toLowerCase();
  if (needle.isEmpty) return const [];
  final found = <Rect>[];
  for (final line in text.lines) {
    final joined = StringBuffer();
    // 이어 붙인 글의 글자마다 몇 번째 낱말인가.
    final owner = <int>[];
    for (var i = 0; i < line.words.length; i++) {
      final word = line.words[i].text.replaceAll(_space, '').toLowerCase();
      joined.write(word);
      owner.addAll(List.filled(word.length, i));
    }
    final haystack = joined.toString();
    var last = -1; // 앞서 찾은 자리의 마지막 낱말
    for (var at = haystack.indexOf(needle); at >= 0; at = haystack.indexOf(needle, at + needle.length)) {
      final from = owner[at], to = owner[at + needle.length - 1];
      var rect = line.words[from].rect;
      for (var i = from + 1; i <= to; i++) {
        rect = rect.expandToInclude(line.words[i].rect);
      }
      // 같은 낱말에서 또 찾으면 앞의 자리에 합친다.
      if (from <= last) {
        found.last = found.last.expandToInclude(rect);
      } else {
        found.add(rect);
      }
      last = to;
    }
  }
  return found;
}
