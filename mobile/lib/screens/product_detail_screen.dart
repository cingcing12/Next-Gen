import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../models/models.dart';
import '../providers/auth_provider.dart';
import '../providers/cart_provider.dart';
import '../providers/store_provider.dart';
import '../theme/app_theme.dart';
import '../widgets/app_toast.dart';
import 'checkout_screen.dart';

class ProductDetailScreen extends StatefulWidget {
  final Product product;
  const ProductDetailScreen({super.key, required this.product});

  @override
  State<ProductDetailScreen> createState() => _ProductDetailScreenState();
}

class _ProductDetailScreenState extends State<ProductDetailScreen> {
  String? _selectedColor;
  String? _selectedSize;
  int _quantity = 1;
  int _activeImageIndex = 0;
  double _reviewRating = 5;
  final _galleryCtrl = PageController();
  final _reviewCtrl = TextEditingController();
  bool _submittingReview = false;

  @override
  void dispose() {
    _galleryCtrl.dispose();
    _reviewCtrl.dispose();
    super.dispose();
  }

  Color _colorFromName(String name) {
    final n = name.trim().toLowerCase();
    if (n.startsWith('#') && n.length >= 7) {
      final hex = int.tryParse(n.substring(1, 7), radix: 16);
      if (hex != null) return Color(0xFF000000 | hex);
    }
    const map = {
      'black': Color(0xFF0F172A),
      'white': Color(0xFFFFFFFF),
      'brown': Color(0xFF5C3A21),
      'beige': Color(0xFFD6C5B3),
      'cream': Color(0xFFF5F0E6),
      'gray': Color(0xFF64748B),
      'grey': Color(0xFF64748B),
      'navy': Color(0xFF1E3A8A),
      'blue': Color(0xFF2563EB),
      'red': Color(0xFFDC2626),
      'green': Color(0xFF16A34A),
      'olive': Color(0xFF556B2F),
      'pink': Color(0xFFEC4899),
      'purple': Color(0xFF7C3AED),
      'yellow': Color(0xFFEAB308),
    };
    return map[n] ?? const Color(0xFF94A3B8);
  }

  void _showSizeGuide() {
    showModalBottomSheet(
      context: context,
      backgroundColor: AppColors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(18)),
      ),
      builder: (_) => Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('Size Guide', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800)),
            const SizedBox(height: 4),
            const Text('Standard Next-Gen Streetwear measurements (cm)', style: TextStyle(fontSize: 12, color: AppColors.textSecondary)),
            const SizedBox(height: 14),
            Table(
              border: TableBorder.all(color: AppColors.border),
              children: const [
                TableRow(
                  decoration: BoxDecoration(color: AppColors.surfaceAlt),
                  children: [
                    Padding(padding: EdgeInsets.all(8), child: Text('Size', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 12))),
                    Padding(padding: EdgeInsets.all(8), child: Text('Chest', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 12))),
                    Padding(padding: EdgeInsets.all(8), child: Text('Length', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 12))),
                  ],
                ),
                TableRow(children: [
                  Padding(padding: EdgeInsets.all(8), child: Text('S', style: TextStyle(fontSize: 12))),
                  Padding(padding: EdgeInsets.all(8), child: Text('102 cm', style: TextStyle(fontSize: 12))),
                  Padding(padding: EdgeInsets.all(8), child: Text('68 cm', style: TextStyle(fontSize: 12))),
                ]),
                TableRow(children: [
                  Padding(padding: EdgeInsets.all(8), child: Text('M', style: TextStyle(fontSize: 12))),
                  Padding(padding: EdgeInsets.all(8), child: Text('108 cm', style: TextStyle(fontSize: 12))),
                  Padding(padding: EdgeInsets.all(8), child: Text('71 cm', style: TextStyle(fontSize: 12))),
                ]),
                TableRow(children: [
                  Padding(padding: EdgeInsets.all(8), child: Text('L', style: TextStyle(fontSize: 12))),
                  Padding(padding: EdgeInsets.all(8), child: Text('114 cm', style: TextStyle(fontSize: 12))),
                  Padding(padding: EdgeInsets.all(8), child: Text('74 cm', style: TextStyle(fontSize: 12))),
                ]),
                TableRow(children: [
                  Padding(padding: EdgeInsets.all(8), child: Text('XL', style: TextStyle(fontSize: 12))),
                  Padding(padding: EdgeInsets.all(8), child: Text('120 cm', style: TextStyle(fontSize: 12))),
                  Padding(padding: EdgeInsets.all(8), child: Text('77 cm', style: TextStyle(fontSize: 12))),
                ]),
              ],
            ),
            const SizedBox(height: 12),
          ],
        ),
      ),
    );
  }

  @override
  void initState() {
    super.initState();
    _selectedColor = widget.product.displayColors.isNotEmpty
        ? widget.product.displayColors.first
        : null;
    _selectedSize = widget.product.sizes.isNotEmpty
        ? widget.product.sizes.first
        : null;
  }

  List<String> get _galleryImages {
    if (widget.product.colorVariants.isNotEmpty) {
      final colorMatch = _selectedColor != null
          ? widget.product.colorVariants.where(
              (v) => v.color.toLowerCase() == _selectedColor!.toLowerCase(),
            )
          : widget.product.colorVariants;
      if (colorMatch.isNotEmpty) {
        final cv = colorMatch.first;
        // If selected size has specific images, show ONLY those images (matches web ProductDetail.vue)
        if (_selectedSize != null && cv.sizeVariants.isNotEmpty) {
          final sizeMatch = cv.sizeVariants.where(
            (s) => s.size.toLowerCase() == _selectedSize!.toLowerCase(),
          );
          if (sizeMatch.isNotEmpty && sizeMatch.first.images.isNotEmpty) {
            return sizeMatch.first.images;
          }
        }
        if (cv.images.isNotEmpty) {
          return cv.images;
        }
      }
    }
    if (widget.product.images.isNotEmpty) return widget.product.images;
    return [widget.product.resolveImage()];
  }

  void _openImagePreview(List<String> images, int initialIndex) {
    if (images.isEmpty) return;
    showGeneralDialog(
      context: context,
      barrierDismissible: true,
      barrierLabel: 'Close preview',
      barrierColor: Colors.black.withValues(alpha: 0.94),
      transitionDuration: const Duration(milliseconds: 220),
      pageBuilder: (ctx, _, __) => _ImagePreviewDialog(
        images: images,
        initialIndex: initialIndex,
        onIndexChanged: (i) {
          if (!mounted) return;
          setState(() => _activeImageIndex = i);
          if (_galleryCtrl.hasClients) {
            _galleryCtrl.jumpToPage(i);
          }
        },
      ),
      transitionBuilder: (_, anim, __, child) {
        final curved = CurvedAnimation(parent: anim, curve: Curves.easeOutCubic);
        return FadeTransition(
          opacity: curved,
          child: ScaleTransition(
            scale: Tween<double>(begin: 0.96, end: 1.0).animate(curved),
            child: child,
          ),
        );
      },
    );
  }

  void _showSnack(String msg, {bool isError = false}) {
    if (isError) {
      AppToast.error(context, msg);
    } else {
      AppToast.success(context, msg);
    }
  }

  @override
  Widget build(BuildContext context) {
    final store = context.watch<StoreProvider>();
    final auth = context.watch<AuthProvider>();
    final cart = context.read<CartProvider>();
    final isWishlisted = store.isWishlisted(widget.product.id);

    final stock = widget.product.resolveStock(color: _selectedColor, size: _selectedSize);
    final price = widget.product.discountedPrice(color: _selectedColor, size: _selectedSize);
    final basePrice = widget.product.resolvePrice(color: _selectedColor, size: _selectedSize);
    final images = _galleryImages;

    return Scaffold(
      appBar: AppBar(
        title: Text(
          widget.product.name,
          style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600),
        ),
        actions: [
          IconButton(
            onPressed: () async {
              if (!auth.isAuthenticated) {
                _showSnack('Please sign in to save items to wishlist.', isError: true);
                return;
              }
              await store.toggleWishlist(widget.product, isAuthenticated: true);
            },
            icon: Icon(
              isWishlisted ? Icons.favorite : Icons.favorite_border,
              color: isWishlisted ? AppColors.danger : AppColors.textPrimary,
            ),
          ),
        ],
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.only(bottom: 24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Image Gallery
            AspectRatio(
              aspectRatio: 1,
              child: Stack(
                children: [
                  PageView.builder(
                    controller: _galleryCtrl,
                    itemCount: images.length,
                    onPageChanged: (i) => setState(() => _activeImageIndex = i),
                    itemBuilder: (_, i) => GestureDetector(
                      onTap: () => _openImagePreview(images, i),
                      child: Container(
                        color: AppColors.surfaceAlt,
                        child: Image.network(
                          images[i],
                          fit: BoxFit.cover,
                          errorBuilder: (_, _, _) => const Icon(Icons.image_not_supported_outlined),
                        ),
                      ),
                    ),
                  ),
                  Positioned(
                    right: 12,
                    bottom: 12,
                    child: GestureDetector(
                      onTap: () => _openImagePreview(images, _activeImageIndex),
                      child: Container(
                        padding: const EdgeInsets.all(7),
                        decoration: BoxDecoration(
                          color: Colors.black.withValues(alpha: 0.52),
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: const Icon(
                          Icons.zoom_out_map_rounded,
                          size: 16,
                          color: Colors.white,
                        ),
                      ),
                    ),
                  ),
                  if (images.length > 1)
                    Positioned(
                      bottom: 12,
                      left: 0,
                      right: 0,
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: List.generate(
                          images.length,
                          (i) => Container(
                            width: _activeImageIndex == i ? 18 : 6,
                            height: 6,
                            margin: const EdgeInsets.symmetric(horizontal: 3),
                            decoration: BoxDecoration(
                              color: _activeImageIndex == i
                                  ? Theme.of(context).colorScheme.primary
                                  : Colors.white70,
                              borderRadius: BorderRadius.circular(4),
                            ),
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),

            // Thumbnail Strip (Matches Web ProductDetail.vue)
            if (images.length > 1)
              SizedBox(
                height: 76,
                child: ListView.separated(
                  scrollDirection: Axis.horizontal,
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
                  itemCount: images.length,
                  separatorBuilder: (_, _) => const SizedBox(width: 8),
                  itemBuilder: (_, i) {
                    final active = i == _activeImageIndex;
                    return GestureDetector(
                      onTap: () {
                        setState(() => _activeImageIndex = i);
                        _galleryCtrl.animateToPage(
                          i,
                          duration: const Duration(milliseconds: 250),
                          curve: Curves.easeOut,
                        );
                      },
                      child: Container(
                        width: 60,
                        height: 60,
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(
                            color: active ? Theme.of(context).colorScheme.primary : AppColors.border,
                            width: active ? 2 : 1,
                          ),
                        ),
                        clipBehavior: Clip.antiAlias,
                        child: Image.network(
                          images[i],
                          fit: BoxFit.cover,
                          errorBuilder: (_, _, _) => const Icon(Icons.image_not_supported_outlined, size: 16),
                        ),
                      ),
                    );
                  },
                ),
              ),

            Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      if (widget.product.category.isNotEmpty)
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                          decoration: BoxDecoration(
                            color: AppColors.surfaceAlt,
                            borderRadius: BorderRadius.circular(6),
                          ),
                          child: Text(
                            widget.product.category.toUpperCase(),
                            style: const TextStyle(fontSize: 10, fontWeight: FontWeight.w700, letterSpacing: 0.8),
                          ),
                        ),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                        decoration: BoxDecoration(
                          color: stock > 0 ? AppColors.successBg : AppColors.dangerBg,
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: Text(
                          stock > 0 ? 'In Stock ($stock)' : 'Out of Stock',
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w600,
                            color: stock > 0 ? AppColors.success : AppColors.danger,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),

                  Text(
                    widget.product.name,
                    style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800),
                  ),
                  const SizedBox(height: 6),

                  Row(
                    children: [
                      Text(
                        '\$${price.toStringAsFixed(2)}',
                        style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w800),
                      ),
                      if (widget.product.discount > 0) ...[
                        const SizedBox(width: 8),
                        Text(
                          '\$${basePrice.toStringAsFixed(2)}',
                          style: const TextStyle(
                            fontSize: 15,
                            color: AppColors.textMuted,
                            decoration: TextDecoration.lineThrough,
                          ),
                        ),
                      ],
                      const Spacer(),
                      const Icon(Icons.star_rounded, size: 18, color: Colors.amber),
                      const SizedBox(width: 3),
                      Text(
                        '${widget.product.rating.toStringAsFixed(1)} (${widget.product.numReviews})',
                        style: const TextStyle(fontSize: 13, color: AppColors.textSecondary),
                      ),
                    ],
                  ),

                  if (widget.product.description.isNotEmpty) ...[
                    const SizedBox(height: 12),
                    Text(
                      widget.product.description,
                      style: const TextStyle(fontSize: 13.5, color: AppColors.textSecondary, height: 1.5),
                    ),
                  ],

                  // Colors (Circular Swatches matching Web)
                  if (widget.product.displayColors.isNotEmpty) ...[
                    const SizedBox(height: 18),
                    Text(
                      'COLOR: ${_selectedColor ?? ''}',
                      style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700, letterSpacing: 0.4),
                    ),
                    const SizedBox(height: 10),
                    Wrap(
                      spacing: 10,
                      runSpacing: 10,
                      children: widget.product.displayColors.map((col) {
                        final active = col == _selectedColor;
                        final c = _colorFromName(col);
                        final isLight = c.computeLuminance() > 0.7;
                        return GestureDetector(
                          onTap: () {
                            setState(() {
                              _selectedColor = col;
                              _activeImageIndex = 0;
                              _quantity = 1;
                            });
                            if (_galleryCtrl.hasClients) {
                              _galleryCtrl.jumpToPage(0);
                            }
                          },
                          child: Container(
                            width: 34,
                            height: 34,
                            padding: const EdgeInsets.all(2),
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              border: Border.all(
                                color: active ? Theme.of(context).colorScheme.primary : AppColors.border,
                                width: active ? 2 : 1,
                              ),
                            ),
                            child: Container(
                              decoration: BoxDecoration(
                                color: c,
                                shape: BoxShape.circle,
                              ),
                              child: active
                                  ? Icon(
                                      Icons.check,
                                      size: 16,
                                      color: isLight ? Theme.of(context).colorScheme.primary : Colors.white,
                                    )
                                  : null,
                            ),
                          ),
                        );
                      }).toList(),
                    ),
                  ],

                  // Sizes + Size Guide
                  if (widget.product.sizes.isNotEmpty) ...[
                    const SizedBox(height: 18),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          'Size: ${_selectedSize ?? ''}',
                          style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
                        ),
                        GestureDetector(
                          onTap: _showSizeGuide,
                          child: const Text(
                            'Size Guide',
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                              color: AppColors.textSecondary,
                              decoration: TextDecoration.underline,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: widget.product.sizes.map((sz) {
                        final active = sz == _selectedSize;
                        return ChoiceChip(
                          label: Text(sz),
                          selected: active,
                          selectedColor: Theme.of(context).colorScheme.primary,
                          checkmarkColor: Theme.of(context).colorScheme.onPrimary,
                          labelStyle: TextStyle(
                            color: active ? Theme.of(context).colorScheme.onPrimary : AppColors.textPrimary,
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                          ),
                          onSelected: (_) {
                            setState(() {
                              _selectedSize = sz;
                              _quantity = 1;
                              _activeImageIndex = 0;
                            });
                            if (_galleryCtrl.hasClients) {
                              _galleryCtrl.jumpToPage(0);
                            }
                          },
                        );
                      }).toList(),
                    ),
                  ],

                  // Quantity + Actions
                  const SizedBox(height: 20),
                  Row(
                    children: [
                      Container(
                        decoration: BoxDecoration(
                          border: Border.all(color: AppColors.border),
                          borderRadius: BorderRadius.circular(10),
                          color: AppColors.surface,
                        ),
                        child: Row(
                          children: [
                            IconButton(
                              onPressed: _quantity > 1 ? () => setState(() => _quantity--) : null,
                              icon: const Icon(Icons.remove, size: 18),
                            ),
                            Text('$_quantity', style: const TextStyle(fontWeight: FontWeight.w700)),
                            IconButton(
                              onPressed: _quantity < stock ? () => setState(() => _quantity++) : null,
                              icon: const Icon(Icons.add, size: 18),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: OutlinedButton(
                          onPressed: stock <= 0
                              ? null
                              : () {
                                  try {
                                    final res = cart.addToCart(
                                      widget.product,
                                      qty: _quantity,
                                      size: _selectedSize,
                                      color: _selectedColor,
                                    );
                                    if (res.capped) {
                                      AppToast.warning(
                                        context,
                                        'Added ${res.addedQty} more (max stock of ${res.maxStock} reached)',
                                      );
                                    } else {
                                      _showSnack('Added to cart');
                                    }
                                  } catch (e) {
                                    AppToast.warning(context, e.toString());
                                  }
                                },
                          style: OutlinedButton.styleFrom(
                            padding: const EdgeInsets.symmetric(vertical: 14),
                          ),
                          child: Text(stock <= 0 ? 'Out of Stock' : 'Add to Cart'),
                        ),
                      ),
                    ],
                  ),
                  if (stock > 0) ...[
                    const SizedBox(height: 10),
                    SizedBox(
                      width: double.infinity,
                      child: ElevatedButton(
                        onPressed: () {
                          try {
                            cart.addToCart(
                              widget.product,
                              qty: _quantity,
                              size: _selectedSize,
                              color: _selectedColor,
                              throwIfMaxed: false,
                            );
                            Navigator.push(
                              context,
                              MaterialPageRoute(builder: (_) => const CheckoutScreen()),
                            );
                          } catch (e) {
                            _showSnack(e.toString(), isError: true);
                          }
                        },
                        style: ElevatedButton.styleFrom(padding: const EdgeInsets.symmetric(vertical: 15)),
                        child: const Text('Buy Now'),
                      ),
                    ),
                  ],

                  // Store Guarantees (Matches Web ProductDetail.vue)
                  const SizedBox(height: 22),
                  const Divider(color: AppColors.border),
                  const SizedBox(height: 14),
                  const Column(
                    children: [
                      Row(
                        children: [
                          Icon(Icons.check, size: 17, color: AppColors.success),
                          SizedBox(width: 10),
                          Text('Free shipping on orders over \$100', style: TextStyle(fontSize: 13, color: AppColors.textSecondary)),
                        ],
                      ),
                      SizedBox(height: 8),
                      Row(
                        children: [
                          Icon(Icons.check, size: 17, color: AppColors.success),
                          SizedBox(width: 10),
                          Text('30-day return policy', style: TextStyle(fontSize: 13, color: AppColors.textSecondary)),
                        ],
                      ),
                      SizedBox(height: 8),
                      Row(
                        children: [
                          Icon(Icons.check, size: 17, color: AppColors.success),
                          SizedBox(width: 10),
                          Text('Secure Bakong KHQR Payments', style: TextStyle(fontSize: 13, color: AppColors.textSecondary)),
                        ],
                      ),
                    ],
                  ),

                  // Write a Review + Customer Reviews
                  const SizedBox(height: 28),
                  const Divider(color: AppColors.border),
                  const SizedBox(height: 14),
                  Text(
                    'Customer Reviews (${widget.product.reviews.length})',
                    style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
                  ),
                  const SizedBox(height: 10),
                  if (auth.isAuthenticated)
                    Container(
                      margin: const EdgeInsets.only(bottom: 14),
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: AppColors.surface,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: AppColors.border),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text('Write a review', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700)),
                          const SizedBox(height: 6),
                          Row(
                            children: List.generate(5, (i) {
                              final star = i + 1;
                              return GestureDetector(
                                onTap: () => setState(() => _reviewRating = star.toDouble()),
                                child: Padding(
                                  padding: const EdgeInsets.only(right: 4),
                                  child: Icon(
                                    star <= _reviewRating ? Icons.star_rounded : Icons.star_outline_rounded,
                                    color: Colors.amber,
                                    size: 24,
                                  ),
                                ),
                              );
                            }),
                          ),
                          const SizedBox(height: 10),
                          TextField(
                            controller: _reviewCtrl,
                            maxLines: 2,
                            decoration: const InputDecoration(hintText: 'Share your thoughts on this item...'),
                          ),
                          const SizedBox(height: 10),
                          SizedBox(
                            width: double.infinity,
                            child: ElevatedButton(
                              onPressed: _submittingReview
                                  ? null
                                  : () async {
                                      if (_reviewCtrl.text.trim().isEmpty) {
                                        _showSnack('Please write a comment.', isError: true);
                                        return;
                                      }
                                      setState(() => _submittingReview = true);
                                      try {
                                        await store.submitReview(
                                          widget.product.id,
                                          rating: _reviewRating,
                                          comment: _reviewCtrl.text,
                                        );
                                        _reviewCtrl.clear();
                                        _showSnack('Review submitted!');
                                      } catch (e) {
                                        _showSnack(e.toString(), isError: true);
                                      } finally {
                                        if (mounted) setState(() => _submittingReview = false);
                                      }
                                    },
                              child: Text(_submittingReview ? 'Submitting...' : 'Submit Review'),
                            ),
                          ),
                        ],
                      ),
                    ),
                  if (widget.product.reviews.isNotEmpty) ...[
                    ...widget.product.reviews.map(
                      (rev) => Container(
                        margin: const EdgeInsets.only(bottom: 10),
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: AppColors.surface,
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(color: AppColors.border),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Text(rev.name, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
                                Row(
                                  children: [
                                    const Icon(Icons.star_rounded, size: 15, color: Colors.amber),
                                    Text(rev.rating.toStringAsFixed(1), style: const TextStyle(fontSize: 12)),
                                  ],
                                ),
                              ],
                            ),
                            const SizedBox(height: 4),
                            Text(rev.comment, style: const TextStyle(fontSize: 12.5, color: AppColors.textSecondary)),
                          ],
                        ),
                      ),
                    ),
                  ] else
                    const Text(
                      'No reviews yet. Be the first to review this item.',
                      style: TextStyle(fontSize: 12.5, color: AppColors.textMuted),
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ImagePreviewDialog extends StatefulWidget {
  final List<String> images;
  final int initialIndex;
  final ValueChanged<int>? onIndexChanged;

  const _ImagePreviewDialog({
    required this.images,
    required this.initialIndex,
    this.onIndexChanged,
  });

  @override
  State<_ImagePreviewDialog> createState() => _ImagePreviewDialogState();
}

class _ImagePreviewDialogState extends State<_ImagePreviewDialog> {
  late final PageController _pageCtrl;
  late int _currentIndex;
  final Map<int, TransformationController> _zoomCtrls = {};

  @override
  void initState() {
    super.initState();
    _currentIndex = widget.initialIndex.clamp(0, widget.images.length - 1);
    _pageCtrl = PageController(initialPage: _currentIndex);
  }

  TransformationController _zoomCtrlFor(int index) {
    return _zoomCtrls.putIfAbsent(index, () => TransformationController());
  }

  void _toggleZoom(int index) {
    final ctrl = _zoomCtrlFor(index);
    if (ctrl.value != Matrix4.identity()) {
      ctrl.value = Matrix4.identity();
    } else {
      ctrl.value = Matrix4.diagonal3Values(2.2, 2.2, 1.0);
    }
  }

  @override
  void dispose() {
    _pageCtrl.dispose();
    for (final c in _zoomCtrls.values) {
      c.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.transparent,
      body: SafeArea(
        child: Stack(
          children: [
            // Swipeable & Zoomable Images
            PageView.builder(
              controller: _pageCtrl,
              itemCount: widget.images.length,
              onPageChanged: (i) {
                setState(() => _currentIndex = i);
                widget.onIndexChanged?.call(i);
              },
              itemBuilder: (_, i) {
                final zoomCtrl = _zoomCtrlFor(i);
                return GestureDetector(
                  onDoubleTap: () => _toggleZoom(i),
                  child: InteractiveViewer(
                    transformationController: zoomCtrl,
                    minScale: 1.0,
                    maxScale: 4.0,
                    child: Center(
                      child: Image.network(
                        widget.images[i],
                        fit: BoxFit.contain,
                        errorBuilder: (_, _, _) => const Icon(
                          Icons.image_not_supported_outlined,
                          color: Colors.white54,
                          size: 48,
                        ),
                      ),
                    ),
                  ),
                );
              },
            ),

            // Top Bar: Counter + Close
            Positioned(
              top: 12,
              left: 16,
              right: 16,
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.14),
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Text(
                      '${_currentIndex + 1} / ${widget.images.length}',
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  IconButton(
                    onPressed: () => Navigator.pop(context),
                    style: IconButton.styleFrom(
                      backgroundColor: Colors.white.withValues(alpha: 0.14),
                      foregroundColor: Colors.white,
                    ),
                    icon: const Icon(Icons.close_rounded, size: 22),
                  ),
                ],
              ),
            ),

            // Bottom Thumbnail Strip
            if (widget.images.length > 1)
              Positioned(
                bottom: 18,
                left: 0,
                right: 0,
                child: SizedBox(
                  height: 60,
                  child: Center(
                    child: ListView.separated(
                      shrinkWrap: true,
                      scrollDirection: Axis.horizontal,
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      itemCount: widget.images.length,
                      separatorBuilder: (_, _) => const SizedBox(width: 8),
                      itemBuilder: (_, i) {
                        final active = i == _currentIndex;
                        return GestureDetector(
                          onTap: () {
                            _pageCtrl.animateToPage(
                              i,
                              duration: const Duration(milliseconds: 220),
                              curve: Curves.easeOut,
                            );
                          },
                          child: Container(
                            width: 54,
                            height: 54,
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(10),
                              border: Border.all(
                                color: active ? Colors.white : Colors.white24,
                                width: active ? 2 : 1,
                              ),
                            ),
                            clipBehavior: Clip.antiAlias,
                            child: Image.network(
                              widget.images[i],
                              fit: BoxFit.cover,
                            ),
                          ),
                        );
                      },
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
