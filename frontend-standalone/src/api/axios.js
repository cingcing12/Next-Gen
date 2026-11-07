import { mockService } from '../mock/mockService';

const delay = (ms = 120) => new Promise(resolve => setTimeout(resolve, ms));

function getCurrentUser() {
  try {
    const raw = localStorage.getItem('userInfo');
    return raw ? JSON.parse(raw) : null;
  } catch (e) {
    return null;
  }
}

// Clean url path (e.g. '/api/products' -> '/products', '/products?search=abc' -> '/products')
function parseUrl(rawUrl) {
  let url = rawUrl.replace(/^https?:\/\/[^\/]+/, ''); // remove domain if any
  url = url.replace(/^\/api/, '');                     // strip leading /api
  const [path, queryString] = url.split('?');
  const query = new URLSearchParams(queryString || '');
  return { path: path.replace(/\/$/, '') || '/', query };
}

async function handleMockRequest(method, rawUrl, data = null) {
  await delay(80 + Math.random() * 80); // natural micro-delay

  const { path, query } = parseUrl(rawUrl);
  const currentUser = getCurrentUser();

  console.log(`[Mock API] ${method.toUpperCase()} ${path}`, data || '');

  // ── 1. AUTH & USERS ────────────────────────────────────────────────────────
  if (path === '/users/login' && method === 'post') {
    return mockService.login(data.email, data.password);
  }
  if (path === '/users/register' && method === 'post') {
    return mockService.register(data.fullName || data.name, data.email, data.password);
  }
  if (path === '/users/google' && method === 'post') {
    return mockService.googleLogin(data.credential);
  }
  if (path === '/users/profile' && method === 'get') {
    return mockService.getUserProfile(currentUser);
  }
  if (path === '/users/profile' && method === 'put') {
    return mockService.updateUserProfile(currentUser, data);
  }
  if (path === '/users/wishlist' && method === 'get') {
    return mockService.getWishlist(currentUser);
  }
  if (path === '/users/wishlist' && method === 'post') {
    return mockService.addToWishlist(currentUser, data.productId);
  }
  if (path.startsWith('/users/wishlist/') && method === 'delete') {
    const prodId = path.split('/')[3];
    return mockService.removeFromWishlist(currentUser, prodId);
  }
  if (path.match(/^\/users\/[^\/]+\/block$/) && method === 'put') {
    const userId = path.split('/')[2];
    return mockService.toggleBlockUser(userId);
  }
  if (path.match(/^\/users\/[^\/]+$/) && method === 'put') {
    const userId = path.split('/')[2];
    return mockService.updateUser(userId, data);
  }
  if (path.match(/^\/users\/[^\/]+$/) && method === 'delete') {
    const userId = path.split('/')[2];
    return mockService.deleteUser(userId);
  }
  if (path === '/users' && method === 'get') {
    return mockService.getUsers();
  }

  // ── 2. PRODUCTS ────────────────────────────────────────────────────────────
  if (path === '/products' && method === 'get') {
    let prods = mockService.getProducts();
    const category = query.get('category');
    if (category) {
      prods = prods.filter(p => (p.category || '').toLowerCase() === category.toLowerCase());
    }
    return prods;
  }
  if (path === '/products' && method === 'post') {
    return mockService.createProduct(data);
  }
  if (path.match(/^\/products\/[^\/]+\/reviews$/) && method === 'post') {
    const prodId = path.split('/')[2];
    return mockService.addReview(prodId, data, currentUser);
  }
  if (path.match(/^\/products\/[^\/]+\/track-cart$/) && method === 'post') {
    const prodId = path.split('/')[2];
    return mockService.trackCart(prodId, data.qty);
  }
  if (path.match(/^\/products\/[^\/]+\/untrack-cart$/) && method === 'post') {
    const prodId = path.split('/')[2];
    return mockService.untrackCart(prodId, data.qty);
  }
  if (path.match(/^\/products\/[^\/]+\/analytics-details$/) && method === 'get') {
    const prodId = path.split('/')[2];
    return mockService.getProductAnalyticsDetails(prodId);
  }
  if (path.match(/^\/products\/[^\/]+$/) && method === 'get') {
    const prodId = path.split('/')[2];
    return mockService.getProductById(prodId);
  }
  if (path.match(/^\/products\/[^\/]+$/) && method === 'put') {
    const prodId = path.split('/')[2];
    return mockService.updateProduct(prodId, data);
  }
  if (path.match(/^\/products\/[^\/]+$/) && method === 'delete') {
    const prodId = path.split('/')[2];
    return mockService.deleteProduct(prodId);
  }

  // ── 3. CATEGORIES ──────────────────────────────────────────────────────────
  if (path === '/categories' && method === 'get') {
    return mockService.getCategories();
  }
  if (path === '/categories' && method === 'post') {
    return mockService.createCategory(data);
  }
  if (path.match(/^\/categories\/[^\/]+$/) && method === 'put') {
    const catId = path.split('/')[2];
    return mockService.updateCategory(catId, data);
  }
  if (path.match(/^\/categories\/[^\/]+$/) && method === 'delete') {
    const catId = path.split('/')[2];
    return mockService.deleteCategory(catId);
  }

  // ── 4. SHIPPING ────────────────────────────────────────────────────────────
  if (path === '/shipping' && method === 'get') {
    return mockService.getShippingMethods();
  }
  if (path === '/shipping/active' && method === 'get') {
    return mockService.getActiveShippingMethods();
  }
  if (path === '/shipping' && method === 'post') {
    return mockService.createShippingMethod(data);
  }
  if (path.match(/^\/shipping\/[^\/]+\/toggle$/) && method === 'patch') {
    const shipId = path.split('/')[2];
    return mockService.toggleShippingMethod(shipId);
  }
  if (path.match(/^\/shipping\/[^\/]+$/) && method === 'put') {
    const shipId = path.split('/')[2];
    return mockService.updateShippingMethod(shipId, data);
  }
  if (path.match(/^\/shipping\/[^\/]+$/) && method === 'delete') {
    const shipId = path.split('/')[2];
    return mockService.deleteShippingMethod(shipId);
  }

  // ── 5. ORDERS ──────────────────────────────────────────────────────────────
  if (path === '/orders' && method === 'get') {
    return mockService.getOrders();
  }
  if (path === '/orders/myorders' && method === 'get') {
    return mockService.getMyOrders(currentUser);
  }
  if (path === '/orders' && method === 'post') {
    return mockService.createOrder(data, currentUser);
  }
  if (path.match(/^\/orders\/[^\/]+$/) && method === 'get') {
    const orderId = path.split('/')[2];
    return mockService.getOrderById(orderId);
  }
  if (path.match(/^\/orders\/[^\/]+\/deliver$/) && method === 'put') {
    const orderId = path.split('/')[2];
    return mockService.markOrderDelivered(orderId);
  }
  if (path.match(/^\/orders\/[^\/]+\/pay$/) && method === 'put') {
    const orderId = path.split('/')[2];
    return mockService.markOrderPaid(orderId);
  }

  // ── 6. BAKONG PAYMENT ──────────────────────────────────────────────────────
  if (path === '/bakong/generate' && method === 'post') {
    return mockService.generateBakongQr(data.orderId, data.amount);
  }
  if (path === '/bakong/check' && method === 'post') {
    return mockService.checkBakongPayment(data.orderId, data.md5);
  }

  // ── 7. SYSTEM CONFIG ───────────────────────────────────────────────────────
  if (path === '/system/config' && method === 'get') {
    return mockService.getSystemConfig();
  }
  if (path === '/system/config' && method === 'put') {
    return mockService.updateSystemConfig(data);
  }

  // ── 8. NOTIFICATIONS ───────────────────────────────────────────────────────
  if (path === '/notifications' && method === 'get') {
    return mockService.getNotifications(currentUser);
  }
  if (path.match(/^\/notifications\/[^\/]+\/read$/) && method === 'put') {
    const notifId = path.split('/')[2];
    return mockService.markNotificationRead(notifId);
  }
  if (path === '/notifications/read-all' && method === 'put') {
    return mockService.markAllNotificationsRead();
  }

  // ── 9. FILE UPLOAD ─────────────────────────────────────────────────────────
  if (path === '/upload' && method === 'post') {
    if (data instanceof FormData) {
      return await mockService.handleFileUpload(data);
    }
    return { urls: ['https://images.unsplash.com/photo-1523381210434-271e8be1f52b?auto=format&fit=crop&q=80&w=1000'] };
  }

  console.warn(`[Mock API] Unhandled route: ${method.toUpperCase()} ${path}`);
  return { success: true, path };
}

// ── Axios-compatible Mock Client ───────────────────────────────────────────
const api = {
  defaults: {
    baseURL: '/api',
    headers: { 'Content-Type': 'application/json' }
  },
  interceptors: {
    request: { use: () => {} },
    response: { use: () => {} }
  },
  async get(url, config) {
    try {
      const data = await handleMockRequest('get', url);
      return { data, status: 200, statusText: 'OK' };
    } catch (err) {
      throw { response: { data: { message: err.message || 'Request failed' }, status: 400 } };
    }
  },
  async post(url, payload, config) {
    try {
      const data = await handleMockRequest('post', url, payload);
      return { data, status: 200, statusText: 'OK' };
    } catch (err) {
      throw { response: { data: { message: err.message || 'Request failed' }, status: 400 } };
    }
  },
  async put(url, payload, config) {
    try {
      const data = await handleMockRequest('put', url, payload);
      return { data, status: 200, statusText: 'OK' };
    } catch (err) {
      throw { response: { data: { message: err.message || 'Request failed' }, status: 400 } };
    }
  },
  async delete(url, config) {
    try {
      const data = await handleMockRequest('delete', url);
      return { data, status: 200, statusText: 'OK' };
    } catch (err) {
      throw { response: { data: { message: err.message || 'Request failed' }, status: 400 } };
    }
  },
  async patch(url, payload, config) {
    try {
      const data = await handleMockRequest('patch', url, payload);
      return { data, status: 200, statusText: 'OK' };
    } catch (err) {
      throw { response: { data: { message: err.message || 'Request failed' }, status: 400 } };
    }
  },
  create() {
    return api;
  }
};

export default api;
