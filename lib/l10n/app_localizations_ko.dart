// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for Korean (`ko`).
class AppLocalizationsKo extends AppLocalizations {
  AppLocalizationsKo([String locale = 'ko']) : super(locale);

  @override
  String get appTitle => 'MD Viewer';

  @override
  String get libraryEmpty => '최근 파일이 없습니다';

  @override
  String get openFile => '파일 열기';

  @override
  String errorFileTooLarge(String size, String limit) {
    return '파일이 너무 커서 열 수 없습니다(${size}MB). 최대 ${limit}MB까지 열 수 있습니다.';
  }

  @override
  String get errorFileUnreadable => '파일을 읽을 수 없습니다.';

  @override
  String get errorUnsupportedType => '.md, .markdown, .txt 파일만 열 수 있습니다.';

  @override
  String get errorPickerFailed => '파일 선택기를 열 수 없습니다.';

  @override
  String get copyCode => '코드 복사';

  @override
  String get codeCopied => '코드를 복사했습니다';

  @override
  String get linkBlocked => '안전을 위해 이 링크는 열지 않습니다.';

  @override
  String get linkOpenFailed => '링크를 열 수 없습니다.';

  @override
  String get imageRemoteDisabled => '원격 이미지를 불러오지 않음';

  @override
  String get imageBlocked => '차단된 이미지';

  @override
  String get imageUnavailable => '이미지를 표시할 수 없음';

  @override
  String get taskDone => '완료';

  @override
  String get taskOpen => '미완료';

  @override
  String get tableOfContents => '목차';

  @override
  String get tocEmpty => '이 문서에는 제목이 없습니다.';

  @override
  String get searchInDocument => '문서 내 검색';

  @override
  String get searchHint => '검색';

  @override
  String get searchPrevious => '이전 결과';

  @override
  String get searchNext => '다음 결과';

  @override
  String get searchClose => '검색 닫기';

  @override
  String searchPosition(int current, int total) {
    return '결과 $total개 중 $current번째';
  }
}
