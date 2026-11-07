export const initialCategories = [
  {
    _id: 'cat_clothing',
    name: 'Clothing',
    subcategories: ['T-Shirts', 'Shirts', 'Jeans', 'Pants', 'Jackets', 'Hoodies'],
    createdAt: new Date().toISOString()
  },
  {
    _id: 'cat_footwear',
    name: 'Footwear',
    subcategories: ['Sneakers', 'Boots', 'Loafers', 'Sandals'],
    createdAt: new Date().toISOString()
  },
  {
    _id: 'cat_accessories',
    name: 'Accessories',
    subcategories: ['Watches', 'Bags', 'Belts', 'Sunglasses', 'Hats'],
    createdAt: new Date().toISOString()
  },
  {
    _id: 'cat_sportswear',
    name: 'Sportswear',
    subcategories: ['Gym Wear', 'Running Shorts', 'Tracksuits'],
    createdAt: new Date().toISOString()
  }
];

export const initialProducts = [
  {
    _id: 'prod_1',
    name: 'Minimalist Heavyweight Cotton Tee',
    description: 'Crafted from 100% organic heavyweight cotton for ultimate durability, breathability, and an effortless relaxed silhouette.',
    images: [
      'https://images.unsplash.com/photo-1521572267360-ee0c2909d518?auto=format&fit=crop&q=80&w=1000',
      'https://images.unsplash.com/photo-1583743814966-8936f5b7be1a?auto=format&fit=crop&q=80&w=1000'
    ],
    category: 'Clothing',
    subCategory: 'T-Shirts',
    price: 35,
    discount: 10,
    stock: 45,
    sizes: ['S', 'M', 'L', 'XL'],
    colors: ['Black', 'White', 'Gray'],
    colorVariants: [
      {
        color: 'Black',
        image: 'https://images.unsplash.com/photo-1521572267360-ee0c2909d518?auto=format&fit=crop&q=80&w=1000',
        images: ['https://images.unsplash.com/photo-1521572267360-ee0c2909d518?auto=format&fit=crop&q=80&w=1000'],
        sizeVariants: [
          { size: 'S', stock: 10, price: 35 },
          { size: 'M', stock: 15, price: 35 },
          { size: 'L', stock: 10, price: 35 },
          { size: 'XL', stock: 5, price: 35 }
        ]
      },
      {
        color: 'White',
        image: 'https://images.unsplash.com/photo-1583743814966-8936f5b7be1a?auto=format&fit=crop&q=80&w=1000',
        images: ['https://images.unsplash.com/photo-1583743814966-8936f5b7be1a?auto=format&fit=crop&q=80&w=1000'],
        sizeVariants: [
          { size: 'S', stock: 5, price: 35 },
          { size: 'M', stock: 8, price: 35 },
          { size: 'L', stock: 6, price: 35 }
        ]
      }
    ],
    rating: 4.8,
    numReviews: 24,
    likes: 89,
    isPublished: true,
    cartCount: 12,
    wishlistCount: 34,
    salesCount: 142,
    reviews: [
      {
        _id: 'rev_1',
        name: 'Vannak Kem',
        rating: 5,
        comment: 'Top tier cotton weight. Holds its boxy fit perfectly even after dozens of washes.',
        createdAt: new Date(Date.now() - 86400000 * 2).toISOString()
      },
      {
        _id: 'rev_2',
        name: 'Sreynet Ly',
        rating: 4.5,
        comment: 'Very comfortable and modern street style. Recommended!',
        createdAt: new Date(Date.now() - 86400000 * 5).toISOString()
      }
    ],
    createdAt: new Date(Date.now() - 86400000 * 10).toISOString()
  },
  {
    _id: 'prod_2',
    name: 'Oversized Streetwear Fleece Hoodie',
    description: 'Ultra-soft brushed fleece interior paired with a structured dual-layer hood. The defining essential for cool evenings and elevated casual layering.',
    images: [
      'https://images.unsplash.com/photo-1556905055-8f358a7a47b2?auto=format&fit=crop&q=80&w=1000',
      'https://images.unsplash.com/photo-1509967419530-da38b4704bc6?auto=format&fit=crop&q=80&w=1000'
    ],
    category: 'Clothing',
    subCategory: 'Hoodies',
    price: 65,
    discount: 15,
    stock: 28,
    sizes: ['M', 'L', 'XL'],
    colors: ['Beige', 'Black'],
    colorVariants: [
      {
        color: 'Beige',
        image: 'https://images.unsplash.com/photo-1556905055-8f358a7a47b2?auto=format&fit=crop&q=80&w=1000',
        images: ['https://images.unsplash.com/photo-1556905055-8f358a7a47b2?auto=format&fit=crop&q=80&w=1000'],
        sizeVariants: [
          { size: 'M', stock: 8, price: 65 },
          { size: 'L', stock: 12, price: 65 },
          { size: 'XL', stock: 8, price: 65 }
        ]
      }
    ],
    rating: 4.9,
    numReviews: 41,
    likes: 126,
    isPublished: true,
    cartCount: 19,
    wishlistCount: 78,
    salesCount: 215,
    reviews: [
      {
        _id: 'rev_3',
        name: 'Bona Keo',
        rating: 5,
        comment: 'So cozy! Best hoodie in my closet by far.',
        createdAt: new Date(Date.now() - 86400000 * 3).toISOString()
      }
    ],
    createdAt: new Date(Date.now() - 86400000 * 12).toISOString()
  },
  {
    _id: 'prod_3',
    name: 'Urban Velocity Leather Sneakers',
    description: 'Clean Scandinavian low-top profile crafted with full-grain calfskin leather, vulcanized natural rubber sole, and ergonomic memory foam insole.',
    images: [
      'https://images.unsplash.com/photo-1549298916-b41d501d3772?auto=format&fit=crop&q=80&w=1000',
      'https://images.unsplash.com/photo-1560769629-975ec94e6a86?auto=format&fit=crop&q=80&w=1000'
    ],
    category: 'Footwear',
    subCategory: 'Sneakers',
    price: 110,
    discount: 0,
    stock: 20,
    sizes: ['40', '41', '42', '43', '44'],
    colors: ['White', 'Navy'],
    colorVariants: [
      {
        color: 'White',
        image: 'https://images.unsplash.com/photo-1549298916-b41d501d3772?auto=format&fit=crop&q=80&w=1000',
        images: ['https://images.unsplash.com/photo-1549298916-b41d501d3772?auto=format&fit=crop&q=80&w=1000'],
        sizeVariants: [
          { size: '40', stock: 4, price: 110 },
          { size: '41', stock: 6, price: 110 },
          { size: '42', stock: 5, price: 110 },
          { size: '43', stock: 5, price: 110 }
        ]
      }
    ],
    rating: 4.7,
    numReviews: 18,
    likes: 95,
    isPublished: true,
    cartCount: 8,
    wishlistCount: 42,
    salesCount: 88,
    reviews: [
      {
        _id: 'rev_4',
        name: 'Rithy Seng',
        rating: 5,
        comment: 'Looks super sleek with both jeans and trousers.',
        createdAt: new Date(Date.now() - 86400000 * 4).toISOString()
      }
    ],
    createdAt: new Date(Date.now() - 86400000 * 15).toISOString()
  },
  {
    _id: 'prod_4',
    name: 'Tailored Wool Blend Overcoat',
    description: 'Timeless single-breasted architectural trench coat. Features notched lapels, horn buttons, deep interior passport pockets, and satin lining.',
    images: [
      'https://images.unsplash.com/photo-1544441893-675973e31985?auto=format&fit=crop&q=80&w=1000',
      'https://images.unsplash.com/photo-1539533018447-63fcce2678e3?auto=format&fit=crop&q=80&w=1000'
    ],
    category: 'Clothing',
    subCategory: 'Jackets',
    price: 180,
    discount: 20,
    stock: 14,
    sizes: ['M', 'L', 'XL'],
    colors: ['Camel', 'Charcoal'],
    colorVariants: [
      {
        color: 'Camel',
        image: 'https://images.unsplash.com/photo-1544441893-675973e31985?auto=format&fit=crop&q=80&w=1000',
        images: ['https://images.unsplash.com/photo-1544441893-675973e31985?auto=format&fit=crop&q=80&w=1000'],
        sizeVariants: [
          { size: 'M', stock: 4, price: 180 },
          { size: 'L', stock: 6, price: 180 },
          { size: 'XL', stock: 4, price: 180 }
        ]
      }
    ],
    rating: 5.0,
    numReviews: 12,
    likes: 110,
    isPublished: true,
    cartCount: 5,
    wishlistCount: 65,
    salesCount: 62,
    reviews: [],
    createdAt: new Date(Date.now() - 86400000 * 8).toISOString()
  },
  {
    _id: 'prod_5',
    name: 'Matte Titanium Chrono Watch',
    description: 'Aerospace-grade matte titanium casing housing a Japanese quartz precision movement, sapphire crystal dome, and genuine Italian leather strap.',
    images: [
      'https://images.unsplash.com/photo-1524805444758-089113d48a6d?auto=format&fit=crop&q=80&w=1000',
      'https://images.unsplash.com/photo-1522335789203-aabd1fc54bc9?auto=format&fit=crop&q=80&w=1000'
    ],
    category: 'Accessories',
    subCategory: 'Watches',
    price: 145,
    discount: 0,
    stock: 15,
    sizes: ['Free Size'],
    colors: ['Black', 'Silver'],
    colorVariants: [
      {
        color: 'Black',
        image: 'https://images.unsplash.com/photo-1524805444758-089113d48a6d?auto=format&fit=crop&q=80&w=1000',
        images: ['https://images.unsplash.com/photo-1524805444758-089113d48a6d?auto=format&fit=crop&q=80&w=1000'],
        sizeVariants: [
          { size: 'Free Size', stock: 15, price: 145 }
        ]
      }
    ],
    rating: 4.9,
    numReviews: 19,
    likes: 140,
    isPublished: true,
    cartCount: 9,
    wishlistCount: 88,
    salesCount: 97,
    reviews: [],
    createdAt: new Date(Date.now() - 86400000 * 20).toISOString()
  },
  {
    _id: 'prod_6',
    name: 'Everyday Waterproof Tech Backpack',
    description: 'Crafted with weatherproof Cordura fabric, dedicated 16-inch padded laptop sleeve, quick-access card slots, and waterproof YKK zippers.',
    images: [
      'https://images.unsplash.com/photo-1553062407-98eeb64c6a62?auto=format&fit=crop&q=80&w=1000'
    ],
    category: 'Accessories',
    subCategory: 'Bags',
    price: 85,
    discount: 5,
    stock: 30,
    sizes: ['Free Size'],
    colors: ['Black'],
    colorVariants: [
      {
        color: 'Black',
        image: 'https://images.unsplash.com/photo-1553062407-98eeb64c6a62?auto=format&fit=crop&q=80&w=1000',
        images: ['https://images.unsplash.com/photo-1553062407-98eeb64c6a62?auto=format&fit=crop&q=80&w=1000'],
        sizeVariants: [
          { size: 'Free Size', stock: 30, price: 85 }
        ]
      }
    ],
    rating: 4.8,
    numReviews: 29,
    likes: 73,
    isPublished: true,
    cartCount: 14,
    wishlistCount: 52,
    salesCount: 130,
    reviews: [],
    createdAt: new Date(Date.now() - 86400000 * 18).toISOString()
  }
];

export const initialShippingMethods = [
  {
    _id: 'ship_1',
    name: 'Vireak Buntham Express',
    description: 'Fast nationwide province & capital delivery',
    price: 1.5,
    estimatedDays: '1 - 2 Days',
    isActive: true,
    icon: '🚚'
  },
  {
    _id: 'ship_2',
    name: 'J&T Express Cambodia',
    description: 'Door-to-door courier service with SMS tracking',
    price: 2.0,
    estimatedDays: '1 - 2 Days',
    isActive: true,
    icon: '📦'
  },
  {
    _id: 'ship_3',
    name: 'Phnom Penh Same-Day Delivery',
    description: 'Direct courier delivery within 2 to 4 hours in Phnom Penh',
    price: 3.5,
    estimatedDays: 'Same Day (2-4 hrs)',
    isActive: true,
    icon: '⚡'
  }
];

export const initialUsers = [
  {
    _id: 'user_admin',
    fullName: 'Admin Next-Gen',
    email: 'admin@nextgen.com',
    role: 'admin',
    phone: '+855 12 345 678',
    address: 'Building A, St. 2004, Phnom Penh',
    location: 'Phnom Penh, Cambodia',
    telegramUsername: '@nextgen_admin',
    image: 'https://images.unsplash.com/photo-1534528741775-53994a69daeb?auto=format&fit=crop&q=80&w=250',
    isBlocked: false,
    token: 'mock-jwt-token-admin',
    wishlist: ['prod_1', 'prod_5'],
    createdAt: new Date(Date.now() - 86400000 * 90).toISOString()
  },
  {
    _id: 'user_demo',
    fullName: 'Sokha Chan',
    email: 'user@nextgen.com',
    role: 'user',
    phone: '+855 98 765 432',
    address: 'Street 271, Boeng Tumpun, Phnom Penh',
    location: 'Phnom Penh',
    telegramUsername: '@sokhachan',
    image: 'https://images.unsplash.com/photo-1539571696357-5a69c17a67c6?auto=format&fit=crop&q=80&w=250',
    isBlocked: false,
    token: 'mock-jwt-token-user',
    wishlist: ['prod_2', 'prod_3'],
    createdAt: new Date(Date.now() - 86400000 * 40).toISOString()
  },
  {
    _id: 'user_3',
    fullName: 'David Miller',
    email: 'david.miller@example.com',
    role: 'user',
    phone: '+855 87 111 222',
    address: 'BKK1, Khan Boeng Keng Kang, Phnom Penh',
    location: 'Phnom Penh',
    telegramUsername: '@davidm',
    image: 'https://images.unsplash.com/photo-1507003211169-0a1dd7228f2d?auto=format&fit=crop&q=80&w=250',
    isBlocked: false,
    token: 'mock-jwt-token-david',
    wishlist: [],
    createdAt: new Date(Date.now() - 86400000 * 20).toISOString()
  }
];

export const initialOrders = [
  {
    _id: 'order_101',
    user: 'user_demo',
    orderItems: [
      {
        product: 'prod_1',
        name: 'Minimalist Heavyweight Cotton Tee',
        qty: 2,
        price: 31.5,
        size: 'L',
        color: 'Black',
        image: 'https://images.unsplash.com/photo-1521572267360-ee0c2909d518?auto=format&fit=crop&q=80&w=400'
      },
      {
        product: 'prod_6',
        name: 'Everyday Waterproof Tech Backpack',
        qty: 1,
        price: 80.75,
        size: 'Free Size',
        color: 'Black',
        image: 'https://images.unsplash.com/photo-1553062407-98eeb64c6a62?auto=format&fit=crop&q=80&w=400'
      }
    ],
    shippingAddress: {
      fullName: 'Sokha Chan',
      phone: '+855 98 765 432',
      address: 'Street 271, Boeng Tumpun, Phnom Penh',
      location: 'Phnom Penh',
      telegramUsername: '@sokhachan'
    },
    paymentMethod: 'Bakong KHQR',
    deliveryCompany: 'Vireak Buntham Express',
    shippingPrice: 1.5,
    totalPrice: 145.25,
    isPaid: true,
    paidAt: new Date(Date.now() - 86400000 * 2).toISOString(),
    isDelivered: true,
    deliveredAt: new Date(Date.now() - 86400000 * 1).toISOString(),
    createdAt: new Date(Date.now() - 86400000 * 2).toISOString()
  },
  {
    _id: 'order_102',
    user: 'user_demo',
    orderItems: [
      {
        product: 'prod_2',
        name: 'Oversized Streetwear Fleece Hoodie',
        qty: 1,
        price: 55.25,
        size: 'XL',
        color: 'Beige',
        image: 'https://images.unsplash.com/photo-1556905055-8f358a7a47b2?auto=format&fit=crop&q=80&w=400'
      }
    ],
    shippingAddress: {
      fullName: 'Sokha Chan',
      phone: '+855 98 765 432',
      address: 'Street 271, Boeng Tumpun, Phnom Penh',
      location: 'Phnom Penh',
      telegramUsername: '@sokhachan'
    },
    paymentMethod: 'Bakong KHQR',
    deliveryCompany: 'J&T Express Cambodia',
    shippingPrice: 2.0,
    totalPrice: 57.25,
    isPaid: true,
    paidAt: new Date(Date.now() - 3600000 * 4).toISOString(),
    isDelivered: false,
    deliveredAt: null,
    createdAt: new Date(Date.now() - 3600000 * 5).toISOString()
  },
  {
    _id: 'order_103',
    user: 'user_3',
    orderItems: [
      {
        product: 'prod_5',
        name: 'Matte Titanium Chrono Watch',
        qty: 1,
        price: 145.0,
        size: 'Free Size',
        color: 'Black',
        image: 'https://images.unsplash.com/photo-1524805444758-089113d48a6d?auto=format&fit=crop&q=80&w=400'
      }
    ],
    shippingAddress: {
      fullName: 'David Miller',
      phone: '+855 87 111 222',
      address: 'BKK1, Khan Boeng Keng Kang, Phnom Penh',
      location: 'Phnom Penh',
      telegramUsername: '@davidm'
    },
    paymentMethod: 'Bakong KHQR',
    deliveryCompany: 'Phnom Penh Same-Day Delivery',
    shippingPrice: 3.5,
    totalPrice: 148.5,
    isPaid: false,
    paidAt: null,
    isDelivered: false,
    deliveredAt: null,
    createdAt: new Date(Date.now() - 3600000 * 1).toISOString()
  }
];

export const initialSystemConfig = {
  homeSlider: [
    {
      image: 'https://images.unsplash.com/photo-1523381210434-271e8be1f52b?auto=format&fit=crop&q=80&w=2070',
      title: 'Redefine Your',
      highlight: 'Style With Us',
      description: 'Discover premium quality clothing for men and women. Designed for comfort, tailored for perfection.'
    },
    {
      image: 'https://images.unsplash.com/photo-1483985988355-763728e1935b?auto=format&fit=crop&q=80&w=2070',
      title: 'Autumn Collection',
      highlight: 'New Arrivals',
      description: 'Embrace the season with our latest exclusive designs. Stay warm, look cool.'
    },
    {
      image: 'https://images.unsplash.com/photo-1441984904996-e0b6ba687e04?auto=format&fit=crop&q=80&w=2070',
      title: 'Elevate Everyday',
      highlight: 'Essentials',
      description: 'Shop our curated collection of timeless wardrobe staples.'
    }
  ],
  featuredProductCount: 4,
  featuredProducts: ['prod_1', 'prod_2', 'prod_3', 'prod_5'],
  aboutShop: {
    title: 'About Our Shop',
    description: 'Next-Gen was born out of a desire to create clothing that looks good and feels incredible. We use sustainable materials and ethical manufacturing to bring you the best in modern fashion.',
    image: 'https://images.unsplash.com/photo-1556905055-8f358a7a47b2?auto=format&fit=crop&q=80&w=2070'
  },
  aboutPage: {
    heroTitle: 'About Next-Gen',
    heroDescription: 'We believe that style is a way to say who you are without having to speak. Our mission is to provide premium, accessible fashion for both men and women, tailored for perfection.',
    heroImage: 'https://images.unsplash.com/photo-1441986300917-64674bd600d8?auto=format&fit=crop&q=80&w=2000',
    valuesTitle: 'Why Shop With Us?',
    valuesDescription: 'We are dedicated to providing the best shopping experience possible, focusing on quality, sustainability, and outstanding customer service.',
    values: [
      { icon: 'Truck', title: 'Fast Delivery', description: 'Partnered with Vireak Buntham and J&T Express for rapid nationwide delivery.' },
      { icon: 'ShieldCheck', title: 'Secure Payments', description: '100% secure payments using Bakong KHQR, the national standard.' },
      { icon: 'RotateCcw', title: 'Easy Returns', description: 'Not happy? Return your items within 30 days for a full refund.' },
      { icon: 'HeartHandshake', title: 'Quality Support', description: 'Our team is available 24/7 to help you with any questions or issues.' }
    ]
  },
  announcementBanner: '🔥 Special Offer: Free Nationwide Delivery on orders over $100!'
};

export const initialNotifications = [
  {
    _id: 'notif_1',
    user: 'user_admin',
    type: 'order',
    title: 'New Order Received',
    message: 'Order #order_102 for $57.25 has been placed by Sokha Chan.',
    isRead: false,
    createdAt: new Date(Date.now() - 3600000 * 5).toISOString()
  },
  {
    _id: 'notif_2',
    user: 'user_admin',
    type: 'system',
    title: 'Inventory Alert',
    message: 'Matte Titanium Chrono Watch has 15 items remaining in stock.',
    isRead: false,
    createdAt: new Date(Date.now() - 86400000 * 1).toISOString()
  },
  {
    _id: 'notif_3',
    user: 'user_demo',
    type: 'order',
    title: 'Order Delivered',
    message: 'Your order #order_101 has been safely delivered!',
    isRead: true,
    createdAt: new Date(Date.now() - 86400000 * 1).toISOString()
  }
];
