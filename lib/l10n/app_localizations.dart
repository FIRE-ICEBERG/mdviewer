import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:material_ui/material_ui.dart' show GlobalMaterialLocalizations;
import 'package:intl/intl.dart' as intl;

import 'app_localizations_en.dart';
import 'app_localizations_ko.dart';

// ignore_for_file: type=lint

/// Callers can lookup localized strings with an instance of AppLocalizations
/// returned by `AppLocalizations.of(context)`.
///
/// Applications need to include `AppLocalizations.delegate()` in their app's
/// `localizationDelegates` list, and the locales they support in the app's
/// `supportedLocales` list. For example:
///
/// ```dart
/// import 'l10n/app_localizations.dart';
///
/// return MaterialApp(
///   localizationsDelegates: AppLocalizations.localizationsDelegates,
///   supportedLocales: AppLocalizations.supportedLocales,
///   home: MyApplicationHome(),
/// );
/// ```
///
/// ## Update pubspec.yaml
///
/// Please make sure to update your pubspec.yaml to include the following
/// packages:
///
/// ```yaml
/// dependencies:
///   # Internationalization support.
///   flutter_localizations:
///     sdk: flutter
///   intl: any # Use the pinned version from flutter_localizations
///
///   # Rest of dependencies
/// ```
///
/// ## iOS Applications
///
/// iOS applications define key application metadata, including supported
/// locales, in an Info.plist file that is built into the application bundle.
/// To configure the locales supported by your app, you’ll need to edit this
/// file.
///
/// First, open your project’s ios/Runner.xcworkspace Xcode workspace file.
/// Then, in the Project Navigator, open the Info.plist file under the Runner
/// project’s Runner folder.
///
/// Next, select the Information Property List item, select Add Item from the
/// Editor menu, then select Localizations from the pop-up menu.
///
/// Select and expand the newly-created Localizations item then, for each
/// locale your application supports, add a new item and select the locale
/// you wish to add from the pop-up menu in the Value field. This list should
/// be consistent with the languages listed in the AppLocalizations.supportedLocales
/// property.
abstract class AppLocalizations {
  AppLocalizations(String locale)
    : localeName = intl.Intl.canonicalizedLocale(locale.toString());

  final String localeName;

  static AppLocalizations of(BuildContext context) {
    return Localizations.of<AppLocalizations>(context, AppLocalizations)!;
  }

  static const LocalizationsDelegate<AppLocalizations> delegate =
      _AppLocalizationsDelegate();

  /// A list of this localizations delegate along with the default localizations
  /// delegates.
  ///
  /// Returns a list of localizations delegates containing this delegate along with
  /// GlobalMaterialLocalizations.delegates.
  ///
  /// Additional delegates can be added by appending to this list in
  /// MaterialApp. This list does not have to be used at all if a custom list
  /// of delegates is preferred or required.
  static const List<LocalizationsDelegate<dynamic>> localizationsDelegates =
      <LocalizationsDelegate<dynamic>>[
        delegate,
        ...GlobalMaterialLocalizations.delegates,
      ];

  /// A list of this localizations delegate's supported locales.
  static const List<Locale> supportedLocales = <Locale>[
    Locale('en'),
    Locale('ko'),
  ];

  /// No description provided for @appTitle.
  ///
  /// In en, this message translates to:
  /// **'Folio'**
  String get appTitle;

  /// No description provided for @libraryEmpty.
  ///
  /// In en, this message translates to:
  /// **'No recent files'**
  String get libraryEmpty;

  /// No description provided for @openFile.
  ///
  /// In en, this message translates to:
  /// **'Open file'**
  String get openFile;

  /// No description provided for @errorFileTooLarge.
  ///
  /// In en, this message translates to:
  /// **'This file is too large to open ({size} MB). The limit is {limit} MB.'**
  String errorFileTooLarge(String size, String limit);

  /// No description provided for @errorFileTooLargeUnknownSize.
  ///
  /// In en, this message translates to:
  /// **'This file is larger than the {limit} MB limit.'**
  String errorFileTooLargeUnknownSize(String limit);

  /// No description provided for @errorFileUnreadable.
  ///
  /// In en, this message translates to:
  /// **'This file could not be read.'**
  String get errorFileUnreadable;

  /// No description provided for @errorUnsupportedType.
  ///
  /// In en, this message translates to:
  /// **'Only .md, .markdown, .txt, .html, .htm and .pdf files can be opened.'**
  String get errorUnsupportedType;

  /// No description provided for @errorFileProtected.
  ///
  /// In en, this message translates to:
  /// **'This file is password-protected and cannot be opened.'**
  String get errorFileProtected;

  /// No description provided for @pdfPageLabel.
  ///
  /// In en, this message translates to:
  /// **'Page {page} of {total}'**
  String pdfPageLabel(int page, int total);

  /// No description provided for @pdfGoToPage.
  ///
  /// In en, this message translates to:
  /// **'Go to page'**
  String get pdfGoToPage;

  /// No description provided for @pdfSearchUnavailable.
  ///
  /// In en, this message translates to:
  /// **'PDF pages can\'t be searched.'**
  String get pdfSearchUnavailable;

  /// No description provided for @errorPickerFailed.
  ///
  /// In en, this message translates to:
  /// **'The file picker could not be opened.'**
  String get errorPickerFailed;

  /// No description provided for @copyCode.
  ///
  /// In en, this message translates to:
  /// **'Copy code'**
  String get copyCode;

  /// No description provided for @codeCopied.
  ///
  /// In en, this message translates to:
  /// **'Code copied'**
  String get codeCopied;

  /// No description provided for @linkBlocked.
  ///
  /// In en, this message translates to:
  /// **'This link type is blocked for safety.'**
  String get linkBlocked;

  /// No description provided for @linkOpenFailed.
  ///
  /// In en, this message translates to:
  /// **'The link could not be opened.'**
  String get linkOpenFailed;

  /// No description provided for @imageRemoteDisabled.
  ///
  /// In en, this message translates to:
  /// **'Remote image not loaded'**
  String get imageRemoteDisabled;

  /// No description provided for @imageBlocked.
  ///
  /// In en, this message translates to:
  /// **'Image blocked'**
  String get imageBlocked;

  /// No description provided for @imageUnavailable.
  ///
  /// In en, this message translates to:
  /// **'Image unavailable'**
  String get imageUnavailable;

  /// No description provided for @taskDone.
  ///
  /// In en, this message translates to:
  /// **'Completed'**
  String get taskDone;

  /// No description provided for @taskOpen.
  ///
  /// In en, this message translates to:
  /// **'Not completed'**
  String get taskOpen;

  /// No description provided for @tableOfContents.
  ///
  /// In en, this message translates to:
  /// **'Table of contents'**
  String get tableOfContents;

  /// No description provided for @tocEmpty.
  ///
  /// In en, this message translates to:
  /// **'This document has no headings.'**
  String get tocEmpty;

  /// No description provided for @searchInDocument.
  ///
  /// In en, this message translates to:
  /// **'Search in document'**
  String get searchInDocument;

  /// No description provided for @searchHint.
  ///
  /// In en, this message translates to:
  /// **'Search'**
  String get searchHint;

  /// No description provided for @searchPrevious.
  ///
  /// In en, this message translates to:
  /// **'Previous match'**
  String get searchPrevious;

  /// No description provided for @searchNext.
  ///
  /// In en, this message translates to:
  /// **'Next match'**
  String get searchNext;

  /// No description provided for @searchClose.
  ///
  /// In en, this message translates to:
  /// **'Close search'**
  String get searchClose;

  /// No description provided for @searchPosition.
  ///
  /// In en, this message translates to:
  /// **'Match {current} of {total}'**
  String searchPosition(int current, int total);

  /// No description provided for @settings.
  ///
  /// In en, this message translates to:
  /// **'Settings'**
  String get settings;

  /// No description provided for @settingsTheme.
  ///
  /// In en, this message translates to:
  /// **'Theme'**
  String get settingsTheme;

  /// No description provided for @themeSystem.
  ///
  /// In en, this message translates to:
  /// **'System'**
  String get themeSystem;

  /// No description provided for @themeLight.
  ///
  /// In en, this message translates to:
  /// **'Light'**
  String get themeLight;

  /// No description provided for @themeDark.
  ///
  /// In en, this message translates to:
  /// **'Dark'**
  String get themeDark;

  /// No description provided for @settingsTextSize.
  ///
  /// In en, this message translates to:
  /// **'Text size'**
  String get settingsTextSize;

  /// No description provided for @settingsRemoteImages.
  ///
  /// In en, this message translates to:
  /// **'Load remote images'**
  String get settingsRemoteImages;

  /// No description provided for @settingsRemoteImagesHint.
  ///
  /// In en, this message translates to:
  /// **'Loading an image from the internet tells its server that you opened the document.'**
  String get settingsRemoteImagesHint;

  /// No description provided for @removeRecent.
  ///
  /// In en, this message translates to:
  /// **'Remove from recent files'**
  String get removeRecent;

  /// No description provided for @libraryTitle.
  ///
  /// In en, this message translates to:
  /// **'Your reading space'**
  String get libraryTitle;

  /// No description provided for @librarySubtitle.
  ///
  /// In en, this message translates to:
  /// **'A little less noise. A little more reading.'**
  String get librarySubtitle;

  /// No description provided for @recentDocuments.
  ///
  /// In en, this message translates to:
  /// **'Recent documents'**
  String get recentDocuments;

  /// No description provided for @librarySearch.
  ///
  /// In en, this message translates to:
  /// **'Find a document'**
  String get librarySearch;

  /// No description provided for @filterAll.
  ///
  /// In en, this message translates to:
  /// **'All files'**
  String get filterAll;

  /// No description provided for @filterMarkdown.
  ///
  /// In en, this message translates to:
  /// **'Markdown'**
  String get filterMarkdown;

  /// No description provided for @filterPdf.
  ///
  /// In en, this message translates to:
  /// **'PDF'**
  String get filterPdf;

  /// No description provided for @filterText.
  ///
  /// In en, this message translates to:
  /// **'Text'**
  String get filterText;

  /// No description provided for @libraryEmptyHint.
  ///
  /// In en, this message translates to:
  /// **'Open your first document. Your recent reads will be waiting here.'**
  String get libraryEmptyHint;

  /// No description provided for @supportedFormats.
  ///
  /// In en, this message translates to:
  /// **'MD · TXT · HTML · PDF  /  Up to 10 MB'**
  String get supportedFormats;

  /// No description provided for @libraryNoResults.
  ///
  /// In en, this message translates to:
  /// **'No matching documents'**
  String get libraryNoResults;

  /// No description provided for @libraryNoResultsHint.
  ///
  /// In en, this message translates to:
  /// **'Try another name or choose a different file type.'**
  String get libraryNoResultsHint;

  /// No description provided for @libraryResetFilters.
  ///
  /// In en, this message translates to:
  /// **'Reset filters'**
  String get libraryResetFilters;

  /// No description provided for @libraryLoadError.
  ///
  /// In en, this message translates to:
  /// **'Recent documents could not be loaded.'**
  String get libraryLoadError;

  /// No description provided for @retry.
  ///
  /// In en, this message translates to:
  /// **'Try again'**
  String get retry;

  /// No description provided for @settingsSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Make yourself at home.'**
  String get settingsSubtitle;

  /// No description provided for @settingsReading.
  ///
  /// In en, this message translates to:
  /// **'Reading'**
  String get settingsReading;

  /// No description provided for @settingsPrivacy.
  ///
  /// In en, this message translates to:
  /// **'Privacy'**
  String get settingsPrivacy;

  /// No description provided for @readingPreviewTitle.
  ///
  /// In en, this message translates to:
  /// **'Room to read.'**
  String get readingPreviewTitle;

  /// No description provided for @readingPreviewBody.
  ///
  /// In en, this message translates to:
  /// **'Good ideas deserve a quiet space. Settle in and enjoy the words in front of you.'**
  String get readingPreviewBody;

  /// No description provided for @readingPreviewLabel.
  ///
  /// In en, this message translates to:
  /// **'PREVIEW'**
  String get readingPreviewLabel;

  /// No description provided for @viewerAppearance.
  ///
  /// In en, this message translates to:
  /// **'Reading settings'**
  String get viewerAppearance;

  /// No description provided for @menuFile.
  ///
  /// In en, this message translates to:
  /// **'File'**
  String get menuFile;

  /// No description provided for @menuOpen.
  ///
  /// In en, this message translates to:
  /// **'Open…'**
  String get menuOpen;

  /// No description provided for @menuEdit.
  ///
  /// In en, this message translates to:
  /// **'Edit'**
  String get menuEdit;

  /// No description provided for @menuCopy.
  ///
  /// In en, this message translates to:
  /// **'Copy'**
  String get menuCopy;

  /// No description provided for @menuSelectAll.
  ///
  /// In en, this message translates to:
  /// **'Select All'**
  String get menuSelectAll;

  /// No description provided for @menuFind.
  ///
  /// In en, this message translates to:
  /// **'Find…'**
  String get menuFind;

  /// No description provided for @menuView.
  ///
  /// In en, this message translates to:
  /// **'View'**
  String get menuView;

  /// No description provided for @menuLargerText.
  ///
  /// In en, this message translates to:
  /// **'Larger Text'**
  String get menuLargerText;

  /// No description provided for @menuSmallerText.
  ///
  /// In en, this message translates to:
  /// **'Smaller Text'**
  String get menuSmallerText;

  /// No description provided for @menuActualSize.
  ///
  /// In en, this message translates to:
  /// **'Actual Size'**
  String get menuActualSize;

  /// No description provided for @menuClose.
  ///
  /// In en, this message translates to:
  /// **'Close'**
  String get menuClose;

  /// No description provided for @menuSettings.
  ///
  /// In en, this message translates to:
  /// **'Settings…'**
  String get menuSettings;

  /// No description provided for @menuHelp.
  ///
  /// In en, this message translates to:
  /// **'Help'**
  String get menuHelp;

  /// No description provided for @menuSupport.
  ///
  /// In en, this message translates to:
  /// **'Folio Support'**
  String get menuSupport;

  /// No description provided for @menuWindow.
  ///
  /// In en, this message translates to:
  /// **'Window'**
  String get menuWindow;
}

class _AppLocalizationsDelegate
    extends LocalizationsDelegate<AppLocalizations> {
  const _AppLocalizationsDelegate();

  @override
  Future<AppLocalizations> load(Locale locale) {
    return SynchronousFuture<AppLocalizations>(lookupAppLocalizations(locale));
  }

  @override
  bool isSupported(Locale locale) =>
      <String>['en', 'ko'].contains(locale.languageCode);

  @override
  bool shouldReload(_AppLocalizationsDelegate old) => false;
}

AppLocalizations lookupAppLocalizations(Locale locale) {
  // Lookup logic when only language code is specified.
  switch (locale.languageCode) {
    case 'en':
      return AppLocalizationsEn();
    case 'ko':
      return AppLocalizationsKo();
  }

  throw FlutterError(
    'AppLocalizations.delegate failed to load unsupported locale "$locale". This is likely '
    'an issue with the localizations generation tool. Please file an issue '
    'on GitHub with a reproducible sample app and the gen-l10n configuration '
    'that was used.',
  );
}
