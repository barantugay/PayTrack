import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/theme/app_theme.dart';
import '../../data/models/group.dart';
import '../../shared/widgets/common_widgets.dart';
import 'group_ui_helpers.dart';
import 'group_view_model.dart';

class GroupsListScreen extends ConsumerWidget {
  const GroupsListScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final groups = ref.watch(groupsProvider);

    return Scaffold(
      appBar: AppBar(title: const Text('Groups')),
      body: groups.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (error, _) => const Center(
          child: Text(
            'Could not load groups.',
            style: TextStyle(color: AppColors.error),
          ),
        ),
        data: (items) {
          if (items.isEmpty) return const _EmptyState();
          return ListView.builder(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 88),
            itemCount: items.length,
            itemBuilder: (context, index) => _GroupCard(group: items[index]),
          );
        },
      ),
      floatingActionButton: FloatingActionButton(
        tooltip: 'Create group',
        onPressed: () => context.push('/create-group'),
        child: const Icon(Icons.add),
      ),
    );
  }
}

class _GroupCard extends ConsumerWidget {
  final Group group;

  const _GroupCard({required this.group});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final share = ref.watch(myShareProvider(group.id));
    final count = group.memberIds.length;
    final memberText = '$count ${count == 1 ? 'member' : 'members'}';
    final subtitle = share == null
        ? memberText
        : '$memberText · your share ${formatMoney(share)}';

    return PayTrackCard(
      onTap: () => context.push('/group/${group.id}'),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  group.name,
                  style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w600,
                    color: AppColors.textPrimary,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  subtitle,
                  style: const TextStyle(
                    fontSize: 14,
                    color: AppColors.textSecondary,
                  ),
                ),
                const SizedBox(height: 12),
                _MemberAvatars(groupId: group.id, memberIds: group.memberIds),
              ],
            ),
          ),
          const Icon(Icons.chevron_right, color: AppColors.textSecondary),
        ],
      ),
    );
  }
}

class _MemberAvatars extends ConsumerWidget {
  final String groupId;
  final List<String> memberIds;

  const _MemberAvatars({required this.groupId, required this.memberIds});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final names = ref.watch(memberNamesProvider(groupId)).value ?? const {};
    final shown = memberIds.take(3).toList();
    const size = 28.0;
    const step = 20.0;

    return SizedBox(
      height: size,
      width: size + (shown.length - 1) * step,
      child: Stack(
        children: [
          for (var i = 0; i < shown.length; i++)
            Positioned(
              left: i * step,
              child: MemberAvatar(name: names[shown[i]] ?? '?', radius: 14),
            ),
        ],
      ),
    );
  }
}

class _EmptyState extends StatelessWidget {
  const _EmptyState();

  @override
  Widget build(BuildContext context) {
    return const Center(
      child: Padding(
        padding: EdgeInsets.all(24),
        child: Text(
          'No groups yet.\nTap + to create your first group.',
          textAlign: TextAlign.center,
          style: TextStyle(color: AppColors.textSecondary),
        ),
      ),
    );
  }
}
