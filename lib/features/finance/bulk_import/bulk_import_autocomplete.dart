import '../../../data/db/app_database.dart';
import 'bulk_import_flag_date.dart';

enum BulkImportAutocompleteKind {
  client,
  category,
  wallet,
  date,
}

class BulkImportAutocompleteMatch {
  const BulkImportAutocompleteMatch({
    required this.kind,
    required this.replaceStart,
    required this.replaceEnd,
    required this.prefix,
  });

  final BulkImportAutocompleteKind kind;
  final int replaceStart;
  final int replaceEnd;
  final String prefix;
}

class BulkImportAutocompleteSuggestion {
  const BulkImportAutocompleteSuggestion({
    required this.label,
    required this.insertText,
    this.subtitle,
  });

  final String label;
  final String insertText;
  final String? subtitle;
}

/// Detects autocomplete context at [selectionOffset] in full [text].
BulkImportAutocompleteMatch? detectBulkImportAutocomplete(String text, int selectionOffset) {
  if (selectionOffset < 0 || selectionOffset > text.length) return null;

  final lineStart = text.lastIndexOf('\n', selectionOffset - 1) + 1;
  final lineEnd = text.indexOf('\n', selectionOffset);
  final line = text.substring(lineStart, lineEnd < 0 ? text.length : lineEnd);
  final offsetInLine = selectionOffset - lineStart;

  final beforeCursor = line.substring(0, offsetInLine.clamp(0, line.length));

  final flagPrefixes = ['cat:', 'w:', 'd:'];
  for (final fp in flagPrefixes) {
    final idx = beforeCursor.toLowerCase().lastIndexOf(fp);
    if (idx >= 0) {
      final between = beforeCursor.substring(idx + fp.length);
      if (!between.contains(' ') && !between.contains('"')) {
        final kind = switch (fp) {
          'cat:' => BulkImportAutocompleteKind.category,
          'w:' => BulkImportAutocompleteKind.wallet,
          _ => BulkImportAutocompleteKind.date,
        };
        return BulkImportAutocompleteMatch(
          kind: kind,
          replaceStart: lineStart + idx + fp.length,
          replaceEnd: selectionOffset,
          prefix: between,
        );
      }
    }
  }

  final atIdx = beforeCursor.lastIndexOf('@');
  if (atIdx >= 0) {
    final token = beforeCursor.substring(atIdx + 1);
    if (!token.contains(' ')) {
      return BulkImportAutocompleteMatch(
        kind: BulkImportAutocompleteKind.client,
        replaceStart: lineStart + atIdx + 1,
        replaceEnd: selectionOffset,
        prefix: token,
      );
    }
  }
  return null;
}

List<BulkImportAutocompleteSuggestion> bulkImportAutocompleteSuggestions({
  required BulkImportAutocompleteMatch match,
  required List<Client> clients,
  required List<ExpenseCategory> expenseCategories,
  required List<ExpenseCategory> gainCategories,
  required List<WalletAccount> wallets,
}) {
  final p = match.prefix.toLowerCase();
  switch (match.kind) {
    case BulkImportAutocompleteKind.client:
      return clients
          .where((c) => c.fullName.toLowerCase().contains(p))
          .take(12)
          .map((c) => BulkImportAutocompleteSuggestion(label: c.fullName, insertText: c.fullName))
          .toList();
    case BulkImportAutocompleteKind.category:
      final all = [
        ...expenseCategories.map((c) => (c, 'Expense')),
        ...gainCategories.map((c) => (c, 'Gain')),
      ];
      return all
          .where((e) => e.$1.name.toLowerCase().contains(p))
          .take(12)
          .map(
            (e) => BulkImportAutocompleteSuggestion(
              label: e.$1.name,
              insertText: e.$1.name.contains(' ') ? '"${e.$1.name}"' : e.$1.name,
              subtitle: e.$2,
            ),
          )
          .toList();
    case BulkImportAutocompleteKind.wallet:
      return wallets
          .where((w) => w.name.toLowerCase().contains(p))
          .take(12)
          .map((w) => BulkImportAutocompleteSuggestion(label: '${w.emoji} ${w.name}', insertText: w.name))
          .toList();
    case BulkImportAutocompleteKind.date:
      return bulkImportDateSuggestions(match.prefix)
          .map(
            (k) => BulkImportAutocompleteSuggestion(
              label: k.label,
              insertText: k.keyword,
              subtitle: k.aliases.isNotEmpty ? k.aliases.join(', ') : null,
            ),
          )
          .toList();
  }
}

String applyBulkImportAutocompleteSuggestion({
  required String text,
  required BulkImportAutocompleteMatch match,
  required String insertText,
}) {
  return text.replaceRange(match.replaceStart, match.replaceEnd, insertText);
}