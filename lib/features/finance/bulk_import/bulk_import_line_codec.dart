import '../../../data/db/app_database.dart';
import '../../../data/ledger_repository.dart';
import '../../../data/ledger_types.dart';
import 'bulk_import_flag_date.dart';
import 'bulk_import_models.dart';

/// A recent or favorite shortcut shown on the import screen.
class BulkImportShortcut {
  const BulkImportShortcut({
    required this.lineText,
    required this.label,
    required this.at,
    this.sourceId,
  });

  final String lineText;
  final String label;
  final DateTime at;
  final String? sourceId;
}

String _quoteFlagValue(String value) {
  if (value.contains(' ') || value.contains('"')) {
    return '"${value.replaceAll('"', '')}"';
  }
  return value;
}

String _formatFlags({
  required DateTime dayLocal,
  required DateTime anchorDay,
  String? categoryName,
  String? walletName,
  bool omitDateIfToday = true,
}) {
  final parts = <String>[];
  final dateToken = formatBulkImportDateFlag(dayLocal, anchorDay);
  if (!omitDateIfToday || dateToken != 'today') {
    parts.add('d:$dateToken');
  }
  if (categoryName != null && categoryName.isNotEmpty) {
    parts.add('cat:${_quoteFlagValue(categoryName)}');
  }
  if (walletName != null && walletName.isNotEmpty) {
    parts.add('w:${_quoteFlagValue(walletName)}');
  }
  if (parts.isEmpty) return '';
  return ' ${parts.join(' ')}';
}

/// Encodes a parsed draft row into a single import line.
String bulkImportLineFromDraft(
  BulkImportDraftLine draft, {
  required List<ExpenseCategory> expenseCategories,
  required List<ExpenseCategory> gainCategories,
  required List<WalletAccount> walletAccounts,
  required List<Client> clients,
  DateTime? anchorDay,
}) {
  final today = anchorDay ?? DateTime(DateTime.now().year, DateTime.now().month, DateTime.now().day);

  if (draft.isClient) {
    final clientName = draft.clientNameHint ??
        clients.where((c) => c.id == draft.clientId).map((c) => c.fullName).firstOrNull ??
        '?';
    final sign = draft.target == BulkImportTarget.clientPayment ? '-' : '+';
    final wallet = draft.accountId.isEmpty
        ? null
        : walletAccounts.where((w) => w.id == draft.accountId).firstOrNull;
    final flags = _formatFlags(
      dayLocal: draft.dayLocal,
      anchorDay: today,
      walletName: wallet?.name,
    );
    return '@$clientName $sign${draft.amountMinor} ${draft.title}$flags'.trim();
  }

  final cats = draft.target == BulkImportTarget.personalGain ? gainCategories : expenseCategories;
  final catName = cats.where((c) => c.id == draft.categoryId).map((c) => c.name).firstOrNull;
  final wallet = walletAccounts.where((w) => w.id == draft.accountId).firstOrNull;
  final walletName = wallet != null && wallet.id != kDefaultPocketAccountId ? wallet.name : null;
  final flags = _formatFlags(
    dayLocal: draft.dayLocal,
    anchorDay: today,
    categoryName: catName,
    walletName: walletName,
  );

  if (draft.target == BulkImportTarget.personalGain) {
    return '+${draft.amountMinor} ${draft.title}$flags'.trim();
  }
  return '${draft.amountMinor} ${draft.title}$flags'.trim();
}

String bulkImportLineFromPersonalEntry({
  required PersonalFinanceEntry entry,
  required List<ExpenseCategory> expenseCategories,
  required List<ExpenseCategory> gainCategories,
  required List<WalletAccount> walletAccounts,
  DateTime? anchorDay,
}) {
  final kind = PersonalFinanceKind.fromInt(entry.kind);
  final target = kind == PersonalFinanceKind.gain
      ? BulkImportTarget.personalGain
      : BulkImportTarget.personalExpense;
  final dayLocal = entry.createdAt.toLocal();
  final day = DateTime(dayLocal.year, dayLocal.month, dayLocal.day);
  final draft = BulkImportDraftLine(
    sourceLineNumber: 0,
    rawLine: '',
    target: target,
    title: entry.title,
    amountMinor: entry.amountMinor,
    dayLocal: day,
    categoryId: entry.categoryId,
    accountId: entry.accountId ?? kDefaultPocketAccountId,
  );
  return bulkImportLineFromDraft(
    draft,
    expenseCategories: expenseCategories,
    gainCategories: gainCategories,
    walletAccounts: walletAccounts,
    clients: const [],
    anchorDay: anchorDay,
  );
}

String bulkImportLineFromLedgerRow({
  required LedgerTransaction transaction,
  required String clientName,
  DateTime? anchorDay,
}) {
  final type = LedgerTxType.fromInt(transaction.txType);
  final target = type == LedgerTxType.payment
      ? BulkImportTarget.clientPayment
      : BulkImportTarget.clientDebt;
  final effective = (transaction.effectiveAt ?? transaction.createdAt).toLocal();
  final day = DateTime(effective.year, effective.month, effective.day);
  final note = (transaction.note ?? '').trim();
  final title = note.isNotEmpty ? note : (type == LedgerTxType.debt ? 'Debt' : 'Payment');
  final draft = BulkImportDraftLine(
    sourceLineNumber: 0,
    rawLine: '',
    target: target,
    title: title,
    amountMinor: transaction.amountMinor,
    dayLocal: day,
    clientId: transaction.clientId,
    clientNameHint: clientName,
    accountId: transaction.accountId ?? '',
  );
  return bulkImportLineFromDraft(
    draft,
    expenseCategories: const [],
    gainCategories: const [],
    walletAccounts: const [],
    clients: const [],
    anchorDay: anchorDay,
  );
}

String bulkImportShortcutLabel(String lineText) {
  final trimmed = lineText.trim();
  if (trimmed.length <= 42) return trimmed;
  return '${trimmed.substring(0, 39)}…';
}