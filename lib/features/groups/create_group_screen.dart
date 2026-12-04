import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/theme/app_theme.dart';
import '../../shared/widgets/common_widgets.dart';
import 'group_ui_helpers.dart';
import 'group_view_model.dart';

class CreateGroupScreen extends ConsumerStatefulWidget {
  const CreateGroupScreen({super.key});

  @override
  ConsumerState<CreateGroupScreen> createState() => _CreateGroupScreenState();
}

class _CreateGroupScreenState extends ConsumerState<CreateGroupScreen> {
  final _nameController = TextEditingController();
  final _emailController = TextEditingController();
  final List<String> _emails = [];

  String? _nameError;
  String? _emailError;
  bool _isChecking = false;

  @override
  void dispose() {
    _nameController.dispose();
    _emailController.dispose();
    super.dispose();
  }

  Future<void> _addEmail() async {
    final email = _emailController.text.trim().toLowerCase();

    if (email.isEmpty) {
      setState(() => _emailError = 'Enter an email address.');
      return;
    }
    if (!email.contains('@') || !email.contains('.')) {
      setState(() => _emailError = 'Enter a valid email address.');
      return;
    }
    if (_emails.contains(email)) {
      setState(() => _emailError = 'This member is already added.');
      return;
    }

    setState(() => _isChecking = true);
    final error = await ref
        .read(groupViewModelProvider.notifier)
        .checkMemberEmail(email);
    if (!mounted) return;

    setState(() {
      _isChecking = false;
      if (error == null) {
        _emails.add(email);
        _emailController.clear();
        _emailError = null;
      } else {
        _emailError = error;
      }
    });
  }

  Future<void> _create() async {
    FocusScope.of(context).unfocus();
    final name = _nameController.text.trim();
    if (name.isEmpty) {
      setState(() => _nameError = 'Group name is required.');
      return;
    }

    if (_emailController.text.trim().isNotEmpty) {
      await _addEmail();
      if (!mounted || _emailError != null) return;
    }

    final group = await ref
        .read(groupViewModelProvider.notifier)
        .createGroup(name, List.of(_emails));
    if (!mounted) return;

    if (group == null) {
      final message = ref.read(groupViewModelProvider).error?.toString() ??
          'Could not create group.';
      showPayTrackSnackBar(context, message, isError: true);
      return;
    }

    showPayTrackSnackBar(context, 'Group "${group.name}" created');
    context.pop();
  }

  @override
  Widget build(BuildContext context) {
    final viewModel = ref.watch(groupViewModelProvider);
    final isLoading = viewModel.isLoading;
    final createError = viewModel.hasError ? viewModel.error.toString() : null;

    return Scaffold(
      appBar: AppBar(
        leading: IconButton(
          icon: const Icon(Icons.close),
          tooltip: 'Close',
          onPressed: () => context.pop(),
        ),
        title: const Text('Create group'),
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          TextField(
            controller: _nameController,
            enabled: !isLoading,
            textCapitalization: TextCapitalization.sentences,
            textInputAction: TextInputAction.next,
            onChanged: (_) {
              if (_nameError != null) setState(() => _nameError = null);
              ref.read(groupViewModelProvider.notifier).clearError();
            },
            decoration: InputDecoration(
              labelText: 'Group name',
              errorText: _nameError,
            ),
          ),
          const SizedBox(height: 24),
          const Text(
            'Invite members',
            style: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.w600,
              color: AppColors.textPrimary,
            ),
          ),
          const SizedBox(height: 8),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: TextField(
                  controller: _emailController,
                  enabled: !isLoading,
                  keyboardType: TextInputType.emailAddress,
                  textInputAction: TextInputAction.done,
                  onSubmitted: (_) => _addEmail(),
                  onChanged: (_) {
                    if (_emailError != null) setState(() => _emailError = null);
                  },
                  decoration: InputDecoration(
                    labelText: 'Email',
                    errorText: _emailError,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Padding(
                padding: const EdgeInsets.only(top: 4),
                child: OutlinedButton(
                  onPressed: (isLoading || _isChecking) ? null : _addEmail,
                  child: const Text('Add'),
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          const _MemberRow(name: 'You', label: 'You (owner)'),
          for (final email in _emails)
            _MemberRow(
              name: email,
              label: email,
              onRemove: isLoading
                  ? null
                  : () => setState(() => _emails.remove(email)),
            ),
          if (createError != null) ...[
            const SizedBox(height: 8),
            Row(
              children: [
                const Icon(Icons.error_outline,
                    size: 16, color: AppColors.error),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    createError,
                    style: const TextStyle(
                      color: AppColors.error,
                      fontSize: 14,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ),
              ],
            ),
          ],
          const SizedBox(height: 16),
          PrimaryButton(
            text: 'Create Group',
            isLoading: isLoading,
            onPressed: _create,
          ),
        ],
      ),
    );
  }
}

class _MemberRow extends StatelessWidget {
  final String name;
  final String label;
  final VoidCallback? onRemove;

  const _MemberRow({required this.name, required this.label, this.onRemove});

  @override
  Widget build(BuildContext context) {
    final isOwner = name == 'You';

    return PayTrackCard(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
      child: Row(
        children: [
          MemberAvatar(name: name),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              label,
              style: const TextStyle(
                fontSize: 15,
                color: AppColors.textPrimary,
              ),
              overflow: TextOverflow.ellipsis,
            ),
          ),
          if (isOwner)
            const SizedBox(width: 48, height: 48)
          else
            IconButton(
              constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
              icon: const Icon(Icons.close),
              tooltip: 'Remove',
              onPressed: onRemove,
            ),
        ],
      ),
    );
  }
}
