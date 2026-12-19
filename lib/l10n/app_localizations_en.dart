// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for English (`en`).
class AppLocalizationsEn extends AppLocalizations {
  AppLocalizationsEn([String locale = 'en']) : super(locale);

  @override
  String get appTitle => 'Folio';

  @override
  String get libraryEmpty => 'No recent files';

  @override
  String get openFile => 'Open file';

  @override
  String errorFileTooLarge(String size, String limit) {
    return 'This file is too large to open ($size MB). The limit is $limit MB.';
  }

  @override
  String errorFileTooLargeUnknownSize(String limit) {
    return 'This file is larger than the $limit MB limit.';
  }

  @override
  String get errorFileUnreadable => 'This file could not be read.';

  @override
  String get errorUnsupportedType =>
      'Only .md, .markdown, .txt, .html, .htm and .pdf files can be opened.';

  @override
  String get errorFileProtected =>
      'This file is password-protected and cannot be opened.';

  @override
  String pdfPageLabel(int page, int total) {
    return 'Page $page of $total';
  }

  @override
  String get pdfGoToPage => 'Go to page';

  @override
  String get pdfSearchUnavailable => 'PDF pages can\'t be searched.';

  @override
  String get errorPickerFailed => 'The file picker could not be opened.';

  @override
  String get copyCode => 'Copy code';

  @override
  String get codeCopied => 'Code copied';

  @override
  String get linkBlocked => 'This link type is blocked for safety.';

  @override
  String get linkOpenFailed => 'The link could not be opened.';

  @override
  String get imageRemoteDisabled => 'Remote image not loaded';

  @override
  String get imageBlocked => 'Image blocked';

  @override
  String get imageUnavailable => 'Image unavailable';

  @override
  String get taskDone => 'Completed';

  @override
  String get taskOpen => 'Not completed';

  @override
  String get tableOfContents => 'Table of contents';

  @override
  String get tocEmpty => 'This document has no headings.';

  @override
  String get searchInDocument => 'Search in document';

  @override
  String get searchHint => 'Search';

  @override
  String get searchPrevious => 'Previous match';

  @override
  String get searchNext => 'Next match';

  @override
  String get searchClose => 'Close search';

  @override
  String searchPosition(int current, int total) {
    return 'Match $current of $total';
  }

  @override
  String get settings => 'Settings';

  @override
  String get settingsTheme => 'Theme';

  @override
  String get themeSystem => 'System';

  @override
  String get themeLight => 'Light';

  @override
  String get themeDark => 'Dark';

  @override
  String get settingsTextSize => 'Text size';

  @override
  String get settingsRemoteImages => 'Load remote images';

  @override
  String get settingsRemoteImagesHint =>
      'Loading an image from the internet tells its server that you opened the document.';

  @override
  String get removeRecent => 'Remove from recent files';

  @override
  String get libraryTitle => 'Your reading space';

  @override
  String get librarySubtitle => 'A little less noise. A little more reading.';

  @override
  String get recentDocuments => 'Recent documents';

  @override
  String get librarySearch => 'Find a document';

  @override
  String get filterAll => 'All files';

  @override
  String get filterMarkdown => 'Markdown';

  @override
  String get filterPdf => 'PDF';

  @override
  String get filterText => 'Text';

  @override
  String get libraryEmptyHint =>
      'Open your first document. Your recent reads will be waiting here.';

  @override
  String get supportedFormats => 'MD · TXT · HTML · PDF  /  Up to 10 MB';

  @override
  String get libraryNoResults => 'No matching documents';

  @override
  String get libraryNoResultsHint =>
      'Try another name or choose a different file type.';

  @override
  String get libraryResetFilters => 'Reset filters';

  @override
  String get libraryLoadError => 'Recent documents could not be loaded.';

  @override
  String get retry => 'Try again';

  @override
  String get settingsSubtitle => 'Make yourself at home.';

  @override
  String get settingsReading => 'Reading';

  @override
  String get settingsPrivacy => 'Privacy';

  @override
  String get readingPreviewTitle => 'Room to read.';

  @override
  String get readingPreviewBody =>
      'Good ideas deserve a quiet space. Settle in and enjoy the words in front of you.';

  @override
  String get readingPreviewLabel => 'PREVIEW';

  @override
  String get viewerAppearance => 'Reading settings';

  @override
  String get menuFile => 'File';

  @override
  String get menuOpen => 'Open…';

  @override
  String get menuEdit => 'Edit';

  @override
  String get menuCopy => 'Copy';

  @override
  String get menuSelectAll => 'Select All';

  @override
  String get menuFind => 'Find…';

  @override
  String get menuView => 'View';

  @override
  String get menuLargerText => 'Larger Text';

  @override
  String get menuSmallerText => 'Smaller Text';

  @override
  String get menuActualSize => 'Actual Size';

  @override
  String get menuClose => 'Close';

  @override
  String get menuSettings => 'Settings…';

  @override
  String get menuHelp => 'Help';

  @override
  String get menuSupport => 'Folio Support';

  @override
  String get menuWindow => 'Window';
}
