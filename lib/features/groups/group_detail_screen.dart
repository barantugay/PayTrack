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
    final currentUserId = ref.watch(currentUserIdProvider);
    final isGroupOwner = group.ownerId == currentUserId;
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
        final recordByMember = {
          for (final record in records) record.memberId: record,
        };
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
            Text(
              'Members (${group.memberIds.length})',
              style: const TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.w600,
                color: AppColors.textPrimary,
              ),
            ),
            const SizedBox(height: 8),
            if (records.isEmpty)
              const Padding(
                padding: EdgeInsets.only(bottom: 12),
                child: Text(
                  'No payments for this period yet.',
                  style: TextStyle(color: AppColors.textSecondary),
                ),
              ),
            for (final memberId in group.memberIds)
              if (recordByMember[memberId] case final record?)
                _MemberCard(
                  record: record,
                  name: names[memberId] ?? 'Member',
                  isMemberOwner: memberId == group.ownerId,
                  canManage: isGroupOwner,
                )
              else
                _PendingSetupMemberCard(
                  name: names[memberId] ?? 'Member',
                  isMemberOwner: memberId == group.ownerId,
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

class _MemberCard extends ConsumerWidget {
  final PaymentRecord record;
  final String name;
  final bool isMemberOwner;
  final bool canManage;

  const _MemberCard({
    required this.record,
    required this.name,
    required this.isMemberOwner,
    required this.canManage,
  });

  Future<void> _runPaymentAction(
    BuildContext context,
    WidgetRef ref, {
    required Future<bool> Function() action,
    required String successMessage,
    required String fallbackError,
  }) async {
    final ok = await action();
    if (!context.mounted) return;
    if (ok) {
      showPayTrackSnackBar(context, successMessage);
    } else {
      final err =
          ref.read(groupViewModelProvider).error?.toString() ?? fallbackError;
      showPayTrackSnackBar(context, err, isError: true);
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isPaid = record.status == PayStatus.paid;
    final isBusy = ref.watch(groupViewModelProvider).isLoading;

    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: const Duration(milliseconds: 250),
      curve: Curves.easeOut,
      builder: (context, value, child) {
        return Opacity(
          opacity: value,
          child: Transform.translate(
            offset: Offset(0, (1 - value) * 8),
            child: child,
          ),
        );
      },
      child: PayTrackCard(
        child: Column(
          children: [
            Row(
              children: [
                MemberAvatar(name: name),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        isMemberOwner ? '$name (owner)' : name,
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
            AnimatedSize(
              duration: const Duration(milliseconds: 250),
              curve: Curves.easeOutCubic,
              child: (!isPaid && canManage)
                  ? Padding(
                      padding: const EdgeInsets.only(top: 12),
                      child: Row(
                        children: [
                          Expanded(
                            child: OutlinedButton(
                              onPressed: isBusy
                                  ? null
                                  : () => _runPaymentAction(
                                        context,
                                        ref,
                                        action: () => ref
                                            .read(
                                              groupViewModelProvider.notifier,
                                            )
                                            .sendReminder(record.id),
                                        successMessage:
                                            'Reminder sent to $name',
                                        fallbackError:
                                            'Could not send reminder.',
                                      ),
                              child: const Text('Send reminder'),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: OutlinedButton(
                              onPressed: isBusy
                                  ? null
                                  : () => _runPaymentAction(
                                        context,
                                        ref,
                                        action: () => ref
                                            .read(
                                              groupViewModelProvider.notifier,
                                            )
                                            .markAsPaid(record.id),
                                        successMessage: '$name marked as paid',
                                        fallbackError:
                                            'Could not update payment.',
                                      ),
                              style: OutlinedButton.styleFrom(
                                foregroundColor: AppColors.primary,
                                side: const BorderSide(
                                  color: AppColors.primary,
                                ),
                              ),
                              child: const Text('Mark as paid'),
                            ),
                          ),
                        ],
                      ),
                    )
                  : const SizedBox.shrink(),
            ),
          ],
        ),
      ),
    );
  }
}

class _PendingSetupMemberCard extends StatelessWidget {
  final String name;
  final bool isMemberOwner;

  const _PendingSetupMemberCard({
    required this.name,
    required this.isMemberOwner,
  });

  @override
  Widget build(BuildContext context) {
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
                  isMemberOwner ? '$name (owner)' : name,
                  style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w600,
                    color: AppColors.textPrimary,
                  ),
                ),
                const SizedBox(height: 2),
                const Text(
                  'No subscription share yet',
                  style: TextStyle(color: AppColors.textSecondary),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
