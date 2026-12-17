import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../groups/group_view_model.dart';

/// main() içinde SharedPreferences.getInstance() sonucuyla override edilir.
final sharedPreferencesProvider = Provider<SharedPreferences>((ref) {
  throw UnimplementedError(
    'sharedPreferencesProvider main() içinde override edilmeli.',
  );
});

/// Yenilemeden kaç gün önce hatırlatma gönderileceği (1-3).
class ReminderDaysNotifier extends Notifier<int> {
  static const key = 'reminder_days';
  static const options = [1, 2, 3];

  @override
  int build() {
    final saved = ref.read(sharedPreferencesProvider).getInt(key);
    return options.contains(saved) ? saved! : 1;
  }

  Future<void> select(int days) async {
    state = days;
    await ref.read(sharedPreferencesProvider).setInt(key, days);
  }
}

final reminderDaysProvider = NotifierProvider<ReminderDaysNotifier, int>(
  ReminderDaysNotifier.new,
);

/// Bulut senkronu açık mı? Kapalıyken değişiklikler yalnızca cihazda kalır
/// ve bekleyen değişiklik kuyruğuna alınır; açılınca gönderilir.
class CloudSyncNotifier extends Notifier<bool> {
  static const key = 'cloud_sync_enabled';

  @override
  bool build() => ref.read(sharedPreferencesProvider).getBool(key) ?? true;

  Future<void> setEnabled(bool enabled) async {
    state = enabled;
    await ref.read(sharedPreferencesProvider).setBool(key, enabled);

    final service = ref.read(syncServiceProvider);
    if (!enabled) {
      service.pause();
      return;
    }
    final userId = ref.read(currentUserIdProvider);
    if (userId != 'local-user') {
      service.resume(userId);
    }
  }
}

final cloudSyncEnabledProvider = NotifierProvider<CloudSyncNotifier, bool>(
  CloudSyncNotifier.new,
);
