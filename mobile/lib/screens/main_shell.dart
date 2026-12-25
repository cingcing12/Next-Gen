import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../providers/auth_provider.dart';
import '../providers/cart_provider.dart';
import '../providers/store_provider.dart';
import '../services/api_service.dart';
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
  final ValueNotifier<bool> _barsVisible = ValueNotifier<bool>(true);
  double _scrollAccum = 0;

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

      store.onForceLogout = (reason) async {
        if (!auth.isAuthenticated) return;
        await auth.logout();
        store.stopNotificationSSE();
        store.clearUserData();
        if (!mounted) return;
        Navigator.of(context).popUntil((route) => route.isFirst);
        setState(() {
          _currentIndex = 0;
          _barsVisible.value = true;
        });
        AppToast.error(context, reason);
      };
      ApiService.onForceLogout = store.onForceLogout;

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
    _barsVisible.dispose();
    context.read<StoreProvider>().stopNotificationSSE();
    super.dispose();
  }

  void _openShop(String? category) {
    _scrollAccum = 0;
    _barsVisible.value = true;
    setState(() {
      _shopCategory = category;
      _currentIndex = 1;
    });
  }

  void _selectTab(int index) {
    _scrollAccum = 0;
    _barsVisible.value = true;
    setState(() {
      _currentIndex = index;
    });
  }

  bool _handleScroll(ScrollNotification notification) {
    if (notification.metrics.axis != Axis.vertical) return false;
    if (notification is ScrollUpdateNotification) {
      final pixels = notification.metrics.pixels;
      final delta = notification.scrollDelta ?? 0;
      if (delta == 0) return false;

      if (pixels <= 12) {
        _scrollAccum = 0;
        if (!_barsVisible.value) _barsVisible.value = true;
        return false;
      }

      // Reset accumulator on direction change
      if ((delta > 0 && _scrollAccum < 0) || (delta < 0 && _scrollAccum > 0)) {
        _scrollAccum = 0;
      }
      _scrollAccum += delta;

      if (_scrollAccum > 28 && pixels > 48) {
        _scrollAccum = 0;
        if (_barsVisible.value) _barsVisible.value = false;
      } else if (_scrollAccum < -24) {
        _scrollAccum = 0;
        if (!_barsVisible.value) _barsVisible.value = true;
      }
    }
    return false;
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

    final topSafe = MediaQuery.of(context).padding.top;
    final bottomSafe = MediaQuery.of(context).padding.bottom;
    final headerHeight = topSafe + kToolbarHeight + 1;
    final bottomNavHeight = bottomSafe + 62;

    final contentChild = NotificationListener<ScrollNotification>(
      onNotification: _handleScroll,
      child: IndexedStack(
        index: _currentIndex,
        children: pages,
      ),
    );

    return Scaffold(
      backgroundColor: AppColors.background,
      body: ValueListenableBuilder<bool>(
        valueListenable: _barsVisible,
        child: contentChild,
        builder: (context, visible, child) {
          return Stack(
            children: [
              // Content stays cached (no widget rebuilds on scroll)
              AnimatedPositioned(
                duration: const Duration(milliseconds: 220),
                curve: Curves.easeOutCubic,
                top: visible ? headerHeight : topSafe,
                left: 0,
                right: 0,
                bottom: visible ? bottomNavHeight : 0,
                child: child!,
              ),

              // Sliding Header
              Positioned(
                top: 0,
                left: 0,
                right: 0,
                child: Container(
                  color: AppColors.surface,
                  height: topSafe,
                ),
              ),
              Positioned(
                top: topSafe,
                left: 0,
                right: 0,
                child: IgnorePointer(
                  ignoring: !visible,
                  child: AnimatedSlide(
                    duration: const Duration(milliseconds: 220),
                    curve: Curves.easeOutCubic,
                    offset: visible ? Offset.zero : const Offset(0, -1.1),
                    child: AnimatedOpacity(
                      duration: const Duration(milliseconds: 180),
                      opacity: visible ? 1.0 : 0.0,
                      child: Container(
                        color: AppColors.surface,
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            SizedBox(
                              height: kToolbarHeight,
                              child: Padding(
                                padding: const EdgeInsets.symmetric(horizontal: 16),
                                child: Row(
                                  children: [
                                    GestureDetector(
                                      onTap: () => _selectTab(0),
                                      child: const BrandLogo(titleSize: 18),
                                    ),
                                    const Spacer(),
                                    if (auth.isAuthenticated)
                                      IconButton(
                                        tooltip: 'Notifications',
                                        onPressed: () {
                                          Navigator.push(
                                            context,
                                            MaterialPageRoute(
                                              builder: (_) => const NotificationsScreen(),
                                            ),
                                          );
                                        },
                                        icon: Badge(
                                          isLabelVisible: unreadCount > 0,
                                          backgroundColor: AppColors.primary,
                                          label: Text(
                                            '$unreadCount',
                                            style: const TextStyle(
                                              fontSize: 10,
                                              color: Colors.white,
                                            ),
                                          ),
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
                              ),
                            ),
                            const Divider(height: 1, color: AppColors.border),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ),

              // GPU-only Sliding Bottom Navigation Bar
              Positioned(
                left: 0,
                right: 0,
                bottom: 0,
                child: IgnorePointer(
                  ignoring: !visible,
                  child: AnimatedSlide(
                    duration: const Duration(milliseconds: 220),
                    curve: Curves.easeOutCubic,
                    offset: visible ? Offset.zero : const Offset(0, 1.1),
                    child: AnimatedOpacity(
                      duration: const Duration(milliseconds: 180),
                      opacity: visible ? 1.0 : 0.0,
                      child: Container(
                        decoration: BoxDecoration(
                          color: AppColors.surface,
                          border: const Border(top: BorderSide(color: AppColors.border)),
                          boxShadow: [
                            BoxShadow(
                              color: Colors.black.withValues(alpha: 0.05),
                              blurRadius: 14,
                              offset: const Offset(0, -3),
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
                                  onTap: () => _selectTab(0),
                                ),
                                _NavTabItem(
                                  index: 1,
                                  currentIndex: _currentIndex,
                                  icon: Icons.storefront_outlined,
                                  activeIcon: Icons.storefront_rounded,
                                  label: 'Shop',
                                  onTap: () => _selectTab(1),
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
                                  onTap: () => _selectTab(3),
                                ),
                                _NavTabItem(
                                  index: 4,
                                  currentIndex: _currentIndex,
                                  icon: Icons.person_outline_rounded,
                                  activeIcon: Icons.person_rounded,
                                  label: 'Account',
                                  onTap: () => _selectTab(4),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ],
          );
        },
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
    final accent = Theme.of(context).colorScheme.primary;
    final color = active ? accent : AppColors.textMuted;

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
                color: accent,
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
                        color: accent,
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
