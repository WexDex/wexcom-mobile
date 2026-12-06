import 'package:flutter_test/flutter_test.dart';
import 'package:wexcom_mobile/data/db/app_database.dart';
import 'package:wexcom_mobile/data/ledger_repository.dart';
import 'package:wexcom_mobile/data/ledger_types.dart';
import 'package:wexcom_mobile/features/finance/bulk_import/bulk_import_line_codec.dart';
import 'package:wexcom_mobile/features/finance/bulk_import/bulk_import_models.dart';

ExpenseCategory _cat(String id, String name, String scope) {
  return ExpenseCategory(
    id: id,
    name: name,
    colorHex: '#22C55E',
    iconCodePoint: 0xe227,
    budgetMinorPerMonth: null,
    scope: scope,
    createdAt: DateTime.utc(2025, 1, 1),
    budgetPeriod: 'month',
    budgetCustomDays: null,
  );
}

void main() {
  final anchor = DateTime(2025, 11, 15);
  final expenses = [_cat('c1', 'Food', 'expense')];
  final gains = <ExpenseCategory>[];
  final wallets = [
    WalletAccount(
      id: 'wallet-cash',
      name: 'Pocket',
      emoji: '💵',
      currencyCode: 'DZD',
      balanceMinor: 0,
      sortOrder: 0,
      createdAt: DateTime.utc(2025, 1, 1),
      updatedAt: DateTime.utc(2025, 1, 1),
    ),
  ];

  test('encodes personal expense with category', () {
    final line = bulkImportLineFromDraft(
      BulkImportDraftLine(
        sourceLineNumber: 1,
        rawLine: '',
        target: BulkImportTarget.personalExpense,
        title: 'lunch',
        amountMinor: 1500,
        dayLocal: anchor,
        categoryId: 'c1',
      ),
      expenseCategories: expenses,
      gainCategories: gains,
      walletAccounts: wallets,
      clients: const [],
      anchorDay: anchor,
    );
    expect(line, '1500 lunch cat:Food');
  });

  test('encodes client payment with date', () {
    final line = bulkImportLineFromDraft(
      BulkImportDraftLine(
        sourceLineNumber: 1,
        rawLine: '',
        target: BulkImportTarget.clientPayment,
        title: 'paid cash',
        amountMinor: 2000,
        dayLocal: DateTime(2025, 11, 10),
        clientId: 'cl1',
        clientNameHint: 'Ahmed',
      ),
      expenseCategories: expenses,
      gainCategories: gains,
      walletAccounts: wallets,
      clients: const [],
      anchorDay: anchor,
    );
    expect(line, '@Ahmed -2000 paid cash d:2025-11-10');
  });

  test('encodes personal entry round-trip fields', () {
    final line = bulkImportLineFromPersonalEntry(
      entry: PersonalFinanceEntry(
        id: 'e1',
        kind: PersonalFinanceKind.expense.index,
        title: 'coffee',
        amountMinor: 300,
        currencyCode: 'DZD',
        note: null,
        categoryId: 'c1',
        accountId: 'wallet-cash',
        fromCurrencyJson: null,
        createdAt: DateTime.utc(2025, 11, 14),
        updatedAt: DateTime.utc(2025, 11, 14),
      ),
      expenseCategories: expenses,
      gainCategories: gains,
      walletAccounts: wallets,
      anchorDay: anchor,
    );
    expect(line, contains('300 coffee'));
    expect(line, contains('d:yesterday'));
    expect(line, contains('cat:Food'));
  });
}