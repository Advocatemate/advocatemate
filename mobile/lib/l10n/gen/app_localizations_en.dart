// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for English (`en`).
class AppLocalizationsEn extends AppLocalizations {
  AppLocalizationsEn([String locale = 'en']) : super(locale);

  @override
  String get appName => 'AdvocateMate';

  @override
  String get appTagline => 'Justice. Knowledge. Always Within Reach.';

  @override
  String get navHome => 'Home';

  @override
  String get navMyCauseList => 'My List';

  @override
  String get navSearch => 'Search';

  @override
  String get navFavourites => 'Saved';

  @override
  String get navMore => 'More';

  @override
  String get dashboard => 'Dashboard';

  @override
  String welcome(String name) {
    return 'Welcome, $name';
  }

  @override
  String get advocateCode => 'Advocate Code';

  @override
  String get advocateCodeHint => 'Enter your APHC advocate code';

  @override
  String get continueAction => 'Continue';

  @override
  String get confirmAction => 'Confirm';

  @override
  String get cancel => 'Cancel';

  @override
  String get retry => 'Retry';

  @override
  String get refresh => 'Refresh';

  @override
  String get save => 'Save';

  @override
  String get share => 'Share';

  @override
  String get download => 'Download';

  @override
  String get logout => 'Log out';

  @override
  String get loginTitle => 'Sign in';

  @override
  String get today => 'Today';

  @override
  String get myCauseList => 'My Cause List';

  @override
  String get dailyCauseList => 'Daily Cause List';

  @override
  String get weeklyCauseList => 'Weekly Cause List';

  @override
  String get supplementaryCauseList => 'Supplementary Cause List';

  @override
  String get liveCourts => 'Live Court Display';

  @override
  String get searchCases => 'Search Cases';

  @override
  String get favouriteAdvocates => 'Favourite Advocates';

  @override
  String get favouriteCases => 'Saved Cases';

  @override
  String get notifications => 'Notifications';

  @override
  String get settings => 'Settings';

  @override
  String get profile => 'Profile';

  @override
  String get publicationStatus => 'Cause-list publication';

  @override
  String get selectDate => 'Select date';

  @override
  String get selectWeek => 'Select week';

  @override
  String court(String number) {
    return 'Court $number';
  }

  @override
  String itemNo(String number) {
    return 'Item $number';
  }

  @override
  String casesCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count cases',
      one: '1 case',
      zero: 'No cases',
    );
    return '$_temp0';
  }

  @override
  String get petitioner => 'Petitioner';

  @override
  String get respondent => 'Respondent';

  @override
  String get petitionerAdvocates => 'Petitioner advocates';

  @override
  String get respondentAdvocates => 'Respondent advocates';

  @override
  String get versus => 'vs';

  @override
  String lastUpdated(String time) {
    return 'Last updated $time';
  }

  @override
  String get offlineBanner =>
      'Showing saved information. This data may not be current.';

  @override
  String get staleBanner =>
      'The court website could not be reached. Showing the last saved copy.';

  @override
  String get liveStaleBanner =>
      'This display data is out of date. It is NOT the current court position.';

  @override
  String get liveNotCurrent => 'Not current';

  @override
  String get liveCurrent => 'Live';

  @override
  String get notInSession => 'Not in session';

  @override
  String get sessionStarted => 'Session started';

  @override
  String get currentItem => 'Current item';

  @override
  String get keptBack => 'Kept back';

  @override
  String get autoRefresh => 'Auto-refresh';

  @override
  String get emptyCauseList => 'No cases are listed for this date.';

  @override
  String get dateNotOffered =>
      'APHC has not published a list for this date yet.';

  @override
  String get emptyFavourites => 'Nothing saved yet.';

  @override
  String get emptyNotifications => 'You have no notifications.';

  @override
  String get emptySearch => 'No matching cases in saved court data.';

  @override
  String get searchHint => 'Case number, party or advocate';

  @override
  String get searchHistory => 'Recent searches';

  @override
  String get clearHistory => 'Clear history';

  @override
  String get filters => 'Filters';

  @override
  String get caseType => 'Case type';

  @override
  String get caseYear => 'Year';

  @override
  String get partyName => 'Party name';

  @override
  String get advocateName => 'Advocate name';

  @override
  String get sortBy => 'Sort';

  @override
  String get sortSequence => 'Court order';

  @override
  String get sortCaseNumber => 'Case number';

  @override
  String get caseDetails => 'Case details';

  @override
  String get caseIdentity => 'Case identity';

  @override
  String get caseInformation => 'Case information';

  @override
  String get parties => 'Parties';

  @override
  String get advocates => 'Advocates';

  @override
  String get vakalath => 'Vakalath';

  @override
  String get listingHistory => 'Listings seen';

  @override
  String get additionalInformation => 'Additional information';

  @override
  String get notYetAvailable => 'Not yet available';

  @override
  String get enrichmentPending => 'Fetching latest details from APHC…';

  @override
  String get enrichmentRunning => 'Retrieving case details…';

  @override
  String get enrichmentCompleted => 'Details up to date';

  @override
  String get enrichmentFailed => 'Could not retrieve latest details';

  @override
  String get enrichmentStale => 'Saved details may be out of date';

  @override
  String get caseSummaryPdf => 'Case summary (generated)';

  @override
  String get generatedPdfNotice =>
      'Generated by AdvocateMate from public APHC data. This is NOT an official court document or order.';

  @override
  String get officialOrdersUnavailable =>
      'Official order PDFs are not available yet.';

  @override
  String get weeklyPdf => 'Weekly list PDF';

  @override
  String get officialPdf => 'Official APHC PDF';

  @override
  String downloading(int percent) {
    return 'Downloading $percent%';
  }

  @override
  String page(int current, int total) {
    return 'Page $current of $total';
  }

  @override
  String get addFavourite => 'Save';

  @override
  String get removeFavourite => 'Remove';

  @override
  String get addAdvocate => 'Add advocate';

  @override
  String get language => 'Language';

  @override
  String get theme => 'Theme';

  @override
  String get themeSystem => 'System';

  @override
  String get themeLight => 'Light';

  @override
  String get themeDark => 'Dark';

  @override
  String get clearCache => 'Clear saved data';

  @override
  String get cacheCleared => 'Saved data cleared';

  @override
  String get notificationPreferences => 'Notification preferences';

  @override
  String get prefPublication => 'Case upload notifications';

  @override
  String get prefFavouriteAdvocates => 'Favourite advocate notifications';

  @override
  String get prefCaseUpdates => 'Case progress notifications';

  @override
  String get prefCourtBoard => 'Live court notifications';

  @override
  String get prefEnrichment => 'Case details ready';

  @override
  String get prefAnnouncements => 'Announcements';

  @override
  String get identityStatus => 'Identity verification';

  @override
  String get identityVerified => 'Verified';

  @override
  String get markAllRead => 'Mark all read';

  @override
  String get errorGeneric => 'Something went wrong. Please try again.';

  @override
  String get errorNetwork => 'No internet connection.';

  @override
  String get sessionExpired => 'Your session has ended. Please sign in again.';

  @override
  String source(String name) {
    return 'Source: $name';
  }

  @override
  String get about => 'About';

  @override
  String get dataNotice =>
      'Court data is retrieved from public Andhra Pradesh High Court sources. Always verify with the official cause list.';

  @override
  String get signInWithGoogle => 'Sign in with Google';

  @override
  String get googleSignInSubtitle =>
      'Use the Google account registered for your advocate code.';

  @override
  String get googleSignInNote =>
      'Your identity is verified automatically against the advocate registry.';

  @override
  String get advocateCodeTitle => 'Enter your Advocate Code';

  @override
  String signedInAsGoogle(String email) {
    return 'Signed in with Google as $email';
  }

  @override
  String get verifyAndContinue => 'Verify and continue';

  @override
  String get useDifferentAccount => 'Use a different Google account';

  @override
  String get continueWithoutAdvocateCode => 'Continue without Advocate Code';

  @override
  String get continueWithoutAdvocateCodeNote =>
      'You can add your code later by signing in again. Your own cause list needs the code.';

  @override
  String get switchGoogleAccount => 'Switch Google account';

  @override
  String get googleAccount => 'Google account';

  @override
  String get identityRegistryVerified =>
      'Verified against the advocate registry';

  @override
  String get errInvalidAdvocateCode =>
      'Invalid Advocate Code. Please check your code and try again.';

  @override
  String get errEmailMismatch =>
      'Your Google account email does not match the email registered for this advocate code. Please sign in with your registered email address.';

  @override
  String get errAdvocateAlreadyLinked =>
      'This advocate code is already linked to a different Google account.';

  @override
  String get errGoogleLinkedElsewhere =>
      'This Google account is already linked to a different advocate code.';

  @override
  String get errAdvocateNotEligible =>
      'This advocate code is not active for AdvocateMate access.';

  @override
  String get errRegistryEmailMissing =>
      'This advocate code has no registered email address, so it cannot be verified.';

  @override
  String get errGoogleCancelled => 'Google sign-in was cancelled.';

  @override
  String get errGoogleNotConfigured =>
      'Google sign-in is not set up in this version of the app.';

  @override
  String get errGoogleUnavailable =>
      'Google sign-in is not available on this device.';

  @override
  String get errGoogleEmailUnverified =>
      'Your Google account email is not verified.';

  @override
  String get errLinkExpired =>
      'Your Google sign-in expired. Please sign in again.';

  @override
  String get accessEndedNotEligible =>
      'Access ended: this advocate code is no longer active.';

  @override
  String get passedOverList => 'Passed-over list';

  @override
  String get passedOverIntro =>
      'Cases the court kept back (passed over), from the APHC display board.';

  @override
  String passedOverRecordedSince(String time) {
    return 'Recorded since $time';
  }

  @override
  String passedOverSummary(int total, int pending) {
    String _temp0 = intl.Intl.pluralLogic(
      total,
      locale: localeName,
      other: '$total items',
      one: '1 item',
    );
    return '$_temp0 · $pending pending';
  }

  @override
  String get passedOverNone =>
      'No passed-over items were recorded for this date.';

  @override
  String get passedOverPending => 'Pending';

  @override
  String get passedOverNoLongerPending => 'No longer pending';

  @override
  String get passedOverOffBoard => 'Off the board';

  @override
  String passedOverKeptAt(String time) {
    return 'Kept back at $time';
  }

  @override
  String passedOverNowAt(String item) {
    return 'Now at $item';
  }

  @override
  String passedOverItemNotFound(String item) {
    return 'Item $item (not found in the court\'s list)';
  }

  @override
  String get passedOverNote =>
      'Shows only what AdvocateMate saw while checking the board. Always confirm in court.';

  @override
  String get passedOverBoardStale =>
      'The display board has not updated recently. Statuses may be out of date.';

  @override
  String pdfVerified(int count) {
    return 'Matches the official PDF ($count items checked)';
  }

  @override
  String pdfDifferences(int differs, int missing, int extra) {
    return 'Checked against the official PDF: $differs differ, $missing not in the PDF, $extra only in the PDF';
  }

  @override
  String get pdfShowDifferences => 'Show differences';

  @override
  String get pdfShowAll => 'Show all';

  @override
  String get pdfUnreadable =>
      'The official PDF could not be read for checking.';

  @override
  String get pdfNotAvailable => 'No official PDF to check against yet.';

  @override
  String get pdfFallbackUnavailable =>
      'The online list could not be loaded. These items were read from the official PDF.';

  @override
  String get pdfFallbackEmpty =>
      'The online list is empty. These items were read from the official PDF.';

  @override
  String get pdfDiffersBadge => 'Differs from PDF';

  @override
  String get pdfNotInPdfBadge => 'Not in PDF';

  @override
  String get pdfOnlyTitle => 'Only in the official PDF';

  @override
  String get courtWise => 'Court-wise';

  @override
  String get advocateCodeWise => 'Advocate code';

  @override
  String get advocateLookupHint => 'Enter an advocate code';

  @override
  String get advocateLookupView => 'View';

  @override
  String get advocateLookupIntro =>
      'Enter any advocate\'s code to see their cases in the cause list.';

  @override
  String get advocateLookupSource =>
      'From the High Court\'s Lexika service. Its dates can be a day behind the Daily list.';

  @override
  String get advocateLookupRecent => 'Recent';

  @override
  String get advocateLookupInvalid => 'Enter digits only (up to 8).';

  @override
  String get errAdvocateNotFound =>
      'No advocate was found for this code. Check the code and try again.';

  @override
  String get errTooManyLookups =>
      'Too many advocate lookups. Please wait a few minutes and try again.';

  @override
  String get quickAccess => 'Quick Access';

  @override
  String get sectionCauseLists => 'Cause lists';

  @override
  String get sectionAccount => 'Account';

  @override
  String get sectionAppearance => 'Appearance';

  @override
  String get sectionData => 'Data and privacy';

  @override
  String stepOf(int current, int total) {
    return 'Step $current of $total';
  }

  @override
  String get viewAll => 'View All';

  @override
  String get liveDisplayBoard => 'Live Display Board';

  @override
  String get courtShortName => 'AP High Court';

  @override
  String get justiceForAll => 'Justice for All';

  @override
  String get justiceForAllSubtitle =>
      'Empowering Advocates with Smart Legal Tools';

  @override
  String get filterAll => 'All';

  @override
  String get savingPdf => 'Saving PDF…';

  @override
  String pdfSaved(String location) {
    return 'PDF saved to $location';
  }

  @override
  String pdfAlreadySaved(String location) {
    return 'This PDF is already saved in $location';
  }

  @override
  String get pdfSaveFailed => 'Could not save the PDF. Please try again.';

  @override
  String get pdfSavePermission =>
      'Allow storage access to save PDFs on this device.';

  @override
  String get liveAllCourts => 'All courts';

  @override
  String get liveFavouriteAdvocates => 'Favourite advocates';

  @override
  String liveMonitoringActive(int seconds, String time) {
    return 'Live monitoring active · Refreshes every $seconds seconds · Last updated $time';
  }

  @override
  String liveMonitoringPaused(String time) {
    return 'Auto-refresh is off · Last updated $time';
  }

  @override
  String get liveColPriority => 'Pri';

  @override
  String get liveColCourt => 'Ct';

  @override
  String get liveColAdvocate => 'Adv';

  @override
  String get liveColCurrent => 'Curr';

  @override
  String get liveColItem => 'Item';

  @override
  String get liveColAhead => 'Ahd';

  @override
  String get liveColEta => 'ETA';

  @override
  String get liveEtaNow => 'Now';

  @override
  String liveRowSemantics(
    int priority,
    String court,
    String item,
    String current,
    String ahead,
    String eta,
  ) {
    return 'Priority $priority, court $court, your item $item, court now at $current, $ahead items ahead, estimated $eta';
  }

  @override
  String get liveTableHint =>
      'Tap a row or item number to open the case. Ahd = items ahead; ETA from the court\'s pace today.';

  @override
  String get liveNoFavouriteAdvocates =>
      'Add favourite advocates to follow their matters on the live display.';

  @override
  String liveFavouritesAll(int count) {
    return 'All favourites · $count';
  }

  @override
  String get favouriteNoMattersToday => 'No matters listed today.';

  @override
  String get favouriteListNotOffered =>
      'Waiting for the official cause list for this date. Automatic checks will continue.';

  @override
  String get favouriteListError =>
      'Could not load this advocate\'s cause list.';

  @override
  String get caseDetailsUnavailable =>
      'Case details are not available for this item.';

  @override
  String mattersAndCourts(int matters, int courts) {
    String _temp0 = intl.Intl.pluralLogic(
      matters,
      locale: localeName,
      other: '$matters matters',
      one: '1 matter',
    );
    String _temp1 = intl.Intl.pluralLogic(
      courts,
      locale: localeName,
      other: '$courts courts',
      one: '1 court',
    );
    return '$_temp0 · $_temp1';
  }

  @override
  String get viewDetails => 'View Details';

  @override
  String get homeNoFavouriteAdvocates =>
      'No favourite advocates yet. Add advocates in Favourites to see their cases here.';

  @override
  String get addFavouriteAdvocates => 'Add favourite advocates';

  @override
  String get sortedByItemNumber => 'Sorted by item number across all courts';

  @override
  String get caseCompleted => 'Case Completed';

  @override
  String liveOfficeChip(int count) {
    return 'OFFICE · $count';
  }

  @override
  String liveAlertsChip(int count) {
    return 'CUSTOM ALERTS · $count';
  }

  @override
  String get customAlertButton => 'Custom Alert';

  @override
  String get addCustomAlert => 'Add Custom Alert';

  @override
  String hearingDate(String date) {
    return 'Hearing date: $date';
  }

  @override
  String get courtLabel => 'Court';

  @override
  String get itemNumberLabel => 'Item number';

  @override
  String get customAlertItemHelp =>
      'Use the exact item shown on the board or cause list, e.g. 36, 24.1 or S-3.';

  @override
  String get optionalLabel => 'Optional label';

  @override
  String get saveAlert => 'Save Alert';

  @override
  String get customAlertCourtRequired => 'Choose a court.';

  @override
  String get customAlertItemInvalid =>
      'Enter the item number exactly as shown, e.g. 36 or 24.1.';

  @override
  String get customAlertSaved => 'Custom alert saved.';

  @override
  String get noCustomAlerts =>
      'No custom alerts for today. Add one to be told as the court approaches an item.';

  @override
  String get liveColLabel => 'Label';

  @override
  String get customAlertsHint =>
      'You are notified when the board is within 10, 5, 3 and 2 items, and when it reaches the item. Tap a row for the case details or to remove an alert.';

  @override
  String get customAlertSheetNote =>
      'Notifications come from the APHC display board, counted by main item number: within 10, 5, 3 and 2 items, and when it reaches this item.';

  @override
  String get deleteAlert => 'Delete alert';

  @override
  String get officeNoMattersToday =>
      'No tracked matters for your favourite advocates today.';

  @override
  String get liveColStatus => 'Status';

  @override
  String get liveColBench => 'Bench';

  @override
  String get allCourtsTableHint => 'Tap a court to open its daily cause list.';

  @override
  String get goodMorning => 'Good morning';

  @override
  String get goodAfternoon => 'Good afternoon';

  @override
  String get goodEvening => 'Good evening';

  @override
  String trackedMattersToday(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count tracked matters',
      one: '1 tracked matter',
      zero: 'no tracked matters',
    );
    return 'You have $_temp0 today.';
  }

  @override
  String get trackedMattersChecking => 'Checking today\'s tracked matters…';

  @override
  String get officePdfPrompt =>
      'Generate or download today\'s comprehensive office PDF';

  @override
  String get officePdf => 'Office PDF';

  @override
  String get liveInSession => 'In session';

  @override
  String get liveCourtsShort => 'Live Courts';

  @override
  String get prefCaseCompletion => 'Case completion notifications';

  @override
  String get prefMatterClash => 'Matter clash notifications';

  @override
  String get pushDeniedNotice =>
      'Notifications are turned off for AdvocateMate in your phone\'s settings. Turn them on there to get alerts on your phone.';

  @override
  String get navLive => 'Live';

  @override
  String get causeListMonitoring => 'Cause List Monitoring';

  @override
  String get monConfigured => 'Configured Courts';

  @override
  String get monObserved => 'Observed on Upload Board';

  @override
  String get monUploaded => 'Uploaded Courts';

  @override
  String get monPending => 'Pending Among Observed';

  @override
  String get monNotObserved => 'Not Observed';

  @override
  String get monNotSitting => 'Not Sitting / Not Applicable';

  @override
  String get monTracked => 'Matters Tracked';

  @override
  String get monNote =>
      'Not observed means status unknown; absence does not establish pending or not sitting.';

  @override
  String monNotObservedList(String courts) {
    return 'Not observed (status unknown): $courts';
  }

  @override
  String monPendingList(String courts) {
    return 'Pending: $courts';
  }

  @override
  String monNotSittingList(String courts) {
    return 'Not sitting / not applicable: $courts';
  }

  @override
  String get privacyPolicy => 'Privacy policy';

  @override
  String get deleteAccount => 'Delete account';

  @override
  String get deleteAccountSubtitle =>
      'How to ask us to delete your account and data';

  @override
  String linkOpenFailed(String url) {
    return 'Could not open the page. Visit $url in your browser.';
  }

  @override
  String get navCauseList => 'Cause List';

  @override
  String get savedAndFavourites => 'Favourites & saved cases';

  @override
  String trackedMattersOn(int count, String date) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count tracked matters',
      one: '1 tracked matter',
      zero: 'no tracked matters',
    );
    return 'You have $_temp0 for $date.';
  }

  @override
  String get monPendingCourtsNone =>
      'Every sitting court has uploaded its cause list.';

  @override
  String advMattersAcross(int matters, int publications) {
    String _temp0 = intl.Intl.pluralLogic(
      matters,
      locale: localeName,
      other: '$matters matters',
      one: '1 matter',
    );
    String _temp1 = intl.Intl.pluralLogic(
      publications,
      locale: localeName,
      other: '$publications publications',
      one: '1 publication',
    );
    return '$_temp0 across $_temp1';
  }

  @override
  String get catDaily => 'Daily';

  @override
  String get catWeekly => 'Weekly';

  @override
  String get catSupplementary => 'Supplementary';

  @override
  String get catPassedOver => 'Passed Over';

  @override
  String categoryCount(String category, int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count matters',
      one: '1 matter',
    );
    return '$category · $_temp0';
  }

  @override
  String mattersCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count matters',
      one: '1 matter',
      zero: 'No matters',
    );
    return '$_temp0';
  }

  @override
  String courtsCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count courts',
      one: '1 court',
    );
    return '$_temp0';
  }

  @override
  String courtEarliestItem(String court, String item) {
    return '$court · Earliest item $item';
  }

  @override
  String get singleBench => 'Single Bench';

  @override
  String get divisionBench => 'Division Bench';

  @override
  String get benchNotPublished => 'Bench not published yet for this date.';

  @override
  String get currentItemLabel => 'Current item';

  @override
  String get unavailable => 'Unavailable';

  @override
  String get matchedMatters => 'Matched matters';

  @override
  String get earliestListedItem => 'Earliest listed item';

  @override
  String listLabel(String list) {
    return '$list Cause List';
  }

  @override
  String advNoMattersOn(String date) {
    return 'No matters are listed for this advocate on $date.';
  }

  @override
  String get courtCauseListPdf => 'Court cause list PDF';

  @override
  String get causeListTools => 'Cause List Tools';

  @override
  String get causeListSelectAdvocate =>
      'Select an advocate to view only their cause list';

  @override
  String get myListChip => 'My list';

  @override
  String liveNowInCourt(String court) {
    return 'Now in Court $court';
  }

  @override
  String liveBoardShowing(String item) {
    return 'Board shows $item';
  }

  @override
  String get liveNoCurrentItem =>
      'The display board is not showing an item for this court right now.';

  @override
  String liveCurrentNotInList(String item) {
    return 'Item $item is not in the synced cause list for this court and date.';
  }

  @override
  String get customAlertDetails => 'Custom Alert Details';

  @override
  String get customAlertCasesUnavailable =>
      'Custom Alert case information is unavailable. The court\'s cause list has not been synced for this date yet.';

  @override
  String trackedAdvocatesLabel(String names) {
    return 'Tracked advocate: $names';
  }

  @override
  String get favouriteAdvocateDetails => 'Favourite Advocate Details';

  @override
  String get causeListPdf => 'Cause List PDF';

  @override
  String get viewCauseList => 'View Cause List';

  @override
  String firstCourtItem(String court, String item) {
    return 'First: $court · Item $item';
  }

  @override
  String get advanceCauseList => 'Advance Cause List';

  @override
  String get downloadCauseList => 'Download Cause List';

  @override
  String get toolWeeklyHint => 'Review this week\'s matched matters.';

  @override
  String get toolAdvanceHint =>
      'Open the AP High Court advanced cause-list search.';

  @override
  String get toolDownloadHint => 'Download the AP High Court weekly PDF.';

  @override
  String get liveWaitingPublication =>
      'Waiting for an accepted official publication for today\'s IST hearing date';

  @override
  String monPendingAmongObserved(int count) {
    return 'Pending among observed ($count)';
  }

  @override
  String earliestItemLine(String item) {
    return 'Earliest item $item';
  }

  @override
  String get tabCases => 'Cases';

  @override
  String get tabSittingNote => 'Sitting Note';

  @override
  String get tabCourtInfo => 'Court Info';

  @override
  String get headingUnavailable => 'Heading unavailable';

  @override
  String get independentMatters => 'Independent matters';

  @override
  String get connectedMatters => 'Connected matters';

  @override
  String get courtAvailable => 'Court is available.';

  @override
  String get courtInSession => 'Court is in session.';

  @override
  String get courtNotSitting => 'Court is not sitting on this date.';

  @override
  String suggestedAction(String action) {
    return 'Suggested action: $action';
  }

  @override
  String get suggestCheckLive => 'Check live status';

  @override
  String get suggestProceed => 'Proceed to this court based on item priority.';

  @override
  String get suggestNotSitting => 'Check the court\'s notice before going.';

  @override
  String currentItemChip(String item) {
    return 'Current item $item';
  }

  @override
  String matchedMattersChip(int count) {
    return 'Matched matters $count';
  }

  @override
  String earliestListedChip(String item) {
    return 'Earliest listed item $item';
  }

  @override
  String get infoCourt => 'Court';

  @override
  String get infoBenchType => 'Bench type';

  @override
  String get infoJudges => 'Judges';

  @override
  String get infoListHeading => 'Official list heading';

  @override
  String get infoSittingTime => 'Sitting time';

  @override
  String get infoProceedingMode => 'Proceeding mode';

  @override
  String get infoLiveStatus => 'Live status';

  @override
  String get infoSuggestion => 'Suggestion';

  @override
  String get sittingNoteNone =>
      'No sitting note is published for this court yet.';

  @override
  String get toolDailyHint =>
      'Court-wise daily cause list and advocate-wise search.';

  @override
  String get toolSupplementaryHint =>
      'Matters added after the daily list was published.';

  @override
  String get toolPassedOverHint => 'Items the courts passed over today.';

  @override
  String get additionalCaseDetails => 'Additional Case Details';

  @override
  String get acdPrayer => 'Prayer';

  @override
  String get acdIaSr => 'IA-SR Filings';

  @override
  String get acdMp => 'Miscellaneous Petitions';

  @override
  String get acdUsr => 'USR Filings';

  @override
  String get acdOther => 'Vakalat and Other Filings';

  @override
  String get acdConnected => 'Connected Cases';

  @override
  String get acdLower => 'Lower-Court Records';

  @override
  String get acdOrders => 'Complete Order History';

  @override
  String get acdCino => 'CINO and Source/SR Number';

  @override
  String get acdScrutiny => 'Scrutiny and Registration Information';

  @override
  String get acdHistoricalJudges => 'Historical Judges';

  @override
  String get acdNotProvided => 'Details not provided';

  @override
  String get acdLoading => 'Loading details from the High Court…';

  @override
  String get acdFailed =>
      'The High Court\'s case page could not be read just now.';

  @override
  String get acdNotFound =>
      'The High Court has no additional details for this case.';

  @override
  String get acdStale =>
      'Showing saved details. The High Court website could not be reached.';

  @override
  String get acdSource => 'Source: High Court of Andhra Pradesh (aphc.gov.in)';

  @override
  String get acdViewOrder => 'View order';

  @override
  String get acdCopy => 'Copy case details';

  @override
  String get acdCopied => 'Case details copied';

  @override
  String monLastSync(String time) {
    return 'Last checked: $time';
  }

  @override
  String monNextCheck(String time) {
    return 'Next check: $time';
  }
}
