import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../../data/ledger_repository.dart';
import '../../../providers/providers.dart';
import '../../../theme/app_theme.dart';
import '../../../utils/money.dart';
import '../personal_finance_editor.dart';
import 'bulk_import_models.dart';
import 'finance_bulk_line_parser.dart';

typedef BulkImportCommitCallback = Future<int> Function(List<BulkImportDraftLine> rows);

/// Confirm-and-edit sheet before saving a single import line.
Future<bool> showBulkImportQuickConfirmSheet({
  required BuildContext context,
  required WidgetRef ref,
  required String initialLineText,
  required BulkImportCommitCallback onCommit,
}) async {
  final result = await showModalBottomSheet<bool>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    showDragHandle: true,
    builder: (ctx) => _BulkImportQuickConfirmSheet(
      initialLineText: initialLineText,
      onCommit: onCommit,
    ),
  );
  return result == true;
}

class _BulkImportQuickConfirmSheet extends ConsumerStatefulWidget {
  const _BulkImportQuickConfirmSheet({
    required this.initialLineText,
    required this.onCommit,
  });

  final String initialLineText;
  final BulkImportCommitCallback onCommit;

  @override
  ConsumerState<_BulkImportQuickConfirmSheet> createState() => _BulkImportQuickConfirmSheetState();
}

class _BulkImportQuickConfirmSheetState extends ConsumerState<_BulkImportQuickConfirmSheet> {
  late final TextEditingController _lineCtrl;
  BulkImportDraftLine? _draft;
  Timer? _debounce;
  var _saving = false;

  @override
  void initState() {
    super.initState();
    _lineCtrl = TextEditingController(text: widget.initialLineText);
    _lineCtrl.addListener(_scheduleParse);
    _parseNow();
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _lineCtrl.dispose();
    super.dispose();
  }

  void _scheduleParse() {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 200), _parseNow);
  }

  void _parseNow() {
    final expenses = ref.read(expenseCategoriesProvider('expense')).valueOrNull ?? [];
    final gains = ref.read(expenseCategoriesProvider('gain')).valueOrNull ?? [];
    final clients = ref.read(activeClientsProvider).valueOrNull ?? [];
    final wallets = ref.read(walletAccountsProvider).valueOrNull ?? [];
    final rows = parseBulkImportText(
      text: _lineCtrl.text,
      expenseCategories: expenses,
      gainCategories: gains,
      clients: clients,
      walletAccounts: wallets,
    );
    setState(() => _draft = rows.isNotEmpty ? rows.first : null);
  }

  String _summary(BulkImportDraftLine r, String currency) {
    final date = DateFormat.MMMd().format(r.dayLocal);
    final amount = MoneyFormat.formatMinor(r.amountMinor, currency, fractionDigits: 0);
    return switch (r.target) {
      BulkImportTarget.personalExpense => 'Expense · ${r.title} · $amount · $date',
      BulkImportTarget.personalGain => 'Gain · ${r.title} · $amount · $date',
      BulkImportTarget.clientDebt => 'Client debt · ${r.clientNameHint ?? "?"} · $amount',
      BulkImportTarget.clientPayment => 'Client payment · ${r.clientNameHint ?? "?"} · $amount',
    };
  }

  Future<void> _save() async {
    final draft = _draft;
    if (draft == null || !draft.canCommit) return;
    setState(() => _saving = true);
    try {
      final saved = await widget.onCommit([draft]);
      if (!mounted) return;
      if (saved > 0) {
        Navigator.pop(context, true);
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Entry saved')),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(e is StateError ? e.message : e.toString())),
        );
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final currency = ref.watch(defaultCurrencyProvider).valueOrNull ?? 'DZD';
    final draft = _draft;
    final canSave = draft != null && draft.canCommit && !_saving;
    final bottom = MediaQuery.viewInsetsOf(context).bottom;

    return Padding(
      padding: EdgeInsets.fromLTRB(
        16,
        8,
        16,
        16 + bottom + MediaQuery.paddingOf(context).bottom,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            'Quick add',
            style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 8),
          TextField(
            controller: _lineCtrl,
            maxLines: 3,
            decoration: const InputDecoration(
              labelText: 'Import line',
              border: OutlineInputBorder(),
            ),
          ),
          const SizedBox(height: 12),
          if (draft == null)
            const Text('Could not parse line', style: TextStyle(color: AppTheme.ledgerDebt))
          else ...[
            Text(_summary(draft, currency), style: const TextStyle(color: AppTheme.mutedFg, fontSize: 13)),
            if (draft.messages.isNotEmpty)
              Text(
                draft.messages.join(' · '),
                style: TextStyle(
                  color: draft.status == BulkImportParseStatus.error
                      ? AppTheme.ledgerDebt
                      : AppTheme.brandSecondary,
                  fontSize: 12,
                ),
              ),
          ],
          const SizedBox(height: 16),
          FilledButton(
            onPressed: canSave ? _save : null,
            child: _saving
                ? const SizedBox(
                    width: 22,
                    height: 22,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Text('Save entry'),
          ),
        ],
      ),
    );
  }
}

/// Shared commit logic for bulk import and quick add.
Future<int> commitBulkImportDraftLines({
  required LedgerRepository repo,
  required String currencyCode,
  required List<BulkImportDraftLine> rows,
}) async {
  var saved = 0;
  for (final row in rows) {
    if (!row.canCommit) continue;
    if (row.isPersonal) {
      await repo.addPersonalFinanceEntry(
        kind: personalKindFor(row.target),
        title: row.title,
        amountMinor: row.amountMinor,
        currencyCode: currencyCode,
        categoryId: row.categoryId,
        accountId: row.accountId,
        createdAt: personalFinanceCreatedAtUtcForSave(dayLocal: row.dayLocal),
      );
    } else {
      if (row.clientId == null) continue;
      await repo.insertTransaction(
        clientId: row.clientId!,
        amountMinor: row.amountMinor,
        type: ledgerTypeFor(row.target),
        note: row.title,
        createdBy: 'bulk_import',
        effectiveAt: DateTime(row.dayLocal.year, row.dayLocal.month, row.dayLocal.day).toUtc(),
        accountId: row.accountId.isEmpty ? null : row.accountId,
      );
    }
    saved += 1;
  }
  return saved;
}