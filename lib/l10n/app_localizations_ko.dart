// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for Korean (`ko`).
class AppLocalizationsKo extends AppLocalizations {
  AppLocalizationsKo([String locale = 'ko']) : super(locale);

  @override
  String get appTitle => 'Folio';

  @override
  String get libraryEmpty => '최근 파일이 없습니다';

  @override
  String get openFile => '파일 열기';

  @override
  String errorFileTooLarge(String size, String limit) {
    return '파일이 너무 커서 열 수 없습니다(${size}MB). 최대 ${limit}MB까지 열 수 있습니다.';
  }

  @override
  String errorFileTooLargeUnknownSize(String limit) {
    return '파일이 너무 커서 열 수 없습니다. 최대 ${limit}MB까지 열 수 있습니다.';
  }

  @override
  String get errorFileUnreadable => '파일을 읽을 수 없습니다.';

  @override
  String get errorUnsupportedType =>
      '.md, .markdown, .txt, .html, .htm, .pdf 파일만 열 수 있습니다.';

  @override
  String get errorFileProtected => '암호로 보호된 파일이라 열 수 없습니다.';

  @override
  String pdfPageLabel(int page, int total) {
    return '$total페이지 중 $page페이지';
  }

  @override
  String get pdfGoToPage => '페이지로 이동';

  @override
  String get pdfSearchUnavailable => 'PDF 페이지는 검색할 수 없습니다.';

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

  @override
  String get settings => '설정';

  @override
  String get settingsTheme => '테마';

  @override
  String get themeSystem => '시스템';

  @override
  String get themeLight => '라이트';

  @override
  String get themeDark => '다크';

  @override
  String get settingsTextSize => '글꼴 크기';

  @override
  String get settingsRemoteImages => '원격 이미지 불러오기';

  @override
  String get settingsRemoteImagesHint =>
      '인터넷의 이미지를 불러오면 해당 서버가 이 문서를 열었다는 사실을 알 수 있습니다.';

  @override
  String get removeRecent => '최근 파일에서 삭제';

  @override
  String get libraryTitle => '나만의 서재';

  @override
  String get librarySubtitle => '문서에 집중하는 가장 편안한 공간.';

  @override
  String get recentDocuments => '최근 문서';

  @override
  String get librarySearch => '문서 찾기';

  @override
  String get filterAll => '전체';

  @override
  String get filterMarkdown => '마크다운';

  @override
  String get filterPdf => 'PDF';

  @override
  String get filterText => '텍스트';

  @override
  String get libraryEmptyHint => '첫 문서를 열어보세요. 읽었던 문서는 이곳에서 다시 만날 수 있어요.';

  @override
  String get supportedFormats => 'MD · TXT · HTML · PDF  /  최대 10MB';

  @override
  String get libraryNoResults => '일치하는 문서가 없습니다';

  @override
  String get libraryNoResultsHint => '다른 이름으로 검색하거나 파일 형식을 바꿔보세요.';

  @override
  String get libraryResetFilters => '필터 초기화';

  @override
  String get libraryLoadError => '최근 문서를 불러오지 못했습니다.';

  @override
  String get retry => '다시 시도';

  @override
  String get settingsSubtitle => '나에게 편안한 읽기 환경을 만들어보세요.';

  @override
  String get settingsReading => '읽기';

  @override
  String get settingsPrivacy => '개인정보 보호';

  @override
  String get readingPreviewTitle => '읽는 즐거움, 온전히.';

  @override
  String get readingPreviewBody =>
      '좋은 문장에는 여유로운 공간이 필요하죠. 편안한 크기로, 눈앞의 이야기에 집중해보세요.';

  @override
  String get readingPreviewLabel => '미리보기';

  @override
  String get viewerAppearance => '읽기 설정';

  @override
  String get menuFile => '파일';

  @override
  String get menuOpen => '열기…';

  @override
  String get menuEdit => '편집';

  @override
  String get menuCopy => '복사';

  @override
  String get menuSelectAll => '모두 선택';

  @override
  String get menuFind => '찾기…';

  @override
  String get menuView => '보기';

  @override
  String get menuLargerText => '텍스트 크게';

  @override
  String get menuSmallerText => '텍스트 작게';

  @override
  String get menuActualSize => '실제 크기';

  @override
  String get menuClose => '닫기';

  @override
  String get menuSettings => '설정…';

  @override
  String get menuHelp => '도움말';

  @override
  String get menuSupport => 'Folio 지원';

  @override
  String get menuWindow => '윈도우';
}
