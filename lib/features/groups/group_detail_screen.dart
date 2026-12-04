import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme/app_theme.dart';
import '../../data/models/group.dart';
import '../../data/models/payment_record.dart';
import '../../shared/widgets/common_widgets.dart';
import 'group_ui_helpers.dart';
import 'group_view_model.dart';

class GroupDetailScreen extends ConsumerWidget {
  final String groupId;

  const GroupDetailScreen({super.key, required this.groupId});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final groupAsync = ref.watch(groupProvider(groupId));

    return Scaffold(
      appBar: AppBar(title: Text(groupAsync.value?.name ?? 'Group')),
      body: groupAsync.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (error, _) => const Center(
          child: Text(
            'Could not load group.',
            style: TextStyle(color: AppColors.error),
          ),
        ),
        data: (group) {
          if (group == null) {
            return const Center(child: Text('Group not found.'));
          }
          return _DetailBody(group: group);
        },
      ),
    );
  }
}

class _DetailBody extends ConsumerWidget {
  final Group group;

  const _DetailBody({required this.group});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final period = ref.watch(paymentPeriodProvider);
    final names = ref.watch(memberNamesProvider(group.id)).value ?? const {};
    final payments = ref.watch(groupPaymentsProvider(group.id));

    return payments.when(
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (error, _) => const Center(
        child: Text(
          'Could not load payments.',
          style: TextStyle(color: AppColors.error),
        ),
      ),
      data: (records) {
        final first = records.isEmpty ? null : records.first;
        return ListView(
          padding: const EdgeInsets.all(16),
          children: [
            _SummaryCard(
              subscriptionName: first == null
                  ? 'Shared subscription'
                  : ref.watch(subscriptionNameProvider(first.subscriptionId)),
              period: period,
              share: first?.shareAmount,
            ),
            const SizedBox(height: 24),
            const Text(
              'Members',
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.w600,
                color: AppColors.textPrimary,
              ),
            ),
            const SizedBox(height: 8),
            if (records.isEmpty)
              const Text(
                'No payments for this period yet.',
                style: TextStyle(color: AppColors.textSecondary),
              )
            else
              for (final record in records)
                _MemberCard(
                  record: record,
                  name: names[record.memberId] ?? 'Member',
                  isOwner: record.memberId == group.ownerId,
                ),
          ],
        );
      },
    );
  }
}

class _SummaryCard extends StatelessWidget {
  final String subscriptionName;
  final String period;
  final double? share;

  const _SummaryCard({
    required this.subscriptionName,
    required this.period,
    required this.share,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.primaryLight,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            subscriptionName,
            style: const TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.w600,
              color: AppColors.textPrimary,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            'Period: ${formatPeriod(period)}',
            style: const TextStyle(color: AppColors.textSecondary),
          ),
          if (share != null) ...[
            const SizedBox(height: 8),
            Text(
              'Share per member ${formatMoney(share!)}',
              style: const TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w500,
                color: AppColors.textPrimary,
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _MemberCard extends StatelessWidget {
  final PaymentRecord record;
  final String name;
  final bool isOwner;

  const _MemberCard({
    required this.record,
    required this.name,
    required this.isOwner,
  });

  @override
  Widget build(BuildContext context) {
    final isPaid = record.status == PayStatus.paid;

    return PayTrackCard(
      child: Row(
        children: [
          MemberAvatar(name: name),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  isOwner ? '$name (owner)' : name,
                  style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w600,
                    color: AppColors.textPrimary,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  'Share ${formatMoney(record.shareAmount)}',
                  style: const TextStyle(color: AppColors.textSecondary),
                ),
              ],
            ),
          ),
          AnimatedSwitcher(
            duration: const Duration(milliseconds: 250),
            switchInCurve: Curves.easeOut,
            child: StatusChip(key: ValueKey(isPaid), isPaid: isPaid),
          ),
        ],
      ),
    );
  }
}
