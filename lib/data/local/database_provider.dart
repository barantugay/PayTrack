import 'package:drift_flutter/drift_flutter.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'app_database.dart';

/// Uygulama boyunca tek bir SQLite bağlantısı.
/// Testlerde bu provider NativeDatabase.memory() ile override edilebilir.
final appDatabaseProvider = Provider<AppDatabase>((ref) {
  final db = AppDatabase(driftDatabase(name: 'paytrack'));
  ref.onDispose(db.close);
  return db;
});
