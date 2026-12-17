import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/theme/app_theme.dart';
import '../../data/models/subscription.dart';
import '../../shared/widgets/common_widgets.dart';
import 'reminder_scheduler.dart';
import 'subscription_providers.dart';
import 'subscription_ui_helpers.dart';
import 'subscription_view_model.dart';

/// 03 Subscriptions: aylık toplam, filtre, abonelik kartları, FAB, boş durum.
class SubscriptionsScreen extends ConsumerWidget {
  const SubscriptionsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final all = ref.watch(subscriptionsProvider);
    final filtered = ref.watch(filteredSubscriptionsProvider);
    final filter = ref.watch(subscriptionFilterProvider);
    // Hatırlatmaları abonelik listesiyle senkron tutar.
    ref.watch(reminderSyncProvider);

    return Scaffold(
      appBar: AppBar(title: const Text('Subscriptions')),
      body: all.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (error, _) => const Center(
          child: Text(
            'Could not load subscriptions.',
            style: TextStyle(color: AppColors.error),
          ),
        ),
        data: (items) {
          if (items.isEmpty) return const _EmptyState();

          final shown = [...(filtered.value ?? const <Subscription>[])]
            ..sort(
              (a, b) => upcomingRenewal(
                a.nextRenewalDate,
                a.billingCycle,
              ).compareTo(upcomingRenewal(b.nextRenewalDate, b.billingCycle)),
            );

          return ListView(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 88),
            children: [
              _TotalCard(count: shown.length),
              const SizedBox(height: 16),
              _FilterBar(selected: filter),
              const SizedBox(height: 12),
              if (shown.isEmpty)
                _NoMatches(filter: filter)
              else
                for (final item in shown) _SubscriptionCard(subscription: item),
            ],
          );
        },
      ),
      floatingActionButton: FloatingActionButton(
        tooltip: 'Add subscription',
        onPressed: () => context.push('/add-subscription'),
        child: const Icon(Icons.add),
      ),
    );
  }
}

class _TotalCard extends ConsumerWidget {
  final int count;

  const _TotalCard({required this.count});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final total = ref.watch(monthlyTotalProvider);
    final currency = ref.watch(displayCurrencyProvider);

    return PayTrackCard(
      padding: const EdgeInsets.all(16),
      child: SizedBox(
        width: double.infinity,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Monthly total',
              style: TextStyle(color: AppColors.textSecondary, fontSize: 13),
            ),
            const SizedBox(height: 4),
            Text(
              formatAmount(total, currency),
              style: const TextStyle(
                fontSize: 28,
                fontWeight: FontWeight.w600,
                color: AppColors.primary,
              ),
            ),
            const SizedBox(height: 2),
            Text(
              '$count ${count == 1 ? 'subscription' : 'subscriptions'}',
              style: const TextStyle(
                color: AppColors.textSecondary,
                fontSize: 12,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _FilterBar extends ConsumerWidget {
  final SubscriptionFilter selected;

  const _FilterBar({required this.selected});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    const labels = {
      SubscriptionFilter.all: 'All',
      SubscriptionFilter.personal: 'Personal',
      SubscriptionFilter.shared: 'Shared',
    };

    return Wrap(
      spacing: 8,
      children: [
        for (final entry in labels.entries)
          ChoiceChip(
            label: Text(entry.value),
            selected: selected == entry.key,
            selectedColor: AppColors.primaryLight,
            onSelected: (_) =>
                ref.read(subscriptionFilterProvider.notifier).select(entry.key),
          ),
      ],
    );
  }
}

class _SubscriptionCard extends StatelessWidget {
  final Subscription subscription;

  const _SubscriptionCard({required this.subscription});

  @override
  Widget build(BuildContext context) {
    final next = upcomingRenewal(
      subscription.nextRenewalDate,
      subscription.billingCycle,
    );
    final days = daysUntil(next);
    final soon = days <= 3;
    final isShared = subscription.type == SubType.shared;
    final name = subscription.name;

    return PayTrackCard(
      onTap: () => context.push('/subscription/${subscription.id}'),
      child: Row(
        children: [
          CircleAvatar(
            backgroundColor: AppColors.primaryLight,
            foregroundColor: AppColors.primary,
            child: Text(
              name.isEmpty ? '?' : name[0].toUpperCase(),
              style: const TextStyle(fontWeight: FontWeight.bold),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontWeight: FontWeight.w600,
                    fontSize: 15,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  '${categoryLabel(subscription.category)} · '
                  '${cycleLabel(subscription.billingCycle)}',
                  style: const TextStyle(
                    color: AppColors.textSecondary,
                    fontSize: 12,
                  ),
                ),
                const SizedBox(height: 4),
                Row(
                  children: [
                    Icon(
                      soon ? Icons.schedule : Icons.event_outlined,
                      size: 14,
                      color: soon ? AppColors.pending : AppColors.textSecondary,
                    ),
                    const SizedBox(width: 4),
                    Flexible(
                      child: Text(
                        renewalText(days),
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: soon ? FontWeight.w600 : FontWeight.w400,
                          color: soon
                              ? AppColors.pending
                              : AppColors.textSecondary,
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text(
                formatAmount(subscription.price, subscription.currency),
                style: const TextStyle(
                  fontWeight: FontWeight.w600,
                  fontSize: 15,
                ),
              ),
              Text(
                cycleSuffix(subscription.billingCycle),
                style: const TextStyle(
                  color: AppColors.textSecondary,
                  fontSize: 12,
                ),
              ),
              if (isShared)
                const Padding(
                  padding: EdgeInsets.only(top: 4),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        Icons.groups_outlined,
                        size: 14,
                        color: AppColors.primary,
                      ),
                      SizedBox(width: 3),
                      Text(
                        'Shared',
                        style: TextStyle(
                          color: AppColors.primary,
                          fontSize: 12,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ],
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

class _NoMatches extends StatelessWidget {
  final SubscriptionFilter filter;

  const _NoMatches({required this.filter});

  @override
  Widget build(BuildContext context) {
    final text = filter == SubscriptionFilter.shared
        ? 'No shared subscriptions yet.'
        : 'No personal subscriptions yet.';
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 32),
      child: Center(
        child: Text(
          text,
          style: const TextStyle(color: AppColors.textSecondary),
        ),
      ),
    );
  }
}

class _EmptyState extends StatelessWidget {
  const _EmptyState();

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 40),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(
              Icons.subscriptions_outlined,
              size: 64,
              color: AppColors.primary,
            ),
            const SizedBox(height: 16),
            const Text(
              'No subscriptions yet',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.w600),
            ),
            const SizedBox(height: 8),
            const Text(
              'Add your first subscription to track renewals and monthly costs.',
              textAlign: TextAlign.center,
              style: TextStyle(color: AppColors.textSecondary),
            ),
            const SizedBox(height: 24),
            PrimaryButton(
              text: 'Add subscription',
              onPressed: () => context.push('/add-subscription'),
            ),
          ],
        ),
      ),
    );
  }
}
