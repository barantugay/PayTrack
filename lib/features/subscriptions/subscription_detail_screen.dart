import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/theme/app_theme.dart';
import '../../data/models/group.dart';
import '../../data/models/subscription.dart';
import '../../data/repositories/subscription_calculator.dart';
import '../../shared/widgets/common_widgets.dart';
import '../groups/group_view_model.dart';
import 'subscription_providers.dart';
import 'subscription_ui_helpers.dart';
import 'subscription_view_model.dart';

/// 06 Subscription Detail (+ 08 silme onay dialogu).
class SubscriptionDetailScreen extends ConsumerStatefulWidget {
  final String subscriptionId;

  const SubscriptionDetailScreen({super.key, required this.subscriptionId});

  @override
  ConsumerState<SubscriptionDetailScreen> createState() =>
      _SubscriptionDetailScreenState();
}

class _SubscriptionDetailScreenState
    extends ConsumerState<SubscriptionDetailScreen> {
  // Silme sırasında yerel veri anında değişir; "bulunamadı" ekranı
  // görünmesin diye bu sırada yükleme göstergesi tutulur.
  bool _deleting = false;

  Future<void> _confirmDelete(Subscription subscription) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Delete subscription?'),
        content: Text(
          subscription.type == SubType.shared
              ? '${subscription.name} will be removed for you and every '
                    'member of the group. This cannot be undone.'
              : '${subscription.name} will be removed from your '
                    'subscriptions. This cannot be undone.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Cancel'),
          ),
          TextButton(
            style: TextButton.styleFrom(foregroundColor: AppColors.error),
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;

    setState(() => _deleting = true);
    final error = await ref
        .read(subscriptionViewModelProvider.notifier)
        .deleteSubscription(subscription.id);
    if (!mounted) return;

    if (error != null) {
      setState(() => _deleting = false);
      showPayTrackSnackBar(context, error, isError: true);
      return;
    }
    showPayTrackSnackBar(context, '${subscription.name} deleted');
    context.pop();
  }

  @override
  Widget build(BuildContext context) {
    final subscription = ref.watch(
      subscriptionByIdProvider(widget.subscriptionId),
    );

    if (_deleting) {
      return Scaffold(
        appBar: AppBar(title: const Text('Subscription')),
        body: const Center(child: CircularProgressIndicator()),
      );
    }

    return subscription.when(
      loading: () => Scaffold(
        appBar: AppBar(title: const Text('Subscription')),
        body: const Center(child: CircularProgressIndicator()),
      ),
      error: (error, _) => Scaffold(
        appBar: AppBar(title: const Text('Subscription')),
        body: const Center(
          child: Text(
            'Could not load subscription.',
            style: TextStyle(color: AppColors.error),
          ),
        ),
      ),
      data: (item) {
        if (item == null) {
          return Scaffold(
            appBar: AppBar(title: const Text('Subscription')),
            body: const Center(
              child: Text('This subscription no longer exists.'),
            ),
          );
        }
        return _buildDetail(item);
      },
    );
  }

  Widget _buildDetail(Subscription item) {
    final myId = ref.watch(currentUserIdProvider);
    final isOwner = item.ownerId == myId;
    final isShared = item.type == SubType.shared;
    final groups = ref.watch(groupsProvider).value ?? const <Group>[];
    final group = groups.where((g) => g.id == item.groupId).firstOrNull;

    final next = upcomingRenewal(item.nextRenewalDate, item.billingCycle);
    final days = daysUntil(next);
    final soon = days <= 3;
    final monthly = monthlyEquivalent(item.price, item.billingCycle);
    final myShare = myMonthlyCost(item, groups);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Subscription'),
        actions: [
          if (isOwner)
            IconButton(
              tooltip: 'Edit',
              icon: const Icon(Icons.edit_outlined),
              onPressed: () => context.push('/edit-subscription/${item.id}'),
            ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Center(
            child: Column(
              children: [
                CircleAvatar(
                  radius: 32,
                  backgroundColor: AppColors.primaryLight,
                  foregroundColor: AppColors.primary,
                  child: Text(
                    item.name.isEmpty ? '?' : item.name[0].toUpperCase(),
                    style: const TextStyle(
                      fontSize: 26,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                Text(
                  item.name,
                  textAlign: TextAlign.center,
                  style: Theme.of(context).textTheme.headlineSmall,
                ),
                const SizedBox(height: 4),
                Text(
                  '${formatAmount(item.price, item.currency)}'
                  '${cycleSuffix(item.billingCycle)}',
                  style: const TextStyle(
                    fontSize: 22,
                    fontWeight: FontWeight.w600,
                    color: AppColors.primary,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 20),
          PayTrackCard(
            child: Column(
              children: [
                _InfoRow(
                  icon: soon ? Icons.schedule : Icons.event_outlined,
                  label: 'Next renewal',
                  value: '${formatDate(next)}\n${renewalText(days)}',
                  valueColor: soon ? AppColors.pending : null,
                ),
                _InfoRow(
                  icon: Icons.repeat,
                  label: 'Billing cycle',
                  value: cycleLabel(item.billingCycle),
                ),
                _InfoRow(
                  icon: categoryIcon(item.category),
                  label: 'Category',
                  value: categoryLabel(item.category),
                ),
                _InfoRow(
                  icon: isShared ? Icons.groups_outlined : Icons.person_outline,
                  label: 'Type',
                  value: isShared
                      ? 'Shared · ${group?.name ?? 'Group'}'
                      : 'Personal',
                ),
                _InfoRow(
                  icon: Icons.payments_outlined,
                  label: isShared ? 'Your monthly share' : 'Monthly cost',
                  value: formatAmount(isShared ? myShare : monthly, item.currency),
                ),
              ],
            ),
          ),
          if (isShared && group != null) ...[
            const SizedBox(height: 4),
            OutlinedButton.icon(
              onPressed: () => context.push('/group/${group.id}'),
              icon: const Icon(Icons.groups_outlined),
              label: const Text('Open group'),
            ),
          ],
          const SizedBox(height: 24),
          if (isOwner)
            OutlinedButton.icon(
              style: OutlinedButton.styleFrom(
                foregroundColor: AppColors.error,
                side: const BorderSide(color: AppColors.error),
              ),
              onPressed: () => _confirmDelete(item),
              icon: const Icon(Icons.delete_outline),
              label: const Text('Delete subscription'),
            )
          else
            const Text(
              'Only the owner can edit or delete this subscription.',
              textAlign: TextAlign.center,
              style: TextStyle(color: AppColors.textSecondary, fontSize: 12),
            ),
        ],
      ),
    );
  }
}

class _InfoRow extends StatelessWidget {
  final IconData icon;
  final String label;
  final String value;
  final Color? valueColor;

  const _InfoRow({
    required this.icon,
    required this.label,
    required this.value,
    this.valueColor,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 20, color: AppColors.textSecondary),
          const SizedBox(width: 12),
          Text(
            label,
            style: const TextStyle(color: AppColors.textSecondary),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              value,
              textAlign: TextAlign.right,
              style: TextStyle(
                fontWeight: FontWeight.w500,
                color: valueColor ?? AppColors.textPrimary,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
