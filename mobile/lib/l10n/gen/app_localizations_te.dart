// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for Telugu (`te`).
class AppLocalizationsTe extends AppLocalizations {
  AppLocalizationsTe([String locale = 'te']) : super(locale);

  @override
  String get appName => 'అడ్వకేట్‌మేట్';

  @override
  String get appTagline => 'న్యాయం. జ్ఞానం. ఎల్లప్పుడూ అందుబాటులో.';

  @override
  String get navHome => 'హోమ్';

  @override
  String get navMyCauseList => 'నా జాబితా';

  @override
  String get navSearch => 'వెతకండి';

  @override
  String get navFavourites => 'సేవ్ చేసినవి';

  @override
  String get navMore => 'మరిన్ని';

  @override
  String get dashboard => 'డాష్‌బోర్డ్';

  @override
  String welcome(String name) {
    return 'స్వాగతం, $name';
  }

  @override
  String get advocateCode => 'న్యాయవాది కోడ్';

  @override
  String get advocateCodeHint => 'మీ APHC న్యాయవాది కోడ్ నమోదు చేయండి';

  @override
  String get continueAction => 'కొనసాగించండి';

  @override
  String get confirmAction => 'నిర్ధారించండి';

  @override
  String get cancel => 'రద్దు చేయండి';

  @override
  String get retry => 'మళ్ళీ ప్రయత్నించండి';

  @override
  String get refresh => 'రిఫ్రెష్';

  @override
  String get save => 'సేవ్ చేయండి';

  @override
  String get share => 'షేర్ చేయండి';

  @override
  String get download => 'డౌన్‌లోడ్';

  @override
  String get logout => 'లాగ్ అవుట్';

  @override
  String get loginTitle => 'సైన్ ఇన్';

  @override
  String get today => 'ఈరోజు';

  @override
  String get myCauseList => 'నా కేసుల జాబితా';

  @override
  String get dailyCauseList => 'రోజువారీ కేసుల జాబితా';

  @override
  String get weeklyCauseList => 'వారపు కేసుల జాబితా';

  @override
  String get supplementaryCauseList => 'అనుబంధ కేసుల జాబితా';

  @override
  String get liveCourts => 'ప్రత్యక్ష కోర్టు డిస్‌ప్లే';

  @override
  String get searchCases => 'కేసులను వెతకండి';

  @override
  String get favouriteAdvocates => 'ఇష్టమైన న్యాయవాదులు';

  @override
  String get favouriteCases => 'సేవ్ చేసిన కేసులు';

  @override
  String get notifications => 'నోటిఫికేషన్లు';

  @override
  String get settings => 'సెట్టింగ్‌లు';

  @override
  String get profile => 'ప్రొఫైల్';

  @override
  String get publicationStatus => 'కేసుల జాబితా ప్రచురణ';

  @override
  String get selectDate => 'తేదీ ఎంచుకోండి';

  @override
  String get selectWeek => 'వారం ఎంచుకోండి';

  @override
  String court(String number) {
    return 'కోర్టు $number';
  }

  @override
  String itemNo(String number) {
    return 'అంశం $number';
  }

  @override
  String casesCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count కేసులు',
      one: '1 కేసు',
      zero: 'కేసులు లేవు',
    );
    return '$_temp0';
  }

  @override
  String get petitioner => 'పిటిషనర్';

  @override
  String get respondent => 'ప్రతివాది';

  @override
  String get petitionerAdvocates => 'పిటిషనర్ న్యాయవాదులు';

  @override
  String get respondentAdvocates => 'ప్రతివాది న్యాయవాదులు';

  @override
  String get versus => 'vs';

  @override
  String lastUpdated(String time) {
    return 'చివరిగా నవీకరించింది $time';
  }

  @override
  String get offlineBanner =>
      'సేవ్ చేసిన సమాచారం చూపబడుతోంది. ఈ సమాచారం తాజాది కాకపోవచ్చు.';

  @override
  String get staleBanner =>
      'కోర్టు వెబ్‌సైట్ అందుబాటులో లేదు. చివరిగా సేవ్ చేసిన కాపీ చూపబడుతోంది.';

  @override
  String get liveStaleBanner =>
      'ఈ డిస్‌ప్లే సమాచారం పాతది. ఇది ప్రస్తుత కోర్టు స్థితి కాదు.';

  @override
  String get liveNotCurrent => 'ప్రస్తుతం కాదు';

  @override
  String get liveCurrent => 'ప్రత్యక్షం';

  @override
  String get notInSession => 'సెషన్‌లో లేదు';

  @override
  String get sessionStarted => 'సెషన్ ప్రారంభమైంది';

  @override
  String get currentItem => 'ప్రస్తుత అంశం';

  @override
  String get keptBack => 'వాయిదా వేసినవి';

  @override
  String get autoRefresh => 'ఆటో-రిఫ్రెష్';

  @override
  String get emptyCauseList => 'ఈ తేదీకి కేసులు జాబితాలో లేవు.';

  @override
  String get dateNotOffered => 'ఈ తేదీకి APHC ఇంకా జాబితా ప్రచురించలేదు.';

  @override
  String get emptyFavourites => 'ఇంకా ఏదీ సేవ్ చేయలేదు.';

  @override
  String get emptyNotifications => 'మీకు నోటిఫికేషన్లు లేవు.';

  @override
  String get emptySearch => 'సేవ్ చేసిన కోర్టు సమాచారంలో సరిపోలే కేసులు లేవు.';

  @override
  String get searchHint => 'కేసు నంబర్, పక్షం లేదా న్యాయవాది';

  @override
  String get searchHistory => 'ఇటీవలి శోధనలు';

  @override
  String get clearHistory => 'చరిత్రను తొలగించండి';

  @override
  String get filters => 'ఫిల్టర్లు';

  @override
  String get caseType => 'కేసు రకం';

  @override
  String get caseYear => 'సంవత్సరం';

  @override
  String get partyName => 'పక్షం పేరు';

  @override
  String get advocateName => 'న్యాయవాది పేరు';

  @override
  String get sortBy => 'క్రమం';

  @override
  String get sortSequence => 'కోర్టు క్రమం';

  @override
  String get sortCaseNumber => 'కేసు నంబర్';

  @override
  String get caseDetails => 'కేసు వివరాలు';

  @override
  String get caseIdentity => 'కేసు గుర్తింపు';

  @override
  String get caseInformation => 'కేసు సమాచారం';

  @override
  String get parties => 'పక్షాలు';

  @override
  String get advocates => 'న్యాయవాదులు';

  @override
  String get vakalath => 'వకాలత్';

  @override
  String get listingHistory => 'నమోదైన జాబితాలు';

  @override
  String get additionalInformation => 'అదనపు సమాచారం';

  @override
  String get notYetAvailable => 'ఇంకా అందుబాటులో లేదు';

  @override
  String get enrichmentPending => 'APHC నుండి తాజా వివరాలు పొందుతున్నాము…';

  @override
  String get enrichmentRunning => 'కేసు వివరాలు పొందుతున్నాము…';

  @override
  String get enrichmentCompleted => 'వివరాలు తాజావి';

  @override
  String get enrichmentFailed => 'తాజా వివరాలు పొందలేకపోయాము';

  @override
  String get enrichmentStale => 'సేవ్ చేసిన వివరాలు పాతవి కావచ్చు';

  @override
  String get caseSummaryPdf => 'కేసు సారాంశం (రూపొందించినది)';

  @override
  String get generatedPdfNotice =>
      'బహిరంగ APHC సమాచారం నుండి అడ్వకేట్‌మేట్ రూపొందించింది. ఇది అధికారిక కోర్టు పత్రం లేదా ఉత్తర్వు కాదు.';

  @override
  String get officialOrdersUnavailable =>
      'అధికారిక ఉత్తర్వుల PDFలు ఇంకా అందుబాటులో లేవు.';

  @override
  String get weeklyPdf => 'వారపు జాబితా PDF';

  @override
  String get officialPdf => 'అధికారిక APHC PDF';

  @override
  String downloading(int percent) {
    return 'డౌన్‌లోడ్ అవుతోంది $percent%';
  }

  @override
  String page(int current, int total) {
    return 'పేజీ $current / $total';
  }

  @override
  String get addFavourite => 'సేవ్ చేయండి';

  @override
  String get removeFavourite => 'తొలగించండి';

  @override
  String get addAdvocate => 'న్యాయవాదిని జోడించండి';

  @override
  String get language => 'భాష';

  @override
  String get theme => 'థీమ్';

  @override
  String get themeSystem => 'సిస్టమ్';

  @override
  String get themeLight => 'లైట్';

  @override
  String get themeDark => 'డార్క్';

  @override
  String get clearCache => 'సేవ్ చేసిన సమాచారం తొలగించండి';

  @override
  String get cacheCleared => 'సేవ్ చేసిన సమాచారం తొలగించబడింది';

  @override
  String get notificationPreferences => 'నోటిఫికేషన్ ప్రాధాన్యతలు';

  @override
  String get prefPublication => 'కేసు అప్‌లోడ్ నోటిఫికేషన్‌లు';

  @override
  String get prefFavouriteAdvocates => 'ఇష్టమైన న్యాయవాది నోటిఫికేషన్‌లు';

  @override
  String get prefCaseUpdates => 'కేసు పురోగతి నోటిఫికేషన్‌లు';

  @override
  String get prefCourtBoard => 'ప్రత్యక్ష కోర్టు నోటిఫికేషన్‌లు';

  @override
  String get prefEnrichment => 'కేసు వివరాలు సిద్ధం';

  @override
  String get prefAnnouncements => 'ప్రకటనలు';

  @override
  String get identityStatus => 'గుర్తింపు ధృవీకరణ';

  @override
  String get identityVerified => 'ధృవీకరించబడింది';

  @override
  String get markAllRead => 'అన్నీ చదివినట్లు గుర్తించండి';

  @override
  String get errorGeneric =>
      'ఏదో పొరపాటు జరిగింది. దయచేసి మళ్ళీ ప్రయత్నించండి.';

  @override
  String get errorNetwork => 'ఇంటర్నెట్ కనెక్షన్ లేదు.';

  @override
  String get sessionExpired =>
      'మీ సెషన్ ముగిసింది. దయచేసి మళ్ళీ సైన్ ఇన్ చేయండి.';

  @override
  String source(String name) {
    return 'మూలం: $name';
  }

  @override
  String get about => 'గురించి';

  @override
  String get dataNotice =>
      'కోర్టు సమాచారం బహిరంగ ఆంధ్రప్రదేశ్ హైకోర్టు మూలాల నుండి పొందబడుతుంది. ఎల్లప్పుడూ అధికారిక కేసుల జాబితాతో సరిచూసుకోండి.';

  @override
  String get signInWithGoogle => 'Google తో సైన్ ఇన్ చేయండి';

  @override
  String get googleSignInSubtitle =>
      'మీ న్యాయవాది కోడ్‌కు నమోదైన Google ఖాతాను ఉపయోగించండి.';

  @override
  String get googleSignInNote =>
      'మీ గుర్తింపు న్యాయవాదుల రిజిస్ట్రీతో స్వయంచాలకంగా ధృవీకరించబడుతుంది.';

  @override
  String get advocateCodeTitle => 'మీ న్యాయవాది కోడ్ నమోదు చేయండి';

  @override
  String signedInAsGoogle(String email) {
    return '$email గా Google తో సైన్ ఇన్ అయ్యారు';
  }

  @override
  String get verifyAndContinue => 'ధృవీకరించి కొనసాగించండి';

  @override
  String get useDifferentAccount => 'వేరే Google ఖాతాను ఉపయోగించండి';

  @override
  String get continueWithoutAdvocateCode =>
      'న్యాయవాది కోడ్ లేకుండా కొనసాగించండి';

  @override
  String get continueWithoutAdvocateCodeNote =>
      'మళ్లీ సైన్ ఇన్ చేసి కోడ్‌ను తర్వాత జోడించవచ్చు. మీ స్వంత కాజ్ లిస్ట్‌కు కోడ్ అవసరం.';

  @override
  String get switchGoogleAccount => 'Google ఖాతా మార్చండి';

  @override
  String get googleAccount => 'Google ఖాతా';

  @override
  String get identityRegistryVerified =>
      'న్యాయవాదుల రిజిస్ట్రీతో ధృవీకరించబడింది';

  @override
  String get errInvalidAdvocateCode =>
      'చెల్లని న్యాయవాది కోడ్. దయచేసి మీ కోడ్‌ను తనిఖీ చేసి మళ్ళీ ప్రయత్నించండి.';

  @override
  String get errEmailMismatch =>
      'మీ Google ఖాతా ఇమెయిల్ ఈ న్యాయవాది కోడ్‌కు నమోదైన ఇమెయిల్‌తో సరిపోలడం లేదు. దయచేసి మీ నమోదిత ఇమెయిల్‌తో సైన్ ఇన్ చేయండి.';

  @override
  String get errAdvocateAlreadyLinked =>
      'ఈ న్యాయవాది కోడ్ ఇప్పటికే వేరే Google ఖాతాకు లింక్ చేయబడింది.';

  @override
  String get errGoogleLinkedElsewhere =>
      'ఈ Google ఖాతా ఇప్పటికే వేరే న్యాయవాది కోడ్‌కు లింక్ చేయబడింది.';

  @override
  String get errAdvocateNotEligible =>
      'ఈ న్యాయవాది కోడ్ అడ్వకేట్‌మేట్ ఉపయోగానికి క్రియాశీలంగా లేదు.';

  @override
  String get errRegistryEmailMissing =>
      'ఈ న్యాయవాది కోడ్‌కు నమోదైన ఇమెయిల్ లేదు, కాబట్టి ధృవీకరించలేము.';

  @override
  String get errGoogleCancelled => 'Google సైన్ ఇన్ రద్దు చేయబడింది.';

  @override
  String get errGoogleNotConfigured =>
      'ఈ యాప్ వెర్షన్‌లో Google సైన్ ఇన్ సెటప్ చేయబడలేదు.';

  @override
  String get errGoogleUnavailable =>
      'ఈ పరికరంలో Google సైన్ ఇన్ అందుబాటులో లేదు.';

  @override
  String get errGoogleEmailUnverified =>
      'మీ Google ఖాతా ఇమెయిల్ ధృవీకరించబడలేదు.';

  @override
  String get errLinkExpired =>
      'మీ Google సైన్ ఇన్ గడువు ముగిసింది. దయచేసి మళ్ళీ సైన్ ఇన్ చేయండి.';

  @override
  String get accessEndedNotEligible =>
      'యాక్సెస్ ముగిసింది: ఈ న్యాయవాది కోడ్ ఇకపై క్రియాశీలంగా లేదు.';

  @override
  String get passedOverList => 'పాస్-ఓవర్ జాబితా';

  @override
  String get passedOverIntro =>
      'కోర్టు వెనక్కి ఉంచిన (పాస్-ఓవర్) కేసులు, APHC డిస్‌ప్లే బోర్డు నుండి.';

  @override
  String passedOverRecordedSince(String time) {
    return '$time నుండి నమోదు చేయబడింది';
  }

  @override
  String passedOverSummary(int total, int pending) {
    String _temp0 = intl.Intl.pluralLogic(
      total,
      locale: localeName,
      other: '$total అంశాలు',
      one: '1 అంశం',
    );
    return '$_temp0 · $pending పెండింగ్';
  }

  @override
  String get passedOverNone => 'ఈ తేదీకి పాస్-ఓవర్ అంశాలు ఏవీ నమోదు కాలేదు.';

  @override
  String get passedOverPending => 'పెండింగ్';

  @override
  String get passedOverNoLongerPending => 'ఇక పెండింగ్‌లో లేదు';

  @override
  String get passedOverOffBoard => 'బోర్డులో లేదు';

  @override
  String passedOverKeptAt(String time) {
    return '$timeకి వెనక్కి ఉంచబడింది';
  }

  @override
  String passedOverNowAt(String item) {
    return 'ప్రస్తుతం $item';
  }

  @override
  String passedOverItemNotFound(String item) {
    return 'అంశం $item (కోర్టు జాబితాలో కనబడలేదు)';
  }

  @override
  String get passedOverNote =>
      'AdvocateMate బోర్డును తనిఖీ చేసినప్పుడు చూసినవి మాత్రమే. ఎల్లప్పుడూ కోర్టులో నిర్ధారించుకోండి.';

  @override
  String get passedOverBoardStale =>
      'డిస్‌ప్లే బోర్డు ఇటీవల నవీకరించబడలేదు. స్థితులు పాతవి కావచ్చు.';

  @override
  String pdfVerified(int count) {
    return 'అధికారిక PDFతో సరిపోలింది ($count అంశాలు తనిఖీ చేయబడ్డాయి)';
  }

  @override
  String pdfDifferences(int differs, int missing, int extra) {
    return 'అధికారిక PDFతో తనిఖీ: $differs తేడాలు, $missing PDFలో లేవు, $extra PDFలో మాత్రమే ఉన్నాయి';
  }

  @override
  String get pdfShowDifferences => 'తేడాలు చూపించు';

  @override
  String get pdfShowAll => 'అన్నీ చూపించు';

  @override
  String get pdfUnreadable => 'తనిఖీ కోసం అధికారిక PDFని చదవలేకపోయాం.';

  @override
  String get pdfNotAvailable =>
      'తనిఖీ చేయడానికి అధికారిక PDF ఇంకా అందుబాటులో లేదు.';

  @override
  String get pdfFallbackUnavailable =>
      'ఆన్‌లైన్ జాబితా లోడ్ కాలేదు. ఈ అంశాలు అధికారిక PDF నుండి చదవబడ్డాయి.';

  @override
  String get pdfFallbackEmpty =>
      'ఆన్‌లైన్ జాబితా ఖాళీగా ఉంది. ఈ అంశాలు అధికారిక PDF నుండి చదవబడ్డాయి.';

  @override
  String get pdfDiffersBadge => 'PDF నుండి తేడా';

  @override
  String get pdfNotInPdfBadge => 'PDFలో లేదు';

  @override
  String get pdfOnlyTitle => 'అధికారిక PDFలో మాత్రమే';

  @override
  String get courtWise => 'కోర్టు వారీగా';

  @override
  String get advocateCodeWise => 'న్యాయవాది కోడ్';

  @override
  String get advocateLookupHint => 'న్యాయవాది కోడ్ నమోదు చేయండి';

  @override
  String get advocateLookupView => 'చూడండి';

  @override
  String get advocateLookupIntro =>
      'ఏ న్యాయవాది కోడ్‌నైనా నమోదు చేసి, కాజ్ లిస్ట్‌లో వారి కేసులు చూడండి.';

  @override
  String get advocateLookupSource =>
      'హైకోర్టు Lexika సేవ నుండి. దాని తేదీలు డైలీ జాబితా కంటే ఒక రోజు వెనుక ఉండవచ్చు.';

  @override
  String get advocateLookupRecent => 'ఇటీవలివి';

  @override
  String get advocateLookupInvalid => 'అంకెలు మాత్రమే నమోదు చేయండి (8 వరకు).';

  @override
  String get errAdvocateNotFound =>
      'ఈ కోడ్‌కు న్యాయవాది కనబడలేదు. కోడ్ సరిచూసి మళ్లీ ప్రయత్నించండి.';

  @override
  String get errTooManyLookups =>
      'చాలా ఎక్కువ న్యాయవాది శోధనలు. కొన్ని నిమిషాలు ఆగి మళ్లీ ప్రయత్నించండి.';

  @override
  String get quickAccess => 'త్వరిత ప్రవేశం';

  @override
  String get sectionCauseLists => 'కాజ్ లిస్ట్‌లు';

  @override
  String get sectionAccount => 'ఖాతా';

  @override
  String get sectionAppearance => 'రూపం';

  @override
  String get sectionData => 'డేటా మరియు గోప్యత';

  @override
  String stepOf(int current, int total) {
    return 'దశ $current/$total';
  }

  @override
  String get viewAll => 'అన్నీ చూడండి';

  @override
  String get liveDisplayBoard => 'లైవ్ డిస్‌ప్లే బోర్డ్';

  @override
  String get courtShortName => 'ఏపీ హైకోర్టు';

  @override
  String get justiceForAll => 'అందరికీ న్యాయం';

  @override
  String get justiceForAllSubtitle =>
      'స్మార్ట్ లీగల్ టూల్స్‌తో న్యాయవాదులకు సాధికారత';

  @override
  String get filterAll => 'అన్నీ';

  @override
  String get savingPdf => 'PDF సేవ్ అవుతోంది…';

  @override
  String pdfSaved(String location) {
    return 'PDF $locationలో సేవ్ అయింది';
  }

  @override
  String pdfAlreadySaved(String location) {
    return 'ఈ PDF ఇప్పటికే $locationలో సేవ్ అయి ఉంది';
  }

  @override
  String get pdfSaveFailed => 'PDF సేవ్ చేయలేకపోయాం. మళ్లీ ప్రయత్నించండి.';

  @override
  String get pdfSavePermission =>
      'PDFలను ఈ పరికరంలో సేవ్ చేయడానికి నిల్వ అనుమతి ఇవ్వండి.';

  @override
  String get liveAllCourts => 'అన్ని కోర్టులు';

  @override
  String get liveFavouriteAdvocates => 'ఇష్టమైన న్యాయవాదులు';

  @override
  String liveMonitoringActive(int seconds, String time) {
    return 'ప్రత్యక్ష పర్యవేక్షణ సక్రియంగా ఉంది · ప్రతి $seconds సెకన్లకు రిఫ్రెష్ · చివరి నవీకరణ $time';
  }

  @override
  String liveMonitoringPaused(String time) {
    return 'ఆటో-రిఫ్రెష్ ఆఫ్‌లో ఉంది · చివరి నవీకరణ $time';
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
  String get liveEtaNow => 'ఇప్పుడు';

  @override
  String liveRowSemantics(
    int priority,
    String court,
    String item,
    String current,
    String ahead,
    String eta,
  ) {
    return 'ప్రాధాన్యం $priority, కోర్టు $court, మీ అంశం $item, కోర్టు ప్రస్తుతం $current వద్ద, ముందు $ahead అంశాలు, అంచనా $eta';
  }

  @override
  String get liveTableHint =>
      'కేసు తెరవడానికి వరుస లేదా అంశం సంఖ్యను నొక్కండి. Ahd = ముందున్న అంశాలు; ETA ఈరోజు కోర్టు వేగం ఆధారంగా.';

  @override
  String get liveNoFavouriteAdvocates =>
      'ప్రత్యక్ష ప్రదర్శనలో వారి కేసులను అనుసరించడానికి ఇష్టమైన న్యాయవాదులను జోడించండి.';

  @override
  String liveFavouritesAll(int count) {
    return 'అన్ని ఇష్టమైనవి · $count';
  }

  @override
  String get favouriteNoMattersToday => 'ఈరోజు కేసులు ఏవీ జాబితాలో లేవు.';

  @override
  String get favouriteListNotOffered =>
      'ఈ తేదీకి అధికారిక కాజ్ లిస్ట్ కోసం వేచి ఉంది. స్వయంచాలక తనిఖీలు కొనసాగుతాయి.';

  @override
  String get favouriteListError =>
      'ఈ న్యాయవాది కాజ్ లిస్ట్‌ను లోడ్ చేయలేకపోయాము.';

  @override
  String get caseDetailsUnavailable =>
      'ఈ అంశానికి కేసు వివరాలు అందుబాటులో లేవు.';

  @override
  String mattersAndCourts(int matters, int courts) {
    String _temp0 = intl.Intl.pluralLogic(
      matters,
      locale: localeName,
      other: '$matters కేసులు',
      one: '1 కేసు',
    );
    String _temp1 = intl.Intl.pluralLogic(
      courts,
      locale: localeName,
      other: '$courts కోర్టులు',
      one: '1 కోర్టు',
    );
    return '$_temp0 · $_temp1';
  }

  @override
  String get viewDetails => 'వివరాలు చూడండి';

  @override
  String get homeNoFavouriteAdvocates =>
      'ఇంకా ఇష్టమైన న్యాయవాదులు లేరు. వారి కేసులు ఇక్కడ చూడటానికి ఇష్టమైనవిలో న్యాయవాదులను జోడించండి.';

  @override
  String get addFavouriteAdvocates => 'ఇష్టమైన న్యాయవాదులను జోడించండి';

  @override
  String get sortedByItemNumber =>
      'అన్ని కోర్టులలో అంశం సంఖ్య ప్రకారం క్రమబద్ధీకరించబడింది';

  @override
  String get caseCompleted => 'కేసు పూర్తయింది';

  @override
  String liveOfficeChip(int count) {
    return 'ఆఫీస్ · $count';
  }

  @override
  String liveAlertsChip(int count) {
    return 'కస్టమ్ అలర్ట్‌లు · $count';
  }

  @override
  String get customAlertButton => 'కస్టమ్ అలర్ట్';

  @override
  String get addCustomAlert => 'కస్టమ్ అలర్ట్ జోడించండి';

  @override
  String hearingDate(String date) {
    return 'విచారణ తేదీ: $date';
  }

  @override
  String get courtLabel => 'కోర్టు';

  @override
  String get itemNumberLabel => 'అంశం సంఖ్య';

  @override
  String get customAlertItemHelp =>
      'బోర్డు లేదా కాజ్ లిస్ట్‌లో చూపిన అంశాన్నే ఉపయోగించండి, ఉదా. 36, 24.1 లేదా S-3.';

  @override
  String get optionalLabel => 'ఐచ్ఛిక లేబుల్';

  @override
  String get saveAlert => 'అలర్ట్ సేవ్ చేయండి';

  @override
  String get customAlertCourtRequired => 'కోర్టును ఎంచుకోండి.';

  @override
  String get customAlertItemInvalid =>
      'అంశం సంఖ్యను చూపిన విధంగానే నమోదు చేయండి, ఉదా. 36 లేదా 24.1.';

  @override
  String get customAlertSaved => 'కస్టమ్ అలర్ట్ సేవ్ అయింది.';

  @override
  String get noCustomAlerts =>
      'ఈరోజు కస్టమ్ అలర్ట్‌లు లేవు. కోర్టు ఒక అంశానికి చేరువవుతున్నప్పుడు తెలుసుకోవడానికి ఒకటి జోడించండి.';

  @override
  String get liveColLabel => 'లేబుల్';

  @override
  String get customAlertsHint =>
      'బోర్డు 10, 5, 3, 2 అంశాల లోపు ఉన్నప్పుడు మరియు అంశానికి చేరినప్పుడు మీకు తెలియజేస్తాము. కేసు వివరాల కోసం లేదా అలర్ట్ తొలగించడానికి వరుసను నొక్కండి.';

  @override
  String get customAlertSheetNote =>
      'నోటిఫికేషన్‌లు APHC డిస్‌ప్లే బోర్డు నుండి, ప్రధాన అంశ సంఖ్య ప్రకారం వస్తాయి: 10, 5, 3, 2 అంశాల లోపు, మరియు ఈ అంశానికి చేరినప్పుడు.';

  @override
  String get deleteAlert => 'అలర్ట్ తొలగించండి';

  @override
  String get officeNoMattersToday =>
      'ఈరోజు మీ ఇష్టమైన న్యాయవాదులకు ట్రాక్ చేసిన కేసులు లేవు.';

  @override
  String get liveColStatus => 'స్థితి';

  @override
  String get liveColBench => 'బెంచ్';

  @override
  String get allCourtsTableHint =>
      'కోర్టు రోజువారీ కాజ్ లిస్ట్ తెరవడానికి కోర్టును నొక్కండి.';

  @override
  String get goodMorning => 'శుభోదయం';

  @override
  String get goodAfternoon => 'శుభ మధ్యాహ్నం';

  @override
  String get goodEvening => 'శుభ సాయంత్రం';

  @override
  String trackedMattersToday(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count ట్రాక్ చేసిన కేసులు ఉన్నాయి',
      one: '1 ట్రాక్ చేసిన కేసు ఉంది',
      zero: 'ట్రాక్ చేసిన కేసులు లేవు',
    );
    return 'ఈరోజు మీకు $_temp0.';
  }

  @override
  String get trackedMattersChecking =>
      'ఈరోజు ట్రాక్ చేసిన కేసులను తనిఖీ చేస్తున్నాము…';

  @override
  String get officePdfPrompt =>
      'ఈరోజు సమగ్ర ఆఫీస్ PDF రూపొందించండి లేదా డౌన్‌లోడ్ చేయండి';

  @override
  String get officePdf => 'ఆఫీస్ PDF';

  @override
  String get liveInSession => 'విచారణలో';

  @override
  String get liveCourtsShort => 'ప్రత్యక్ష కోర్టులు';

  @override
  String get prefCaseCompletion => 'కేసు పూర్తి నోటిఫికేషన్‌లు';

  @override
  String get prefMatterClash => 'కేసుల ఢీ నోటిఫికేషన్‌లు';

  @override
  String get pushDeniedNotice =>
      'మీ ఫోన్ సెట్టింగ్‌లలో AdvocateMate నోటిఫికేషన్‌లు ఆఫ్‌లో ఉన్నాయి. ఫోన్‌లో అలర్ట్‌లు పొందడానికి అక్కడ ఆన్ చేయండి.';

  @override
  String get navLive => 'లైవ్';

  @override
  String get causeListMonitoring => 'కాజ్ లిస్ట్ పర్యవేక్షణ';

  @override
  String get monConfigured => 'నిర్ణయించిన కోర్టులు';

  @override
  String get monObserved => 'అప్‌లోడ్ బోర్డులో కనిపించినవి';

  @override
  String get monUploaded => 'అప్‌లోడ్ అయిన కోర్టులు';

  @override
  String get monPending => 'కనిపించిన వాటిలో పెండింగ్';

  @override
  String get monNotObserved => 'కనిపించనివి';

  @override
  String get monNotSitting => 'కూర్చోని / వర్తించనివి';

  @override
  String get monTracked => 'ట్రాక్ చేసిన కేసులు';

  @override
  String get monNote =>
      'కనిపించనివి అంటే స్థితి తెలియదు; లేకపోవడం వల్ల పెండింగ్ లేదా కూర్చోలేదని నిర్ధారించలేము.';

  @override
  String monNotObservedList(String courts) {
    return 'కనిపించనివి (స్థితి తెలియదు): $courts';
  }

  @override
  String monPendingList(String courts) {
    return 'పెండింగ్: $courts';
  }

  @override
  String monNotSittingList(String courts) {
    return 'కూర్చోని / వర్తించనివి: $courts';
  }

  @override
  String get privacyPolicy => 'గోప్యతా విధానం';

  @override
  String get deleteAccount => 'ఖాతాను తొలగించండి';

  @override
  String get deleteAccountSubtitle =>
      'మీ ఖాతా మరియు డేటా తొలగింపును ఎలా కోరాలి';

  @override
  String linkOpenFailed(String url) {
    return 'పేజీని తెరవలేకపోయాం. మీ బ్రౌజర్‌లో $url తెరవండి.';
  }

  @override
  String get navCauseList => 'కాజ్ లిస్ట్';

  @override
  String get savedAndFavourites => 'ఇష్టమైనవి & సేవ్ చేసిన కేసులు';

  @override
  String trackedMattersOn(int count, String date) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count ట్రాక్ చేసిన కేసులు ఉన్నాయి',
      one: '1 ట్రాక్ చేసిన కేసు ఉంది',
      zero: 'ట్రాక్ చేసిన కేసులు లేవు',
    );
    return '$date కోసం మీకు $_temp0.';
  }

  @override
  String get monPendingCourtsNone =>
      'కూర్చునే ప్రతి కోర్టు తన కాజ్ లిస్ట్‌ను అప్‌లోడ్ చేసింది.';

  @override
  String advMattersAcross(int matters, int publications) {
    String _temp0 = intl.Intl.pluralLogic(
      publications,
      locale: localeName,
      other: '$publications ప్రచురణలలో',
      one: '1 ప్రచురణలో',
    );
    String _temp1 = intl.Intl.pluralLogic(
      matters,
      locale: localeName,
      other: '$matters కేసులు',
      one: '1 కేసు',
    );
    return '$_temp0 $_temp1';
  }

  @override
  String get catDaily => 'రోజువారీ';

  @override
  String get catWeekly => 'వారపు';

  @override
  String get catSupplementary => 'అనుబంధ';

  @override
  String get catPassedOver => 'దాటిపోయినవి';

  @override
  String categoryCount(String category, int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count కేసులు',
      one: '1 కేసు',
    );
    return '$category · $_temp0';
  }

  @override
  String mattersCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count కేసులు',
      one: '1 కేసు',
      zero: 'కేసులు లేవు',
    );
    return '$_temp0';
  }

  @override
  String courtsCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count కోర్టులు',
      one: '1 కోర్టు',
    );
    return '$_temp0';
  }

  @override
  String courtEarliestItem(String court, String item) {
    return '$court · మొదటి అంశం $item';
  }

  @override
  String get singleBench => 'సింగిల్ బెంచ్';

  @override
  String get divisionBench => 'డివిజన్ బెంచ్';

  @override
  String get benchNotPublished => 'ఈ తేదీకి బెంచ్ ఇంకా ప్రచురించలేదు.';

  @override
  String get currentItemLabel => 'ప్రస్తుత అంశం';

  @override
  String get unavailable => 'అందుబాటులో లేదు';

  @override
  String get matchedMatters => 'సరిపోలిన కేసులు';

  @override
  String get earliestListedItem => 'మొదటి జాబితా అంశం';

  @override
  String listLabel(String list) {
    return '$list కాజ్ లిస్ట్';
  }

  @override
  String advNoMattersOn(String date) {
    return '$date న ఈ న్యాయవాదికి కేసులు జాబితాలో లేవు.';
  }

  @override
  String get courtCauseListPdf => 'కోర్టు కాజ్ లిస్ట్ PDF';

  @override
  String get causeListTools => 'కాజ్ లిస్ట్ సాధనాలు';

  @override
  String get causeListSelectAdvocate =>
      'వారి కాజ్ లిస్ట్ మాత్రమే చూడటానికి న్యాయవాదిని ఎంచుకోండి';

  @override
  String get myListChip => 'నా జాబితా';

  @override
  String liveNowInCourt(String court) {
    return 'ఇప్పుడు కోర్టు $courtలో';
  }

  @override
  String liveBoardShowing(String item) {
    return 'బోర్డు $item చూపుతోంది';
  }

  @override
  String get liveNoCurrentItem =>
      'డిస్‌ప్లే బోర్డు ప్రస్తుతం ఈ కోర్టుకు అంశాన్ని చూపడం లేదు.';

  @override
  String liveCurrentNotInList(String item) {
    return 'ఈ కోర్టు మరియు తేదీకి సమకాలీకరించిన కాజ్ లిస్ట్‌లో అంశం $item లేదు.';
  }

  @override
  String get customAlertDetails => 'కస్టమ్ అలర్ట్ వివరాలు';

  @override
  String get customAlertCasesUnavailable =>
      'కస్టమ్ అలర్ట్ కేసు సమాచారం అందుబాటులో లేదు. ఈ తేదీకి కోర్టు కాజ్ లిస్ట్ ఇంకా సమకాలీకరించలేదు.';

  @override
  String trackedAdvocatesLabel(String names) {
    return 'ట్రాక్ చేసిన న్యాయవాది: $names';
  }

  @override
  String get favouriteAdvocateDetails => 'ఇష్టమైన న్యాయవాది వివరాలు';

  @override
  String get causeListPdf => 'కాజ్ లిస్ట్ PDF';

  @override
  String get viewCauseList => 'కాజ్ లిస్ట్ చూడండి';

  @override
  String firstCourtItem(String court, String item) {
    return 'మొదట: $court · అంశం $item';
  }

  @override
  String get advanceCauseList => 'అడ్వాన్స్ కాజ్ లిస్ట్';

  @override
  String get downloadCauseList => 'కాజ్ లిస్ట్ డౌన్‌లోడ్';

  @override
  String get toolWeeklyHint => 'ఈ వారం సరిపోలిన కేసులను చూడండి.';

  @override
  String get toolAdvanceHint =>
      'AP హైకోర్టు అడ్వాన్స్‌డ్ కాజ్ లిస్ట్ శోధనను తెరవండి.';

  @override
  String get toolDownloadHint => 'AP హైకోర్టు వారపు PDF డౌన్‌లోడ్ చేయండి.';

  @override
  String get liveWaitingPublication =>
      'నేటి (IST) విచారణ తేదీకి ఆమోదించిన అధికారిక ప్రచురణ కోసం వేచి ఉంది';

  @override
  String monPendingAmongObserved(int count) {
    return 'గమనించిన వాటిలో పెండింగ్ ($count)';
  }

  @override
  String earliestItemLine(String item) {
    return 'మొదటి అంశం $item';
  }

  @override
  String get tabCases => 'కేసులు';

  @override
  String get tabSittingNote => 'సిట్టింగ్ నోట్';

  @override
  String get tabCourtInfo => 'కోర్టు సమాచారం';

  @override
  String get headingUnavailable => 'శీర్షిక అందుబాటులో లేదు';

  @override
  String get independentMatters => 'స్వతంత్ర కేసులు';

  @override
  String get connectedMatters => 'అనుసంధాన కేసులు';

  @override
  String get courtAvailable => 'కోర్టు అందుబాటులో ఉంది.';

  @override
  String get courtInSession => 'కోర్టు విచారణలో ఉంది.';

  @override
  String get courtNotSitting => 'ఈ తేదీన కోర్టు కూర్చోవడం లేదు.';

  @override
  String suggestedAction(String action) {
    return 'సూచించిన చర్య: $action';
  }

  @override
  String get suggestCheckLive => 'లైవ్ స్థితిని చూడండి';

  @override
  String get suggestProceed => 'అంశం ప్రాధాన్యత ప్రకారం ఈ కోర్టుకు వెళ్ళండి.';

  @override
  String get suggestNotSitting => 'వెళ్ళే ముందు కోర్టు నోటీసును చూడండి.';

  @override
  String currentItemChip(String item) {
    return 'ప్రస్తుత అంశం $item';
  }

  @override
  String matchedMattersChip(int count) {
    return 'సరిపోలిన కేసులు $count';
  }

  @override
  String earliestListedChip(String item) {
    return 'మొదటి జాబితా అంశం $item';
  }

  @override
  String get infoCourt => 'కోర్టు';

  @override
  String get infoBenchType => 'బెంచ్ రకం';

  @override
  String get infoJudges => 'న్యాయమూర్తులు';

  @override
  String get infoListHeading => 'అధికారిక జాబితా శీర్షిక';

  @override
  String get infoSittingTime => 'సిట్టింగ్ సమయం';

  @override
  String get infoProceedingMode => 'విచారణ విధానం';

  @override
  String get infoLiveStatus => 'లైవ్ స్థితి';

  @override
  String get infoSuggestion => 'సూచన';

  @override
  String get sittingNoteNone => 'ఈ కోర్టుకు ఇంకా సిట్టింగ్ నోట్ ప్రచురించలేదు.';

  @override
  String get toolDailyHint =>
      'కోర్టు వారీ రోజువారీ కాజ్ లిస్ట్ మరియు న్యాయవాది వారీ శోధన.';

  @override
  String get toolSupplementaryHint => 'రోజువారీ జాబితా తర్వాత చేర్చిన కేసులు.';

  @override
  String get toolPassedOverHint => 'ఈరోజు కోర్టులు దాటవేసిన అంశాలు.';

  @override
  String get additionalCaseDetails => 'అదనపు కేసు వివరాలు';

  @override
  String get acdPrayer => 'ప్రార్థన';

  @override
  String get acdIaSr => 'IA-SR దాఖలాలు';

  @override
  String get acdMp => 'ఇతర పిటిషన్లు';

  @override
  String get acdUsr => 'USR దాఖలాలు';

  @override
  String get acdOther => 'వకాలత్ మరియు ఇతర దాఖలాలు';

  @override
  String get acdConnected => 'సంబంధిత కేసులు';

  @override
  String get acdLower => 'దిగువ కోర్టు రికార్డులు';

  @override
  String get acdOrders => 'పూర్తి ఉత్తర్వుల చరిత్ర';

  @override
  String get acdCino => 'CINO మరియు మూల/SR నంబర్';

  @override
  String get acdScrutiny => 'పరిశీలన మరియు నమోదు సమాచారం';

  @override
  String get acdHistoricalJudges => 'గత న్యాయమూర్తులు';

  @override
  String get acdNotProvided => 'వివరాలు ఇవ్వలేదు';

  @override
  String get acdLoading => 'హైకోర్టు నుండి వివరాలు లోడ్ అవుతున్నాయి…';

  @override
  String get acdFailed => 'హైకోర్టు కేసు పేజీని ప్రస్తుతం చదవలేకపోయాము.';

  @override
  String get acdNotFound => 'ఈ కేసుకు హైకోర్టులో అదనపు వివరాలు లేవు.';

  @override
  String get acdStale =>
      'సేవ్ చేసిన వివరాలు చూపుతున్నాము. హైకోర్టు వెబ్‌సైట్ అందుబాటులో లేదు.';

  @override
  String get acdSource => 'మూలం: ఆంధ్రప్రదేశ్ హైకోర్టు (aphc.gov.in)';

  @override
  String get acdViewOrder => 'ఉత్తర్వు చూడండి';

  @override
  String get acdCopy => 'కేసు వివరాలు కాపీ చేయండి';

  @override
  String get acdCopied => 'కేసు వివరాలు కాపీ అయ్యాయి';

  @override
  String monLastSync(String time) {
    return 'చివరి తనిఖీ: $time';
  }

  @override
  String monNextCheck(String time) {
    return 'తదుపరి తనిఖీ: $time';
  }
}
