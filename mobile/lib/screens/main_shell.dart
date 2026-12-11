import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../providers/auth_provider.dart';
import '../providers/cart_provider.dart';
import '../providers/store_provider.dart';
import '../theme/app_theme.dart';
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

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      final auth = context.read<AuthProvider>();
      final cart = context.read<CartProvider>();
      final store = context.read<StoreProvider>();
      await auth.init();
      await cart.init();
      await store.bootstrap(isAuthenticated: auth.isAuthenticated);
    });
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

      // Bottom Navigation Bar (No Footer)
      bottomNavigationBar: Container(
        decoration: const BoxDecoration(
          border: Border(top: BorderSide(color: AppColors.border)),
        ),
        child: NavigationBar(
          selectedIndex: _currentIndex,
          onDestinationSelected: (idx) => setState(() => _currentIndex = idx),
          backgroundColor: AppColors.surface,
          indicatorColor: AppColors.surfaceAlt,
          elevation: 0,
          labelBehavior: NavigationDestinationLabelBehavior.alwaysShow,
          destinations: [
            const NavigationDestination(
              icon: Icon(Icons.home_outlined),
              selectedIcon: Icon(Icons.home_rounded, color: AppColors.primary),
              label: 'Home',
            ),
            const NavigationDestination(
              icon: Icon(Icons.storefront_outlined),
              selectedIcon: Icon(Icons.storefront_rounded, color: AppColors.primary),
              label: 'Shop',
            ),
            const NavigationDestination(
              icon: Icon(Icons.favorite_border),
              selectedIcon: Icon(Icons.favorite, color: AppColors.primary),
              label: 'Wishlist',
            ),
            NavigationDestination(
              icon: Badge(
                isLabelVisible: cartCount > 0,
                backgroundColor: AppColors.primary,
                label: Text('$cartCount', style: const TextStyle(fontSize: 10, color: Colors.white)),
                child: const Icon(Icons.shopping_bag_outlined),
              ),
              selectedIcon: Badge(
                isLabelVisible: cartCount > 0,
                backgroundColor: AppColors.primary,
                label: Text('$cartCount', style: const TextStyle(fontSize: 10, color: Colors.white)),
                child: const Icon(Icons.shopping_bag, color: AppColors.primary),
              ),
              label: 'Cart',
            ),
            const NavigationDestination(
              icon: Icon(Icons.person_outline),
              selectedIcon: Icon(Icons.person, color: AppColors.primary),
              label: 'Account',
            ),
          ],
        ),
      ),
    );
  }
}
