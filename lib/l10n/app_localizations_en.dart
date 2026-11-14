// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for English (`en`).
class AppLocalizationsEn extends AppLocalizations {
  AppLocalizationsEn([String locale = 'en']) : super(locale);

  @override
  String get appTitle => 'MD Viewer';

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
      'Only .md, .markdown, .txt and .pdf files can be opened.';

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
}
