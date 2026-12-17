import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/theme/app_theme.dart';
import '../../data/models/subscription.dart';
import '../../shared/widgets/common_widgets.dart';
import '../catalog/catalog_screen.dart';
import '../groups/group_view_model.dart';
import 'subscription_providers.dart';
import 'subscription_ui_helpers.dart';
import 'subscription_view_model.dart';

/// 05 Add Subscription ve 07 Edit Subscription: aynı form.
/// [subscriptionId] verilirse düzenleme modunda açılır.
class SubscriptionFormScreen extends ConsumerStatefulWidget {
  final String? subscriptionId;

  const SubscriptionFormScreen({super.key, this.subscriptionId});

  bool get isEditing => subscriptionId != null;

  @override
  ConsumerState<SubscriptionFormScreen> createState() =>
      _SubscriptionFormScreenState();
}

class _SubscriptionFormScreenState
    extends ConsumerState<SubscriptionFormScreen> {
  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  final _priceController = TextEditingController();

  String _currency = 'TRY';
  BillingCycle _cycle = BillingCycle.monthly;
  DateTime _renewal = DateTime.now();
  Category _category = Category.entertainment;
  SubType _type = SubType.personal;
  String? _groupId;
  String? _groupError;
  String? _logoAsset;

  Subscription? _original;
  String? _loadError;

  @override
  void initState() {
    super.initState();
    _currency = ref.read(displayCurrencyProvider);
    final today = DateTime.now();
    _renewal = DateTime(today.year, today.month, today.day);
    if (widget.isEditing) {
      _loadOriginal();
    }
  }

  @override
  void dispose() {
    _nameController.dispose();
    _priceController.dispose();
    super.dispose();
  }

  Future<void> _loadOriginal() async {
    final repository = ref.read(subscriptionRepositoryProvider);
    final myId = ref.read(currentUserIdProvider);
    final subscription = await repository.getById(widget.subscriptionId!);
    if (!mounted) return;

    if (subscription == null) {
      setState(() => _loadError = 'This subscription no longer exists.');
      return;
    }
    if (subscription.ownerId != myId) {
      setState(
        () => _loadError = 'Only the owner can edit this subscription.',
      );
      return;
    }

    setState(() {
      _original = subscription;
      _nameController.text = subscription.name;
      _priceController.text = priceToText(subscription.price);
      _currency = subscription.currency;
      _cycle = subscription.billingCycle;
      _renewal = subscription.nextRenewalDate;
      _category = subscription.category;
      _type = subscription.type;
      _groupId = subscription.groupId;
      _logoAsset = subscription.logoAsset;
    });
  }

  double? _parsePrice(String? value) {
    return double.tryParse((value ?? '').trim().replaceAll(',', '.'));
  }

  String? _validateName(String? value) {
    final text = (value ?? '').trim();
    if (text.isEmpty) return 'Enter a name for this subscription.';
    if (text.length > 40) return 'Name must be 40 characters or fewer.';
    return null;
  }

  String? _validatePrice(String? value) {
    if ((value ?? '').trim().isEmpty) return 'Enter a price.';
    final price = _parsePrice(value);
    if (price == null) return 'Enter a valid number.';
    if (price <= 0) return 'Price must be greater than zero.';
    return null;
  }

  Future<void> _pickFromCatalog() async {
    final item = await context.push<ServiceItem>('/catalog');
    if (item == null || !mounted) return;
    setState(() {
      _nameController.text = item.name;
      _priceController.text = priceToText(item.defaultPrice);
      if (supportedCurrencies.contains(item.currency)) {
        _currency = item.currency;
      }
      _cycle = cycleFromCatalog(item.billingCycle);
      _category = categoryFromCatalog(item.category);
    });
  }

  Future<void> _pickDate() async {
    final now = DateTime.now();
    final firstYear = _renewal.year < now.year - 1 ? _renewal.year : now.year - 1;
    final lastYear = _renewal.year > now.year + 5 ? _renewal.year : now.year + 5;
    final picked = await showDatePicker(
      context: context,
      initialDate: _renewal,
      firstDate: DateTime(firstYear),
      lastDate: DateTime(lastYear, 12, 31),
    );
    if (picked != null) {
      setState(() => _renewal = picked);
    }
  }

  Future<void> _save() async {
    final formValid = _formKey.currentState!.validate();
    final needsGroup = _type == SubType.shared && _groupId == null;
    setState(() {
      _groupError = needsGroup ? 'Select a group to share with.' : null;
    });
    if (!formValid || needsGroup) return;

    final name = _nameController.text.trim();
    final price = _parsePrice(_priceController.text)!;
    final groupId = _type == SubType.shared ? _groupId : null;
    final viewModel = ref.read(subscriptionViewModelProvider.notifier);

    final String? error;
    if (widget.isEditing) {
      final original = _original;
      if (original == null) return;
      error = await viewModel.updateSubscription(
        Subscription(
          id: original.id,
          ownerId: original.ownerId,
          name: name,
          price: price,
          currency: _currency,
          billingCycle: _cycle,
          nextRenewalDate: _renewal,
          category: _category,
          type: _type,
          groupId: groupId,
          logoAsset: _logoAsset,
          isActive: original.isActive,
          updatedAt: DateTime.now(),
        ),
      );
    } else {
      error = await viewModel.addSubscription(
        name: name,
        price: price,
        currency: _currency,
        billingCycle: _cycle,
        nextRenewalDate: _renewal,
        category: _category,
        type: _type,
        groupId: groupId,
        logoAsset: _logoAsset,
      );
    }

    if (!mounted) return;
    if (error != null) {
      showPayTrackSnackBar(context, error, isError: true);
      return;
    }
    showPayTrackSnackBar(
      context,
      widget.isEditing ? '$name updated' : '$name added',
    );
    context.pop();
  }

  @override
  Widget build(BuildContext context) {
    final title = widget.isEditing ? 'Edit subscription' : 'Add subscription';

    if (widget.isEditing && _original == null) {
      return Scaffold(
        appBar: AppBar(title: Text(title)),
        body: Center(
          child: _loadError == null
              ? const CircularProgressIndicator()
              : Padding(
                  padding: const EdgeInsets.all(24),
                  child: Text(
                    _loadError!,
                    textAlign: TextAlign.center,
                    style: const TextStyle(color: AppColors.error),
                  ),
                ),
        ),
      );
    }

    final isSaving = ref.watch(subscriptionViewModelProvider).isLoading;

    return Scaffold(
      appBar: AppBar(title: Text(title)),
      body: Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            if (!widget.isEditing) ...[
              OutlinedButton.icon(
                onPressed: _pickFromCatalog,
                icon: const Icon(Icons.search),
                label: const Text('Choose from catalog'),
              ),
              const SizedBox(height: 16),
            ],
            TextFormField(
              controller: _nameController,
              decoration: const InputDecoration(
                labelText: 'Name',
                hintText: 'e.g. Netflix',
              ),
              textCapitalization: TextCapitalization.words,
              textInputAction: TextInputAction.next,
              validator: _validateName,
            ),
            const SizedBox(height: 16),
            TextFormField(
              controller: _priceController,
              decoration: const InputDecoration(
                labelText: 'Price',
                hintText: 'e.g. 229,99',
              ),
              keyboardType: const TextInputType.numberWithOptions(
                decimal: true,
              ),
              inputFormatters: [
                FilteringTextInputFormatter.allow(RegExp(r'[0-9.,]')),
              ],
              textInputAction: TextInputAction.done,
              validator: _validatePrice,
            ),
            const _Label('Currency'),
            Wrap(
              spacing: 8,
              children: [
                for (final code in supportedCurrencies)
                  ChoiceChip(
                    label: Text('${currencySymbol(code)} $code'),
                    selected: _currency == code,
                    selectedColor: AppColors.primaryLight,
                    onSelected: (_) => setState(() => _currency = code),
                  ),
              ],
            ),
            const _Label('Billing cycle'),
            SegmentedButton<BillingCycle>(
              segments: const [
                ButtonSegment(
                  value: BillingCycle.monthly,
                  label: Text('Monthly'),
                ),
                ButtonSegment(
                  value: BillingCycle.yearly,
                  label: Text('Yearly'),
                ),
                ButtonSegment(
                  value: BillingCycle.weekly,
                  label: Text('Weekly'),
                ),
              ],
              selected: {_cycle},
              onSelectionChanged: (value) =>
                  setState(() => _cycle = value.first),
            ),
            const _Label('Next renewal date'),
            OutlinedButton.icon(
              onPressed: _pickDate,
              icon: const Icon(Icons.calendar_today_outlined, size: 18),
              label: Align(
                alignment: Alignment.centerLeft,
                child: Text(formatDate(_renewal)),
              ),
            ),
            const _Label('Category'),
            Wrap(
              spacing: 8,
              runSpacing: 4,
              children: [
                for (final category in Category.values)
                  ChoiceChip(
                    avatar: Icon(categoryIcon(category), size: 18),
                    label: Text(categoryLabel(category)),
                    selected: _category == category,
                    selectedColor: AppColors.primaryLight,
                    onSelected: (_) => setState(() => _category = category),
                  ),
              ],
            ),
            const _Label('Type'),
            SegmentedButton<SubType>(
              segments: const [
                ButtonSegment(
                  value: SubType.personal,
                  icon: Icon(Icons.person_outline),
                  label: Text('Personal'),
                ),
                ButtonSegment(
                  value: SubType.shared,
                  icon: Icon(Icons.groups_outlined),
                  label: Text('Shared'),
                ),
              ],
              selected: {_type},
              onSelectionChanged: (value) => setState(() {
                _type = value.first;
                _groupError = null;
              }),
            ),
            if (_type == SubType.shared) _buildGroupPicker(),
            const SizedBox(height: 28),
            PrimaryButton(
              text: widget.isEditing ? 'Save changes' : 'Save',
              isLoading: isSaving,
              onPressed: _save,
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildGroupPicker() {
    final groups = ref.watch(groupsProvider);

    return groups.when(
      loading: () => const Padding(
        padding: EdgeInsets.only(top: 16),
        child: Center(child: CircularProgressIndicator()),
      ),
      error: (error, _) => const Padding(
        padding: EdgeInsets.only(top: 16),
        child: Text(
          'Could not load groups.',
          style: TextStyle(color: AppColors.error),
        ),
      ),
      data: (items) {
        if (items.isEmpty) {
          return Padding(
            padding: const EdgeInsets.only(top: 16),
            child: PayTrackCard(
              child: SizedBox(
                width: double.infinity,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text('You are not in any group yet.'),
                    TextButton(
                      onPressed: () => context.push('/create-group'),
                      child: const Text('Create a group'),
                    ),
                  ],
                ),
              ),
            ),
          );
        }
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const _Label('Group'),
            Wrap(
              spacing: 8,
              children: [
                for (final group in items)
                  ChoiceChip(
                    avatar: const Icon(Icons.groups_outlined, size: 18),
                    label: Text(group.name),
                    selected: _groupId == group.id,
                    selectedColor: AppColors.primaryLight,
                    onSelected: (_) => setState(() {
                      _groupId = group.id;
                      _groupError = null;
                    }),
                  ),
              ],
            ),
            if (_groupError != null)
              Padding(
                padding: const EdgeInsets.only(top: 6, left: 4),
                child: Text(
                  _groupError!,
                  style: const TextStyle(color: AppColors.error, fontSize: 12),
                ),
              ),
          ],
        );
      },
    );
  }
}

class _Label extends StatelessWidget {
  final String text;

  const _Label(this.text);

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: 20, bottom: 8),
      child: Text(
        text,
        style: const TextStyle(
          fontSize: 13,
          fontWeight: FontWeight.w500,
          color: AppColors.textSecondary,
        ),
      ),
    );
  }
}
