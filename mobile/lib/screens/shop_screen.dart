import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../models/models.dart';
import '../providers/store_provider.dart';
import '../theme/app_theme.dart';
import '../widgets/product_card.dart';

class ShopScreen extends StatefulWidget {
  final String? initialCategory;
  const ShopScreen({super.key, this.initialCategory});

  @override
  State<ShopScreen> createState() => _ShopScreenState();
}

class _ShopScreenState extends State<ShopScreen> {
  final _searchCtrl = TextEditingController();
  String _selectedCategory = 'all';
  String _sortBy = 'featured';
  bool _onlyInStock = false;

  @override
  void initState() {
    super.initState();
    if (widget.initialCategory != null && widget.initialCategory!.isNotEmpty) {
      _selectedCategory = widget.initialCategory!;
    }
  }

  @override
  void didUpdateWidget(covariant ShopScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.initialCategory != oldWidget.initialCategory) {
      setState(() {
        _selectedCategory = widget.initialCategory ?? 'all';
      });
    }
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  List<Product> _filtered(List<Product> source) {
    var list = List<Product>.from(source);

    if (_selectedCategory != 'all') {
      list = list.where((p) => p.category.toLowerCase() == _selectedCategory.toLowerCase()).toList();
    }

    final q = _searchCtrl.text.trim().toLowerCase();
    if (q.isNotEmpty) {
      list = list.where((p) {
        return p.name.toLowerCase().contains(q) ||
            p.category.toLowerCase().contains(q) ||
            p.description.toLowerCase().contains(q);
      }).toList();
    }

    if (_onlyInStock) {
      list = list.where((p) => p.resolveStock() > 0).toList();
    }

    if (_sortBy == 'price-low') {
      list.sort((a, b) => a.discountedPrice().compareTo(b.discountedPrice()));
    } else if (_sortBy == 'price-high') {
      list.sort((a, b) => b.discountedPrice().compareTo(a.discountedPrice()));
    } else if (_sortBy == 'rating') {
      list.sort((a, b) => b.rating.compareTo(a.rating));
    }

    return list;
  }

  @override
  Widget build(BuildContext context) {
    final store = context.watch<StoreProvider>();
    final products = _filtered(store.products);

    return RefreshIndicator(
      color: AppColors.primary,
      onRefresh: () => store.fetchProducts(),
      child: Column(
        children: [
          // Search & Sort Bar
          Container(
            color: AppColors.surface,
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
            child: Column(
              children: [
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: _searchCtrl,
                        onChanged: (_) => setState(() {}),
                        decoration: InputDecoration(
                          hintText: 'Search products...',
                          prefixIcon: const Icon(Icons.search, size: 18, color: AppColors.textMuted),
                          suffixIcon: _searchCtrl.text.isNotEmpty
                              ? IconButton(
                                  icon: const Icon(Icons.close, size: 16),
                                  onPressed: () => setState(() => _searchCtrl.clear()),
                                )
                              : null,
                          isDense: true,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    PopupMenuButton<String>(
                      initialValue: _sortBy,
                      onSelected: (val) => setState(() => _sortBy = val),
                      icon: Container(
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(
                          border: Border.all(color: AppColors.border),
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: const Icon(Icons.tune_rounded, size: 18, color: AppColors.textPrimary),
                      ),
                      itemBuilder: (_) => [
                        const PopupMenuItem(value: 'featured', child: Text('Sort: Featured')),
                        const PopupMenuItem(value: 'price-low', child: Text('Price: Low to High')),
                        const PopupMenuItem(value: 'price-high', child: Text('Price: High to Low')),
                        const PopupMenuItem(value: 'rating', child: Text('Highest Rated')),
                        PopupMenuItem(
                          value: _sortBy,
                          onTap: () => setState(() => _onlyInStock = !_onlyInStock),
                          child: Row(
                            children: [
                              Icon(
                                _onlyInStock ? Icons.check_box : Icons.check_box_outline_blank,
                                size: 18,
                              ),
                              const SizedBox(width: 8),
                              const Text('In Stock Only'),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                // Category Pills
                SizedBox(
                  height: 34,
                  child: ListView(
                    scrollDirection: Axis.horizontal,
                    children: [
                      _catChip('All', 'all'),
                      ...store.categories.map((c) => _catChip(c, c)),
                    ],
                  ),
                ),
              ],
            ),
          ),

          const Divider(height: 1, color: AppColors.border),

          // Count Bar
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  _selectedCategory == 'all' ? 'All Products' : _selectedCategory,
                  style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
                ),
                Text(
                  '${products.length} items',
                  style: const TextStyle(fontSize: 12, color: AppColors.textSecondary),
                ),
              ],
            ),
          ),

          // Products Grid
          Expanded(
            child: store.loadingProducts && store.products.isEmpty
                ? const Center(child: CircularProgressIndicator(color: AppColors.primary))
                : products.isEmpty
                    ? Center(
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(Icons.shopping_bag_outlined, size: 40, color: AppColors.textMuted),
                            const SizedBox(height: 10),
                            const Text('No products found', style: TextStyle(fontWeight: FontWeight.w600)),
                            const SizedBox(height: 12),
                            ElevatedButton(
                              onPressed: () {
                                setState(() {
                                  _selectedCategory = 'all';
                                  _onlyInStock = false;
                                  _searchCtrl.clear();
                                });
                              },
                              child: const Text('Reset Filters'),
                            ),
                          ],
                        ),
                      )
                    : GridView.builder(
                        padding: const EdgeInsets.fromLTRB(16, 4, 16, 20),
                        gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                          crossAxisCount: 2,
                          mainAxisSpacing: 12,
                          crossAxisSpacing: 12,
                          childAspectRatio: 0.56,
                        ),
                        itemCount: products.length,
                        itemBuilder: (_, i) => ProductCard(product: products[i]),
                      ),
          ),
        ],
      ),
    );
  }

  Widget _catChip(String label, String value) {
    final active = _selectedCategory.toLowerCase() == value.toLowerCase();
    return Padding(
      padding: const EdgeInsets.only(right: 8),
      child: ChoiceChip(
        label: Text(label),
        selected: active,
        selectedColor: AppColors.primary,
        backgroundColor: AppColors.surfaceAlt,
        side: BorderSide.none,
        labelStyle: TextStyle(
          fontSize: 12,
          fontWeight: FontWeight.w600,
          color: active ? Colors.white : AppColors.textPrimary,
        ),
        onSelected: (_) => setState(() => _selectedCategory = value),
      ),
    );
  }
}
