// API models (freezed + json_serializable, snake_case keys via build.yaml).
// Dates are kept as the ISO strings the backend sends; parse them in the UI.
import 'package:freezed_annotation/freezed_annotation.dart';

part 'models.freezed.dart';
part 'models.g.dart';

// ------------------------------------------------------------------ auth
@freezed
abstract class Me with _$Me {
  const factory Me({
    required String userId,
    required String role,
    @Default('en') String preferredLanguage,
    String? advocateCode,
    String? advocateName,
    String? displayName,
    String? email,
    String? googleEmail,
    String? identityVerification,
    String? verificationMethod,
    String? linkedAt,
    String? mobile,
    String? createdAt,
  }) = _Me;

  factory Me.fromJson(Map<String, dynamic> json) => _$MeFromJson(json);
}

/// Response of POST /auth/google and /auth/google/link.
@freezed
abstract class GoogleSignInResult with _$GoogleSignInResult {
  const factory GoogleSignInResult({
    required String status, // signed_in | advocate_code_required
    String? accessToken,
    String? refreshToken,
    int? expiresIn,
    String? sessionId,
    String? linkToken,
    int? linkExpiresIn,
    String? googleEmail,
  }) = _GoogleSignInResult;

  factory GoogleSignInResult.fromJson(Map<String, dynamic> json) => _$GoogleSignInResultFromJson(json);
}

// ------------------------------------------------------------------ advocate cause list
@freezed
abstract class AdvocateListing with _$AdvocateListing {
  const factory AdvocateListing({
    required String itemNo,
    required String courtNo,
    required String listType,
    required String rawCase,
    String? caseNumber,
    String? caseId,
    String? application,
    String? applicationDescription,
    String? petitioner,
    String? respondent,
    @Default([]) List<String> petitionerAdvocates,
    @Default([]) List<String> respondentAdvocates,
    String? district,
    String? stage,
  }) = _AdvocateListing;

  factory AdvocateListing.fromJson(Map<String, dynamic> json) => _$AdvocateListingFromJson(json);
}

@freezed
abstract class AdvocateCourtGroup with _$AdvocateCourtGroup {
  const factory AdvocateCourtGroup({
    required String courtNo,
    @Default([]) List<AdvocateListing> cases,
    String? bench, // the bench sitting in the court on the list date (court cause list / publication board)
    @Default([]) List<String> judges, // the bench split into one judge per entry
    // The court's own hearing notes for the date ("To be Heard on ... (AT 10:30 AM - PROCEEDINGS THROUGH
    // HYBRID MODE)") and the time / mode read from them; empty when the court's list is not synced.
    @Default([]) List<String> sittingNotes,
    String? sittingTime,
    String? proceedingMode,
  }) = _AdvocateCourtGroup;

  factory AdvocateCourtGroup.fromJson(Map<String, dynamic> json) => _$AdvocateCourtGroupFromJson(json);
}

@freezed
abstract class AdvocateCauseList with _$AdvocateCauseList {
  const factory AdvocateCauseList({
    required String advocateCode,
    String? advocateName,
    required String listDate,
    @Default(true) bool dateOfferedBySource,
    @Default([]) List<String> availableDates,
    required int totalCases,
    @Default([]) List<AdvocateCourtGroup> courts,
    String? fetchedAt,
    @Default(false) bool stale,
    String? source,
  }) = _AdvocateCauseList;

  factory AdvocateCauseList.fromJson(Map<String, dynamic> json) => _$AdvocateCauseListFromJson(json);
}

// ------------------------------------------------------------------ cause lists
@freezed
abstract class ListDates with _$ListDates {
  const factory ListDates({
    required String listType,
    @Default([]) List<String> dates,
    String? fetchedAt,
    @Default(false) bool stale,
  }) = _ListDates;

  factory ListDates.fromJson(Map<String, dynamic> json) => _$ListDatesFromJson(json);
}

@freezed
abstract class CourtSummary with _$CourtSummary {
  const factory CourtSummary({
    required String courtNo,
    required String courtName,
    int? caseCount,
    String? bench,
    String? syncedAt,
  }) = _CourtSummary;

  factory CourtSummary.fromJson(Map<String, dynamic> json) => _$CourtSummaryFromJson(json);
}

@freezed
abstract class CourtsResponse with _$CourtsResponse {
  const factory CourtsResponse({
    required String listType,
    required String listDate,
    @Default([]) List<CourtSummary> courts,
    String? fetchedAt,
    @Default(false) bool stale,
  }) = _CourtsResponse;

  factory CourtsResponse.fromJson(Map<String, dynamic> json) => _$CourtsResponseFromJson(json);
}

@freezed
abstract class ApplicationRef with _$ApplicationRef {
  const factory ApplicationRef({required String number, String? description}) = _ApplicationRef;

  factory ApplicationRef.fromJson(Map<String, dynamic> json) => _$ApplicationRefFromJson(json);
}

@freezed
abstract class ListingItem with _$ListingItem {
  const factory ListingItem({
    required int sequence,
    required String itemNo,
    String? caseId,
    required String caseNumber,
    @Default([]) List<ApplicationRef> applications,
    String? petitioner,
    String? respondent,
    @Default([]) List<String> petitionerAdvocates,
    @Default([]) List<String> respondentAdvocates,
    String? district,
    String? listSection,
    String? stage,
    String? remarks,
    PdfCheck? pdfCheck, // result of checking this item against the official court PDF
    List<int>? pdfPages, // set when the item was read from the official PDF
  }) = _ListingItem;

  factory ListingItem.fromJson(Map<String, dynamic> json) => _$ListingItemFromJson(json);
}

@freezed
abstract class CourtListing with _$CourtListing {
  const factory CourtListing({
    required String listType,
    required String listDate,
    required String courtNo,
    String? bench,
    @Default([]) List<String> headings,
    required String status,
    required int totalCases,
    String? fetchedAt,
    @Default(false) bool stale,
    String? source,
    @Default([]) List<ListingItem> items,
    @Default('online_list') String itemsSource, // online_list | official_pdf
    String? fallbackReason, // online_list_unavailable | online_list_empty
    PdfVerification? pdfVerification,
  }) = _CourtListing;

  factory CourtListing.fromJson(Map<String, dynamic> json) => _$CourtListingFromJson(json);
}

@freezed
abstract class PdfCheck with _$PdfCheck {
  const factory PdfCheck({
    required String status, // match | differs | not_in_pdf
    @Default([]) List<String> fields,
  }) = _PdfCheck;

  factory PdfCheck.fromJson(Map<String, dynamic> json) => _$PdfCheckFromJson(json);
}

@freezed
abstract class PdfVerification with _$PdfVerification {
  const factory PdfVerification({
    required String status, // verified | differences | failed | pdf_empty | not_available
    String? source,
    String? sourceUrl,
    String? checkedAt,
    @Default(0) int matched,
    @Default(0) int differs,
    @Default(0) int notInPdf,
    @Default(0) int pdfOnly,
    @Default([]) List<ListingItem> pdfOnlyItems,
    String? errorCode,
  }) = _PdfVerification;

  factory PdfVerification.fromJson(Map<String, dynamic> json) => _$PdfVerificationFromJson(json);
}

// ------------------------------------------------------------------ passed-over list
@freezed
abstract class PassedOverEntry with _$PassedOverEntry {
  const factory PassedOverEntry({
    required String itemNo,
    required String listPrefix,
    String? listType,
    required String status, // pending | no_longer_pending | off_board
    required String firstSeenAt,
    required String lastSeenAt,
    String? removedAt,
    @JsonKey(name: 'case') ListingItem? listing,
  }) = _PassedOverEntry;

  factory PassedOverEntry.fromJson(Map<String, dynamic> json) => _$PassedOverEntryFromJson(json);
}

@freezed
abstract class PassedOverCourt with _$PassedOverCourt {
  const factory PassedOverCourt({
    required String courtNo,
    String? coram,
    String? currentItem,
    @Default(0) int pending,
    @Default([]) List<PassedOverEntry> items,
  }) = _PassedOverCourt;

  factory PassedOverCourt.fromJson(Map<String, dynamic> json) => _$PassedOverCourtFromJson(json);
}

@freezed
abstract class PassedOverList with _$PassedOverList {
  const factory PassedOverList({
    required String listDate,
    @Default(false) bool isToday,
    String? source,
    String? observedFrom,
    String? boardFetchedAt,
    bool? boardStale,
    @Default([]) List<String> availableDates,
    @Default(0) int total,
    @Default(0) int pending,
    @Default([]) List<PassedOverCourt> courts,
    String? note,
  }) = _PassedOverList;

  factory PassedOverList.fromJson(Map<String, dynamic> json) => _$PassedOverListFromJson(json);
}

@freezed
abstract class PublicationCourt with _$PublicationCourt {
  const factory PublicationCourt({
    required String courtNo,
    String? benchCode,
    String? coram,
    required String status,
    String? uploadedAt,
    @Default(false) bool hasPdf,
  }) = _PublicationCourt;

  factory PublicationCourt.fromJson(Map<String, dynamic> json) => _$PublicationCourtFromJson(json);
}

/// How far the courts' cause lists for the date are published (APHC upload board).
@freezed
abstract class CauseListMonitoring with _$CauseListMonitoring {
  const factory CauseListMonitoring({
    @Default(0) int configuredCourts,
    @Default(0) int observed,
    @Default(0) int uploaded,
    @Default(0) int pending,
    @Default(0) int notSitting,
    @Default(0) int notObserved,
    @Default([]) List<String> pendingCourts,
    @Default([]) List<String> notSittingCourts,
    @Default([]) List<String> notObservedCourts,
  }) = _CauseListMonitoring;

  factory CauseListMonitoring.fromJson(Map<String, dynamic> json) => _$CauseListMonitoringFromJson(json);
}

@freezed
abstract class PublicationStatus with _$PublicationStatus {
  const factory PublicationStatus({
    required String listDate,
    String? fetchedAt,
    String? nextCheckAt, // when the server reads APHC's upload board next
    @Default(false) bool stale,
    @Default({}) Map<String, int> summary,
    @Default([]) List<PublicationCourt> courts,
    CauseListMonitoring? monitoring, // absent from servers older than 1.0.3; the app then derives it
  }) = _PublicationStatus;

  factory PublicationStatus.fromJson(Map<String, dynamic> json) => _$PublicationStatusFromJson(json);
}

// ------------------------------------------------------------------ cases
@freezed
abstract class EnrichmentJob with _$EnrichmentJob {
  const factory EnrichmentJob({
    required String id,
    required String status,
    @Default(0) int attempts,
    @Default(0) int maxAttempts,
    String? nextAttemptAt,
    String? errorCode,
  }) = _EnrichmentJob;

  factory EnrichmentJob.fromJson(Map<String, dynamic> json) => _$EnrichmentJobFromJson(json);
}

@freezed
abstract class EnrichmentStatus with _$EnrichmentStatus {
  const factory EnrichmentStatus({
    required String caseId,
    required String state, // not_requested | pending | running | completed | failed
    String? freshness, // fresh | stale
    String? fetchedAt,
    EnrichmentJob? job,
    int? pollAfterSeconds,
  }) = _EnrichmentStatus;

  factory EnrichmentStatus.fromJson(Map<String, dynamic> json) => _$EnrichmentStatusFromJson(json);
}

@freezed
abstract class CaseDetails with _$CaseDetails {
  const factory CaseDetails({
    required Map<String, dynamic> identity,
    @Default({}) Map<String, dynamic> information,
    @Default({}) Map<String, dynamic> parties,
    @Default({}) Map<String, dynamic> advocates,
    @Default({}) Map<String, dynamic> additional,
    required EnrichmentStatus enrichment,
    @Default({}) Map<String, dynamic> provenance,
    @Default([]) List<String> unavailableSections,
    String? unavailableNote,
  }) = _CaseDetails;

  factory CaseDetails.fromJson(Map<String, dynamic> json) => _$CaseDetailsFromJson(json);
}

extension CaseDetailsX on CaseDetails {
  String get caseId => identity['case_id'] as String;
  String get display => identity['display'] as String? ?? '';
  List<Map<String, dynamic>> _list(Map<String, dynamic> m, String k) =>
      ((m[k] as List?) ?? const []).cast<Map<String, dynamic>>();
  List<Map<String, dynamic>> get petitioners => _list(parties, 'petitioners');
  List<Map<String, dynamic>> get respondents => _list(parties, 'respondents');
  List<Map<String, dynamic>> get vakalath => _list(advocates, 'vakalath');
  List<Map<String, dynamic>> get observedListings => _list(additional, 'observed_listings');
}

/// "Additional Case Details" from the court's own case page (POST /cases/{id}/official-details).
class OfficialDetails {
  const OfficialDetails(this.details);
  factory OfficialDetails.fromJson(Map<String, dynamic> json) =>
      OfficialDetails(Map<String, dynamic>.from(json['details'] as Map));
  final Map<String, dynamic> details;

  String? text(String key) => details[key] as String?;
  List<Map<String, dynamic>> records(String key) =>
      [for (final r in (details[key] as List?) ?? const []) Map<String, dynamic>.from(r as Map)];
}

// ------------------------------------------------------------------ live board
@freezed
abstract class BoardCourt with _$BoardCourt {
  const factory BoardCourt({
    required String courtNo,
    required String state, // not_in_session | session_started | in_progress
    String? currentItem,
    String? keptBack,
    @Default([]) List<String> pendingSerials,
    String? coram,
    double? minutesPerItem, // the court's observed pace today (backend); null until it has moved enough
    @Default([]) List<String> completedItems, // items the board confirmed completed today ("D-29")
  }) = _BoardCourt;

  factory BoardCourt.fromJson(Map<String, dynamic> json) => _$BoardCourtFromJson(json);
}

@freezed
abstract class LiveBoard with _$LiveBoard {
  const factory LiveBoard({
    required String fetchedAt,
    required int ageSeconds,
    required bool stale,
    required bool isCurrent,
    @Default(180) int staleAfterSeconds,
    String? source,
    @Default([]) List<BoardCourt> courts,
    String? note,
  }) = _LiveBoard;

  factory LiveBoard.fromJson(Map<String, dynamic> json) => _$LiveBoardFromJson(json);
}

// ------------------------------------------------------------------ favourites / notifications / search
@freezed
abstract class FavouriteAdvocate with _$FavouriteAdvocate {
  const factory FavouriteAdvocate({
    required String id,
    required String advocateCode,
    String? advocateName,
    String? label,
    required String createdAt,
  }) = _FavouriteAdvocate;

  factory FavouriteAdvocate.fromJson(Map<String, dynamic> json) => _$FavouriteAdvocateFromJson(json);
}

@freezed
abstract class FavouriteCase with _$FavouriteCase {
  const factory FavouriteCase({
    required String id,
    required String caseId,
    required String caseNumber,
    String? note,
    String? petitioner,
    String? respondent,
    required String createdAt,
  }) = _FavouriteCase;

  factory FavouriteCase.fromJson(Map<String, dynamic> json) => _$FavouriteCaseFromJson(json);
}

@freezed
abstract class CustomAlert with _$CustomAlert {
  const factory CustomAlert({
    required String id,
    required String listDate,
    required String courtNo,
    @Default('D') String listPrefix,
    required String itemNo,
    String? label,
    required String createdAt,
    @Default([]) List<CustomAlertCase> cases, // the case(s) listed at the alert's court and item
    String? bench,
    @Default(false) bool causeListSynced,
  }) = _CustomAlert;

  factory CustomAlert.fromJson(Map<String, dynamic> json) => _$CustomAlertFromJson(json);
}

/// A case listed at a custom alert's court and item on its date.
@freezed
abstract class CustomAlertCase with _$CustomAlertCase {
  const factory CustomAlertCase({
    required String itemNo,
    String? caseId,
    String? caseNumber,
    String? petitioner,
    String? respondent,
    @Default([]) List<String> petitionerAdvocates,
    @Default([]) List<String> respondentAdvocates,
    String? stage,
    String? district,
    @Default([]) List<String> trackedAdvocates,
  }) = _CustomAlertCase;

  factory CustomAlertCase.fromJson(Map<String, dynamic> json) => _$CustomAlertCaseFromJson(json);
}

@freezed
abstract class AppNotification with _$AppNotification {
  const factory AppNotification({
    required String id,
    required String category,
    required String title,
    required String body,
    String? deepLink,
    @Default({}) Map<String, dynamic> data,
    @Default(false) bool read,
    required String createdAt,
  }) = _AppNotification;

  factory AppNotification.fromJson(Map<String, dynamic> json) => _$AppNotificationFromJson(json);
}

@freezed
abstract class NotificationPage with _$NotificationPage {
  const factory NotificationPage({
    @Default([]) List<AppNotification> items,
    @Default(0) int unreadCount,
    @Default(0) int total,
  }) = _NotificationPage;

  factory NotificationPage.fromJson(Map<String, dynamic> json) => _$NotificationPageFromJson(json);
}

@freezed
abstract class NotificationPrefs with _$NotificationPrefs {
  const factory NotificationPrefs({
    @Default(true) bool causeListPublication,
    @Default(true) bool favouriteAdvocates,
    @Default(true) bool caseUpdates,
    @Default(true) bool courtBoard,
    @Default(true) bool enrichment,
    @Default(true) bool announcements,
    @Default(true) bool caseCompletion,
    @Default(true) bool matterClash,
  }) = _NotificationPrefs;

  factory NotificationPrefs.fromJson(Map<String, dynamic> json) => _$NotificationPrefsFromJson(json);
}

@freezed
abstract class LastListed with _$LastListed {
  const factory LastListed({required String listDate, required String courtNo, required String itemNo}) = _LastListed;

  factory LastListed.fromJson(Map<String, dynamic> json) => _$LastListedFromJson(json);
}

@freezed
abstract class SearchResult with _$SearchResult {
  const factory SearchResult({
    required String caseId,
    required String caseNumber,
    String? petitioner,
    String? respondent,
    String? status,
    LastListed? lastListed,
  }) = _SearchResult;

  factory SearchResult.fromJson(Map<String, dynamic> json) => _$SearchResultFromJson(json);
}

@freezed
abstract class SearchResponse with _$SearchResponse {
  const factory SearchResponse({
    @Default(0) int total,
    @Default([]) List<SearchResult> results,
    String? exactCaseNumber,
    @Default(false) bool exactCaseKnown,
    String? hint,
  }) = _SearchResponse;

  factory SearchResponse.fromJson(Map<String, dynamic> json) => _$SearchResponseFromJson(json);
}
