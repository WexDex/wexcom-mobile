import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/db/app_database.dart';
import '../data/ledger_repository.dart';
import '../data/ledger_types.dart';
import '../features/finance/bulk_import/bulk_import_line_codec.dart';
import '../features/finance/bulk_import/bulk_import_recent.dart';
import '../services/contacts_service.dart';
import '../services/sync_service.dart';
import '../utils/balance_display.dart';

final appDatabaseProvider = Provider<AppDatabase>((ref) {
  final db = AppDatabase();
  ref.onDispose(db.close);
  return db;
});

final ledgerRepositoryProvider = Provider<LedgerRepository>((ref) {
  return LedgerRepository(ref.watch(appDatabaseProvider));
});

final defaultCurrencyProvider = FutureProvider<String>((ref) async {
  final repo = ref.watch(ledgerRepositoryProvider);
  return repo.defaultCurrencyCode();
});

final contactsAutofillEnabledProvider = FutureProvider<bool>((ref) async {
  final repo = ref.watch(ledgerRepositoryProvider);
  return repo.contactsAutofillEnabled();
});

final profileNameProvider = FutureProvider<String?>((ref) async {
  final repo = ref.watch(ledgerRepositoryProvider);
  return repo.profileName();
});

final lifetimeTotalsProvider = FutureProvider<LifetimeTotals>((ref) async {
  final repo = ref.watch(ledgerRepositoryProvider);
  return repo.lifetimeTotals();
});

final overdueAlertDaysProvider = FutureProvider<int>((ref) async {
  final repo = ref.watch(ledgerRepositoryProvider);
  return repo.overdueAlertDays();
});

final contactsServiceProvider = Provider<ContactsService>((ref) {
  return ContactsService();
});

final syncSettingsProvider = StreamProvider<SyncSettingsData>((ref) {
  return ref.watch(ledgerRepositoryProvider).watchSyncSettings();
});

final syncLoginPresetsProvider = StreamProvider<List<SyncLoginPreset>>((ref) {
  return ref.watch(ledgerRepositoryProvider).watchSyncLoginPresets();
});

final syncServiceProvider = Provider<SyncService?>((ref) {
  final settings = ref.watch(syncSettingsProvider).valueOrNull;
  if (settings == null) return null;
  final config = SyncConnectionConfig(
    serverUrl: settings.serverUrl ?? '',
    username: settings.username ?? '',
    password: settings.password ?? '',
  );
  if (!config.isValid) return null;
  return SyncService(config);
});

final serverStatusProvider = StreamProvider.autoDispose<ServerStatus>((ref) async* {
  while (true) {
    final service = ref.read(syncServiceProvider);
    if (service == null) {
      throw Exception('Sync server is not configured.');
    }
    final localSha = await ref.read(ledgerRepositoryProvider).currentExportSha256();
    final status = await service.getStatus(localSha256: localSha);
    yield status;
    await Future<void>.delayed(const Duration(seconds: 30));
  }
});

final activeClientsProvider = StreamProvider.autoDispose<List<Client>>((ref) {
  return ref.watch(ledgerRepositoryProvider).watchActiveClients();
});

final archivedClientsProvider = StreamProvider.autoDispose<List<Client>>((ref) {
  return ref.watch(ledgerRepositoryProvider).watchArchivedClients();
});

final clientProvider = StreamProvider.autoDispose.family<Client?, String>((ref, id) {
  return ref.watch(ledgerRepositoryProvider).watchClient(id);
});

final clientTransactionsProvider =
    StreamProvider.autoDispose.family<List<LedgerTransaction>, String>((ref, clientId) {
  return ref.watch(ledgerRepositoryProvider).watchTransactions(clientId);
});

final allTransactionsProvider =
    StreamProvider.autoDispose.family<List<LedgerTransactionWithClient>, String?>((ref, clientId) {
  return ref.watch(ledgerRepositoryProvider).watchAllTransactions(clientId: clientId);
});

final clientTagsProvider =
    StreamProvider.autoDispose.family<List<Tag>, String>((ref, clientId) {
  return ref.watch(ledgerRepositoryProvider).watchClientTags(clientId);
});

final transactionTagsProvider =
    StreamProvider.autoDispose.family<List<Tag>, String>((ref, txId) {
  return ref.watch(ledgerRepositoryProvider).watchTransactionTags(txId);
});

final clientScopeTagsProvider = StreamProvider.autoDispose<List<Tag>>((ref) {
  return ref.watch(ledgerRepositoryProvider).watchTags('client');
});

final transactionScopeTagsProvider = StreamProvider.autoDispose<List<Tag>>((ref) {
  return ref.watch(ledgerRepositoryProvider).watchTags('transaction');
});

final transactionTagIdsProvider = StreamProvider.autoDispose<Map<String, Set<String>>>((ref) {
  return ref.watch(ledgerRepositoryProvider).watchTransactionTagIds();
});

final quickAddSuggestionsProvider = StreamProvider.autoDispose<List<QuickAddSuggestion>>((ref) {
  return ref.watch(ledgerRepositoryProvider).watchTopQuickActions();
});

final clientInsightProvider =
    FutureProvider.autoDispose.family<String, String>((ref, clientId) async {
  final repo = ref.watch(ledgerRepositoryProvider);
  final days = await repo.overdueAlertDays();
  return repo.payerInsightLabel(clientId, days);
});

final clientOverdueProvider =
    FutureProvider.autoDispose.family<bool, String>((ref, clientId) async {
  final repo = ref.watch(ledgerRepositoryProvider);
  final days = await repo.overdueAlertDays();
  return repo.hasOverdueDebt(clientId, days);
});

final personalFinanceFavoritesProvider =
    StreamProvider.autoDispose.family<List<PersonalFinanceFavorite>, PersonalFinanceKind>((ref, kind) {
  return ref.watch(ledgerRepositoryProvider).watchPersonalFinanceFavorites(kind);
});

final bulkImportFavoritesProvider = StreamProvider.autoDispose<List<BulkImportFavorite>>((ref) {
  return ref.watch(ledgerRepositoryProvider).watchBulkImportFavorites();
});

final bulkImportRecentShortcutsProvider =
    StreamProvider.autoDispose<List<BulkImportShortcut>>((ref) {
  final repo = ref.watch(ledgerRepositoryProvider);
  final settings = ref.watch(appSettingsProvider).valueOrNull;
  final limit = repo.normalizeBulkImportRecentCount(settings?.bulkImportRecentCount);
  final expenses = ref.watch(expenseCategoriesProvider('expense')).valueOrNull ?? [];
  final gains = ref.watch(expenseCategoriesProvider('gain')).valueOrNull ?? [];
  final wallets = ref.watch(walletAccountsProvider).valueOrNull ?? [];

  return watchMergedBulkImportRecents(
    repo: repo,
    limit: limit,
    expenseCategories: expenses,
    gainCategories: gains,
    walletAccounts: wallets,
  );
});

final personalFinanceEntriesProvider = StreamProvider.autoDispose
    .family<List<PersonalFinanceEntry>, PersonalFinanceKind>((ref, kind) {
  return ref.watch(ledgerRepositoryProvider).watchPersonalFinanceEntries(kind);
});

final transactionTemplatesProvider =
    StreamProvider.autoDispose<List<TransactionTemplate>>((ref) {
  return ref.watch(ledgerRepositoryProvider).watchTemplates();
});

final auditLogProvider = StreamProvider.autoDispose<List<AuditLogData>>((ref) {
  return ref.watch(ledgerRepositoryProvider).watchAuditLog();
});

final appSettingsProvider = StreamProvider<AppSetting?>((ref) {
  return ref.watch(ledgerRepositoryProvider).watchAppSettings();
});

// ── Part D — Expense categories ───────────────────────────────────────────

final expenseCategoriesProvider = StreamProvider.autoDispose
    .family<List<ExpenseCategory>, String>((ref, scope) {
  return ref.watch(ledgerRepositoryProvider).watchCategories(scope);
});

final monthlySpendProvider = StreamProvider.autoDispose
    .family<Map<String, int>, String>((ref, scope) {
  final now = DateTime.now();
  final monthStart = DateTime(now.year, now.month);
  return ref.watch(ledgerRepositoryProvider).watchSpendPerCategory(scope, monthStart);
});

// ── Part E — Wishlist ────────────────────────────────────────────────────

final wishlistItemsProvider = StreamProvider.autoDispose
    .family<List<WishlistItem>, bool>((ref, purchased) {
  return ref.watch(ledgerRepositoryProvider).watchWishlistItems(purchased: purchased);
});

// ── Part F — Wallet & Savings ────────────────────────────────────────────

final walletAccountsProvider = StreamProvider.autoDispose<List<WalletAccount>>((ref) {
  return ref.watch(ledgerRepositoryProvider).watchWalletAccounts();
});

final walletLedgerProvider =
    StreamProvider.autoDispose.family<List<WalletLedgerEntry>, String>((ref, accountId) {
  return ref.watch(ledgerRepositoryProvider).watchWalletLedger(accountId);
});

final savingsGoalsProvider = StreamProvider.autoDispose<List<SavingsGoal>>((ref) {
  return ref.watch(ledgerRepositoryProvider).watchSavingsGoals();
});

/// Sum of wallet accounts converted to the default currency at current FX.
final walletTotalProvider = FutureProvider.autoDispose<int>((ref) async {
  final repo = ref.watch(ledgerRepositoryProvider);
  final wallets = ref.watch(walletAccountsProvider).valueOrNull ?? [];
  var total = 0;
  for (final a in wallets) {
    total += await repo.convertWalletToDefaultMinor(a.balanceMinor, a.currencyCode);
  }
  return total;
});

/// Cash on hand = wallet total. Alias of [walletTotalProvider].
final cashOnHandProvider = walletTotalProvider;

/// Net worth = sum(wallet at current FX) + receivables − payables
final netWorthProvider = FutureProvider.autoDispose<int>((ref) async {
  final repo = ref.watch(ledgerRepositoryProvider);
  final wallets = ref.watch(walletAccountsProvider).valueOrNull ?? [];
  final clients = ref.watch(activeClientsProvider).valueOrNull ?? [];
  var walletTotal = 0;
  for (final a in wallets) {
    walletTotal += await repo.convertWalletToDefaultMinor(a.balanceMinor, a.currencyCode);
  }
  return walletTotal + ClientBalanceTotals.fromClients(clients).netMinor;
});

final allWalletLedgerProvider = StreamProvider.autoDispose<List<WalletLedgerEntry>>((ref) {
  return ref.watch(ledgerRepositoryProvider).watchAllWalletLedger();
});

final managedCurrenciesProvider = StreamProvider.autoDispose<List<ManagedCurrency>>((ref) {
  return ref.watch(ledgerRepositoryProvider).watchManagedCurrencies();
});

final currentRateProvider = StreamProvider.autoDispose.family<num?, String>((ref, code) {
  return ref.watch(ledgerRepositoryProvider).watchCurrentRate(code);
});

final rateHistoryProvider =
    StreamProvider.autoDispose.family<List<ExchangeRateHistoryData>, String>((ref, code) {
  return ref.watch(ledgerRepositoryProvider).watchRateHistory(code);
});

final subscriptionsProvider = StreamProvider.autoDispose<List<SubscriptionItem>>((ref) {
  return ref.watch(ledgerRepositoryProvider).watchSubscriptionItems();
});

// ── Part G — Analytics period providers ──────────────────────────────────────

typedef _PeriodKey = ({String scope, DateTime start, DateTime end});

final spendForPeriodProvider = StreamProvider.autoDispose
    .family<Map<String, int>, _PeriodKey>((ref, key) {
  return ref
      .watch(ledgerRepositoryProvider)
      .watchSpendForPeriod(key.scope, key.start, key.end);
});

typedef _CategoryPeriodKey = ({String categoryId, DateTime start, DateTime end});

final entriesForCategoryPeriodProvider = StreamProvider.autoDispose
    .family<List<PersonalFinanceEntry>, _CategoryPeriodKey>((ref, key) {
  return ref
      .watch(ledgerRepositoryProvider)
      .watchEntriesForCategoryPeriod(key.categoryId, key.start, key.end);
});

/// Count of subscriptions that are overdue or within their warning window.
final financeBadgeCountProvider = StreamProvider<int>((ref) {
  return ref.watch(ledgerRepositoryProvider).watchDueSoonOrOverdueCount();
});
