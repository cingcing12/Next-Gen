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
  String _selectedPriceRange = 'all';
  String _selectedColor = '';
  String _selectedSize = '';
  String _sortBy = 'featured';
  bool _onlyInStock = false;

  static const _priceRanges = [
    {'id': 'all', 'label': 'All Prices', 'min': 0.0, 'max': 999999.0},
    {'id': 'under-25', 'label': 'Under \$25', 'min': 0.0, 'max': 24.99},
    {'id': '25-50', 'label': '\$25 – \$50', 'min': 25.0, 'max': 50.0},
    {'id': '50-100', 'label': '\$50 – \$100', 'min': 50.0, 'max': 100.0},
    {'id': 'over-100', 'label': '\$100+', 'min': 100.01, 'max': 999999.0},
  ];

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

  int get _activeFilterCount {
    int c = 0;
    if (_selectedCategory != 'all') c++;
    if (_selectedPriceRange != 'all') c++;
    if (_selectedColor.isNotEmpty) c++;
    if (_selectedSize.isNotEmpty) c++;
    if (_onlyInStock) c++;
    if (_searchCtrl.text.trim().isNotEmpty) c++;
    return c;
  }

  void _clearAll() {
    setState(() {
      _selectedCategory = 'all';
      _selectedPriceRange = 'all';
      _selectedColor = '';
      _selectedSize = '';
      _onlyInStock = false;
      _sortBy = 'featured';
      _searchCtrl.clear();
    });
  }

  List<String> _allCategories(StoreProvider store) {
    final set = <String>{};
    for (final c in store.categories) {
      if (c.trim().isNotEmpty) set.add(c.trim());
    }
    for (final p in store.products) {
      if (p.category.trim().isNotEmpty) set.add(p.category.trim());
    }
    return set.toList();
  }

  List<String> _allColors(StoreProvider store) {
    final set = <String>{};
    for (final p in store.products) {
      for (final c in p.displayColors) {
        set.add(c);
      }
    }
    return set.toList();
  }

  List<String> _allSizes(StoreProvider store) {
    final set = <String>{};
    for (final p in store.products) {
      for (final s in p.sizes) {
        if (s.trim().isNotEmpty) set.add(s.trim());
      }
    }
    return set.toList();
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

    if (_selectedPriceRange != 'all') {
      final range = _priceRanges.firstWhere((r) => r['id'] == _selectedPriceRange);
      final min = range['min'] as double;
      final max = range['max'] as double;
      list = list.where((p) {
        final price = p.discountedPrice();
        return price >= min && price <= max;
      }).toList();
    }

    if (_selectedColor.isNotEmpty) {
      list = list.where((p) => p.displayColors.any((c) => c.toLowerCase() == _selectedColor.toLowerCase())).toList();
    }

    if (_selectedSize.isNotEmpty) {
      list = list.where((p) => p.sizes.any((s) => s.toUpperCase() == _selectedSize.toUpperCase())).toList();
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

  void _openFilterSheet(StoreProvider store) {
    final cats = _allCategories(store);
    final cols = _allColors(store);
    final sizes = _allSizes(store);

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setModalState) => DraggableScrollableSheet(
          expand: false,
          initialChildSize: 0.78,
          maxChildSize: 0.92,
          minChildSize: 0.45,
          builder: (_, scrollCtrl) => Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 14, 12, 10),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Text('Filters', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
                    IconButton(
                      icon: const Icon(Icons.close, size: 20),
                      onPressed: () => Navigator.pop(ctx),
                    ),
                  ],
                ),
              ),
              const Divider(height: 1, color: AppColors.border),
              Expanded(
                child: ListView(
                  controller: scrollCtrl,
                  padding: const EdgeInsets.all(20),
                  children: [
                    // Categories
                    const Text('CATEGORIES', style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: AppColors.textMuted, letterSpacing: 0.8)),
                    const SizedBox(height: 10),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        _modalChip('All Categories', _selectedCategory == 'all', () {
                          setState(() => _selectedCategory = 'all');
                          setModalState(() {});
                        }),
                        ...cats.map((c) => _modalChip(c, _selectedCategory.toLowerCase() == c.toLowerCase(), () {
                              setState(() => _selectedCategory = c);
                              setModalState(() {});
                            })),
                      ],
                    ),
                    const SizedBox(height: 20),

                    // Price Range
                    const Text('PRICE RANGE', style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: AppColors.textMuted, letterSpacing: 0.8)),
                    const SizedBox(height: 8),
                    ..._priceRanges.map((r) {
                      final id = r['id'] as String;
                      final active = _selectedPriceRange == id;
                      return InkWell(
                        onTap: () {
                          setState(() => _selectedPriceRange = id);
                          setModalState(() {});
                        },
                        child: Padding(
                          padding: const EdgeInsets.symmetric(vertical: 7),
                          child: Row(
                            children: [
                              Icon(
                                active ? Icons.radio_button_checked : Icons.radio_button_off,
                                size: 18,
                                color: active ? AppColors.primary : AppColors.textMuted,
                              ),
                              const SizedBox(width: 10),
                              Text(
                                r['label'] as String,
                                style: TextStyle(
                                  fontSize: 13,
                                  fontWeight: active ? FontWeight.w700 : FontWeight.w500,
                                ),
                              ),
                            ],
                          ),
                        ),
                      );
                    }),

                    // Colors
                    if (cols.isNotEmpty) ...[
                      const SizedBox(height: 18),
                      const Text('COLOR', style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: AppColors.textMuted, letterSpacing: 0.8)),
                      const SizedBox(height: 10),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: cols.map((col) {
                          final active = _selectedColor == col;
                          return _modalChip(col, active, () {
                            setState(() => _selectedColor = active ? '' : col);
                            setModalState(() {});
                          });
                        }).toList(),
                      ),
                    ],

                    // Sizes
                    if (sizes.isNotEmpty) ...[
                      const SizedBox(height: 18),
                      const Text('SIZE', style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: AppColors.textMuted, letterSpacing: 0.8)),
                      const SizedBox(height: 10),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: sizes.map((sz) {
                          final active = _selectedSize == sz;
                          return _modalChip(sz, active, () {
                            setState(() => _selectedSize = active ? '' : sz);
                            setModalState(() {});
                          });
                        }).toList(),
                      ),
                    ],

                    const SizedBox(height: 18),
                    SwitchListTile(
                      contentPadding: EdgeInsets.zero,
                      title: const Text('In Stock Items Only', style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600)),
                      value: _onlyInStock,
                      activeThumbColor: AppColors.primary,
                      onChanged: (v) {
                        setState(() => _onlyInStock = v);
                        setModalState(() {});
                      },
                    ),
                  ],
                ),
              ),
              Container(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
                decoration: const BoxDecoration(
                  border: Border(top: BorderSide(color: AppColors.border)),
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: OutlinedButton(
                        onPressed: () {
                          _clearAll();
                          setModalState(() {});
                        },
                        child: const Text('Reset'),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: ElevatedButton(
                        onPressed: () => Navigator.pop(ctx),
                        child: const Text('View Results'),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _modalChip(String label, bool active, VoidCallback onTap) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
        decoration: BoxDecoration(
          color: active ? Theme.of(context).colorScheme.primary : AppColors.surfaceAlt,
          borderRadius: BorderRadius.circular(8),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w600,
            color: active ? Theme.of(context).colorScheme.onPrimary : AppColors.textPrimary,
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final store = context.watch<StoreProvider>();
    final products = _filtered(store.products);

    return RefreshIndicator(
      color: AppColors.primary,
      onRefresh: () => store.fetchProducts(),
      child: ListView(
        padding: const EdgeInsets.only(bottom: 24),
        children: [
          // Clean Web-Style Header & Breadcrumbs
          Container(
            color: AppColors.surface,
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const Text('Home', style: TextStyle(fontSize: 11.5, color: AppColors.textMuted)),
                    const Icon(Icons.chevron_right, size: 14, color: AppColors.textMuted),
                    const Text('Shop', style: TextStyle(fontSize: 11.5, color: AppColors.textPrimary, fontWeight: FontWeight.w600)),
                    if (_selectedCategory != 'all') ...[
                      const Icon(Icons.chevron_right, size: 14, color: AppColors.textMuted),
                      Text(_selectedCategory, style: const TextStyle(fontSize: 11.5, color: AppColors.textPrimary, fontWeight: FontWeight.w600)),
                    ],
                  ],
                ),
                const SizedBox(height: 8),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  crossAxisAlignment: CrossAxisAlignment.baseline,
                  textBaseline: TextBaseline.alphabetic,
                  children: [
                    Text(
                      _selectedCategory == 'all' ? 'All Products' : _selectedCategory,
                      style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w800, letterSpacing: -0.3),
                    ),
                    Text(
                      '${products.length} ${products.length == 1 ? 'item' : 'items'}',
                      style: const TextStyle(fontSize: 12.5, color: AppColors.textSecondary, fontWeight: FontWeight.w500),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const Divider(height: 1, color: AppColors.border),

          // Toolbar (Filters + Search + Sort) matching Web Shop.vue
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 10),
            child: Column(
              children: [
                Row(
                  children: [
                    OutlinedButton.icon(
                      onPressed: () => _openFilterSheet(store),
                      icon: const Icon(Icons.tune_rounded, size: 16),
                      label: Text(_activeFilterCount > 0 ? 'Filters ($_activeFilterCount)' : 'Filters'),
                      style: OutlinedButton.styleFrom(
                        backgroundColor: _activeFilterCount > 0
                            ? Theme.of(context).colorScheme.primary
                            : Colors.white,
                        foregroundColor: _activeFilterCount > 0
                            ? Theme.of(context).colorScheme.onPrimary
                            : AppColors.textPrimary,
                        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                      ),
                    ),
                    const SizedBox(width: 8),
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
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          border: Border.all(color: AppColors.border),
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: const Icon(Icons.swap_vert_rounded, size: 18, color: AppColors.textPrimary),
                      ),
                      itemBuilder: (_) => const [
                        PopupMenuItem(value: 'featured', child: Text('Sort: Featured')),
                        PopupMenuItem(value: 'price-low', child: Text('Price: Low to High')),
                        PopupMenuItem(value: 'price-high', child: Text('Price: High to Low')),
                        PopupMenuItem(value: 'rating', child: Text('Highest Rated')),
                      ],
                    ),
                  ],
                ),

                // Active Filter Chips
                if (_activeFilterCount > 0) ...[
                  const SizedBox(height: 10),
                  SizedBox(
                    height: 30,
                    child: ListView(
                      scrollDirection: Axis.horizontal,
                      children: [
                        if (_selectedCategory != 'all')
                          _activeChip('Category: $_selectedCategory', () => setState(() => _selectedCategory = 'all')),
                        if (_selectedPriceRange != 'all')
                          _activeChip(
                            _priceRanges.firstWhere((r) => r['id'] == _selectedPriceRange)['label'] as String,
                            () => setState(() => _selectedPriceRange = 'all'),
                          ),
                        if (_selectedColor.isNotEmpty)
                          _activeChip('Color: $_selectedColor', () => setState(() => _selectedColor = '')),
                        if (_selectedSize.isNotEmpty)
                          _activeChip('Size: $_selectedSize', () => setState(() => _selectedSize = '')),
                        if (_onlyInStock)
                          _activeChip('In Stock', () => setState(() => _onlyInStock = false)),
                        TextButton(
                          onPressed: _clearAll,
                          style: TextButton.styleFrom(padding: const EdgeInsets.symmetric(horizontal: 8)),
                          child: const Text('Clear all', style: TextStyle(fontSize: 11.5, color: AppColors.textSecondary, decoration: TextDecoration.underline)),
                        ),
                      ],
                    ),
                  ),
                ],
              ],
            ),
          ),

          // Products Grid
          if (store.loadingProducts && store.products.isEmpty)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 60),
              child: Center(child: CircularProgressIndicator(color: AppColors.primary)),
            )
          else if (products.isEmpty)
            Padding(
              padding: const EdgeInsets.all(24),
              child: Container(
                padding: const EdgeInsets.all(28),
                decoration: BoxDecoration(
                  color: AppColors.surface,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: AppColors.border),
                ),
                child: Column(
                  children: [
                    const Icon(Icons.shopping_bag_outlined, size: 40, color: AppColors.textMuted),
                    const SizedBox(height: 10),
                    const Text('No products match your criteria', style: TextStyle(fontWeight: FontWeight.w700)),
                    const SizedBox(height: 12),
                    ElevatedButton(
                      onPressed: _clearAll,
                      child: const Text('Reset Filters'),
                    ),
                  ],
                ),
              ),
            )
          else
            GridView.builder(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              padding: const EdgeInsets.symmetric(horizontal: 16),
              gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: 2,
                mainAxisSpacing: 12,
                crossAxisSpacing: 12,
                childAspectRatio: 0.51,
              ),
              itemCount: products.length,
              itemBuilder: (_, i) => ProductCard(product: products[i]),
            ),
        ],
      ),
    );
  }

  Widget _activeChip(String label, VoidCallback onRemove) {
    return Container(
      margin: const EdgeInsets.only(right: 6),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: AppColors.surfaceAlt,
        borderRadius: BorderRadius.circular(6),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(label, style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w600)),
          const SizedBox(width: 4),
          GestureDetector(
            onTap: onRemove,
            child: const Icon(Icons.close, size: 13, color: AppColors.textSecondary),
          ),
        ],
      ),
    );
  }
}
