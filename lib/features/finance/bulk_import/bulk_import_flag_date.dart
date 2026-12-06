/// Relative and literal date values for bulk import `d:` flags.
class BulkImportDateKeyword {
  const BulkImportDateKeyword({
    required this.keyword,
    required this.label,
    this.aliases = const [],
  });

  final String keyword;
  final String label;
  final List<String> aliases;
}

const bulkImportDateKeywords = [
  BulkImportDateKeyword(keyword: 'today', label: 'Today'),
  BulkImportDateKeyword(keyword: 'yesterday', label: 'Yesterday'),
  BulkImportDateKeyword(keyword: 'tomorrow', label: 'Tomorrow'),
  BulkImportDateKeyword(keyword: 'lastweek', label: 'Last week', aliases: ['lw']),
  BulkImportDateKeyword(keyword: 'lastmonth', label: 'Last month', aliases: ['lm']),
];

/// Suggestions for autocomplete matching [prefix] (case-insensitive).
List<BulkImportDateKeyword> bulkImportDateSuggestions(String prefix) {
  final p = prefix.trim().toLowerCase();
  if (p.isEmpty) return bulkImportDateKeywords;
  return bulkImportDateKeywords
      .where((k) {
        if (k.keyword.startsWith(p)) return true;
        return k.aliases.any((a) => a.startsWith(p));
      })
      .toList();
}

/// Parses a `d:` flag value. [anchorDay] is calendar today (date-only).
DateTime? parseBulkImportFlagDate(String raw, DateTime anchorDay) {
  final trimmed = raw.trim();
  if (trimmed.isEmpty) return null;

  final lower = trimmed.toLowerCase();
  for (final kw in bulkImportDateKeywords) {
    if (lower == kw.keyword || kw.aliases.contains(lower)) {
      return _resolveKeyword(kw.keyword, anchorDay);
    }
  }

  final iso = RegExp(r'^(\d{4})-(\d{1,2})-(\d{1,2})$').firstMatch(trimmed);
  if (iso != null) {
    final y = int.parse(iso.group(1)!);
    final mo = int.parse(iso.group(2)!);
    final d = int.parse(iso.group(3)!);
    return DateTime(y, mo, d);
  }
  final dmy = RegExp(r'^(\d{1,2})[/-](\d{1,2})[/-](\d{4})$').firstMatch(trimmed);
  if (dmy != null) {
    final d = int.parse(dmy.group(1)!);
    final mo = int.parse(dmy.group(2)!);
    final y = int.parse(dmy.group(3)!);
    return DateTime(y, mo, d);
  }
  return null;
}

DateTime _resolveKeyword(String keyword, DateTime anchorDay) {
  final base = DateTime(anchorDay.year, anchorDay.month, anchorDay.day);
  switch (keyword) {
    case 'today':
      return base;
    case 'yesterday':
      return base.subtract(const Duration(days: 1));
    case 'tomorrow':
      return base.add(const Duration(days: 1));
    case 'lastweek':
      return base.subtract(const Duration(days: 7));
    case 'lastmonth':
      final prevMonth = base.month == 1 ? 12 : base.month - 1;
      final prevYear = base.month == 1 ? base.year - 1 : base.year;
      final lastDayPrev = DateTime(prevYear, prevMonth + 1, 0).day;
      final day = base.day.clamp(1, lastDayPrev);
      return DateTime(prevYear, prevMonth, day);
    default:
      return base;
  }
}

/// Formats a day for re-insertion into import line text.
String formatBulkImportDateFlag(DateTime dayLocal, DateTime anchorDay) {
  final d = DateTime(dayLocal.year, dayLocal.month, dayLocal.day);
  final today = DateTime(anchorDay.year, anchorDay.month, anchorDay.day);
  if (d == today) return 'today';
  if (d == today.subtract(const Duration(days: 1))) return 'yesterday';
  if (d == today.add(const Duration(days: 1))) return 'tomorrow';
  return '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';
}