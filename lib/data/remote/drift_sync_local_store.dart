import 'dart:async';
import 'dart:convert';

import 'package:drift/drift.dart';

import '../local/app_database.dart';
import '../models/app_user.dart';
import '../models/group.dart';
import '../models/payment_record.dart';
import '../models/pending_change.dart';
import '../models/subscription.dart';
import 'sync_local_store.dart';

/// [SyncLocalStore]'un kalıcı (SQLite / Drift) uygulaması.
/// InMemorySyncLocalStore ile aynı davranışı sağlar; fark, uygulama
/// kapanınca verinin kaybolmamasıdır.
class DriftSyncLocalStore implements SyncLocalStore {
  final AppDatabase db;

  DriftSyncLocalStore(this.db);

  static DateTime _time(int ms) => DateTime.fromMillisecondsSinceEpoch(ms);

  // ---------------------------------------------------------------- Groups

  @override
  Stream<List<Group>> watchGroups(String userId) {
    final query = db.select(db.groupRows)
      ..where((t) => t.isDeleted.equals(false));
    return query.watch().map(
          (rows) => List<Group>.unmodifiable(
            rows.map(_groupFromRow).where((g) => g.memberIds.contains(userId)),
          ),
        );
  }

  @override
  Future<Group?> getGroup(String id) async {
    final row = await (db.select(db.groupRows)..where((t) => t.id.equals(id)))
        .getSingleOrNull();
    if (row == null || row.isDeleted) return null;
    return _groupFromRow(row);
  }

  @override
  Future<bool> upsertGroup(Group group) {
    return db.transaction(() async {
      final existing = await (db.select(db.groupRows)
            ..where((t) => t.id.equals(group.id)))
          .getSingleOrNull();
      final existingAt = existing == null ? null : _time(existing.updatedAt);
      if (!shouldApplyIncoming(existingAt, group.updatedAt)) return false;
      await db.into(db.groupRows).insertOnConflictUpdate(
            GroupRowsCompanion(
              id: Value(group.id),
              name: Value(group.name),
              ownerId: Value(group.ownerId),
              memberIdsJson: Value(jsonEncode(group.memberIds)),
              isDeleted: Value(group.isDeleted),
              updatedAt: Value(group.updatedAt.millisecondsSinceEpoch),
            ),
          );
      return true;
    });
  }

  Group _groupFromRow(GroupRow row) {
    return Group(
      id: row.id,
      name: row.name,
      ownerId: row.ownerId,
      memberIds: List<String>.from(jsonDecode(row.memberIdsJson) as List),
      isDeleted: row.isDeleted,
      updatedAt: _time(row.updatedAt),
    );
  }

  // -------------------------------------------------------------- Payments

  @override
  Stream<List<PaymentRecord>> watchPayments(String groupId, String period) {
    final query = db.select(db.paymentRows)
      ..where(
        (t) =>
            t.groupId.equals(groupId) &
            t.period.equals(period) &
            t.isDeleted.equals(false),
      );
    return query.watch().map(
          (rows) => List<PaymentRecord>.unmodifiable(rows.map(_paymentFromRow)),
        );
  }

  @override
  Future<PaymentRecord?> getPayment(String id) async {
    final row = await (db.select(db.paymentRows)
          ..where((t) => t.id.equals(id)))
        .getSingleOrNull();
    if (row == null || row.isDeleted) return null;
    return _paymentFromRow(row);
  }

  @override
  Future<bool> upsertPayment(PaymentRecord payment) {
    return db.transaction(() async {
      final existing = await (db.select(db.paymentRows)
            ..where((t) => t.id.equals(payment.id)))
          .getSingleOrNull();
      final existingAt = existing == null ? null : _time(existing.updatedAt);
      if (!shouldApplyIncoming(existingAt, payment.updatedAt)) return false;
      await db.into(db.paymentRows).insertOnConflictUpdate(
            PaymentRowsCompanion(
              id: Value(payment.id),
              subscriptionId: Value(payment.subscriptionId),
              groupId: Value(payment.groupId),
              memberId: Value(payment.memberId),
              period: Value(payment.period),
              shareAmount: Value(payment.shareAmount),
              status: Value(payment.status.name),
              paidAt: Value(payment.paidAt?.millisecondsSinceEpoch),
              isDeleted: Value(payment.isDeleted),
              updatedAt: Value(payment.updatedAt.millisecondsSinceEpoch),
            ),
          );
      return true;
    });
  }

  PaymentRecord _paymentFromRow(PaymentRow row) {
    final paidAt = row.paidAt;
    return PaymentRecord(
      id: row.id,
      subscriptionId: row.subscriptionId,
      groupId: row.groupId,
      memberId: row.memberId,
      period: row.period,
      shareAmount: row.shareAmount,
      status: PayStatus.values.byName(row.status),
      paidAt: paidAt == null ? null : _time(paidAt),
      isDeleted: row.isDeleted,
      updatedAt: _time(row.updatedAt),
    );
  }

  // --------------------------------------------------------- Subscriptions

  /// Kullanıcının görebildiği abonelikler: kendi oluşturdukları + üyesi
  /// olduğu gruplardaki paylaşımlı abonelikler. Silinenler (isDeleted) hariç.
  @override
  Stream<List<Subscription>> watchSubscriptions(String userId) {
    final query = db.select(db.subscriptionRows)
      ..where((t) => t.isDeleted.equals(false))
      ..orderBy([(t) => OrderingTerm.asc(t.nextRenewalDate)]);

    return _combineLatest<List<SubscriptionRow>, List<Group>,
        List<Subscription>>(
      query.watch(),
      watchGroups(userId),
      (rows, groups) {
        final groupIds = groups.map((g) => g.id).toSet();
        return List<Subscription>.unmodifiable(
          rows
              .where(
                (r) =>
                    r.ownerId == userId ||
                    (r.type == SubType.shared.name &&
                        r.groupId != null &&
                        groupIds.contains(r.groupId)),
              )
              .map(_subscriptionFromRow),
        );
      },
    );
  }

  @override
  Future<Subscription?> getSubscription(String id) async {
    final row = await (db.select(db.subscriptionRows)
          ..where((t) => t.id.equals(id)))
        .getSingleOrNull();
    if (row == null || row.isDeleted) return null;
    return _subscriptionFromRow(row);
  }

  @override
  Future<bool> upsertSubscription(Subscription subscription) {
    return db.transaction(() async {
      final existing = await (db.select(db.subscriptionRows)
            ..where((t) => t.id.equals(subscription.id)))
          .getSingleOrNull();
      final existingAt = existing == null ? null : _time(existing.updatedAt);
      if (!shouldApplyIncoming(existingAt, subscription.updatedAt)) {
        return false;
      }
      await db.into(db.subscriptionRows).insertOnConflictUpdate(
            SubscriptionRowsCompanion(
              id: Value(subscription.id),
              ownerId: Value(subscription.ownerId),
              name: Value(subscription.name),
              price: Value(subscription.price),
              currency: Value(subscription.currency),
              billingCycle: Value(subscription.billingCycle.name),
              nextRenewalDate:
                  Value(subscription.nextRenewalDate.millisecondsSinceEpoch),
              category: Value(subscription.category.name),
              type: Value(subscription.type.name),
              groupId: Value(subscription.groupId),
              logoAsset: Value(subscription.logoAsset),
              isActive: Value(subscription.isActive),
              isDeleted: Value(subscription.isDeleted),
              updatedAt: Value(subscription.updatedAt.millisecondsSinceEpoch),
            ),
          );
      return true;
    });
  }

  Subscription _subscriptionFromRow(SubscriptionRow row) {
    return Subscription(
      id: row.id,
      ownerId: row.ownerId,
      name: row.name,
      price: row.price,
      currency: row.currency,
      billingCycle: BillingCycle.values.byName(row.billingCycle),
      nextRenewalDate: _time(row.nextRenewalDate),
      category: Category.values.byName(row.category),
      type: SubType.values.byName(row.type),
      groupId: row.groupId,
      logoAsset: row.logoAsset,
      isActive: row.isActive,
      isDeleted: row.isDeleted,
      updatedAt: _time(row.updatedAt),
    );
  }

  // ------------------------------------------------------- Pending changes

  @override
  Future<void> enqueueChange(PendingChange change) {
    return db.transaction(() async {
      final key = '${change.entityType.name}:${change.entityId}';
      final existing = await (db.select(db.pendingChangeRows)
            ..where((t) => t.entityKey.equals(key)))
          .get();
      final latest = existing.isEmpty
          ? null
          : existing
              .map((r) => _time(r.updatedAt))
              .reduce((a, b) => a.isAfter(b) ? a : b);
      if (latest != null && !shouldApplyIncoming(latest, change.updatedAt)) {
        return;
      }
      await (db.delete(db.pendingChangeRows)
            ..where((t) => t.entityKey.equals(key)))
          .go();
      await db.into(db.pendingChangeRows).insertOnConflictUpdate(
            PendingChangeRowsCompanion(
              id: Value(change.id),
              entityKey: Value(key),
              entityType: Value(change.entityType.name),
              entityId: Value(change.entityId),
              operation: Value(change.operation.name),
              payloadJson: Value(jsonEncode(change.payload)),
              updatedAt: Value(change.updatedAt.millisecondsSinceEpoch),
            ),
          );
    });
  }

  @override
  Future<List<PendingChange>> getPendingChanges() async {
    final rows = await (db.select(db.pendingChangeRows)
          ..orderBy([(t) => OrderingTerm.asc(t.updatedAt)]))
        .get();
    return rows
        .map(
          (r) => PendingChange(
            id: r.id,
            entityType: SyncEntityType.values.byName(r.entityType),
            entityId: r.entityId,
            operation: SyncOperation.values.byName(r.operation),
            payload: Map<String, dynamic>.from(jsonDecode(r.payloadJson) as Map),
            updatedAt: _time(r.updatedAt),
          ),
        )
        .toList();
  }

  @override
  Future<void> removePendingChange(String changeId) async {
    await (db.delete(db.pendingChangeRows)
          ..where((t) => t.id.equals(changeId)))
        .go();
  }

  // ------------------------------------------------------------ User cache

  @override
  Future<void> cacheUserProfiles(List<AppUser> users) {
    return db.transaction(() async {
      for (final user in users) {
        final existing = await (db.select(db.cachedUserRows)
              ..where((t) => t.uid.equals(user.uid)))
            .getSingleOrNull();
        final email = user.email.trim().toLowerCase();
        final mergedEmail = email.isNotEmpty ? email : (existing?.email ?? '');
        final mergedName = user.displayName.isNotEmpty
            ? user.displayName
            : (existing?.displayName ?? '');
        if (mergedEmail.isEmpty && mergedName.isEmpty) continue;
        await db.into(db.cachedUserRows).insertOnConflictUpdate(
              CachedUserRowsCompanion(
                uid: Value(user.uid),
                email: Value(mergedEmail),
                displayName: Value(mergedName),
              ),
            );
      }
    });
  }

  @override
  Future<String?> findCachedUserIdByEmail(String email) async {
    final normalized = email.trim().toLowerCase();
    if (normalized.isEmpty) return null;
    final rows = await (db.select(db.cachedUserRows)
          ..where((t) => t.email.equals(normalized))
          ..limit(1))
        .get();
    return rows.isEmpty ? null : rows.first.uid;
  }

  @override
  Future<void> cacheUserNames(Map<String, String> names) {
    return db.transaction(() async {
      for (final entry in names.entries) {
        final existing = await (db.select(db.cachedUserRows)
              ..where((t) => t.uid.equals(entry.key)))
            .getSingleOrNull();
        await db.into(db.cachedUserRows).insertOnConflictUpdate(
              CachedUserRowsCompanion(
                uid: Value(entry.key),
                email: Value(existing?.email ?? ''),
                displayName: Value(entry.value),
              ),
            );
      }
    });
  }

  @override
  Future<Map<String, String>> getCachedUserNames(List<String> userIds) async {
    if (userIds.isEmpty) return {};
    final rows = await (db.select(db.cachedUserRows)
          ..where((t) => t.uid.isIn(userIds)))
        .get();
    return {
      for (final r in rows)
        if (r.displayName.isNotEmpty) r.uid: r.displayName,
    };
  }

  /// Veritabanını kapatmak [appDatabaseProvider]'ın işidir.
  @override
  void dispose() {}
}

/// İki akışın en son değerlerini birleştirir (rxdart'ın combineLatest'i gibi).
/// İkisi de en az bir değer üretince çalışmaya başlar.
Stream<R> _combineLatest<A, B, R>(
  Stream<A> a,
  Stream<B> b,
  R Function(A, B) combine,
) {
  late final StreamController<R> controller;
  StreamSubscription<A>? subA;
  StreamSubscription<B>? subB;
  A? lastA;
  B? lastB;
  var hasA = false;
  var hasB = false;

  void emit() {
    if (hasA && hasB) {
      controller.add(combine(lastA as A, lastB as B));
    }
  }

  controller = StreamController<R>(
    onListen: () {
      subA = a.listen((value) {
        lastA = value;
        hasA = true;
        emit();
      }, onError: controller.addError);
      subB = b.listen((value) {
        lastB = value;
        hasB = true;
        emit();
      }, onError: controller.addError);
    },
    onCancel: () async {
      await subA?.cancel();
      await subB?.cancel();
    },
  );
  return controller.stream;
}
