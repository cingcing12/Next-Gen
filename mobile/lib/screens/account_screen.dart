import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import '../models/models.dart';
import '../providers/auth_provider.dart';
import '../providers/store_provider.dart';
import '../theme/app_theme.dart';
import 'about_screen.dart';
import 'contact_screen.dart';
import 'login_screen.dart';
import 'order_detail_screen.dart';
import 'register_screen.dart';

class AccountScreen extends StatefulWidget {
  const AccountScreen({super.key});

  @override
  State<AccountScreen> createState() => _AccountScreenState();
}

class _AccountScreenState extends State<AccountScreen> {
  int _activeTab = 0; // 0 = Order History, 1 = Account & Support
  String _orderFilter = 'all'; // 'all', 'paid', 'pending', 'delivered'
  final _orderSearchCtrl = TextEditingController();

  @override
  void dispose() {
    _orderSearchCtrl.dispose();
    super.dispose();
  }

  void _showSnack(String msg, {bool isError = false}) {
    ScaffoldMessenger.of(context).hideCurrentSnackBar();
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(msg),
        backgroundColor: isError ? AppColors.danger : AppColors.primary,
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  Future<void> _editProfile() async {
    final auth = context.read<AuthProvider>();
    final nameCtrl = TextEditingController(text: auth.user?.fullName ?? '');
    final phoneCtrl = TextEditingController(text: auth.user?.phone ?? '');

    final saved = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppColors.surface,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        title: const Text('Edit Profile', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: nameCtrl,
              decoration: const InputDecoration(labelText: 'Full Name'),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: phoneCtrl,
              keyboardType: TextInputType.phone,
              decoration: const InputDecoration(labelText: 'Phone Number'),
            ),
          ],
        ),
        actions: [
          OutlinedButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Save'),
          ),
        ],
      ),
    );

    if (saved == true && mounted) {
      try {
        await auth.updateProfile(fullName: nameCtrl.text, phone: phoneCtrl.text);
        _showSnack('Profile updated!');
      } catch (e) {
        _showSnack(e.toString(), isError: true);
      }
    }
    nameCtrl.dispose();
    phoneCtrl.dispose();
  }

  Future<void> _confirmLogout() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppColors.surface,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        title: const Text('Logout', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
        content: const Text(
          'Are you sure you want to sign out?',
          style: TextStyle(fontSize: 13.5, color: AppColors.textSecondary),
        ),
        actions: [
          OutlinedButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Confirm'),
          ),
        ],
      ),
    );

    if (confirmed == true && mounted) {
      await context.read<AuthProvider>().logout();
      if (mounted) {
        context.read<StoreProvider>()
          ..wishlist.clear()
          ..myOrders.clear()
          ..notifications.clear();
      }
    }
  }

  List<Map<String, dynamic>> _filteredOrders(List<Map<String, dynamic>> orders) {
    final q = _orderSearchCtrl.text.trim().toLowerCase();
    return orders.where((order) {
      final isPaid = order['isPaid'] == true;
      final isDelivered = order['isDelivered'] == true;

      if (_orderFilter == 'paid' && !isPaid) return false;
      if (_orderFilter == 'pending' && isPaid) return false;
      if (_orderFilter == 'delivered' && !isDelivered) return false;

      if (q.isNotEmpty) {
        final id = (order['_id'] ?? '').toString().toLowerCase();
        final items = order['orderItems'] is List ? order['orderItems'] as List : [];
        final matchesItem = items.any((it) => (it is Map ? (it['name'] ?? '') : '').toString().toLowerCase().contains(q));
        if (!id.contains(q) && !matchesItem) return false;
      }
      return true;
    }).toList();
  }

  Widget _storeInfoLinks() {
    return Container(
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        children: [
          ListTile(
            leading: const Icon(Icons.info_outline, size: 20, color: AppColors.textPrimary),
            title: const Text('About Next-Gen', style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600)),
            trailing: const Icon(Icons.chevron_right, size: 18, color: AppColors.textMuted),
            onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const AboutScreen())),
          ),
          const Divider(height: 1, color: AppColors.border),
          ListTile(
            leading: const Icon(Icons.support_agent_outlined, size: 20, color: AppColors.textPrimary),
            title: const Text('Contact & Support', style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600)),
            trailing: const Icon(Icons.chevron_right, size: 18, color: AppColors.textMuted),
            onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const ContactScreen())),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthProvider>();
    final store = context.watch<StoreProvider>();

    if (!auth.isAuthenticated) {
      return ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Container(
            padding: const EdgeInsets.all(22),
            decoration: BoxDecoration(
              color: AppColors.surface,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: AppColors.border),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Welcome to Next-Gen',
                  style: TextStyle(fontSize: 19, fontWeight: FontWeight.w800),
                ),
                const SizedBox(height: 4),
                const Text(
                  'Sign in or create an account to track orders, save favorites, and checkout faster.',
                  style: TextStyle(fontSize: 13, color: AppColors.textSecondary, height: 1.4),
                ),
                const SizedBox(height: 18),
                SizedBox(
                  width: double.infinity,
                  child: ElevatedButton(
                    onPressed: () {
                      Navigator.push(context, MaterialPageRoute(builder: (_) => const LoginScreen()));
                    },
                    child: const Text('Sign in'),
                  ),
                ),
                const SizedBox(height: 10),
                SizedBox(
                  width: double.infinity,
                  child: OutlinedButton(
                    onPressed: () {
                      Navigator.push(context, MaterialPageRoute(builder: (_) => const RegisterScreen()));
                    },
                    child: const Text('Create account'),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          _storeInfoLinks(),
        ],
      );
    }

    final totalSpent = store.myOrders.fold<double>(
      0,
      (sum, o) => sum + (double.tryParse((o['totalPrice'] ?? 0).toString()) ?? 0),
    );
    final deliveredCount = store.myOrders.where((o) => o['isDelivered'] == true).length;
    final filteredOrders = _filteredOrders(store.myOrders);

    return RefreshIndicator(
      color: AppColors.primary,
      onRefresh: () async {
        await auth.fetchProfile();
        await store.fetchMyOrders();
      },
      child: ListView(
        padding: const EdgeInsets.only(bottom: 24),
        children: [
          // Web-Style Dark Profile Hero Card
          Container(
            margin: const EdgeInsets.fromLTRB(16, 14, 16, 0),
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(
              color: AppColors.primary,
              borderRadius: BorderRadius.circular(18),
            ),
            child: Column(
              children: [
                Row(
                  children: [
                    Stack(
                      children: [
                        Container(
                          width: 56,
                          height: 56,
                          decoration: BoxDecoration(
                            color: Colors.white.withValues(alpha: 0.14),
                            borderRadius: BorderRadius.circular(14),
                            border: Border.all(color: Colors.white24),
                          ),
                          alignment: Alignment.center,
                          child: Text(
                            (auth.user?.fullName.isNotEmpty == true ? auth.user!.fullName[0] : 'U').toUpperCase(),
                            style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w800, fontSize: 22),
                          ),
                        ),
                        Positioned(
                          bottom: -1,
                          right: -1,
                          child: Container(
                            width: 14,
                            height: 14,
                            decoration: BoxDecoration(
                              color: AppColors.success,
                              shape: BoxShape.circle,
                              border: Border.all(color: AppColors.primary, width: 2.5),
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            auth.user?.fullName ?? 'Member',
                            style: const TextStyle(color: Colors.white, fontSize: 17, fontWeight: FontWeight.w800),
                          ),
                          const SizedBox(height: 4),
                          Row(
                            children: [
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                                decoration: BoxDecoration(
                                  color: Colors.white.withValues(alpha: 0.16),
                                  borderRadius: BorderRadius.circular(4),
                                ),
                                child: Text(
                                  (auth.user?.role ?? 'member').toUpperCase(),
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontSize: 9,
                                    fontWeight: FontWeight.w700,
                                    letterSpacing: 0.8,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 6),
                              Expanded(
                                child: Text(
                                  auth.user?.email ?? '',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(color: Colors.white70, fontSize: 11.5),
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ],
                ),

                const SizedBox(height: 16),
                Divider(color: Colors.white.withValues(alpha: 0.12), height: 1),
                const SizedBox(height: 14),

                // 3 Stat Counters (Orders, Spent, Delivered)
                Row(
                  children: [
                    _heroStat('${store.myOrders.length}', 'ORDERS'),
                    Container(width: 1, height: 28, color: Colors.white.withValues(alpha: 0.15)),
                    _heroStat('\$${totalSpent.toStringAsFixed(2)}', 'SPENT'),
                    Container(width: 1, height: 28, color: Colors.white.withValues(alpha: 0.15)),
                    _heroStat('$deliveredCount', 'DELIVERED'),
                  ],
                ),
              ],
            ),
          ),

          // Underline Tab Bar (Order History | Account & Support)
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
            child: Row(
              children: [
                _tabButton(
                  index: 0,
                  label: 'Order History',
                  count: store.myOrders.length,
                ),
                const SizedBox(width: 20),
                _tabButton(
                  index: 1,
                  label: 'Settings & Info',
                ),
              ],
            ),
          ),
          const Divider(height: 1, color: AppColors.border),

          if (_activeTab == 1)
            Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                children: [
                  Container(
                    decoration: BoxDecoration(
                      color: AppColors.surface,
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: AppColors.border),
                    ),
                    child: Column(
                      children: [
                        ListTile(
                          leading: const Icon(Icons.edit_outlined, size: 20, color: AppColors.textPrimary),
                          title: const Text('Edit Profile', style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600)),
                          subtitle: const Text('Update name and phone number', style: TextStyle(fontSize: 11.5, color: AppColors.textMuted)),
                          trailing: const Icon(Icons.chevron_right, size: 18, color: AppColors.textMuted),
                          onTap: _editProfile,
                        ),
                        const Divider(height: 1, color: AppColors.border),
                        ListTile(
                          leading: const Icon(Icons.logout, size: 20, color: AppColors.danger),
                          title: const Text('Sign out', style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600, color: AppColors.danger)),
                          onTap: _confirmLogout,
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 14),
                  _storeInfoLinks(),
                ],
              ),
            )
          else
            Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Search + Filter Chips
                  TextField(
                    controller: _orderSearchCtrl,
                    onChanged: (_) => setState(() {}),
                    decoration: InputDecoration(
                      hintText: 'Search order # or product...',
                      prefixIcon: const Icon(Icons.search, size: 18, color: AppColors.textMuted),
                      suffixIcon: _orderSearchCtrl.text.isNotEmpty
                          ? IconButton(
                              icon: const Icon(Icons.close, size: 16),
                              onPressed: () => setState(() => _orderSearchCtrl.clear()),
                            )
                          : null,
                      isDense: true,
                    ),
                  ),
                  const SizedBox(height: 10),
                  SizedBox(
                    height: 34,
                    child: ListView(
                      scrollDirection: Axis.horizontal,
                      children: [
                        _filterChip('All', 'all'),
                        _filterChip('Paid', 'paid'),
                        _filterChip('Pending', 'pending'),
                        _filterChip('Delivered', 'delivered'),
                      ],
                    ),
                  ),
                  const SizedBox(height: 14),

                  if (store.loadingOrders)
                    const Padding(
                      padding: EdgeInsets.symmetric(vertical: 32),
                      child: Center(child: CircularProgressIndicator(color: AppColors.primary)),
                    )
                  else if (filteredOrders.isEmpty)
                    Container(
                      padding: const EdgeInsets.all(28),
                      decoration: BoxDecoration(
                        color: AppColors.surface,
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(color: AppColors.border),
                      ),
                      child: Center(
                        child: Column(
                          children: [
                            const Icon(Icons.inventory_2_outlined, size: 36, color: AppColors.textMuted),
                            const SizedBox(height: 8),
                            Text(
                              store.myOrders.isEmpty ? "You haven't ordered yet" : 'No matching orders',
                              style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14),
                            ),
                            if (_orderFilter != 'all' || _orderSearchCtrl.text.isNotEmpty) ...[
                              const SizedBox(height: 10),
                              OutlinedButton(
                                onPressed: () {
                                  setState(() {
                                    _orderFilter = 'all';
                                    _orderSearchCtrl.clear();
                                  });
                                },
                                child: const Text('Clear Filters', style: TextStyle(fontSize: 12)),
                              ),
                            ],
                          ],
                        ),
                      ),
                    )
                  else
                    ...filteredOrders.map((order) => _buildWebStyleOrderCard(order)),
                ],
              ),
            ),
        ],
      ),
    );
  }

  Widget _heroStat(String value, String label) {
    return Expanded(
      child: Column(
        children: [
          Text(
            value,
            style: const TextStyle(color: Colors.white, fontSize: 17, fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 2),
          Text(
            label,
            style: const TextStyle(color: Colors.white60, fontSize: 9.5, fontWeight: FontWeight.w700, letterSpacing: 1),
          ),
        ],
      ),
    );
  }

  Widget _tabButton({required int index, required String label, int? count}) {
    final active = _activeTab == index;
    return GestureDetector(
      onTap: () => setState(() => _activeTab = index),
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 12),
        decoration: BoxDecoration(
          border: Border(
            bottom: BorderSide(
              color: active ? AppColors.primary : Colors.transparent,
              width: 2,
            ),
          ),
        ),
        child: Row(
          children: [
            Text(
              label,
              style: TextStyle(
                fontSize: 13,
                fontWeight: active ? FontWeight.w700 : FontWeight.w500,
                color: active ? AppColors.primary : AppColors.textSecondary,
              ),
            ),
            if (count != null) ...[
              const SizedBox(width: 6),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1.5),
                decoration: BoxDecoration(
                  color: active ? AppColors.primary : AppColors.surfaceAlt,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Text(
                  '$count',
                  style: TextStyle(
                    fontSize: 10,
                    fontWeight: FontWeight.w700,
                    color: active ? Colors.white : AppColors.textSecondary,
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _filterChip(String label, String value) {
    final active = _orderFilter == value;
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
        onSelected: (_) => setState(() => _orderFilter = value),
      ),
    );
  }

  Widget _buildWebStyleOrderCard(Map<String, dynamic> order) {
    final id = (order['_id'] ?? '').toString();
    final shortId = id.length >= 8 ? id.substring(id.length - 8).toUpperCase() : id;
    final isPaid = order['isPaid'] == true;
    final isDelivered = order['isDelivered'] == true;
    final total = double.tryParse((order['totalPrice'] ?? 0).toString()) ?? 0;
    final items = order['orderItems'] is List ? order['orderItems'] as List : [];
    final firstItem = items.isNotEmpty && items.first is Map ? items.first as Map : null;
    final thumb = firstItem != null ? normalizeImageUrl((firstItem['image'] ?? '').toString()) : '';
    final createdAt = (order['createdAt'] ?? '').toString();
    final dateLabel = createdAt.length >= 10 ? createdAt.substring(0, 10) : '';

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        children: [
          // Order Header
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 12, 14, 10),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Text(
                            '#$shortId',
                            style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w800),
                          ),
                          const SizedBox(width: 6),
                          GestureDetector(
                            onTap: () {
                              Clipboard.setData(ClipboardData(text: id));
                              _showSnack('Order ID copied');
                            },
                            child: const Icon(Icons.copy_rounded, size: 13, color: AppColors.textMuted),
                          ),
                        ],
                      ),
                      if (dateLabel.isNotEmpty)
                        Text(dateLabel, style: const TextStyle(fontSize: 11, color: AppColors.textMuted)),
                    ],
                  ),
                ),
                _statusPill(isPaid ? 'PAID' : 'PENDING', isPaid ? AppColors.success : AppColors.warning, isPaid ? AppColors.successBg : AppColors.warningBg),
                const SizedBox(width: 6),
                _statusPill(isDelivered ? 'DELIVERED' : 'PROCESSING', isDelivered ? AppColors.success : AppColors.textSecondary, isDelivered ? AppColors.successBg : AppColors.surfaceAlt),
              ],
            ),
          ),

          const Divider(height: 1, color: AppColors.border),

          // First Item Preview
          if (firstItem != null)
            Padding(
              padding: const EdgeInsets.all(14),
              child: Row(
                children: [
                  ClipRRect(
                    borderRadius: BorderRadius.circular(8),
                    child: Container(
                      width: 52,
                      height: 52,
                      color: AppColors.surfaceAlt,
                      child: thumb.isNotEmpty
                          ? Image.network(
                              thumb,
                              fit: BoxFit.cover,
                              errorBuilder: (_, _, _) => const Icon(Icons.shopping_bag_outlined, size: 20),
                            )
                          : const Icon(Icons.shopping_bag_outlined, size: 20),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          (firstItem['name'] ?? '').toString(),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w700),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          [
                            'Qty: ${firstItem['qty'] ?? 1}',
                            if (firstItem['size'] != null) 'Size: ${firstItem['size']}',
                            if (items.length > 1) '+${items.length - 1} more',
                          ].join(' · '),
                          style: const TextStyle(fontSize: 11.5, color: AppColors.textSecondary),
                        ),
                      ],
                    ),
                  ),
                  Text(
                    '\$${total.toStringAsFixed(2)}',
                    style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w800),
                  ),
                ],
              ),
            ),

          // Footer Actions (Track & Invoice)
          Container(
            padding: const EdgeInsets.fromLTRB(14, 10, 14, 12),
            decoration: const BoxDecoration(
              color: AppColors.background,
              borderRadius: BorderRadius.vertical(bottom: Radius.circular(14)),
              border: Border(top: BorderSide(color: AppColors.border)),
            ),
            child: Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: () {
                      Navigator.push(
                        context,
                        MaterialPageRoute(builder: (_) => OrderDetailScreen(order: order)),
                      );
                    },
                    icon: const Icon(Icons.local_shipping_outlined, size: 15),
                    label: const Text('Track Order', style: TextStyle(fontSize: 12)),
                    style: OutlinedButton.styleFrom(
                      backgroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(vertical: 9),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: ElevatedButton.icon(
                    onPressed: () {
                      Navigator.push(
                        context,
                        MaterialPageRoute(builder: (_) => OrderDetailScreen(order: order)),
                      );
                    },
                    icon: const Icon(Icons.receipt_long_outlined, size: 15),
                    label: const Text('Invoice', style: TextStyle(fontSize: 12)),
                    style: ElevatedButton.styleFrom(
                      padding: const EdgeInsets.symmetric(vertical: 9),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _statusPill(String text, Color fg, Color bg) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(5),
      ),
      child: Text(
        text,
        style: TextStyle(fontSize: 9.5, fontWeight: FontWeight.w700, color: fg, letterSpacing: 0.4),
      ),
    );
  }
}
