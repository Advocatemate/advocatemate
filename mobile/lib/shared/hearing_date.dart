import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/formatters.dart';
import '../core/loaded.dart';
import '../features/live_courts/live_courts_screen.dart' show liveBoardProvider;
import 'court_repository.dart';
import 'models/models.dart';

/// APHC's publication board for the latest hearing date (court-wise upload status, coram).
final publicationStatusProvider = FutureProvider.autoDispose<Loaded<PublicationStatus>>(
  (ref) => ref.watch(courtRepositoryProvider).publicationStatus(),
);

/// The court rises at 16:15 IST (same as the backend's COURT_DAY_END). From then on the lists APHC uploads are
/// for the next hearing date, and the display board only repeats the day's last items.
bool courtDayOver(DateTime now) {
  final ist = now.toUtc().add(const Duration(hours: 5, minutes: 30));
  return ist.hour * 60 + ist.minute >= 16 * 60 + 15;
}

/// The hearing date Home follows (tracked matters, favourite advocates, Cause List Monitoring), as on the
/// reference app: the date APHC is publishing cause lists for. On a day the court is sitting (the display
/// board shows a court in session today) that day stays the hearing date until the court rises, even when
/// tomorrow's lists are already being published. After 16:15 the date moves on as soon as the next lists are
/// published, whatever the board still shows. Null while still being worked out.
String? resolveHearingDate({
  required DateTime now,
  String? published,
  bool statusFailed = false,
  bool? sittingToday,
}) {
  final today = Fmt.isoDate(now);
  if (courtDayOver(now)) sittingToday = false;
  if (sittingToday == true) return today;
  if (published == null) return statusFailed ? today : null;
  if (published.compareTo(today) <= 0) return today;
  // A later date is published: wait for the board before moving on, so a sitting day is not skipped.
  if (sittingToday == null) return null;
  return published;
}

/// Whether the display board shows any court in session today (null while the board is loading).
bool? courtSittingToday(AsyncValue<Loaded<LiveBoard>> board) {
  if (board.hasError && !board.hasValue) return false;
  final loaded = board.value;
  if (loaded == null) return null;
  final b = loaded.data;
  if (!b.isCurrent || b.stale) return false;
  return b.courts.any((c) => c.state != 'not_in_session');
}

final hearingDateProvider = Provider.autoDispose<String?>((ref) {
  final status = ref.watch(publicationStatusProvider);
  final board = ref.watch(liveBoardProvider);
  return resolveHearingDate(
    now: DateTime.now(),
    published: status.value?.data.listDate,
    statusFailed: status.hasError && !status.hasValue,
    sittingToday: courtSittingToday(board),
  );
});

/// Whether today's date has an accepted official publication: the court is sitting today, or the lists
/// APHC is publishing are today's. False on a weekend or holiday, when the reference's Live favourites say
/// "Waiting for an accepted official publication for today's IST hearing date". Null while loading.
bool? todayHasPublication({required DateTime now, String? published, bool? sittingToday}) {
  if (sittingToday == true) return true;
  if (published == null || sittingToday == null) return null;
  return published == Fmt.isoDate(now);
}

final todayPublishedProvider = Provider.autoDispose<bool?>((ref) {
  final status = ref.watch(publicationStatusProvider);
  final board = ref.watch(liveBoardProvider);
  return todayHasPublication(
    now: DateTime.now(),
    published: status.value?.data.listDate,
    sittingToday: courtSittingToday(board),
  );
});
