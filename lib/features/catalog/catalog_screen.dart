import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';

import '../../core/theme/app_theme.dart';
import '../../shared/widgets/common_widgets.dart';

class ServiceItem {
  final String id;
  final String name;
  final String category;
  final double defaultPrice;
  final String currency;
  final String billingCycle;

  ServiceItem({
    required this.id,
    required this.name,
    required this.category,
    required this.defaultPrice,
    required this.currency,
    required this.billingCycle,
  });

  factory ServiceItem.fromJson(Map<String, dynamic> json) {
    return ServiceItem(
      id: json['id'] as String,
      name: json['name'] as String,
      category: json['category'] as String,
      defaultPrice: (json['defaultPrice'] as num).toDouble(),
      currency: json['currency'] as String,
      billingCycle: json['billingCycle'] as String,
    );
  }
}

class CatalogScreen extends StatefulWidget {
  const CatalogScreen({super.key});

  @override
  State<CatalogScreen> createState() => _CatalogScreenState();
}

class _CatalogScreenState extends State<CatalogScreen> {
  List<ServiceItem> _allServices = [];
  List<ServiceItem> _filteredServices = [];
  String _searchQuery = '';
  String _selectedCategory = 'All';
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _loadCatalog();
  }

  Future<void> _loadCatalog() async {
    final jsonString = await rootBundle.loadString('assets/data/services.json');
    final List<dynamic> data = json.decode(jsonString);
    setState(() {
      _allServices = data.map((e) => ServiceItem.fromJson(e)).toList();
      _filteredServices = _allServices;
      _isLoading = false;
    });
  }

  void _applyFilter() {
    setState(() {
      _filteredServices = _allServices.where((service) {
        final matchesCategory =
            _selectedCategory == 'All' || service.category == _selectedCategory;
        final matchesQuery = service.name.toLowerCase().contains(
          _searchQuery.toLowerCase(),
        );
        return matchesCategory && matchesQuery;
      }).toList();
    });
  }

  @override
  Widget build(BuildContext context) {
    final categories = ['All', ..._allServices.map((e) => e.category).toSet()];

    return Scaffold(
      appBar: AppBar(title: const Text('Service Catalog')),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : Column(
              children: [
                Padding(
                  padding: const EdgeInsets.all(16),
                  child: TextField(
                    decoration: const InputDecoration(
                      hintText: 'Search service (e.g. Netflix, Spotify)...',
                      prefixIcon: Icon(Icons.search),
                    ),
                    onChanged: (value) {
                      _searchQuery = value;
                      _applyFilter();
                    },
                  ),
                ),
                SizedBox(
                  height: 40,
                  child: ListView.separated(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    scrollDirection: Axis.horizontal,
                    itemCount: categories.length,
                    separatorBuilder: (_, _) => const SizedBox(width: 8),
                    itemBuilder: (context, index) {
                      final cat = categories[index];
                      final selected = cat == _selectedCategory;
                      return ChoiceChip(
                        label: Text(cat),
                        selected: selected,
                        selectedColor: AppColors.primaryLight,
                        onSelected: (_) {
                          _selectedCategory = cat;
                          _applyFilter();
                        },
                      );
                    },
                  ),
                ),
                const SizedBox(height: 12),
                Expanded(
                  child: _filteredServices.isEmpty
                      ? const Center(child: Text('No matching services found.'))
                      : ListView.builder(
                          padding: const EdgeInsets.symmetric(horizontal: 16),
                          itemCount: _filteredServices.length,
                          itemBuilder: (context, index) {
                            final item = _filteredServices[index];
                            return PayTrackCard(
                              onTap: () {
                                showPayTrackSnackBar(
                                  context,
                                  '${item.name} selected',
                                );
                                context.pop(item);
                              },
                              child: Row(
                                children: [
                                  CircleAvatar(
                                    backgroundColor: AppColors.primaryLight,
                                    foregroundColor: AppColors.primary,
                                    child: Text(
                                      item.name[0],
                                      style: const TextStyle(
                                        fontWeight: FontWeight.bold,
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 12),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          item.name,
                                          style: const TextStyle(
                                            fontWeight: FontWeight.w600,
                                            fontSize: 15,
                                          ),
                                        ),
                                        Text(
                                          item.category,
                                          style: const TextStyle(
                                            color: AppColors.textSecondary,
                                            fontSize: 12,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                  Text(
                                    '${item.defaultPrice.toStringAsFixed(2)} ${item.currency}',
                                    style: const TextStyle(
                                      fontWeight: FontWeight.bold,
                                      color: AppColors.primary,
                                    ),
                                  ),
                                ],
                              ),
                            );
                          },
                        ),
                ),
              ],
            ),
    );
  }
}
