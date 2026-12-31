import 'package:drift/drift.dart' hide isNotNull;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:wexcom_mobile/data/db/app_database.dart';
import 'package:wexcom_mobile/data/ledger_repository.dart';
import 'package:wexcom_mobile/data/ledger_types.dart';

void main() {
  late AppDatabase db;
  late LedgerRepository repo;

  setUp(() {
    db = AppDatabase(NativeDatabase.memory());
    repo = LedgerRepository(db);
  });

  tearDown(() async {
    await db.close();
  });

  test('payment then debt balance and posted snapshots', () async {
    final cid = await repo.createClient(fullName: 'Ada');

    await repo.insertTransaction(
      clientId: cid,
      amountMinor: 5000,
      type: LedgerTxType.payment,
    );
    expect(await repo.computeBalance(cid), -5000);

    await repo.insertTransaction(
      clientId: cid,
      amountMinor: 2000,
      type: LedgerTxType.debt,
    );
    expect(await repo.computeBalance(cid), -3000);

    final client = await db.select(db.clients).getSingle();
    expect(client.balanceMinor, -3000);

    final txs = await (db.select(db.ledgerTransactions)
          ..orderBy([(t) => OrderingTerm.asc(t.createdAt)]))
        .get();
    expect(txs, hasLength(2));
    expect(txs[0].postedBalanceBeforeMinor, 0);
    expect(txs[0].postedBalanceAfterMinor, -5000);
    expect(txs[1].postedBalanceBeforeMinor, -5000);
    expect(txs[1].postedBalanceAfterMinor, -3000);
  });

  test('cancel fills cancel snapshots and recomputes balance', () async {
    final cid = await repo.createClient(fullName: 'Bob');

    await repo.insertTransaction(
      clientId: cid,
      amountMinor: 1000,
      type: LedgerTxType.payment,
    );
    await repo.insertTransaction(
      clientId: cid,
      amountMinor: 400,
      type: LedgerTxType.debt,
    );

    expect(await repo.computeBalance(cid), -600);

    final txs = await db.select(db.ledgerTransactions).get();
    final paymentId = txs.firstWhere((t) => t.txType == LedgerTxType.payment.index).id;

    await repo.cancelTransaction(paymentId);

    expect(await repo.computeBalance(cid), 400);

    final cancelled = await (db.select(db.ledgerTransactions)..where((t) => t.id.equals(paymentId)))
        .getSingle();
    expect(cancelled.txStatus, LedgerTxStatus.cancelled.index);
    expect(cancelled.cancelledAt, isNotNull);
    expect(cancelled.cancelBalanceBeforeMinor, -600);
    expect(cancelled.cancelBalanceAfterMinor, 400);

    final client = await db.select(db.clients).getSingle();
    expect(client.balanceMinor, 400);
  });

  test('client payment increases wallet; debt decreases wallet', () async {
    final cid = await repo.createClient(fullName: 'Cara');
    await repo.adjustAccountBalance(kDefaultPocketAccountId, 10000);

    await repo.insertTransaction(
      clientId: cid,
      amountMinor: 2500,
      type: LedgerTxType.payment,
      accountId: kDefaultPocketAccountId,
    );
    var pocket = await (db.select(db.walletAccounts)
          ..where((a) => a.id.equals(kDefaultPocketAccountId)))
        .getSingle();
    expect(pocket.balanceMinor, 12500);

    await repo.insertTransaction(
      clientId: cid,
      amountMinor: 1000,
      type: LedgerTxType.debt,
      accountId: kDefaultPocketAccountId,
    );
    pocket = await (db.select(db.walletAccounts)
          ..where((a) => a.id.equals(kDefaultPocketAccountId)))
        .getSingle();
    expect(pocket.balanceMinor, 11500);

    final ledger = await db.select(db.walletLedgerEntries).get();
    expect(ledger.where((e) => e.source == kClientTxWalletSource), hasLength(2));
  });

  test('client tx without wallet does not move cash', () async {
    final cid = await repo.createClient(fullName: 'Dan');
    await repo.adjustAccountBalance(kDefaultPocketAccountId, 5000);
    await repo.insertTransaction(
      clientId: cid,
      amountMinor: 800,
      type: LedgerTxType.payment,
    );
    final pocket = await (db.select(db.walletAccounts)
          ..where((a) => a.id.equals(kDefaultPocketAccountId)))
        .getSingle();
    expect(pocket.balanceMinor, 5000);
  });

  test('edit and cancel reverse then re-apply client wallet delta', () async {
    final cid = await repo.createClient(fullName: 'Eve');
    await repo.adjustAccountBalance(kDefaultPocketAccountId, 4000);
    await repo.insertTransaction(
      clientId: cid,
      amountMinor: 500,
      type: LedgerTxType.payment,
      accountId: kDefaultPocketAccountId,
    );
    final tx = await db.select(db.ledgerTransactions).getSingle();

    await repo.updateTransaction(
      id: tx.id,
      amountMinor: 700,
      type: LedgerTxType.debt,
      setAccountId: true,
      accountId: kDefaultPocketAccountId,
    );
    var pocket = await (db.select(db.walletAccounts)
          ..where((a) => a.id.equals(kDefaultPocketAccountId)))
        .getSingle();
    // reverse +500 payment, then apply −700 debt
    expect(pocket.balanceMinor, 3300);

    await repo.cancelTransaction(tx.id);
    pocket = await (db.select(db.walletAccounts)
          ..where((a) => a.id.equals(kDefaultPocketAccountId)))
        .getSingle();
    expect(pocket.balanceMinor, 4000);
  });

  test('missing wallet on client tx throws', () async {
    final cid = await repo.createClient(fullName: 'Fay');
    expect(
      () => repo.insertTransaction(
        clientId: cid,
        amountMinor: 100,
        type: LedgerTxType.payment,
        accountId: 'wallet-missing',
      ),
      throwsStateError,
    );
  });
}
