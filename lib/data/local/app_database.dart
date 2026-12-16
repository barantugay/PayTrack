import 'package:drift/drift.dart';

part 'app_database.g.dart';

// Zaman alanları milisaniye (int) olarak tutulur. Drift'in dateTime() sütunu
// saniyeye yuvarladığı için updatedAt karşılaştırması (çakışma çözümü) bozulurdu.

@DataClassName('SubscriptionRow')
class SubscriptionRows extends Table {
  TextColumn get id => text()();
  TextColumn get ownerId => text()();
  TextColumn get name => text()();
  RealColumn get price => real()();
  TextColumn get currency => text()();
  TextColumn get billingCycle => text()();
  IntColumn get nextRenewalDate => integer()();
  TextColumn get category => text()();
  TextColumn get type => text()();
  TextColumn get groupId => text().nullable()();
  TextColumn get logoAsset => text().nullable()();
  BoolColumn get isActive => boolean().withDefault(const Constant(true))();
  BoolColumn get isDeleted => boolean().withDefault(const Constant(false))();
  IntColumn get updatedAt => integer()();

  @override
  Set<Column> get primaryKey => {id};
}

@DataClassName('GroupRow')
class GroupRows extends Table {
  TextColumn get id => text()();
  TextColumn get name => text()();
  TextColumn get ownerId => text()();
  // Üye id'leri JSON listesi olarak saklanır: ["uid1","uid2"]
  TextColumn get memberIdsJson => text()();
  BoolColumn get isDeleted => boolean().withDefault(const Constant(false))();
  IntColumn get updatedAt => integer()();

  @override
  Set<Column> get primaryKey => {id};
}

@DataClassName('PaymentRow')
class PaymentRows extends Table {
  TextColumn get id => text()();
  TextColumn get subscriptionId => text()();
  TextColumn get groupId => text()();
  TextColumn get memberId => text()();
  TextColumn get period => text()();
  RealColumn get shareAmount => real()();
  TextColumn get status => text()();
  IntColumn get paidAt => integer().nullable()();
  BoolColumn get isDeleted => boolean().withDefault(const Constant(false))();
  IntColumn get updatedAt => integer()();

  @override
  Set<Column> get primaryKey => {id};
}

@DataClassName('PendingChangeRow')
class PendingChangeRows extends Table {
  TextColumn get id => text()();
  // "<entityType>:<entityId>" - aynı kayıt için tek bekleyen değişiklik tutulur
  TextColumn get entityKey => text()();
  TextColumn get entityType => text()();
  TextColumn get entityId => text()();
  TextColumn get operation => text()();
  TextColumn get payloadJson => text()();
  IntColumn get updatedAt => integer()();

  @override
  Set<Column> get primaryKey => {id};
}

@DataClassName('CachedUserRow')
class CachedUserRows extends Table {
  TextColumn get uid => text()();
  TextColumn get email => text().withDefault(const Constant(''))();
  TextColumn get displayName => text().withDefault(const Constant(''))();

  @override
  Set<Column> get primaryKey => {uid};
}

@DriftDatabase(
  tables: [
    SubscriptionRows,
    GroupRows,
    PaymentRows,
    PendingChangeRows,
    CachedUserRows,
  ],
)
class AppDatabase extends _$AppDatabase {
  AppDatabase(super.e);

  @override
  int get schemaVersion => 1;
}
