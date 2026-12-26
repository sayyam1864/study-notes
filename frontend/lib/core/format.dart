import 'package:intl/intl.dart';

/// "Just now", "5 min ago", "Yesterday", "Mon", "12 Mar", "12 Mar 2025".
String relativeDate(DateTime date) {
  final now = DateTime.now();
  final diff = now.difference(date);
  if (diff.inSeconds < 60) return 'Just now';
  if (diff.inMinutes < 60) return '${diff.inMinutes} min ago';
  final today = DateTime(now.year, now.month, now.day);
  final day = DateTime(date.year, date.month, date.day);
  final days = today.difference(day).inDays;
  if (days == 0) return 'Today, ${DateFormat.jm().format(date)}';
  if (days == 1) return 'Yesterday';
  if (days < 7) return DateFormat.EEEE().format(date);
  if (date.year == now.year) return DateFormat('d MMM').format(date);
  return DateFormat('d MMM y').format(date);
}

String fullDate(DateTime date) => DateFormat("d MMMM y 'at' h:mm a").format(date);

String greeting() {
  final h = DateTime.now().hour;
  if (h < 5) return 'Burning the midnight oil';
  if (h < 12) return 'Good morning';
  if (h < 17) return 'Good afternoon';
  return 'Good evening';
}

String plural(int n, String word, [String? pluralWord]) => '$n ${n == 1 ? word : (pluralWord ?? '${word}s')}';
