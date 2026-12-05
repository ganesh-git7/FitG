import '../models/user_model.dart';

/// Returns the target that applied on [day]: the latest snapshot that took
/// effect before the end of that day. Days before the first snapshot use the
/// first one. [historyOldestFirst] must be sorted oldest first.
TargetSnapshot? resolveTargetForDay(
  List<TargetSnapshot> historyOldestFirst,
  DateTime day,
) {
  if (historyOldestFirst.isEmpty) return null;
  final endOfDay = DateTime(day.year, day.month, day.day + 1);
  TargetSnapshot? found;
  for (final s in historyOldestFirst) {
    if (s.effectiveFrom.toLocal().isBefore(endOfDay)) {
      found = s;
    } else {
      break;
    }
  }
  return found ?? historyOldestFirst.first;
}
