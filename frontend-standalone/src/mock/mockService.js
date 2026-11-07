import {
  initialCategories,
  initialProducts,
  initialShippingMethods,
  initialUsers,
  initialOrders,
  initialSystemConfig,
  initialNotifications
} from './initialData';

const STORAGE_KEYS = {
  INITIALIZED: 'nextgen_mock_initialized',
  PRODUCTS: 'nextgen_mock_products',
  CATEGORIES: 'nextgen_mock_categories',
  SHIPPING: 'nextgen_mock_shipping',
  USERS: 'nextgen_mock_users',
  ORDERS: 'nextgen_mock_orders',
  SYSTEM_CONFIG: 'nextgen_mock_systemConfig',
  NOTIFICATIONS: 'nextgen_mock_notifications'
};

export function initMockDatabase(forceReset = false) {
  if (typeof window === 'undefined') return;

  const initialized = localStorage.getItem(STORAGE_KEYS.INITIALIZED);
  if (!initialized || forceReset) {
    localStorage.setItem(STORAGE_KEYS.PRODUCTS, JSON.stringify(initialProducts));
    localStorage.setItem(STORAGE_KEYS.CATEGORIES, JSON.stringify(initialCategories));
    localStorage.setItem(STORAGE_KEYS.SHIPPING, JSON.stringify(initialShippingMethods));
    localStorage.setItem(STORAGE_KEYS.USERS, JSON.stringify(initialUsers));
    localStorage.setItem(STORAGE_KEYS.ORDERS, JSON.stringify(initialOrders));
    localStorage.setItem(STORAGE_KEYS.SYSTEM_CONFIG, JSON.stringify(initialSystemConfig));
    localStorage.setItem(STORAGE_KEYS.NOTIFICATIONS, JSON.stringify(initialNotifications));
    localStorage.setItem(STORAGE_KEYS.INITIALIZED, 'true');
    console.log('[Mock DB] Initialized mock database with demo data.');
  }
}

// Ensure database is initialized immediately
initMockDatabase();

// ── Storage Helpers ────────────────────────────────────────────────────────
function getItem(key, fallback = []) {
  try {
    const raw = localStorage.getItem(key);
    return raw ? JSON.parse(raw) : fallback;
  } catch (e) {
    console.error('Failed reading from localStorage', e);
    return fallback;
  }
}

function setItem(key, value) {
  try {
    localStorage.setItem(key, JSON.stringify(value));
  } catch (e) {
    console.error('Failed writing to localStorage', e);
  }
}

// ── SSE Mock Dispatcher ───────────────────────────────────────────────────
function dispatchMockEvent(eventName, data) {
  if (typeof window !== 'undefined') {
    window.dispatchEvent(new CustomEvent(eventName, { detail: data }));
  }
}

// ── Demo Bakong KHQR image generator ───────────────────────────────────────
function generateDemoQrCode(amount, orderId) {
  // SVG embedded QR-like placeholder that renders sharp in high quality
  const svg = `<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 300 300" width="300" height="300">
    <rect width="300" height="300" fill="#ffffff" rx="16"/>
    <!-- Red Bakong header bar -->
    <rect x="20" y="20" width="260" height="50" rx="8" fill="#e11d48"/>
    <text x="150" y="52" fill="#ffffff" font-family="system-ui, sans-serif" font-weight="bold" font-size="20" text-anchor="middle">BAKONG KHQR</text>
    <!-- Frame markers -->
    <rect x="35" y="85" width="60" height="60" rx="6" fill="#0f172a"/>
    <rect x="47" y="97" width="36" height="36" rx="4" fill="#ffffff"/>
    <rect x="55" y="105" width="20" height="20" rx="2" fill="#0f172a"/>
    <rect x="205" y="85" width="60" height="60" rx="6" fill="#0f172a"/>
    <rect x="217" y="97" width="36" height="36" rx="4" fill="#ffffff"/>
    <rect x="225" y="105" width="20" height="20" rx="2" fill="#0f172a"/>
    <rect x="35" y="205" width="60" height="60" rx="6" fill="#0f172a"/>
    <rect x="47" y="217" width="36" height="36" rx="4" fill="#ffffff"/>
    <rect x="55" y="225" width="20" height="20" rx="2" fill="#0f172a"/>
    <!-- Center matrix pattern -->
    <g fill="#0f172a">
      <rect x="110" y="90" width="16" height="16" rx="2"/>
      <rect x="135" y="90" width="16" height="16" rx="2"/>
      <rect x="160" y="90" width="16" height="16" rx="2"/>
      <rect x="180" y="100" width="16" height="16" rx="2"/>
      <rect x="110" y="120" width="20" height="16" rx="2"/>
      <rect x="140" y="125" width="20" height="20" rx="4" fill="#e11d48"/>
      <rect x="170" y="120" width="16" height="16" rx="2"/>
      <rect x="110" y="150" width="16" height="16" rx="2"/>
      <rect x="135" y="155" width="30" height="16" rx="2"/>
      <rect x="175" y="150" width="16" height="16" rx="2"/>
      <rect x="110" y="180" width="24" height="16" rx="2"/>
      <rect x="145" y="180" width="20" height="16" rx="2"/>
      <rect x="175" y="180" width="20" height="16" rx="2"/>
      <rect x="110" y="210" width="16" height="16" rx="2"/>
      <rect x="135" y="210" width="20" height="16" rx="2"/>
      <rect x="165" y="210" width="16" height="16" rx="2"/>
      <rect x="200" y="160" width="16" height="16" rx="2"/>
      <rect x="230" y="160" width="16" height="16" rx="2"/>
      <rect x="210" y="190" width="36" height="16" rx="2"/>
      <rect x="205" y="220" width="16" height="16" rx="2"/>
      <rect x="235" y="220" width="16" height="16" rx="2"/>
    </g>
    <!-- Amount footer -->
    <rect x="20" y="270" width="260" height="24" rx="4" fill="#f1f5f9"/>
    <text x="150" y="286" fill="#475569" font-family="system-ui, sans-serif" font-weight="600" font-size="12" text-anchor="middle">Scan with any Banking App ($${amount.toFixed(2)})</text>
  </svg>`;
  return `data:image/svg+xml;utf8,${encodeURIComponent(svg)}`;
}

// ── Mock Services ─────────────────────────────────────────────────────────
export const mockService = {
  // PRODUCTS
  getProducts() {
    return getItem(STORAGE_KEYS.PRODUCTS, initialProducts);
  },
  getProductById(id) {
    const list = this.getProducts();
    const found = list.find(p => p._id === id);
    if (!found) throw new Error('Product not found');
    return found;
  },
  createProduct(data) {
    const list = this.getProducts();
    const newProduct = {
      _id: 'prod_' + Date.now(),
      rating: 5.0,
      numReviews: 0,
      likes: 0,
      cartCount: 0,
      wishlistCount: 0,
      salesCount: 0,
      reviews: [],
      isPublished: true,
      createdAt: new Date().toISOString(),
      ...data
    };
    list.unshift(newProduct);
    setItem(STORAGE_KEYS.PRODUCTS, list);
    dispatchMockEvent('system:product_updated', newProduct);
    return newProduct;
  },
  updateProduct(id, data) {
    const list = this.getProducts();
    const idx = list.findIndex(p => p._id === id);
    if (idx === -1) throw new Error('Product not found');
    list[idx] = { ...list[idx], ...data, updatedAt: new Date().toISOString() };
    setItem(STORAGE_KEYS.PRODUCTS, list);
    dispatchMockEvent('system:product_updated', list[idx]);
    return list[idx];
  },
  deleteProduct(id) {
    let list = this.getProducts();
    list = list.filter(p => p._id !== id);
    setItem(STORAGE_KEYS.PRODUCTS, list);
    dispatchMockEvent('system:product_updated', { _id: id, deleted: true });
    return { message: 'Product deleted successfully' };
  },
  addReview(productId, reviewData, currentUser) {
    const list = this.getProducts();
    const prod = list.find(p => p._id === productId);
    if (!prod) throw new Error('Product not found');
    if (!prod.reviews) prod.reviews = [];
    const newReview = {
      _id: 'rev_' + Date.now(),
      name: currentUser?.fullName || reviewData.name || 'Anonymous Customer',
      rating: Number(reviewData.rating) || 5,
      comment: reviewData.comment || '',
      createdAt: new Date().toISOString()
    };
    prod.reviews.unshift(newReview);
    prod.numReviews = prod.reviews.length;
    prod.rating = +(prod.reviews.reduce((sum, r) => sum + r.rating, 0) / prod.numReviews).toFixed(1);
    setItem(STORAGE_KEYS.PRODUCTS, list);
    return { message: 'Review added', product: prod };
  },
  trackCart(productId, delta) {
    const list = this.getProducts();
    const prod = list.find(p => p._id === productId);
    if (prod) {
      prod.cartCount = Math.max(0, (prod.cartCount || 0) + Number(delta || 1));
      setItem(STORAGE_KEYS.PRODUCTS, list);
    }
    return { success: true };
  },
  untrackCart(productId, qty) {
    const list = this.getProducts();
    const prod = list.find(p => p._id === productId);
    if (prod) {
      prod.cartCount = Math.max(0, (prod.cartCount || 0) - Number(qty || 1));
      setItem(STORAGE_KEYS.PRODUCTS, list);
    }
    return { success: true };
  },
  getProductAnalyticsDetails(id) {
    const prods = this.getProducts();
    const prod = prods.find(p => p._id === id);
    const users = this.getUsers();
    const orders = this.getOrders();

    // 1. Cart users
    let cartUsers = [];
    if (prod && Array.isArray(prod.cartUsers) && prod.cartUsers.length > 0) {
      cartUsers = prod.cartUsers.map(cu => {
        const u = typeof cu.user === 'string' ? users.find(x => x._id === cu.user) : cu.user;
        return {
          user: u || { fullName: 'Demo Customer', email: 'user@nextgen.com', image: 'https://images.unsplash.com/photo-1535713875002-d1d0cf377fde?auto=format&fit=crop&q=80&w=250' },
          count: cu.count || 1
        };
      });
    } else if (prod && prod.cartCount > 0) {
      const demoUser = users.find(u => u.role !== 'admin') || users[0];
      cartUsers = [{ user: demoUser, count: prod.cartCount }];
    }

    // 2. Wishlist users
    const wishlistUsers = users.filter(u => Array.isArray(u.wishlist) && u.wishlist.includes(id)).map(u => ({
      _id: u._id,
      fullName: u.fullName,
      email: u.email,
      image: u.image
    }));

    // 3. Bought users
    const boughtMap = new Map();
    orders.forEach(order => {
      const hasItem = (order.orderItems || []).some(item => item.product === id || item._id === id);
      if (hasItem) {
        const u = users.find(x => x._id === order.user) || {
          _id: order.user || 'user_' + order._id,
          fullName: order.shippingAddress?.fullName || 'Customer',
          email: 'customer@nextgen.com',
          image: 'https://images.unsplash.com/photo-1535713875002-d1d0cf377fde?auto=format&fit=crop&q=80&w=250'
        };
        boughtMap.set(String(u._id), u);
      }
    });

    return {
      cartUsers,
      wishlistUsers,
      boughtUsers: Array.from(boughtMap.values())
    };
  },

  // CATEGORIES
  getCategories() {
    return getItem(STORAGE_KEYS.CATEGORIES, initialCategories);
  },
  createCategory(data) {
    const list = this.getCategories();
    const newCat = {
      _id: 'cat_' + Date.now(),
      name: data.name,
      subcategories: data.subcategories || [],
      createdAt: new Date().toISOString()
    };
    list.push(newCat);
    setItem(STORAGE_KEYS.CATEGORIES, list);
    dispatchMockEvent('system:category_updated', newCat);
    return newCat;
  },
  updateCategory(id, data) {
    const list = this.getCategories();
    const idx = list.findIndex(c => c._id === id);
    if (idx === -1) throw new Error('Category not found');
    list[idx] = { ...list[idx], ...data };
    setItem(STORAGE_KEYS.CATEGORIES, list);
    dispatchMockEvent('system:category_updated', list[idx]);
    return list[idx];
  },
  deleteCategory(id) {
    let list = this.getCategories();
    list = list.filter(c => c._id !== id);
    setItem(STORAGE_KEYS.CATEGORIES, list);
    dispatchMockEvent('system:category_updated', { _id: id, deleted: true });
    return { message: 'Category deleted successfully' };
  },

  // SHIPPING METHODS
  getShippingMethods() {
    return getItem(STORAGE_KEYS.SHIPPING, initialShippingMethods);
  },
  getActiveShippingMethods() {
    return this.getShippingMethods().filter(s => s.isActive);
  },
  createShippingMethod(data) {
    const list = this.getShippingMethods();
    const newMethod = {
      _id: 'ship_' + Date.now(),
      name: data.name,
      description: data.description || '',
      price: Number(data.price) || 0,
      estimatedDays: data.estimatedDays || '',
      isActive: data.isActive !== undefined ? data.isActive : true,
      icon: data.icon || '🚚'
    };
    list.push(newMethod);
    setItem(STORAGE_KEYS.SHIPPING, list);
    dispatchMockEvent('system:shipping_updated', newMethod);
    return newMethod;
  },
  updateShippingMethod(id, data) {
    const list = this.getShippingMethods();
    const idx = list.findIndex(s => s._id === id);
    if (idx === -1) throw new Error('Shipping method not found');
    list[idx] = { ...list[idx], ...data };
    setItem(STORAGE_KEYS.SHIPPING, list);
    dispatchMockEvent('system:shipping_updated', list[idx]);
    return list[idx];
  },
  toggleShippingMethod(id) {
    const list = this.getShippingMethods();
    const item = list.find(s => s._id === id);
    if (!item) throw new Error('Shipping method not found');
    item.isActive = !item.isActive;
    setItem(STORAGE_KEYS.SHIPPING, list);
    dispatchMockEvent('system:shipping_updated', item);
    return item;
  },
  deleteShippingMethod(id) {
    let list = this.getShippingMethods();
    list = list.filter(s => s._id !== id);
    setItem(STORAGE_KEYS.SHIPPING, list);
    dispatchMockEvent('system:shipping_updated', { _id: id, deleted: true });
    return { message: 'Shipping method deleted' };
  },

  // USERS & AUTH
  getUsers() {
    return getItem(STORAGE_KEYS.USERS, initialUsers);
  },
  login(email, password) {
    const list = this.getUsers();
    let user = list.find(u => u.email.toLowerCase() === (email || '').toLowerCase());
    if (!user) {
      // Allow demo login for any email
      user = {
        _id: 'user_' + Date.now(),
        fullName: email.split('@')[0],
        email: email,
        role: email.includes('admin') ? 'admin' : 'user',
        phone: '+855 12 000 000',
        address: 'Phnom Penh, Cambodia',
        location: 'Phnom Penh',
        telegramUsername: '@' + email.split('@')[0],
        image: 'https://images.unsplash.com/photo-1535713875002-d1d0cf377fde?auto=format&fit=crop&q=80&w=250',
        isBlocked: false,
        token: 'mock-jwt-token-' + Date.now(),
        wishlist: []
      };
      list.push(user);
      setItem(STORAGE_KEYS.USERS, list);
    }
    if (user.isBlocked) {
      throw new Error('Your account has been suspended by administration.');
    }
    return { ...user, token: user.token || 'mock-jwt-token-' + user._id };
  },
  register(fullName, email, password) {
    const list = this.getUsers();
    const existing = list.find(u => u.email.toLowerCase() === email.toLowerCase());
    if (existing) {
      return this.login(email, password);
    }
    const newUser = {
      _id: 'user_' + Date.now(),
      fullName,
      email,
      role: 'user',
      phone: '',
      address: '',
      location: '',
      telegramUsername: '',
      image: 'https://images.unsplash.com/photo-1535713875002-d1d0cf377fde?auto=format&fit=crop&q=80&w=250',
      isBlocked: false,
      token: 'mock-jwt-token-' + Date.now(),
      wishlist: []
    };
    list.push(newUser);
    setItem(STORAGE_KEYS.USERS, list);
    return newUser;
  },
  googleLogin(credential) {
    return this.login('google.user@example.com', 'google_pass');
  },
  getUserProfile(currentUser) {
    if (!currentUser) throw new Error('Not authorized');
    const list = this.getUsers();
    const user = list.find(u => u._id === currentUser._id || u.email === currentUser.email);
    return user || currentUser;
  },
  updateUserProfile(currentUser, updateData) {
    const list = this.getUsers();
    const idx = list.findIndex(u => u._id === currentUser?._id || u.email === currentUser?.email);
    if (idx === -1) throw new Error('User not found');
    list[idx] = { ...list[idx], ...updateData };
    setItem(STORAGE_KEYS.USERS, list);
    // update localStorage auth info
    localStorage.setItem('userInfo', JSON.stringify(list[idx]));
    return list[idx];
  },
  updateUser(id, data) {
    const list = this.getUsers();
    const idx = list.findIndex(u => u._id === id);
    if (idx === -1) throw new Error('User not found');
    list[idx] = { ...list[idx], ...data };
    setItem(STORAGE_KEYS.USERS, list);
    return list[idx];
  },
  toggleBlockUser(id) {
    const list = this.getUsers();
    const user = list.find(u => u._id === id);
    if (!user) throw new Error('User not found');
    user.isBlocked = !user.isBlocked;
    setItem(STORAGE_KEYS.USERS, list);
    return { _id: user._id, isBlocked: user.isBlocked };
  },
  deleteUser(id) {
    let list = this.getUsers();
    list = list.filter(u => u._id !== id);
    setItem(STORAGE_KEYS.USERS, list);
    return { message: 'User deleted' };
  },

  // WISHLIST
  getWishlist(currentUser) {
    const list = this.getUsers();
    const user = list.find(u => u._id === currentUser?._id || u.email === currentUser?.email);
    const wishlistIds = user?.wishlist || [];
    const products = this.getProducts();
    return products.filter(p => wishlistIds.includes(p._id));
  },
  addToWishlist(currentUser, productId) {
    const list = this.getUsers();
    const user = list.find(u => u._id === currentUser?._id || u.email === currentUser?.email);
    if (!user) throw new Error('Please login to manage wishlist');
    if (!user.wishlist) user.wishlist = [];
    if (!user.wishlist.includes(productId)) {
      user.wishlist.push(productId);
      setItem(STORAGE_KEYS.USERS, list);
      // increment product wishlistCount
      const prods = this.getProducts();
      const p = prods.find(item => item._id === productId);
      if (p) {
        p.wishlistCount = (p.wishlistCount || 0) + 1;
        setItem(STORAGE_KEYS.PRODUCTS, prods);
      }
    }
    return this.getWishlist(user);
  },
  removeFromWishlist(currentUser, productId) {
    const list = this.getUsers();
    const user = list.find(u => u._id === currentUser?._id || u.email === currentUser?.email);
    if (user && user.wishlist) {
      user.wishlist = user.wishlist.filter(id => id !== productId);
      setItem(STORAGE_KEYS.USERS, list);
      // decrement product wishlistCount
      const prods = this.getProducts();
      const p = prods.find(item => item._id === productId);
      if (p && p.wishlistCount > 0) {
        p.wishlistCount = p.wishlistCount - 1;
        setItem(STORAGE_KEYS.PRODUCTS, prods);
      }
    }
    return this.getWishlist(user);
  },

  // ORDERS
  getOrders() {
    return getItem(STORAGE_KEYS.ORDERS, initialOrders);
  },
  getOrderById(id) {
    const list = this.getOrders();
    const found = list.find(o => o._id === id);
    if (!found) throw new Error('Order not found');
    return found;
  },
  getMyOrders(currentUser) {
    const all = this.getOrders();
    if (!currentUser) return [];
    return all.filter(o => o.user === currentUser._id || o.shippingAddress?.fullName === currentUser.fullName);
  },
  createOrder(orderData, currentUser) {
    const list = this.getOrders();
    const newOrder = {
      _id: 'order_' + Math.floor(1000 + Math.random() * 9000),
      user: currentUser?._id || 'user_demo',
      createdAt: new Date().toISOString(),
      isPaid: false,
      isDelivered: false,
      paidAt: null,
      deliveredAt: null,
      ...orderData
    };
    list.unshift(newOrder);
    setItem(STORAGE_KEYS.ORDERS, list);

    // Create admin notification
    this.createNotification({
      type: 'order',
      title: 'New Order Received',
      message: `Order #${newOrder._id} for $${(newOrder.totalPrice || 0).toFixed(2)} placed by ${newOrder.shippingAddress?.fullName || 'Customer'}.`
    });

    dispatchMockEvent('system:order_updated', newOrder);
    return newOrder;
  },
  markOrderPaid(orderId) {
    const list = this.getOrders();
    const order = list.find(o => o._id === orderId);
    if (!order) throw new Error('Order not found');
    order.isPaid = true;
    order.paidAt = new Date().toISOString();
    setItem(STORAGE_KEYS.ORDERS, list);
    dispatchMockEvent('system:order_updated', order);
    return order;
  },
  markOrderDelivered(orderId) {
    const list = this.getOrders();
    const order = list.find(o => o._id === orderId);
    if (!order) throw new Error('Order not found');
    order.isDelivered = true;
    order.deliveredAt = new Date().toISOString();
    setItem(STORAGE_KEYS.ORDERS, list);
    dispatchMockEvent('system:order_updated', order);
    return order;
  },

  // BAKONG KHQR SIMULATION
  generateBakongQr(orderId, amount) {
    const md5 = 'bakong_demo_md5_' + Date.now();
    const qrImage = generateDemoQrCode(Number(amount) || 0, orderId);
    return { qrImage, md5 };
  },
  checkBakongPayment(orderId, md5) {
    // In mock mode, immediately mark order paid on poll check
    if (orderId) {
      try {
        this.markOrderPaid(orderId);
      } catch (e) {}
    }
    return {
      success: true,
      message: 'Bakong KHQR payment verified successfully',
      transactionId: 'TXN_' + Date.now()
    };
  },

  // SYSTEM CONFIG
  getSystemConfig() {
    return getItem(STORAGE_KEYS.SYSTEM_CONFIG, initialSystemConfig);
  },
  updateSystemConfig(config) {
    const current = this.getSystemConfig();
    const updated = { ...current, ...config };
    setItem(STORAGE_KEYS.SYSTEM_CONFIG, updated);
    return updated;
  },

  // NOTIFICATIONS
  getNotifications(currentUser) {
    const list = getItem(STORAGE_KEYS.NOTIFICATIONS, initialNotifications);
    if (!currentUser) return list;
    if (currentUser.role === 'admin') return list;
    return list.filter(n => !n.user || n.user === currentUser._id || n.user === 'user_demo');
  },
  createNotification(notifData) {
    const list = getItem(STORAGE_KEYS.NOTIFICATIONS, initialNotifications);
    const newNotif = {
      _id: 'notif_' + Date.now(),
      isRead: false,
      createdAt: new Date().toISOString(),
      ...notifData
    };
    list.unshift(newNotif);
    setItem(STORAGE_KEYS.NOTIFICATIONS, list);
    return newNotif;
  },
  markNotificationRead(id) {
    const list = getItem(STORAGE_KEYS.NOTIFICATIONS, initialNotifications);
    const notif = list.find(n => n._id === id);
    if (notif) {
      notif.isRead = true;
      setItem(STORAGE_KEYS.NOTIFICATIONS, list);
    }
    return { success: true };
  },
  markAllNotificationsRead() {
    const list = getItem(STORAGE_KEYS.NOTIFICATIONS, initialNotifications);
    list.forEach(n => { n.isRead = true; });
    setItem(STORAGE_KEYS.NOTIFICATIONS, list);
    return { success: true };
  },

  // FILE UPLOADER (resizes & compresses uploaded File into optimized Base64 Data URL)
  async handleFileUpload(formData) {
    const files = formData.getAll('images');
    if (!files || files.length === 0) {
      return { urls: [] };
    }
    const promises = files.map(file => {
      if (typeof file === 'string') return Promise.resolve(file);
      return new Promise((resolve) => {
        const reader = new FileReader();
        reader.onload = (e) => {
          const rawUrl = e.target.result;
          if (typeof window === 'undefined' || typeof Image === 'undefined') {
            resolve(rawUrl);
            return;
          }
          const img = new Image();
          img.onload = () => {
            try {
              const maxDim = 1200;
              let width = img.width;
              let height = img.height;
              if (width > maxDim || height > maxDim) {
                if (width > height) {
                  height = Math.round((height * maxDim) / width);
                  width = maxDim;
                } else {
                  width = Math.round((width * maxDim) / height);
                  height = maxDim;
                }
              }
              const canvas = document.createElement('canvas');
              canvas.width = width;
              canvas.height = height;
              const ctx = canvas.getContext('2d');
              ctx.drawImage(img, 0, 0, width, height);
              const compressed = canvas.toDataURL('image/jpeg', 0.82);
              resolve(compressed);
            } catch (err) {
              resolve(rawUrl);
            }
          };
          img.onerror = () => resolve(rawUrl);
          img.src = rawUrl;
        };
        reader.onerror = () => resolve('https://images.unsplash.com/photo-1523381210434-271e8be1f52b?auto=format&fit=crop&q=80&w=1000');
        reader.readAsDataURL(file);
      });
    });
    const urls = await Promise.all(promises);
    return { urls };
  },

  // RESET TO DEMO DATA
  resetToDemoData() {
    initMockDatabase(true);
    if (typeof window !== 'undefined') {
      window.location.reload();
    }
  }
};
