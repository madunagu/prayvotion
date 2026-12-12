/// Human relative labels for feed timestamps (mirrors the reference cards).
String relativeTimeLabel(DateTime? date, {DateTime? now}) {
  if (date == null) return '';
  final reference = now ?? DateTime.now();
  final diff = date.difference(reference);
  final days = diff.inDays;

  if (diff.isNegative) {
    final past = -days;
    if (past == 0) return 'Today';
    if (past == 1) return 'Yesterday';
    if (past < 7) return '$past days ago';
    return _dateLabel(date);
  }

  if (days == 0) return 'Today';
  if (days == 1) return 'Tomorrow';
  if (days < 7) return 'In $days days';
  return _dateLabel(date);
}

String _dateLabel(DateTime date) =>
    '${date.year}-${date.month.toString().padLeft(2, '0')}-${date.day.toString().padLeft(2, '0')}';

/// `m:ss` duration label used on music cards.
String durationLabel(Duration? duration) {
  if (duration == null || duration <= Duration.zero) return '';
  final totalSeconds = duration.inSeconds;
  final minutes = totalSeconds ~/ 60;
  final seconds = (totalSeconds % 60).toString().padLeft(2, '0');
  return '$minutes:$seconds';
}
