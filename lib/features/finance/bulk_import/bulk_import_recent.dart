import 'dart:async';

import '../../../data/db/app_database.dart';
import '../../../data/ledger_repository.dart';
import 'bulk_import_line_codec.dart';

List<BulkImportShortcut> mergeBulkImportRecentShortcuts({
  required List<PersonalFinanceEntry> personal,
  required List<LedgerTransactionWithClient> ledger,
  required int limit,
  required List<ExpenseCategory> expenseCategories,
  required List<ExpenseCategory> gainCategories,
  required List<WalletAccount> walletAccounts,
}) {
  final anchor = DateTime(DateTime.now().year, DateTime.now().month, DateTime.now().day);
  final items = <({DateTime at, String line})>[];

  for (final e in personal) {
    final line = bulkImportLineFromPersonalEntry(
      entry: e,
      expenseCategories: expenseCategories,
      gainCategories: gainCategories,
      walletAccounts: walletAccounts,
      anchorDay: anchor,
    );
    items.add((at: e.createdAt, line: line));
  }
  for (final row in ledger) {
    final t = row.transaction;
    final at = t.effectiveAt ?? t.createdAt;
    final line = bulkImportLineFromLedgerRow(
      transaction: t,
      clientName: row.clientName,
      anchorDay: anchor,
    );
    items.add((at: at, line: line));
  }

  items.sort((a, b) => b.at.compareTo(a.at));

  final seen = <String>{};
  final out = <BulkImportShortcut>[];
  for (final item in items) {
    if (seen.contains(item.line)) continue;
    seen.add(item.line);
    out.add(
      BulkImportShortcut(
        lineText: item.line,
        label: bulkImportShortcutLabel(item.line),
        at: item.at,
      ),
    );
    if (out.length >= limit) break;
  }
  return out;
}

Stream<List<BulkImportShortcut>> watchMergedBulkImportRecents({
  required LedgerRepository repo,
  required int limit,
  required List<ExpenseCategory> expenseCategories,
  required List<ExpenseCategory> gainCategories,
  required List<WalletAccount> walletAccounts,
}) {
  final controller = StreamController<List<BulkImportShortcut>>();
  List<PersonalFinanceEntry> personal = [];
  List<LedgerTransactionWithClient> ledger = [];
  var personalReady = false;
  var ledgerReady = false;

  void emit() {
    if (!personalReady || !ledgerReady) return;
  if (controller.isClosed) return;
    controller.add(
      mergeBulkImportRecentShortcuts(
        personal: personal,
        ledger: ledger,
        limit: limit,
        expenseCategories: expenseCategories,
        gainCategories: gainCategories,
        walletAccounts: walletAccounts,
      ),
    );
  }

  final fetchLimit = limit.clamp(3, 10) * 2;
  final subPersonal = repo.watchRecentPersonalFinanceEntries(fetchLimit).listen((rows) {
    personal = rows;
    personalReady = true;
    emit();
  });
  final subLedger = repo.watchRecentLedgerTransactions(fetchLimit).listen((rows) {
    ledger = rows;
    ledgerReady = true;
    emit();
  });

  controller.onCancel = () async {
    await subPersonal.cancel();
    await subLedger.cancel();
  };

  return controller.stream;
}