import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme/app_theme.dart';
import '../../shared/widgets/common_widgets.dart';
import '../auth/auth_providers.dart';
import '../groups/group_view_model.dart';
import '../subscriptions/reminder_scheduler.dart';
import '../subscriptions/subscription_ui_helpers.dart';
import '../subscriptions/subscription_view_model.dart';
import 'settings_providers.dart';

/// 13 Settings: hesap, para birimi, hatırlatma günü, bulut senkronu, kurlar.
class SettingsScreen extends ConsumerStatefulWidget {
  const SettingsScreen({super.key});

  @override
  ConsumerState<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends ConsumerState<SettingsScreen> {
  Future<void> _confirmSignOut() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Sign out?'),
        content: const Text(
          'Your subscriptions stay on this device. Reminders on this device '
          'will be turned off until you sign in again.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Cancel'),
          ),
          TextButton(
            style: TextButton.styleFrom(foregroundColor: AppColors.error),
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text('Sign out'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;

    final userId = ref.read(currentUserIdProvider);
    final syncService = ref.read(syncServiceProvider);
    final syncEnabled = ref.read(cloudSyncEnabledProvider);

    // Oturum kapanınca bu ekran yok olur; bu yüzden önce temizlik yapılır.
    await ref.read(reminderSchedulerProvider).cancelAll();
    syncService.dispose();

    final success = await ref.read(authViewModelProvider.notifier).signOut();
    if (!success && mounted) {
      if (syncEnabled && userId != 'local-user') syncService.resume(userId);
      showPayTrackSnackBar(
        context,
        'Sign out failed. Please try again.',
        isError: true,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final user = ref.watch(authStateProvider).value;
    final currency = ref.watch(displayCurrencyProvider);
    final reminderDays = ref.watch(reminderDaysProvider);
    final syncEnabled = ref.watch(cloudSyncEnabledProvider);
    final rates = ref.watch(exchangeRatesProvider);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Settings'),
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh),
            tooltip: 'Refresh Rates',
            onPressed: () => ref.invalidate(exchangeRatesProvider),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          if (user != null) ...[
            const _SectionTitle('Account'),
            PayTrackCard(
              child: Row(
                children: [
                  CircleAvatar(
                    backgroundColor: AppColors.primaryLight,
                    foregroundColor: AppColors.primary,
                    child: Text(
                      user.displayName.isEmpty
                          ? '?'
                          : user.displayName[0].toUpperCase(),
                      style: const TextStyle(fontWeight: FontWeight.bold),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          user.displayName,
                          style: const TextStyle(fontWeight: FontWeight.w600),
                        ),
                        Text(
                          user.email,
                          style: const TextStyle(
                            color: AppColors.textSecondary,
                            fontSize: 12,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 20),
          ],
          const _SectionTitle('Default currency'),
          PayTrackCard(
            child: DropdownButtonHideUnderline(
              child: DropdownButton<String>(
                value: currency,
                isExpanded: true,
                items: [
                  for (final code in supportedCurrencies)
                    DropdownMenuItem(
                      value: code,
                      child: Text(
                        '${currencySymbol(code)} $code',
                        style: const TextStyle(fontWeight: FontWeight.w600),
                      ),
                    ),
                ],
                onChanged: (value) {
                  if (value == null) return;
                  ref.read(displayCurrencyProvider.notifier).select(value);
                  showPayTrackSnackBar(context, 'Currency set to $value');
                },
              ),
            ),
          ),
          const SizedBox(height: 20),
          const _SectionTitle('Renewal reminders'),
          PayTrackCard(
            child: SizedBox(
              width: double.infinity,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Remind me before a subscription renews',
                    style: TextStyle(fontSize: 13),
                  ),
                  const SizedBox(height: 12),
                  SegmentedButton<int>(
                    segments: [
                      for (final days in ReminderDaysNotifier.options)
                        ButtonSegment(
                          value: days,
                          label: Text(days == 1 ? '1 day' : '$days days'),
                        ),
                    ],
                    selected: {reminderDays},
                    onSelectionChanged: (value) => ref
                        .read(reminderDaysProvider.notifier)
                        .select(value.first),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 20),
          const _SectionTitle('Cloud sync'),
          PayTrackCard(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
            child: SwitchListTile(
              contentPadding: const EdgeInsets.symmetric(horizontal: 6),
              title: const Text('Sync with cloud'),
              subtitle: const Text(
                'Share groups and back up your data. When off, changes stay '
                'on this device and are sent once you turn it back on.',
              ),
              value: syncEnabled,
              onChanged: (value) =>
                  ref.read(cloudSyncEnabledProvider.notifier).setEnabled(value),
            ),
          ),
          const SizedBox(height: 20),
          const _SectionTitle('Live exchange rates (1 USD)'),
          rates.when(
            loading: () => const Center(
              child: Padding(
                padding: EdgeInsets.all(24),
                child: CircularProgressIndicator(),
              ),
            ),
            error: (error, _) => const Text(
              'Could not load exchange rates.',
              style: TextStyle(color: AppColors.error),
            ),
            data: (map) => Column(
              children: [
                for (final code in supportedCurrencies.where((c) => c != 'USD'))
                  PayTrackCard(
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          'USD → $code',
                          style: const TextStyle(
                            fontWeight: FontWeight.w600,
                            fontSize: 15,
                          ),
                        ),
                        Text(
                          (map[code] ?? 0.0).toStringAsFixed(2),
                          style: const TextStyle(
                            fontWeight: FontWeight.bold,
                            color: AppColors.primary,
                            fontSize: 16,
                          ),
                        ),
                      ],
                    ),
                  ),
              ],
            ),
          ),
          if (user != null) ...[
            const SizedBox(height: 20),
            OutlinedButton.icon(
              style: OutlinedButton.styleFrom(
                foregroundColor: AppColors.error,
                side: const BorderSide(color: AppColors.error),
              ),
              onPressed: _confirmSignOut,
              icon: const Icon(Icons.logout),
              label: const Text('Sign out'),
            ),
          ],
        ],
      ),
    );
  }
}

class _SectionTitle extends StatelessWidget {
  final String text;

  const _SectionTitle(this.text);

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Text(
        text,
        style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
      ),
    );
  }
}
