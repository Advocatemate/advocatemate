import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:intl/intl.dart' as intl;

import 'app_localizations_en.dart';
import 'app_localizations_te.dart';

// ignore_for_file: type=lint

/// Callers can lookup localized strings with an instance of AppLocalizations
/// returned by `AppLocalizations.of(context)`.
///
/// Applications need to include `AppLocalizations.delegate()` in their app's
/// `localizationDelegates` list, and the locales they support in the app's
/// `supportedLocales` list. For example:
///
/// ```dart
/// import 'gen/app_localizations.dart';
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
  /// GlobalMaterialLocalizations.delegate, GlobalCupertinoLocalizations.delegate,
  /// and GlobalWidgetsLocalizations.delegate.
  ///
  /// Additional delegates can be added by appending to this list in
  /// MaterialApp. This list does not have to be used at all if a custom list
  /// of delegates is preferred or required.
  static const List<LocalizationsDelegate<dynamic>> localizationsDelegates =
      <LocalizationsDelegate<dynamic>>[
        delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
      ];

  /// A list of this localizations delegate's supported locales.
  static const List<Locale> supportedLocales = <Locale>[
    Locale('en'),
    Locale('te'),
  ];

  /// No description provided for @appName.
  ///
  /// In en, this message translates to:
  /// **'AdvocateMate'**
  String get appName;

  /// No description provided for @appTagline.
  ///
  /// In en, this message translates to:
  /// **'Justice. Knowledge. Always Within Reach.'**
  String get appTagline;

  /// No description provided for @navHome.
  ///
  /// In en, this message translates to:
  /// **'Home'**
  String get navHome;

  /// No description provided for @navMyCauseList.
  ///
  /// In en, this message translates to:
  /// **'My List'**
  String get navMyCauseList;

  /// No description provided for @navSearch.
  ///
  /// In en, this message translates to:
  /// **'Search'**
  String get navSearch;

  /// No description provided for @navFavourites.
  ///
  /// In en, this message translates to:
  /// **'Saved'**
  String get navFavourites;

  /// No description provided for @navMore.
  ///
  /// In en, this message translates to:
  /// **'More'**
  String get navMore;

  /// No description provided for @dashboard.
  ///
  /// In en, this message translates to:
  /// **'Dashboard'**
  String get dashboard;

  /// No description provided for @welcome.
  ///
  /// In en, this message translates to:
  /// **'Welcome, {name}'**
  String welcome(String name);

  /// No description provided for @advocateCode.
  ///
  /// In en, this message translates to:
  /// **'Advocate Code'**
  String get advocateCode;

  /// No description provided for @advocateCodeHint.
  ///
  /// In en, this message translates to:
  /// **'Enter your APHC advocate code'**
  String get advocateCodeHint;

  /// No description provided for @continueAction.
  ///
  /// In en, this message translates to:
  /// **'Continue'**
  String get continueAction;

  /// No description provided for @confirmAction.
  ///
  /// In en, this message translates to:
  /// **'Confirm'**
  String get confirmAction;

  /// No description provided for @cancel.
  ///
  /// In en, this message translates to:
  /// **'Cancel'**
  String get cancel;

  /// No description provided for @retry.
  ///
  /// In en, this message translates to:
  /// **'Retry'**
  String get retry;

  /// No description provided for @refresh.
  ///
  /// In en, this message translates to:
  /// **'Refresh'**
  String get refresh;

  /// No description provided for @save.
  ///
  /// In en, this message translates to:
  /// **'Save'**
  String get save;

  /// No description provided for @share.
  ///
  /// In en, this message translates to:
  /// **'Share'**
  String get share;

  /// No description provided for @download.
  ///
  /// In en, this message translates to:
  /// **'Download'**
  String get download;

  /// No description provided for @logout.
  ///
  /// In en, this message translates to:
  /// **'Log out'**
  String get logout;

  /// No description provided for @loginTitle.
  ///
  /// In en, this message translates to:
  /// **'Sign in'**
  String get loginTitle;

  /// No description provided for @today.
  ///
  /// In en, this message translates to:
  /// **'Today'**
  String get today;

  /// No description provided for @myCauseList.
  ///
  /// In en, this message translates to:
  /// **'My Cause List'**
  String get myCauseList;

  /// No description provided for @dailyCauseList.
  ///
  /// In en, this message translates to:
  /// **'Daily Cause List'**
  String get dailyCauseList;

  /// No description provided for @weeklyCauseList.
  ///
  /// In en, this message translates to:
  /// **'Weekly Cause List'**
  String get weeklyCauseList;

  /// No description provided for @supplementaryCauseList.
  ///
  /// In en, this message translates to:
  /// **'Supplementary Cause List'**
  String get supplementaryCauseList;

  /// No description provided for @liveCourts.
  ///
  /// In en, this message translates to:
  /// **'Live Court Display'**
  String get liveCourts;

  /// No description provided for @searchCases.
  ///
  /// In en, this message translates to:
  /// **'Search Cases'**
  String get searchCases;

  /// No description provided for @favouriteAdvocates.
  ///
  /// In en, this message translates to:
  /// **'Favourite Advocates'**
  String get favouriteAdvocates;

  /// No description provided for @favouriteCases.
  ///
  /// In en, this message translates to:
  /// **'Saved Cases'**
  String get favouriteCases;

  /// No description provided for @notifications.
  ///
  /// In en, this message translates to:
  /// **'Notifications'**
  String get notifications;

  /// No description provided for @settings.
  ///
  /// In en, this message translates to:
  /// **'Settings'**
  String get settings;

  /// No description provided for @profile.
  ///
  /// In en, this message translates to:
  /// **'Profile'**
  String get profile;

  /// No description provided for @publicationStatus.
  ///
  /// In en, this message translates to:
  /// **'Cause-list publication'**
  String get publicationStatus;

  /// No description provided for @selectDate.
  ///
  /// In en, this message translates to:
  /// **'Select date'**
  String get selectDate;

  /// No description provided for @selectWeek.
  ///
  /// In en, this message translates to:
  /// **'Select week'**
  String get selectWeek;

  /// No description provided for @court.
  ///
  /// In en, this message translates to:
  /// **'Court {number}'**
  String court(String number);

  /// No description provided for @itemNo.
  ///
  /// In en, this message translates to:
  /// **'Item {number}'**
  String itemNo(String number);

  /// No description provided for @casesCount.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =0{No cases} =1{1 case} other{{count} cases}}'**
  String casesCount(int count);

  /// No description provided for @petitioner.
  ///
  /// In en, this message translates to:
  /// **'Petitioner'**
  String get petitioner;

  /// No description provided for @respondent.
  ///
  /// In en, this message translates to:
  /// **'Respondent'**
  String get respondent;

  /// No description provided for @petitionerAdvocates.
  ///
  /// In en, this message translates to:
  /// **'Petitioner advocates'**
  String get petitionerAdvocates;

  /// No description provided for @respondentAdvocates.
  ///
  /// In en, this message translates to:
  /// **'Respondent advocates'**
  String get respondentAdvocates;

  /// No description provided for @versus.
  ///
  /// In en, this message translates to:
  /// **'vs'**
  String get versus;

  /// No description provided for @lastUpdated.
  ///
  /// In en, this message translates to:
  /// **'Last updated {time}'**
  String lastUpdated(String time);

  /// No description provided for @offlineBanner.
  ///
  /// In en, this message translates to:
  /// **'Showing saved information. This data may not be current.'**
  String get offlineBanner;

  /// No description provided for @staleBanner.
  ///
  /// In en, this message translates to:
  /// **'The court website could not be reached. Showing the last saved copy.'**
  String get staleBanner;

  /// No description provided for @liveStaleBanner.
  ///
  /// In en, this message translates to:
  /// **'This display data is out of date. It is NOT the current court position.'**
  String get liveStaleBanner;

  /// No description provided for @liveNotCurrent.
  ///
  /// In en, this message translates to:
  /// **'Not current'**
  String get liveNotCurrent;

  /// No description provided for @liveCurrent.
  ///
  /// In en, this message translates to:
  /// **'Live'**
  String get liveCurrent;

  /// No description provided for @notInSession.
  ///
  /// In en, this message translates to:
  /// **'Not in session'**
  String get notInSession;

  /// No description provided for @sessionStarted.
  ///
  /// In en, this message translates to:
  /// **'Session started'**
  String get sessionStarted;

  /// No description provided for @currentItem.
  ///
  /// In en, this message translates to:
  /// **'Current item'**
  String get currentItem;

  /// No description provided for @keptBack.
  ///
  /// In en, this message translates to:
  /// **'Kept back'**
  String get keptBack;

  /// No description provided for @autoRefresh.
  ///
  /// In en, this message translates to:
  /// **'Auto-refresh'**
  String get autoRefresh;

  /// No description provided for @emptyCauseList.
  ///
  /// In en, this message translates to:
  /// **'No cases are listed for this date.'**
  String get emptyCauseList;

  /// No description provided for @dateNotOffered.
  ///
  /// In en, this message translates to:
  /// **'APHC has not published a list for this date yet.'**
  String get dateNotOffered;

  /// No description provided for @emptyFavourites.
  ///
  /// In en, this message translates to:
  /// **'Nothing saved yet.'**
  String get emptyFavourites;

  /// No description provided for @emptyNotifications.
  ///
  /// In en, this message translates to:
  /// **'You have no notifications.'**
  String get emptyNotifications;

  /// No description provided for @emptySearch.
  ///
  /// In en, this message translates to:
  /// **'No matching cases in saved court data.'**
  String get emptySearch;

  /// No description provided for @searchHint.
  ///
  /// In en, this message translates to:
  /// **'Case number, party or advocate'**
  String get searchHint;

  /// No description provided for @searchHistory.
  ///
  /// In en, this message translates to:
  /// **'Recent searches'**
  String get searchHistory;

  /// No description provided for @clearHistory.
  ///
  /// In en, this message translates to:
  /// **'Clear history'**
  String get clearHistory;

  /// No description provided for @filters.
  ///
  /// In en, this message translates to:
  /// **'Filters'**
  String get filters;

  /// No description provided for @caseType.
  ///
  /// In en, this message translates to:
  /// **'Case type'**
  String get caseType;

  /// No description provided for @caseYear.
  ///
  /// In en, this message translates to:
  /// **'Year'**
  String get caseYear;

  /// No description provided for @partyName.
  ///
  /// In en, this message translates to:
  /// **'Party name'**
  String get partyName;

  /// No description provided for @advocateName.
  ///
  /// In en, this message translates to:
  /// **'Advocate name'**
  String get advocateName;

  /// No description provided for @sortBy.
  ///
  /// In en, this message translates to:
  /// **'Sort'**
  String get sortBy;

  /// No description provided for @sortSequence.
  ///
  /// In en, this message translates to:
  /// **'Court order'**
  String get sortSequence;

  /// No description provided for @sortCaseNumber.
  ///
  /// In en, this message translates to:
  /// **'Case number'**
  String get sortCaseNumber;

  /// No description provided for @caseDetails.
  ///
  /// In en, this message translates to:
  /// **'Case details'**
  String get caseDetails;

  /// No description provided for @caseIdentity.
  ///
  /// In en, this message translates to:
  /// **'Case identity'**
  String get caseIdentity;

  /// No description provided for @caseInformation.
  ///
  /// In en, this message translates to:
  /// **'Case information'**
  String get caseInformation;

  /// No description provided for @parties.
  ///
  /// In en, this message translates to:
  /// **'Parties'**
  String get parties;

  /// No description provided for @advocates.
  ///
  /// In en, this message translates to:
  /// **'Advocates'**
  String get advocates;

  /// No description provided for @vakalath.
  ///
  /// In en, this message translates to:
  /// **'Vakalath'**
  String get vakalath;

  /// No description provided for @listingHistory.
  ///
  /// In en, this message translates to:
  /// **'Listings seen'**
  String get listingHistory;

  /// No description provided for @additionalInformation.
  ///
  /// In en, this message translates to:
  /// **'Additional information'**
  String get additionalInformation;

  /// No description provided for @notYetAvailable.
  ///
  /// In en, this message translates to:
  /// **'Not yet available'**
  String get notYetAvailable;

  /// No description provided for @enrichmentPending.
  ///
  /// In en, this message translates to:
  /// **'Fetching latest details from APHC…'**
  String get enrichmentPending;

  /// No description provided for @enrichmentRunning.
  ///
  /// In en, this message translates to:
  /// **'Retrieving case details…'**
  String get enrichmentRunning;

  /// No description provided for @enrichmentCompleted.
  ///
  /// In en, this message translates to:
  /// **'Details up to date'**
  String get enrichmentCompleted;

  /// No description provided for @enrichmentFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not retrieve latest details'**
  String get enrichmentFailed;

  /// No description provided for @enrichmentStale.
  ///
  /// In en, this message translates to:
  /// **'Saved details may be out of date'**
  String get enrichmentStale;

  /// No description provided for @caseSummaryPdf.
  ///
  /// In en, this message translates to:
  /// **'Case summary (generated)'**
  String get caseSummaryPdf;

  /// No description provided for @generatedPdfNotice.
  ///
  /// In en, this message translates to:
  /// **'Generated by AdvocateMate from public APHC data. This is NOT an official court document or order.'**
  String get generatedPdfNotice;

  /// No description provided for @officialOrdersUnavailable.
  ///
  /// In en, this message translates to:
  /// **'Official order PDFs are not available yet.'**
  String get officialOrdersUnavailable;

  /// No description provided for @weeklyPdf.
  ///
  /// In en, this message translates to:
  /// **'Weekly list PDF'**
  String get weeklyPdf;

  /// No description provided for @officialPdf.
  ///
  /// In en, this message translates to:
  /// **'Official APHC PDF'**
  String get officialPdf;

  /// No description provided for @downloading.
  ///
  /// In en, this message translates to:
  /// **'Downloading {percent}%'**
  String downloading(int percent);

  /// No description provided for @page.
  ///
  /// In en, this message translates to:
  /// **'Page {current} of {total}'**
  String page(int current, int total);

  /// No description provided for @addFavourite.
  ///
  /// In en, this message translates to:
  /// **'Save'**
  String get addFavourite;

  /// No description provided for @removeFavourite.
  ///
  /// In en, this message translates to:
  /// **'Remove'**
  String get removeFavourite;

  /// No description provided for @addAdvocate.
  ///
  /// In en, this message translates to:
  /// **'Add advocate'**
  String get addAdvocate;

  /// No description provided for @language.
  ///
  /// In en, this message translates to:
  /// **'Language'**
  String get language;

  /// No description provided for @theme.
  ///
  /// In en, this message translates to:
  /// **'Theme'**
  String get theme;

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

  /// No description provided for @clearCache.
  ///
  /// In en, this message translates to:
  /// **'Clear saved data'**
  String get clearCache;

  /// No description provided for @cacheCleared.
  ///
  /// In en, this message translates to:
  /// **'Saved data cleared'**
  String get cacheCleared;

  /// No description provided for @notificationPreferences.
  ///
  /// In en, this message translates to:
  /// **'Notification preferences'**
  String get notificationPreferences;

  /// No description provided for @prefPublication.
  ///
  /// In en, this message translates to:
  /// **'Case upload notifications'**
  String get prefPublication;

  /// No description provided for @prefFavouriteAdvocates.
  ///
  /// In en, this message translates to:
  /// **'Favourite advocate notifications'**
  String get prefFavouriteAdvocates;

  /// No description provided for @prefCaseUpdates.
  ///
  /// In en, this message translates to:
  /// **'Case progress notifications'**
  String get prefCaseUpdates;

  /// No description provided for @prefCourtBoard.
  ///
  /// In en, this message translates to:
  /// **'Live court notifications'**
  String get prefCourtBoard;

  /// No description provided for @prefEnrichment.
  ///
  /// In en, this message translates to:
  /// **'Case details ready'**
  String get prefEnrichment;

  /// No description provided for @prefAnnouncements.
  ///
  /// In en, this message translates to:
  /// **'Announcements'**
  String get prefAnnouncements;

  /// No description provided for @identityStatus.
  ///
  /// In en, this message translates to:
  /// **'Identity verification'**
  String get identityStatus;

  /// No description provided for @identityVerified.
  ///
  /// In en, this message translates to:
  /// **'Verified'**
  String get identityVerified;

  /// No description provided for @markAllRead.
  ///
  /// In en, this message translates to:
  /// **'Mark all read'**
  String get markAllRead;

  /// No description provided for @errorGeneric.
  ///
  /// In en, this message translates to:
  /// **'Something went wrong. Please try again.'**
  String get errorGeneric;

  /// No description provided for @errorNetwork.
  ///
  /// In en, this message translates to:
  /// **'No internet connection.'**
  String get errorNetwork;

  /// No description provided for @sessionExpired.
  ///
  /// In en, this message translates to:
  /// **'Your session has ended. Please sign in again.'**
  String get sessionExpired;

  /// No description provided for @source.
  ///
  /// In en, this message translates to:
  /// **'Source: {name}'**
  String source(String name);

  /// No description provided for @about.
  ///
  /// In en, this message translates to:
  /// **'About'**
  String get about;

  /// No description provided for @dataNotice.
  ///
  /// In en, this message translates to:
  /// **'Court data is retrieved from public Andhra Pradesh High Court sources. Always verify with the official cause list.'**
  String get dataNotice;

  /// No description provided for @signInWithGoogle.
  ///
  /// In en, this message translates to:
  /// **'Sign in with Google'**
  String get signInWithGoogle;

  /// No description provided for @googleSignInSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Use the Google account registered for your advocate code.'**
  String get googleSignInSubtitle;

  /// No description provided for @googleSignInNote.
  ///
  /// In en, this message translates to:
  /// **'Your identity is verified automatically against the advocate registry.'**
  String get googleSignInNote;

  /// No description provided for @advocateCodeTitle.
  ///
  /// In en, this message translates to:
  /// **'Enter your Advocate Code'**
  String get advocateCodeTitle;

  /// No description provided for @signedInAsGoogle.
  ///
  /// In en, this message translates to:
  /// **'Signed in with Google as {email}'**
  String signedInAsGoogle(String email);

  /// No description provided for @verifyAndContinue.
  ///
  /// In en, this message translates to:
  /// **'Verify and continue'**
  String get verifyAndContinue;

  /// No description provided for @useDifferentAccount.
  ///
  /// In en, this message translates to:
  /// **'Use a different Google account'**
  String get useDifferentAccount;

  /// No description provided for @continueWithoutAdvocateCode.
  ///
  /// In en, this message translates to:
  /// **'Continue without Advocate Code'**
  String get continueWithoutAdvocateCode;

  /// No description provided for @continueWithoutAdvocateCodeNote.
  ///
  /// In en, this message translates to:
  /// **'You can add your code later by signing in again. Your own cause list needs the code.'**
  String get continueWithoutAdvocateCodeNote;

  /// No description provided for @switchGoogleAccount.
  ///
  /// In en, this message translates to:
  /// **'Switch Google account'**
  String get switchGoogleAccount;

  /// No description provided for @googleAccount.
  ///
  /// In en, this message translates to:
  /// **'Google account'**
  String get googleAccount;

  /// No description provided for @identityRegistryVerified.
  ///
  /// In en, this message translates to:
  /// **'Verified against the advocate registry'**
  String get identityRegistryVerified;

  /// No description provided for @errInvalidAdvocateCode.
  ///
  /// In en, this message translates to:
  /// **'Invalid Advocate Code. Please check your code and try again.'**
  String get errInvalidAdvocateCode;

  /// No description provided for @errEmailMismatch.
  ///
  /// In en, this message translates to:
  /// **'Your Google account email does not match the email registered for this advocate code. Please sign in with your registered email address.'**
  String get errEmailMismatch;

  /// No description provided for @errAdvocateAlreadyLinked.
  ///
  /// In en, this message translates to:
  /// **'This advocate code is already linked to a different Google account.'**
  String get errAdvocateAlreadyLinked;

  /// No description provided for @errGoogleLinkedElsewhere.
  ///
  /// In en, this message translates to:
  /// **'This Google account is already linked to a different advocate code.'**
  String get errGoogleLinkedElsewhere;

  /// No description provided for @errAdvocateNotEligible.
  ///
  /// In en, this message translates to:
  /// **'This advocate code is not active for AdvocateMate access.'**
  String get errAdvocateNotEligible;

  /// No description provided for @errRegistryEmailMissing.
  ///
  /// In en, this message translates to:
  /// **'This advocate code has no registered email address, so it cannot be verified.'**
  String get errRegistryEmailMissing;

  /// No description provided for @errGoogleCancelled.
  ///
  /// In en, this message translates to:
  /// **'Google sign-in was cancelled.'**
  String get errGoogleCancelled;

  /// No description provided for @errGoogleNotConfigured.
  ///
  /// In en, this message translates to:
  /// **'Google sign-in is not set up in this version of the app.'**
  String get errGoogleNotConfigured;

  /// No description provided for @errGoogleUnavailable.
  ///
  /// In en, this message translates to:
  /// **'Google sign-in is not available on this device.'**
  String get errGoogleUnavailable;

  /// No description provided for @errGoogleEmailUnverified.
  ///
  /// In en, this message translates to:
  /// **'Your Google account email is not verified.'**
  String get errGoogleEmailUnverified;

  /// No description provided for @errLinkExpired.
  ///
  /// In en, this message translates to:
  /// **'Your Google sign-in expired. Please sign in again.'**
  String get errLinkExpired;

  /// No description provided for @accessEndedNotEligible.
  ///
  /// In en, this message translates to:
  /// **'Access ended: this advocate code is no longer active.'**
  String get accessEndedNotEligible;

  /// No description provided for @passedOverList.
  ///
  /// In en, this message translates to:
  /// **'Passed-over list'**
  String get passedOverList;

  /// No description provided for @passedOverIntro.
  ///
  /// In en, this message translates to:
  /// **'Cases the court kept back (passed over), from the APHC display board.'**
  String get passedOverIntro;

  /// No description provided for @passedOverRecordedSince.
  ///
  /// In en, this message translates to:
  /// **'Recorded since {time}'**
  String passedOverRecordedSince(String time);

  /// No description provided for @passedOverSummary.
  ///
  /// In en, this message translates to:
  /// **'{total, plural, =1{1 item} other{{total} items}} · {pending} pending'**
  String passedOverSummary(int total, int pending);

  /// No description provided for @passedOverNone.
  ///
  /// In en, this message translates to:
  /// **'No passed-over items were recorded for this date.'**
  String get passedOverNone;

  /// No description provided for @passedOverPending.
  ///
  /// In en, this message translates to:
  /// **'Pending'**
  String get passedOverPending;

  /// No description provided for @passedOverNoLongerPending.
  ///
  /// In en, this message translates to:
  /// **'No longer pending'**
  String get passedOverNoLongerPending;

  /// No description provided for @passedOverOffBoard.
  ///
  /// In en, this message translates to:
  /// **'Off the board'**
  String get passedOverOffBoard;

  /// No description provided for @passedOverKeptAt.
  ///
  /// In en, this message translates to:
  /// **'Kept back at {time}'**
  String passedOverKeptAt(String time);

  /// No description provided for @passedOverNowAt.
  ///
  /// In en, this message translates to:
  /// **'Now at {item}'**
  String passedOverNowAt(String item);

  /// No description provided for @passedOverItemNotFound.
  ///
  /// In en, this message translates to:
  /// **'Item {item} (not found in the court\'s list)'**
  String passedOverItemNotFound(String item);

  /// No description provided for @passedOverNote.
  ///
  /// In en, this message translates to:
  /// **'Shows only what AdvocateMate saw while checking the board. Always confirm in court.'**
  String get passedOverNote;

  /// No description provided for @passedOverBoardStale.
  ///
  /// In en, this message translates to:
  /// **'The display board has not updated recently. Statuses may be out of date.'**
  String get passedOverBoardStale;

  /// No description provided for @pdfVerified.
  ///
  /// In en, this message translates to:
  /// **'Matches the official PDF ({count} items checked)'**
  String pdfVerified(int count);

  /// No description provided for @pdfDifferences.
  ///
  /// In en, this message translates to:
  /// **'Checked against the official PDF: {differs} differ, {missing} not in the PDF, {extra} only in the PDF'**
  String pdfDifferences(int differs, int missing, int extra);

  /// No description provided for @pdfShowDifferences.
  ///
  /// In en, this message translates to:
  /// **'Show differences'**
  String get pdfShowDifferences;

  /// No description provided for @pdfShowAll.
  ///
  /// In en, this message translates to:
  /// **'Show all'**
  String get pdfShowAll;

  /// No description provided for @pdfUnreadable.
  ///
  /// In en, this message translates to:
  /// **'The official PDF could not be read for checking.'**
  String get pdfUnreadable;

  /// No description provided for @pdfNotAvailable.
  ///
  /// In en, this message translates to:
  /// **'No official PDF to check against yet.'**
  String get pdfNotAvailable;

  /// No description provided for @pdfFallbackUnavailable.
  ///
  /// In en, this message translates to:
  /// **'The online list could not be loaded. These items were read from the official PDF.'**
  String get pdfFallbackUnavailable;

  /// No description provided for @pdfFallbackEmpty.
  ///
  /// In en, this message translates to:
  /// **'The online list is empty. These items were read from the official PDF.'**
  String get pdfFallbackEmpty;

  /// No description provided for @pdfDiffersBadge.
  ///
  /// In en, this message translates to:
  /// **'Differs from PDF'**
  String get pdfDiffersBadge;

  /// No description provided for @pdfNotInPdfBadge.
  ///
  /// In en, this message translates to:
  /// **'Not in PDF'**
  String get pdfNotInPdfBadge;

  /// No description provided for @pdfOnlyTitle.
  ///
  /// In en, this message translates to:
  /// **'Only in the official PDF'**
  String get pdfOnlyTitle;

  /// No description provided for @courtWise.
  ///
  /// In en, this message translates to:
  /// **'Court-wise'**
  String get courtWise;

  /// No description provided for @advocateCodeWise.
  ///
  /// In en, this message translates to:
  /// **'Advocate code'**
  String get advocateCodeWise;

  /// No description provided for @advocateLookupHint.
  ///
  /// In en, this message translates to:
  /// **'Enter an advocate code'**
  String get advocateLookupHint;

  /// No description provided for @advocateLookupView.
  ///
  /// In en, this message translates to:
  /// **'View'**
  String get advocateLookupView;

  /// No description provided for @advocateLookupIntro.
  ///
  /// In en, this message translates to:
  /// **'Enter any advocate\'s code to see their cases in the cause list.'**
  String get advocateLookupIntro;

  /// No description provided for @advocateLookupSource.
  ///
  /// In en, this message translates to:
  /// **'From the High Court\'s Lexika service. Its dates can be a day behind the Daily list.'**
  String get advocateLookupSource;

  /// No description provided for @advocateLookupRecent.
  ///
  /// In en, this message translates to:
  /// **'Recent'**
  String get advocateLookupRecent;

  /// No description provided for @advocateLookupInvalid.
  ///
  /// In en, this message translates to:
  /// **'Enter digits only (up to 8).'**
  String get advocateLookupInvalid;

  /// No description provided for @errAdvocateNotFound.
  ///
  /// In en, this message translates to:
  /// **'No advocate was found for this code. Check the code and try again.'**
  String get errAdvocateNotFound;

  /// No description provided for @errTooManyLookups.
  ///
  /// In en, this message translates to:
  /// **'Too many advocate lookups. Please wait a few minutes and try again.'**
  String get errTooManyLookups;

  /// No description provided for @quickAccess.
  ///
  /// In en, this message translates to:
  /// **'Quick Access'**
  String get quickAccess;

  /// No description provided for @sectionCauseLists.
  ///
  /// In en, this message translates to:
  /// **'Cause lists'**
  String get sectionCauseLists;

  /// No description provided for @sectionAccount.
  ///
  /// In en, this message translates to:
  /// **'Account'**
  String get sectionAccount;

  /// No description provided for @sectionAppearance.
  ///
  /// In en, this message translates to:
  /// **'Appearance'**
  String get sectionAppearance;

  /// No description provided for @sectionData.
  ///
  /// In en, this message translates to:
  /// **'Data and privacy'**
  String get sectionData;

  /// No description provided for @stepOf.
  ///
  /// In en, this message translates to:
  /// **'Step {current} of {total}'**
  String stepOf(int current, int total);

  /// No description provided for @viewAll.
  ///
  /// In en, this message translates to:
  /// **'View All'**
  String get viewAll;

  /// No description provided for @liveDisplayBoard.
  ///
  /// In en, this message translates to:
  /// **'Live Display Board'**
  String get liveDisplayBoard;

  /// No description provided for @courtShortName.
  ///
  /// In en, this message translates to:
  /// **'AP High Court'**
  String get courtShortName;

  /// No description provided for @justiceForAll.
  ///
  /// In en, this message translates to:
  /// **'Justice for All'**
  String get justiceForAll;

  /// No description provided for @justiceForAllSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Empowering Advocates with Smart Legal Tools'**
  String get justiceForAllSubtitle;

  /// No description provided for @filterAll.
  ///
  /// In en, this message translates to:
  /// **'All'**
  String get filterAll;

  /// No description provided for @savingPdf.
  ///
  /// In en, this message translates to:
  /// **'Saving PDF…'**
  String get savingPdf;

  /// No description provided for @pdfSaved.
  ///
  /// In en, this message translates to:
  /// **'PDF saved to {location}'**
  String pdfSaved(String location);

  /// No description provided for @pdfAlreadySaved.
  ///
  /// In en, this message translates to:
  /// **'This PDF is already saved in {location}'**
  String pdfAlreadySaved(String location);

  /// No description provided for @pdfSaveFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not save the PDF. Please try again.'**
  String get pdfSaveFailed;

  /// No description provided for @pdfSavePermission.
  ///
  /// In en, this message translates to:
  /// **'Allow storage access to save PDFs on this device.'**
  String get pdfSavePermission;

  /// No description provided for @liveAllCourts.
  ///
  /// In en, this message translates to:
  /// **'All courts'**
  String get liveAllCourts;

  /// No description provided for @liveFavouriteAdvocates.
  ///
  /// In en, this message translates to:
  /// **'Favourite advocates'**
  String get liveFavouriteAdvocates;

  /// No description provided for @liveMonitoringActive.
  ///
  /// In en, this message translates to:
  /// **'Live monitoring active · Refreshes every {seconds} seconds · Last updated {time}'**
  String liveMonitoringActive(int seconds, String time);

  /// No description provided for @liveMonitoringPaused.
  ///
  /// In en, this message translates to:
  /// **'Auto-refresh is off · Last updated {time}'**
  String liveMonitoringPaused(String time);

  /// No description provided for @liveColPriority.
  ///
  /// In en, this message translates to:
  /// **'Pri'**
  String get liveColPriority;

  /// No description provided for @liveColCourt.
  ///
  /// In en, this message translates to:
  /// **'Ct'**
  String get liveColCourt;

  /// No description provided for @liveColAdvocate.
  ///
  /// In en, this message translates to:
  /// **'Adv'**
  String get liveColAdvocate;

  /// No description provided for @liveColCurrent.
  ///
  /// In en, this message translates to:
  /// **'Curr'**
  String get liveColCurrent;

  /// No description provided for @liveColItem.
  ///
  /// In en, this message translates to:
  /// **'Item'**
  String get liveColItem;

  /// No description provided for @liveColAhead.
  ///
  /// In en, this message translates to:
  /// **'Ahd'**
  String get liveColAhead;

  /// No description provided for @liveColEta.
  ///
  /// In en, this message translates to:
  /// **'ETA'**
  String get liveColEta;

  /// No description provided for @liveEtaNow.
  ///
  /// In en, this message translates to:
  /// **'Now'**
  String get liveEtaNow;

  /// No description provided for @liveRowSemantics.
  ///
  /// In en, this message translates to:
  /// **'Priority {priority}, court {court}, your item {item}, court now at {current}, {ahead} items ahead, estimated {eta}'**
  String liveRowSemantics(
    int priority,
    String court,
    String item,
    String current,
    String ahead,
    String eta,
  );

  /// No description provided for @liveTableHint.
  ///
  /// In en, this message translates to:
  /// **'Tap a row or item number to open the case. Ahd = items ahead; ETA from the court\'s pace today.'**
  String get liveTableHint;

  /// No description provided for @liveNoFavouriteAdvocates.
  ///
  /// In en, this message translates to:
  /// **'Add favourite advocates to follow their matters on the live display.'**
  String get liveNoFavouriteAdvocates;

  /// No description provided for @liveFavouritesAll.
  ///
  /// In en, this message translates to:
  /// **'All favourites · {count}'**
  String liveFavouritesAll(int count);

  /// No description provided for @favouriteNoMattersToday.
  ///
  /// In en, this message translates to:
  /// **'No matters listed today.'**
  String get favouriteNoMattersToday;

  /// No description provided for @favouriteListNotOffered.
  ///
  /// In en, this message translates to:
  /// **'Waiting for the official cause list for this date. Automatic checks will continue.'**
  String get favouriteListNotOffered;

  /// No description provided for @favouriteListError.
  ///
  /// In en, this message translates to:
  /// **'Could not load this advocate\'s cause list.'**
  String get favouriteListError;

  /// No description provided for @caseDetailsUnavailable.
  ///
  /// In en, this message translates to:
  /// **'Case details are not available for this item.'**
  String get caseDetailsUnavailable;

  /// No description provided for @mattersAndCourts.
  ///
  /// In en, this message translates to:
  /// **'{matters, plural, =1{1 matter} other{{matters} matters}} · {courts, plural, =1{1 court} other{{courts} courts}}'**
  String mattersAndCourts(int matters, int courts);

  /// No description provided for @viewDetails.
  ///
  /// In en, this message translates to:
  /// **'View Details'**
  String get viewDetails;

  /// No description provided for @homeNoFavouriteAdvocates.
  ///
  /// In en, this message translates to:
  /// **'No favourite advocates yet. Add advocates in Favourites to see their cases here.'**
  String get homeNoFavouriteAdvocates;

  /// No description provided for @addFavouriteAdvocates.
  ///
  /// In en, this message translates to:
  /// **'Add favourite advocates'**
  String get addFavouriteAdvocates;

  /// No description provided for @sortedByItemNumber.
  ///
  /// In en, this message translates to:
  /// **'Sorted by item number across all courts'**
  String get sortedByItemNumber;

  /// No description provided for @caseCompleted.
  ///
  /// In en, this message translates to:
  /// **'Case Completed'**
  String get caseCompleted;

  /// No description provided for @liveOfficeChip.
  ///
  /// In en, this message translates to:
  /// **'OFFICE · {count}'**
  String liveOfficeChip(int count);

  /// No description provided for @liveAlertsChip.
  ///
  /// In en, this message translates to:
  /// **'CUSTOM ALERTS · {count}'**
  String liveAlertsChip(int count);

  /// No description provided for @customAlertButton.
  ///
  /// In en, this message translates to:
  /// **'Custom Alert'**
  String get customAlertButton;

  /// No description provided for @addCustomAlert.
  ///
  /// In en, this message translates to:
  /// **'Add Custom Alert'**
  String get addCustomAlert;

  /// No description provided for @hearingDate.
  ///
  /// In en, this message translates to:
  /// **'Hearing date: {date}'**
  String hearingDate(String date);

  /// No description provided for @courtLabel.
  ///
  /// In en, this message translates to:
  /// **'Court'**
  String get courtLabel;

  /// No description provided for @itemNumberLabel.
  ///
  /// In en, this message translates to:
  /// **'Item number'**
  String get itemNumberLabel;

  /// No description provided for @customAlertItemHelp.
  ///
  /// In en, this message translates to:
  /// **'Use the exact item shown on the board or cause list, e.g. 36, 24.1 or S-3.'**
  String get customAlertItemHelp;

  /// No description provided for @optionalLabel.
  ///
  /// In en, this message translates to:
  /// **'Optional label'**
  String get optionalLabel;

  /// No description provided for @saveAlert.
  ///
  /// In en, this message translates to:
  /// **'Save Alert'**
  String get saveAlert;

  /// No description provided for @customAlertCourtRequired.
  ///
  /// In en, this message translates to:
  /// **'Choose a court.'**
  String get customAlertCourtRequired;

  /// No description provided for @customAlertItemInvalid.
  ///
  /// In en, this message translates to:
  /// **'Enter the item number exactly as shown, e.g. 36 or 24.1.'**
  String get customAlertItemInvalid;

  /// No description provided for @customAlertSaved.
  ///
  /// In en, this message translates to:
  /// **'Custom alert saved.'**
  String get customAlertSaved;

  /// No description provided for @noCustomAlerts.
  ///
  /// In en, this message translates to:
  /// **'No custom alerts for today. Add one to be told as the court approaches an item.'**
  String get noCustomAlerts;

  /// No description provided for @liveColLabel.
  ///
  /// In en, this message translates to:
  /// **'Label'**
  String get liveColLabel;

  /// No description provided for @customAlertsHint.
  ///
  /// In en, this message translates to:
  /// **'You are notified when the board is within 10, 5, 3 and 2 items, and when it reaches the item. Tap a row for the case details or to remove an alert.'**
  String get customAlertsHint;

  /// No description provided for @customAlertSheetNote.
  ///
  /// In en, this message translates to:
  /// **'Notifications come from the APHC display board, counted by main item number: within 10, 5, 3 and 2 items, and when it reaches this item.'**
  String get customAlertSheetNote;

  /// No description provided for @deleteAlert.
  ///
  /// In en, this message translates to:
  /// **'Delete alert'**
  String get deleteAlert;

  /// No description provided for @officeNoMattersToday.
  ///
  /// In en, this message translates to:
  /// **'No tracked matters for your favourite advocates today.'**
  String get officeNoMattersToday;

  /// No description provided for @liveColStatus.
  ///
  /// In en, this message translates to:
  /// **'Status'**
  String get liveColStatus;

  /// No description provided for @liveColBench.
  ///
  /// In en, this message translates to:
  /// **'Bench'**
  String get liveColBench;

  /// No description provided for @allCourtsTableHint.
  ///
  /// In en, this message translates to:
  /// **'Tap a court to open its daily cause list.'**
  String get allCourtsTableHint;

  /// No description provided for @goodMorning.
  ///
  /// In en, this message translates to:
  /// **'Good morning'**
  String get goodMorning;

  /// No description provided for @goodAfternoon.
  ///
  /// In en, this message translates to:
  /// **'Good afternoon'**
  String get goodAfternoon;

  /// No description provided for @goodEvening.
  ///
  /// In en, this message translates to:
  /// **'Good evening'**
  String get goodEvening;

  /// No description provided for @trackedMattersToday.
  ///
  /// In en, this message translates to:
  /// **'You have {count, plural, =0{no tracked matters} =1{1 tracked matter} other{{count} tracked matters}} today.'**
  String trackedMattersToday(int count);

  /// No description provided for @trackedMattersChecking.
  ///
  /// In en, this message translates to:
  /// **'Checking today\'s tracked matters…'**
  String get trackedMattersChecking;

  /// No description provided for @officePdfPrompt.
  ///
  /// In en, this message translates to:
  /// **'Generate or download today\'s comprehensive office PDF'**
  String get officePdfPrompt;

  /// No description provided for @officePdf.
  ///
  /// In en, this message translates to:
  /// **'Office PDF'**
  String get officePdf;

  /// No description provided for @liveInSession.
  ///
  /// In en, this message translates to:
  /// **'In session'**
  String get liveInSession;

  /// No description provided for @liveCourtsShort.
  ///
  /// In en, this message translates to:
  /// **'Live Courts'**
  String get liveCourtsShort;

  /// No description provided for @prefCaseCompletion.
  ///
  /// In en, this message translates to:
  /// **'Case completion notifications'**
  String get prefCaseCompletion;

  /// No description provided for @prefMatterClash.
  ///
  /// In en, this message translates to:
  /// **'Matter clash notifications'**
  String get prefMatterClash;

  /// No description provided for @pushDeniedNotice.
  ///
  /// In en, this message translates to:
  /// **'Notifications are turned off for AdvocateMate in your phone\'s settings. Turn them on there to get alerts on your phone.'**
  String get pushDeniedNotice;

  /// No description provided for @navLive.
  ///
  /// In en, this message translates to:
  /// **'Live'**
  String get navLive;

  /// No description provided for @causeListMonitoring.
  ///
  /// In en, this message translates to:
  /// **'Cause List Monitoring'**
  String get causeListMonitoring;

  /// No description provided for @monConfigured.
  ///
  /// In en, this message translates to:
  /// **'Configured Courts'**
  String get monConfigured;

  /// No description provided for @monObserved.
  ///
  /// In en, this message translates to:
  /// **'Observed on Upload Board'**
  String get monObserved;

  /// No description provided for @monUploaded.
  ///
  /// In en, this message translates to:
  /// **'Uploaded Courts'**
  String get monUploaded;

  /// No description provided for @monPending.
  ///
  /// In en, this message translates to:
  /// **'Pending Among Observed'**
  String get monPending;

  /// No description provided for @monNotObserved.
  ///
  /// In en, this message translates to:
  /// **'Not Observed'**
  String get monNotObserved;

  /// No description provided for @monNotSitting.
  ///
  /// In en, this message translates to:
  /// **'Not Sitting / Not Applicable'**
  String get monNotSitting;

  /// No description provided for @monTracked.
  ///
  /// In en, this message translates to:
  /// **'Matters Tracked'**
  String get monTracked;

  /// No description provided for @monNote.
  ///
  /// In en, this message translates to:
  /// **'Not observed means status unknown; absence does not establish pending or not sitting.'**
  String get monNote;

  /// No description provided for @monNotObservedList.
  ///
  /// In en, this message translates to:
  /// **'Not observed (status unknown): {courts}'**
  String monNotObservedList(String courts);

  /// No description provided for @monPendingList.
  ///
  /// In en, this message translates to:
  /// **'Pending: {courts}'**
  String monPendingList(String courts);

  /// No description provided for @monNotSittingList.
  ///
  /// In en, this message translates to:
  /// **'Not sitting / not applicable: {courts}'**
  String monNotSittingList(String courts);

  /// No description provided for @privacyPolicy.
  ///
  /// In en, this message translates to:
  /// **'Privacy policy'**
  String get privacyPolicy;

  /// No description provided for @deleteAccount.
  ///
  /// In en, this message translates to:
  /// **'Delete account'**
  String get deleteAccount;

  /// No description provided for @deleteAccountSubtitle.
  ///
  /// In en, this message translates to:
  /// **'How to ask us to delete your account and data'**
  String get deleteAccountSubtitle;

  /// No description provided for @linkOpenFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not open the page. Visit {url} in your browser.'**
  String linkOpenFailed(String url);

  /// No description provided for @navCauseList.
  ///
  /// In en, this message translates to:
  /// **'Cause List'**
  String get navCauseList;

  /// No description provided for @savedAndFavourites.
  ///
  /// In en, this message translates to:
  /// **'Favourites & saved cases'**
  String get savedAndFavourites;

  /// No description provided for @trackedMattersOn.
  ///
  /// In en, this message translates to:
  /// **'You have {count, plural, =0{no tracked matters} =1{1 tracked matter} other{{count} tracked matters}} for {date}.'**
  String trackedMattersOn(int count, String date);

  /// No description provided for @monPendingCourtsNone.
  ///
  /// In en, this message translates to:
  /// **'Every sitting court has uploaded its cause list.'**
  String get monPendingCourtsNone;

  /// No description provided for @advMattersAcross.
  ///
  /// In en, this message translates to:
  /// **'{matters, plural, =1{1 matter} other{{matters} matters}} across {publications, plural, =1{1 publication} other{{publications} publications}}'**
  String advMattersAcross(int matters, int publications);

  /// No description provided for @catDaily.
  ///
  /// In en, this message translates to:
  /// **'Daily'**
  String get catDaily;

  /// No description provided for @catWeekly.
  ///
  /// In en, this message translates to:
  /// **'Weekly'**
  String get catWeekly;

  /// No description provided for @catSupplementary.
  ///
  /// In en, this message translates to:
  /// **'Supplementary'**
  String get catSupplementary;

  /// No description provided for @catPassedOver.
  ///
  /// In en, this message translates to:
  /// **'Passed Over'**
  String get catPassedOver;

  /// No description provided for @categoryCount.
  ///
  /// In en, this message translates to:
  /// **'{category} · {count, plural, =1{1 matter} other{{count} matters}}'**
  String categoryCount(String category, int count);

  /// No description provided for @mattersCount.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =0{No matters} =1{1 matter} other{{count} matters}}'**
  String mattersCount(int count);

  /// No description provided for @courtsCount.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 court} other{{count} courts}}'**
  String courtsCount(int count);

  /// No description provided for @courtEarliestItem.
  ///
  /// In en, this message translates to:
  /// **'{court} · Earliest item {item}'**
  String courtEarliestItem(String court, String item);

  /// No description provided for @singleBench.
  ///
  /// In en, this message translates to:
  /// **'Single Bench'**
  String get singleBench;

  /// No description provided for @divisionBench.
  ///
  /// In en, this message translates to:
  /// **'Division Bench'**
  String get divisionBench;

  /// No description provided for @benchNotPublished.
  ///
  /// In en, this message translates to:
  /// **'Bench not published yet for this date.'**
  String get benchNotPublished;

  /// No description provided for @currentItemLabel.
  ///
  /// In en, this message translates to:
  /// **'Current item'**
  String get currentItemLabel;

  /// No description provided for @unavailable.
  ///
  /// In en, this message translates to:
  /// **'Unavailable'**
  String get unavailable;

  /// No description provided for @matchedMatters.
  ///
  /// In en, this message translates to:
  /// **'Matched matters'**
  String get matchedMatters;

  /// No description provided for @earliestListedItem.
  ///
  /// In en, this message translates to:
  /// **'Earliest listed item'**
  String get earliestListedItem;

  /// No description provided for @listLabel.
  ///
  /// In en, this message translates to:
  /// **'{list} Cause List'**
  String listLabel(String list);

  /// No description provided for @advNoMattersOn.
  ///
  /// In en, this message translates to:
  /// **'No matters are listed for this advocate on {date}.'**
  String advNoMattersOn(String date);

  /// No description provided for @courtCauseListPdf.
  ///
  /// In en, this message translates to:
  /// **'Court cause list PDF'**
  String get courtCauseListPdf;

  /// No description provided for @causeListTools.
  ///
  /// In en, this message translates to:
  /// **'Cause List Tools'**
  String get causeListTools;

  /// No description provided for @causeListSelectAdvocate.
  ///
  /// In en, this message translates to:
  /// **'Select an advocate to view only their cause list'**
  String get causeListSelectAdvocate;

  /// No description provided for @myListChip.
  ///
  /// In en, this message translates to:
  /// **'My list'**
  String get myListChip;

  /// No description provided for @liveNowInCourt.
  ///
  /// In en, this message translates to:
  /// **'Now in Court {court}'**
  String liveNowInCourt(String court);

  /// No description provided for @liveBoardShowing.
  ///
  /// In en, this message translates to:
  /// **'Board shows {item}'**
  String liveBoardShowing(String item);

  /// No description provided for @liveNoCurrentItem.
  ///
  /// In en, this message translates to:
  /// **'The display board is not showing an item for this court right now.'**
  String get liveNoCurrentItem;

  /// No description provided for @liveCurrentNotInList.
  ///
  /// In en, this message translates to:
  /// **'Item {item} is not in the synced cause list for this court and date.'**
  String liveCurrentNotInList(String item);

  /// No description provided for @customAlertDetails.
  ///
  /// In en, this message translates to:
  /// **'Custom Alert Details'**
  String get customAlertDetails;

  /// No description provided for @customAlertCasesUnavailable.
  ///
  /// In en, this message translates to:
  /// **'Custom Alert case information is unavailable. The court\'s cause list has not been synced for this date yet.'**
  String get customAlertCasesUnavailable;

  /// No description provided for @trackedAdvocatesLabel.
  ///
  /// In en, this message translates to:
  /// **'Tracked advocate: {names}'**
  String trackedAdvocatesLabel(String names);

  /// No description provided for @favouriteAdvocateDetails.
  ///
  /// In en, this message translates to:
  /// **'Favourite Advocate Details'**
  String get favouriteAdvocateDetails;

  /// No description provided for @causeListPdf.
  ///
  /// In en, this message translates to:
  /// **'Cause List PDF'**
  String get causeListPdf;

  /// No description provided for @viewCauseList.
  ///
  /// In en, this message translates to:
  /// **'View Cause List'**
  String get viewCauseList;

  /// No description provided for @firstCourtItem.
  ///
  /// In en, this message translates to:
  /// **'First: {court} · Item {item}'**
  String firstCourtItem(String court, String item);

  /// No description provided for @advanceCauseList.
  ///
  /// In en, this message translates to:
  /// **'Advance Cause List'**
  String get advanceCauseList;

  /// No description provided for @downloadCauseList.
  ///
  /// In en, this message translates to:
  /// **'Download Cause List'**
  String get downloadCauseList;

  /// No description provided for @toolWeeklyHint.
  ///
  /// In en, this message translates to:
  /// **'Review this week\'s matched matters.'**
  String get toolWeeklyHint;

  /// No description provided for @toolAdvanceHint.
  ///
  /// In en, this message translates to:
  /// **'Open the AP High Court advanced cause-list search.'**
  String get toolAdvanceHint;

  /// No description provided for @toolDownloadHint.
  ///
  /// In en, this message translates to:
  /// **'Download the AP High Court weekly PDF.'**
  String get toolDownloadHint;

  /// No description provided for @liveWaitingPublication.
  ///
  /// In en, this message translates to:
  /// **'Waiting for an accepted official publication for today\'s IST hearing date'**
  String get liveWaitingPublication;

  /// No description provided for @monPendingAmongObserved.
  ///
  /// In en, this message translates to:
  /// **'Pending among observed ({count})'**
  String monPendingAmongObserved(int count);

  /// No description provided for @earliestItemLine.
  ///
  /// In en, this message translates to:
  /// **'Earliest item {item}'**
  String earliestItemLine(String item);

  /// No description provided for @tabCases.
  ///
  /// In en, this message translates to:
  /// **'Cases'**
  String get tabCases;

  /// No description provided for @tabSittingNote.
  ///
  /// In en, this message translates to:
  /// **'Sitting Note'**
  String get tabSittingNote;

  /// No description provided for @tabCourtInfo.
  ///
  /// In en, this message translates to:
  /// **'Court Info'**
  String get tabCourtInfo;

  /// No description provided for @headingUnavailable.
  ///
  /// In en, this message translates to:
  /// **'Heading unavailable'**
  String get headingUnavailable;

  /// No description provided for @independentMatters.
  ///
  /// In en, this message translates to:
  /// **'Independent matters'**
  String get independentMatters;

  /// No description provided for @connectedMatters.
  ///
  /// In en, this message translates to:
  /// **'Connected matters'**
  String get connectedMatters;

  /// No description provided for @courtAvailable.
  ///
  /// In en, this message translates to:
  /// **'Court is available.'**
  String get courtAvailable;

  /// No description provided for @courtInSession.
  ///
  /// In en, this message translates to:
  /// **'Court is in session.'**
  String get courtInSession;

  /// No description provided for @courtNotSitting.
  ///
  /// In en, this message translates to:
  /// **'Court is not sitting on this date.'**
  String get courtNotSitting;

  /// No description provided for @suggestedAction.
  ///
  /// In en, this message translates to:
  /// **'Suggested action: {action}'**
  String suggestedAction(String action);

  /// No description provided for @suggestCheckLive.
  ///
  /// In en, this message translates to:
  /// **'Check live status'**
  String get suggestCheckLive;

  /// No description provided for @suggestProceed.
  ///
  /// In en, this message translates to:
  /// **'Proceed to this court based on item priority.'**
  String get suggestProceed;

  /// No description provided for @suggestNotSitting.
  ///
  /// In en, this message translates to:
  /// **'Check the court\'s notice before going.'**
  String get suggestNotSitting;

  /// No description provided for @currentItemChip.
  ///
  /// In en, this message translates to:
  /// **'Current item {item}'**
  String currentItemChip(String item);

  /// No description provided for @matchedMattersChip.
  ///
  /// In en, this message translates to:
  /// **'Matched matters {count}'**
  String matchedMattersChip(int count);

  /// No description provided for @earliestListedChip.
  ///
  /// In en, this message translates to:
  /// **'Earliest listed item {item}'**
  String earliestListedChip(String item);

  /// No description provided for @infoCourt.
  ///
  /// In en, this message translates to:
  /// **'Court'**
  String get infoCourt;

  /// No description provided for @infoBenchType.
  ///
  /// In en, this message translates to:
  /// **'Bench type'**
  String get infoBenchType;

  /// No description provided for @infoJudges.
  ///
  /// In en, this message translates to:
  /// **'Judges'**
  String get infoJudges;

  /// No description provided for @infoListHeading.
  ///
  /// In en, this message translates to:
  /// **'Official list heading'**
  String get infoListHeading;

  /// No description provided for @infoSittingTime.
  ///
  /// In en, this message translates to:
  /// **'Sitting time'**
  String get infoSittingTime;

  /// No description provided for @infoProceedingMode.
  ///
  /// In en, this message translates to:
  /// **'Proceeding mode'**
  String get infoProceedingMode;

  /// No description provided for @infoLiveStatus.
  ///
  /// In en, this message translates to:
  /// **'Live status'**
  String get infoLiveStatus;

  /// No description provided for @infoSuggestion.
  ///
  /// In en, this message translates to:
  /// **'Suggestion'**
  String get infoSuggestion;

  /// No description provided for @sittingNoteNone.
  ///
  /// In en, this message translates to:
  /// **'No sitting note is published for this court yet.'**
  String get sittingNoteNone;

  /// No description provided for @toolDailyHint.
  ///
  /// In en, this message translates to:
  /// **'Court-wise daily cause list and advocate-wise search.'**
  String get toolDailyHint;

  /// No description provided for @toolSupplementaryHint.
  ///
  /// In en, this message translates to:
  /// **'Matters added after the daily list was published.'**
  String get toolSupplementaryHint;

  /// No description provided for @toolPassedOverHint.
  ///
  /// In en, this message translates to:
  /// **'Items the courts passed over today.'**
  String get toolPassedOverHint;

  /// No description provided for @additionalCaseDetails.
  ///
  /// In en, this message translates to:
  /// **'Additional Case Details'**
  String get additionalCaseDetails;

  /// No description provided for @acdPrayer.
  ///
  /// In en, this message translates to:
  /// **'Prayer'**
  String get acdPrayer;

  /// No description provided for @acdIaSr.
  ///
  /// In en, this message translates to:
  /// **'IA-SR Filings'**
  String get acdIaSr;

  /// No description provided for @acdMp.
  ///
  /// In en, this message translates to:
  /// **'Miscellaneous Petitions'**
  String get acdMp;

  /// No description provided for @acdUsr.
  ///
  /// In en, this message translates to:
  /// **'USR Filings'**
  String get acdUsr;

  /// No description provided for @acdOther.
  ///
  /// In en, this message translates to:
  /// **'Vakalat and Other Filings'**
  String get acdOther;

  /// No description provided for @acdConnected.
  ///
  /// In en, this message translates to:
  /// **'Connected Cases'**
  String get acdConnected;

  /// No description provided for @acdLower.
  ///
  /// In en, this message translates to:
  /// **'Lower-Court Records'**
  String get acdLower;

  /// No description provided for @acdOrders.
  ///
  /// In en, this message translates to:
  /// **'Complete Order History'**
  String get acdOrders;

  /// No description provided for @acdCino.
  ///
  /// In en, this message translates to:
  /// **'CINO and Source/SR Number'**
  String get acdCino;

  /// No description provided for @acdScrutiny.
  ///
  /// In en, this message translates to:
  /// **'Scrutiny and Registration Information'**
  String get acdScrutiny;

  /// No description provided for @acdHistoricalJudges.
  ///
  /// In en, this message translates to:
  /// **'Historical Judges'**
  String get acdHistoricalJudges;

  /// No description provided for @acdNotProvided.
  ///
  /// In en, this message translates to:
  /// **'Details not provided'**
  String get acdNotProvided;

  /// No description provided for @acdLoading.
  ///
  /// In en, this message translates to:
  /// **'Loading details from the High Court…'**
  String get acdLoading;

  /// No description provided for @acdFailed.
  ///
  /// In en, this message translates to:
  /// **'The High Court\'s case page could not be read just now.'**
  String get acdFailed;

  /// No description provided for @acdNotFound.
  ///
  /// In en, this message translates to:
  /// **'The High Court has no additional details for this case.'**
  String get acdNotFound;

  /// No description provided for @acdStale.
  ///
  /// In en, this message translates to:
  /// **'Showing saved details. The High Court website could not be reached.'**
  String get acdStale;

  /// No description provided for @acdSource.
  ///
  /// In en, this message translates to:
  /// **'Source: High Court of Andhra Pradesh (aphc.gov.in)'**
  String get acdSource;

  /// No description provided for @acdViewOrder.
  ///
  /// In en, this message translates to:
  /// **'View order'**
  String get acdViewOrder;

  /// No description provided for @acdCopy.
  ///
  /// In en, this message translates to:
  /// **'Copy case details'**
  String get acdCopy;

  /// No description provided for @acdCopied.
  ///
  /// In en, this message translates to:
  /// **'Case details copied'**
  String get acdCopied;

  /// No description provided for @monLastSync.
  ///
  /// In en, this message translates to:
  /// **'Last checked: {time}'**
  String monLastSync(String time);

  /// No description provided for @monNextCheck.
  ///
  /// In en, this message translates to:
  /// **'Next check: {time}'**
  String monNextCheck(String time);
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
      <String>['en', 'te'].contains(locale.languageCode);

  @override
  bool shouldReload(_AppLocalizationsDelegate old) => false;
}

AppLocalizations lookupAppLocalizations(Locale locale) {
  // Lookup logic when only language code is specified.
  switch (locale.languageCode) {
    case 'en':
      return AppLocalizationsEn();
    case 'te':
      return AppLocalizationsTe();
  }

  throw FlutterError(
    'AppLocalizations.delegate failed to load unsupported locale "$locale". This is likely '
    'an issue with the localizations generation tool. Please file an issue '
    'on GitHub with a reproducible sample app and the gen-l10n configuration '
    'that was used.',
  );
}
