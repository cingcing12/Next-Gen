import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../providers/auth_provider.dart';
import '../providers/cart_provider.dart';
import '../providers/store_provider.dart';
import '../theme/app_theme.dart';
import '../widgets/app_toast.dart';
import 'home_screen.dart';
import 'shop_screen.dart';
import 'wishlist_screen.dart';
import 'cart_screen.dart';
import 'account_screen.dart';
import 'notifications_screen.dart';

class MainShell extends StatefulWidget {
  const MainShell({super.key});

  @override
  State<MainShell> createState() => _MainShellState();
}

class _MainShellState extends State<MainShell> {
  int _currentIndex = 0;
  String? _shopCategory;
  bool _wasAuthenticated = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      final auth = context.read<AuthProvider>();
      final cart = context.read<CartProvider>();
      final store = context.read<StoreProvider>();

      store.onNotificationReceived = (notif) {
        if (!mounted) return;
        final title = (notif['title'] ?? 'Notification').toString();
        final message = (notif['message'] ?? '').toString();
        AppToast.info(
          context,
          message,
          title: title,
          actionLabel: 'View',
          onAction: () {
            if (!mounted) return;
            Navigator.push(
              context,
              MaterialPageRoute(builder: (_) => const NotificationsScreen()),
            );
          },
        );
      };

      await auth.init();
      await cart.init();
      await store.bootstrap(isAuthenticated: auth.isAuthenticated);
      _wasAuthenticated = auth.isAuthenticated;
      if (auth.isAuthenticated) {
        store.startNotificationSSE();
      }
    });
  }

  @override
  void dispose() {
    context.read<StoreProvider>().stopNotificationSSE();
    super.dispose();
  }

  void _openShop(String? category) {
    setState(() {
      _shopCategory = category;
      _currentIndex = 1;
    });
  }

  @override
  Widget build(BuildContext context) {
    final cartCount = context.watch<CartProvider>().totalItems;
    final auth = context.watch<AuthProvider>();
    final unreadCount = context.watch<StoreProvider>().unreadNotificationCount;

    if (auth.isAuthenticated != _wasAuthenticated) {
      _wasAuthenticated = auth.isAuthenticated;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        final store = context.read<StoreProvider>();
        if (auth.isAuthenticated) {
          store.fetchNotifications();
          store.startNotificationSSE();
        } else {
          store.stopNotificationSSE();
        }
      });
    }

    final pages = [
      HomeScreen(onOpenShop: _openShop),
      ShopScreen(initialCategory: _shopCategory),
      WishlistScreen(
        onBrowseShop: () => _openShop(null),
        onGoToAccount: () => setState(() => _currentIndex = 4),
      ),
      CartScreen(onBrowseShop: () => _openShop(null)),
      const AccountScreen(),
    ];

    return Scaffold(
      // Clean AppBar with Brand Logo (No Hamburger Menu)
      appBar: AppBar(
        automaticallyImplyLeading: false,
        title: GestureDetector(
          onTap: () => setState(() => _currentIndex = 0),
          child: const BrandLogo(titleSize: 18),
        ),
        bottom: const PreferredSize(
          preferredSize: Size.fromHeight(1),
          child: Divider(height: 1, color: AppColors.border),
        ),
        actions: [
          if (auth.isAuthenticated)
            IconButton(
              tooltip: 'Notifications',
              onPressed: () {
                Navigator.push(
                  context,
                  MaterialPageRoute(builder: (_) => const NotificationsScreen()),
                );
              },
              icon: Badge(
                isLabelVisible: unreadCount > 0,
                backgroundColor: AppColors.primary,
                label: Text('$unreadCount', style: const TextStyle(fontSize: 10, color: Colors.white)),
                child: const Icon(Icons.notifications_none, size: 22),
              ),
            ),
          IconButton(
            tooltip: 'Search in shop',
            icon: const Icon(Icons.search, size: 22),
            onPressed: () => _openShop(null),
          ),
        ],
      ),

      body: IndexedStack(
        index: _currentIndex,
        children: pages,
      ),

      // Sleek Custom Bottom Navigation Bar (No Footer)
      bottomNavigationBar: Container(
        decoration: BoxDecoration(
          color: AppColors.surface,
          border: const Border(top: BorderSide(color: AppColors.border)),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.03),
              blurRadius: 12,
              offset: const Offset(0, -2),
            ),
          ],
        ),
        child: SafeArea(
          top: false,
          child: SizedBox(
            height: 62,
            child: Row(
              children: [
                _NavTabItem(
                  index: 0,
                  currentIndex: _currentIndex,
                  icon: Icons.home_outlined,
                  activeIcon: Icons.home_rounded,
                  label: 'Home',
                  onTap: () => setState(() => _currentIndex = 0),
                ),
                _NavTabItem(
                  index: 1,
                  currentIndex: _currentIndex,
                  icon: Icons.storefront_outlined,
                  activeIcon: Icons.storefront_rounded,
                  label: 'Shop',
                  onTap: () => setState(() => _currentIndex = 1),
                ),
                _NavTabItem(
                  index: 2,
                  currentIndex: _currentIndex,
                  icon: Icons.favorite_border_rounded,
                  activeIcon: Icons.favorite_rounded,
                  label: 'Wishlist',
                  onTap: () => setState(() => _currentIndex = 2),
                ),
                _NavTabItem(
                  index: 3,
                  currentIndex: _currentIndex,
                  icon: Icons.shopping_bag_outlined,
                  activeIcon: Icons.shopping_bag_rounded,
                  label: 'Cart',
                  badgeCount: cartCount,
                  onTap: () => setState(() => _currentIndex = 3),
                ),
                _NavTabItem(
                  index: 4,
                  currentIndex: _currentIndex,
                  icon: Icons.person_outline_rounded,
                  activeIcon: Icons.person_rounded,
                  label: 'Account',
                  onTap: () => setState(() => _currentIndex = 4),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _NavTabItem extends StatelessWidget {
  final int index;
  final int currentIndex;
  final IconData icon;
  final IconData activeIcon;
  final String label;
  final int badgeCount;
  final VoidCallback onTap;

  const _NavTabItem({
    required this.index,
    required this.currentIndex,
    required this.icon,
    required this.activeIcon,
    required this.label,
    this.badgeCount = 0,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final active = index == currentIndex;
    final color = active ? AppColors.primary : AppColors.textMuted;

    return Expanded(
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            AnimatedContainer(
              duration: const Duration(milliseconds: 200),
              curve: Curves.easeOut,
              width: active ? 22 : 0,
              height: 2.5,
              margin: const EdgeInsets.only(bottom: 6),
              decoration: BoxDecoration(
                color: AppColors.primary,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
            Stack(
              clipBehavior: Clip.none,
              children: [
                Icon(
                  active ? activeIcon : icon,
                  size: 22,
                  color: color,
                ),
                if (badgeCount > 0)
                  Positioned(
                    top: -5,
                    right: -8,
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 4.5, vertical: 1),
                      constraints: const BoxConstraints(minWidth: 16, minHeight: 16),
                      decoration: BoxDecoration(
                        color: AppColors.primary,
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(color: Colors.white, width: 1.5),
                      ),
                      child: Text(
                        badgeCount > 99 ? '99+' : '$badgeCount',
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 9,
                          fontWeight: FontWeight.w700,
                          height: 1.1,
                        ),
                      ),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 3),
            Text(
              label,
              style: TextStyle(
                fontSize: 10.5,
                fontWeight: active ? FontWeight.w700 : FontWeight.w500,
                color: color,
                letterSpacing: 0.1,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
