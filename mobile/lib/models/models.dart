String normalizeImageUrl(String url) {
  final trimmed = url.trim();
  if (trimmed.isEmpty) return trimmed;
  if (trimmed.contains('res.cloudinary.com') &&
      trimmed.contains('/image/upload/') &&
      !trimmed.contains('/f_')) {
    return trimmed.replaceFirst('/image/upload/', '/image/upload/f_jpg,q_auto/');
  }
  return trimmed;
}

class SizeVariant {
  final String size;
  final int stock;
  final double? price;
  final List<String> images;

  SizeVariant({
    required this.size,
    required this.stock,
    this.price,
    required this.images,
  });

  factory SizeVariant.fromJson(Map<String, dynamic> json) {
    final imgs = <String>[];
    if (json['images'] is List) {
      imgs.addAll((json['images'] as List).map((e) => normalizeImageUrl(e.toString())));
    } else if (json['image'] != null && json['image'].toString().isNotEmpty) {
      imgs.add(normalizeImageUrl(json['image'].toString()));
    }
    return SizeVariant(
      size: (json['size'] ?? '').toString(),
      stock: int.tryParse((json['stock'] ?? 0).toString()) ?? 0,
      price: json['price'] != null ? double.tryParse(json['price'].toString()) : null,
      images: imgs,
    );
  }
}

class ColorVariant {
  final String color;
  final int stock;
  final List<String> images;
  final List<SizeVariant> sizeVariants;

  ColorVariant({
    required this.color,
    required this.stock,
    required this.images,
    required this.sizeVariants,
  });

  factory ColorVariant.fromJson(Map<String, dynamic> json) {
    final imgs = <String>[];
    if (json['images'] is List) {
      imgs.addAll((json['images'] as List).map((e) => normalizeImageUrl(e.toString())));
    } else if (json['image'] != null && json['image'].toString().isNotEmpty) {
      imgs.add(normalizeImageUrl(json['image'].toString()));
    }
    final svs = <SizeVariant>[];
    if (json['sizeVariants'] is List) {
      svs.addAll(
        (json['sizeVariants'] as List)
            .whereType<Map<String, dynamic>>()
            .map(SizeVariant.fromJson),
      );
    }
    return ColorVariant(
      color: (json['color'] ?? '').toString(),
      stock: int.tryParse((json['stock'] ?? 0).toString()) ?? 0,
      images: imgs,
      sizeVariants: svs,
    );
  }
}

class ProductReview {
  final String name;
  final double rating;
  final String comment;
  final String createdAt;

  ProductReview({
    required this.name,
    required this.rating,
    required this.comment,
    required this.createdAt,
  });

  factory ProductReview.fromJson(Map<String, dynamic> json) {
    return ProductReview(
      name: (json['name'] ?? 'Customer').toString(),
      rating: double.tryParse((json['rating'] ?? 5).toString()) ?? 5,
      comment: (json['comment'] ?? '').toString(),
      createdAt: (json['createdAt'] ?? '').toString(),
    );
  }
}

class Product {
  final String id;
  final String name;
  final String description;
  final double price;
  final double discount;
  final String category;
  final String subCategory;
  final int stock;
  final double rating;
  final int numReviews;
  final bool isPublished;
  final List<String> images;
  final List<String> sizes;
  final List<String> colors;
  final List<ColorVariant> colorVariants;
  final List<ProductReview> reviews;

  Product({
    required this.id,
    required this.name,
    required this.description,
    required this.price,
    required this.discount,
    required this.category,
    required this.subCategory,
    required this.stock,
    required this.rating,
    required this.numReviews,
    required this.isPublished,
    required this.images,
    required this.sizes,
    required this.colors,
    required this.colorVariants,
    required this.reviews,
  });

  factory Product.fromJson(Map<String, dynamic> json) {
    final imgs = <String>[];
    if (json['images'] is List) {
      imgs.addAll((json['images'] as List).map((e) => normalizeImageUrl(e.toString())));
    } else if (json['image'] != null && json['image'].toString().isNotEmpty) {
      imgs.add(normalizeImageUrl(json['image'].toString()));
    }

    final cvs = <ColorVariant>[];
    if (json['colorVariants'] is List) {
      cvs.addAll(
        (json['colorVariants'] as List)
            .whereType<Map<String, dynamic>>()
            .map(ColorVariant.fromJson),
      );
    }

    final revs = <ProductReview>[];
    if (json['reviews'] is List) {
      revs.addAll(
        (json['reviews'] as List)
            .whereType<Map<String, dynamic>>()
            .map(ProductReview.fromJson),
      );
    }

    return Product(
      id: (json['_id'] ?? '').toString(),
      name: (json['name'] ?? '').toString(),
      description: (json['description'] ?? '').toString(),
      price: double.tryParse((json['price'] ?? 0).toString()) ?? 0,
      discount: double.tryParse((json['discount'] ?? 0).toString()) ?? 0,
      category: (json['category'] ?? '').toString(),
      subCategory: (json['subCategory'] ?? '').toString(),
      stock: int.tryParse((json['stock'] ?? 0).toString()) ?? 0,
      rating: double.tryParse((json['rating'] ?? 0).toString()) ?? 0,
      numReviews: int.tryParse((json['numReviews'] ?? 0).toString()) ?? 0,
      isPublished: json['isPublished'] != false,
      images: imgs,
      sizes: json['sizes'] is List ? (json['sizes'] as List).map((e) => e.toString()).toList() : [],
      colors: json['colors'] is List ? (json['colors'] as List).map((e) => e.toString()).toList() : [],
      colorVariants: cvs,
      reviews: revs,
    );
  }

  List<String> get displayColors {
    final raw = colorVariants.isNotEmpty ? colorVariants.map((v) => v.color).toList() : colors;
    return raw
        .where((c) => c.trim().isNotEmpty && c.toLowerCase() != 'default' && c.toLowerCase() != 'no color')
        .toList();
  }

  double resolvePrice({String? color, String? size}) {
    if (colorVariants.isNotEmpty) {
      ColorVariant variant = colorVariants.first;
      if (color != null && color.isNotEmpty) {
        final match = colorVariants.where((v) => v.color.toLowerCase() == color.toLowerCase());
        if (match.isNotEmpty) variant = match.first;
      }
      if (variant.sizeVariants.isNotEmpty) {
        SizeVariant? sv;
        if (size != null && size.isNotEmpty) {
          final m = variant.sizeVariants.where((s) => s.size == size);
          if (m.isNotEmpty) sv = m.first;
        }
        sv ??= variant.sizeVariants.first;
        if (sv.price != null && sv.price! > 0) return sv.price!;
        final priced = variant.sizeVariants.where((s) => (s.price ?? 0) > 0);
        if (priced.isNotEmpty) return priced.first.price!;
      }
    }
    return price;
  }

  double discountedPrice({String? color, String? size}) {
    final base = resolvePrice(color: color, size: size);
    if (discount > 0) return base * (1 - discount / 100);
    return base;
  }

  int resolveStock({String? color, String? size}) {
    if (colorVariants.isNotEmpty) {
      ColorVariant? variant;
      if (color != null && color.isNotEmpty) {
        final match = colorVariants.where((v) => v.color.toLowerCase() == color.toLowerCase());
        if (match.isNotEmpty) variant = match.first;
      }
      variant ??= colorVariants.first;

      if (variant.sizeVariants.isNotEmpty) {
        if (size != null && size.isNotEmpty) {
          final m = variant.sizeVariants.where((s) => s.size == size);
          if (m.isNotEmpty) return m.first.stock;
        }
        return variant.sizeVariants.fold<int>(0, (sum, s) => sum + s.stock);
      }
      return variant.stock;
    }
    return stock;
  }

  String resolveImage({String? color}) {
    if (color != null && color.isNotEmpty && colorVariants.isNotEmpty) {
      final match = colorVariants.where((v) => v.color.toLowerCase() == color.toLowerCase());
      if (match.isNotEmpty && match.first.images.isNotEmpty) {
        return match.first.images.first;
      }
    }
    if (images.isNotEmpty) return images.first;
    return 'https://via.placeholder.com/400';
  }
}

class CartItem {
  final String productId;
  final String name;
  final String image;
  final double price;
  int qty;
  final String? size;
  final String? color;
  final int maxStock;

  CartItem({
    required this.productId,
    required this.name,
    required this.image,
    required this.price,
    required this.qty,
    this.size,
    this.color,
    required this.maxStock,
  });

  Map<String, dynamic> toJson() => {
        'product': productId,
        'name': name,
        'image': image,
        'price': price,
        'qty': qty,
        'size': size,
        'color': color,
        'maxStock': maxStock,
      };

  factory CartItem.fromJson(Map<String, dynamic> json) => CartItem(
        productId: (json['product'] ?? '').toString(),
        name: (json['name'] ?? '').toString(),
        image: (json['image'] ?? '').toString(),
        price: double.tryParse((json['price'] ?? 0).toString()) ?? 0,
        qty: int.tryParse((json['qty'] ?? 1).toString()) ?? 1,
        size: json['size']?.toString(),
        color: json['color']?.toString(),
        maxStock: int.tryParse((json['maxStock'] ?? 99).toString()) ?? 99,
      );
}

class ShippingMethod {
  final String id;
  final String name;
  final String description;
  final double fee;
  final String estimatedDays;

  ShippingMethod({
    required this.id,
    required this.name,
    required this.description,
    required this.fee,
    required this.estimatedDays,
  });

  factory ShippingMethod.fromJson(Map<String, dynamic> json) => ShippingMethod(
        id: (json['_id'] ?? '').toString(),
        name: (json['name'] ?? '').toString(),
        description: (json['description'] ?? '').toString(),
        fee: double.tryParse((json['fee'] ?? json['price'] ?? 0).toString()) ?? 0,
        estimatedDays: (json['estimatedDays'] ?? json['deliveryTime'] ?? '').toString(),
      );
}

class HomeSlide {
  final String image;
  final String title;
  final String highlight;
  final String description;

  HomeSlide({
    required this.image,
    required this.title,
    required this.highlight,
    required this.description,
  });

  factory HomeSlide.fromJson(Map<String, dynamic> json) => HomeSlide(
        image: normalizeImageUrl((json['image'] ?? '').toString()),
        title: (json['title'] ?? '').toString(),
        highlight: (json['highlight'] ?? '').toString(),
        description: (json['description'] ?? '').toString(),
      );
}

class UserModel {
  final String id;
  final String fullName;
  final String email;
  final String phone;
  final String address;
  final String location;
  final String telegramUsername;
  final String image;
  final String role;

  UserModel({
    required this.id,
    required this.fullName,
    required this.email,
    required this.phone,
    this.address = '',
    this.location = '',
    this.telegramUsername = '',
    this.image = '',
    required this.role,
  });

  factory UserModel.fromJson(Map<String, dynamic> json) => UserModel(
        id: (json['_id'] ?? '').toString(),
        fullName: (json['fullName'] ?? json['name'] ?? '').toString(),
        email: (json['email'] ?? '').toString(),
        phone: (json['phone'] ?? '').toString(),
        address: (json['address'] ?? '').toString(),
        location: (json['location'] ?? '').toString(),
        telegramUsername:
            (json['telegramUsername'] ?? json['telegram'] ?? '').toString(),
        image: (json['image'] ?? '').toString(),
        role: (json['role'] ?? 'user').toString(),
      );
}
