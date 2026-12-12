import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';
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
  int _currentPage = 1;
  static const int _itemsPerPage = 5;
  final _orderSearchCtrl = TextEditingController();
  bool _uploadingAvatar = false;

  String? _resolveAvatarUrl(String? raw) {
    if (raw == null || raw.trim().isEmpty) return null;
    if (raw.contains('via.placeholder')) return null;
    return normalizeImageUrl(raw);
  }

  Future<void> _pickAndUploadAvatar() async {
    final auth = context.read<AuthProvider>();
    try {
      final picker = ImagePicker();
      final picked = await picker.pickImage(
        source: ImageSource.gallery,
        maxWidth: 800,
        maxHeight: 800,
        imageQuality: 85,
      );
      if (picked == null) return;
      final bytes = await picked.readAsBytes();
      if (bytes.length > 2 * 1024 * 1024) {
        if (mounted) _showSnack('Image size must be less than 2MB.', isError: true);
        return;
      }
      if (mounted) setState(() => _uploadingAvatar = true);
      await auth.uploadAvatar(bytes: bytes, filename: picked.name);
      if (mounted) _showSnack('Profile avatar updated!');
    } catch (e) {
      if (mounted) _showSnack('Avatar upload failed: $e', isError: true);
    } finally {
      if (mounted) setState(() => _uploadingAvatar = false);
    }
  }

  Widget _buildAvatarContent(UserModel? user, {double fontSize = 22}) {
    final url = _resolveAvatarUrl(user?.image);
    final initial = (user?.fullName.isNotEmpty == true ? user!.fullName[0] : 'U').toUpperCase();
    if (url == null) {
      return Text(
        initial,
        style: TextStyle(color: Colors.white, fontWeight: FontWeight.w800, fontSize: fontSize),
      );
    }
    return Image.network(
      url,
      fit: BoxFit.cover,
      width: double.infinity,
      height: double.infinity,
      errorBuilder: (_, _, _) => Center(
        child: Text(
          initial,
          style: TextStyle(color: Colors.white, fontWeight: FontWeight.w800, fontSize: fontSize),
        ),
      ),
    );
  }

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
    final user = auth.user;
    final nameCtrl = TextEditingController(text: user?.fullName ?? '');
    final emailCtrl = TextEditingController(text: user?.email ?? '');
    final phoneCtrl = TextEditingController(text: user?.phone ?? '');
    final telegramCtrl = TextEditingController(text: user?.telegramUsername ?? '');
    final addressCtrl = TextEditingController(text: user?.address ?? '');
    bool saving = false;

    final saved = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) {
        return StatefulBuilder(
          builder: (ctx, setSheetState) {
            return Padding(
              padding: EdgeInsets.fromLTRB(
                20,
                12,
                20,
                MediaQuery.of(ctx).viewInsets.bottom + 20,
              ),
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Center(
                      child: Container(
                        width: 40,
                        height: 4,
                        decoration: BoxDecoration(
                          color: AppColors.border,
                          borderRadius: BorderRadius.circular(4),
                        ),
                      ),
                    ),
                    const SizedBox(height: 16),
                    Row(
                      children: [
                        Container(
                          width: 36,
                          height: 36,
                          decoration: BoxDecoration(
                            color: AppColors.surfaceAlt,
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: const Icon(
                            Icons.person_outline_rounded,
                            size: 19,
                            color: AppColors.textPrimary,
                          ),
                        ),
                        const SizedBox(width: 10),
                        const Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Personal Information',
                                style: TextStyle(
                                  fontSize: 16,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                              Text(
                                'Update your profile & delivery details',
                                style: TextStyle(
                                  fontSize: 11.5,
                                  color: AppColors.textMuted,
                                ),
                              ),
                            ],
                          ),
                        ),
                        IconButton(
                          onPressed: saving ? null : () => Navigator.pop(ctx, false),
                          icon: const Icon(Icons.close, size: 20, color: AppColors.textMuted),
                        ),
                      ],
                    ),
                    const SizedBox(height: 16),
                    const Divider(height: 1, color: AppColors.border),
                    const SizedBox(height: 16),

                    // Editable Avatar Preview (matches web Profile.vue)
                    Center(
                      child: Column(
                        children: [
                          GestureDetector(
                            onTap: (_uploadingAvatar || saving)
                                ? null
                                : () async {
                                    await _pickAndUploadAvatar();
                                    if (ctx.mounted) setSheetState(() {});
                                  },
                            child: Stack(
                              children: [
                                Container(
                                  width: 72,
                                  height: 72,
                                  clipBehavior: Clip.antiAlias,
                                  decoration: BoxDecoration(
                                    color: AppColors.primary,
                                    borderRadius: BorderRadius.circular(18),
                                    border: Border.all(color: AppColors.border),
                                  ),
                                  alignment: Alignment.center,
                                  child: _uploadingAvatar
                                      ? const SizedBox(
                                          width: 22,
                                          height: 22,
                                          child: CircularProgressIndicator(
                                            strokeWidth: 2.2,
                                            color: Colors.white,
                                          ),
                                        )
                                      : _buildAvatarContent(auth.user, fontSize: 28),
                                ),
                                Positioned(
                                  right: -2,
                                  bottom: -2,
                                  child: Container(
                                    width: 24,
                                    height: 24,
                                    decoration: BoxDecoration(
                                      color: AppColors.surface,
                                      shape: BoxShape.circle,
                                      border: Border.all(color: AppColors.border),
                                    ),
                                    child: const Icon(
                                      Icons.camera_alt_outlined,
                                      size: 13,
                                      color: AppColors.textPrimary,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(height: 6),
                          GestureDetector(
                            onTap: (_uploadingAvatar || saving)
                                ? null
                                : () async {
                                    await _pickAndUploadAvatar();
                                    if (ctx.mounted) setSheetState(() {});
                                  },
                            child: Text(
                              _uploadingAvatar ? 'Uploading...' : 'Change Photo',
                              style: const TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                                color: Color(0xFF4F46E5),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 16),

                    const Text('Full Name', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: AppColors.textSecondary)),
                    const SizedBox(height: 6),
                    TextField(
                      controller: nameCtrl,
                      decoration: const InputDecoration(
                        hintText: 'Your full name',
                        prefixIcon: Icon(Icons.badge_outlined, size: 18, color: AppColors.textMuted),
                        isDense: true,
                      ),
                    ),
                    const SizedBox(height: 12),

                    const Text('Email Address', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: AppColors.textSecondary)),
                    const SizedBox(height: 6),
                    TextField(
                      controller: emailCtrl,
                      readOnly: true,
                      style: const TextStyle(color: AppColors.textMuted),
                      decoration: InputDecoration(
                        filled: true,
                        fillColor: AppColors.background,
                        prefixIcon: const Icon(Icons.email_outlined, size: 18, color: AppColors.textMuted),
                        suffixIcon: const Icon(Icons.lock_outline, size: 16, color: AppColors.textMuted),
                        isDense: true,
                      ),
                    ),
                    const SizedBox(height: 12),

                    const Text('Phone Number', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: AppColors.textSecondary)),
                    const SizedBox(height: 6),
                    TextField(
                      controller: phoneCtrl,
                      keyboardType: TextInputType.phone,
                      decoration: const InputDecoration(
                        hintText: '012 345 678',
                        prefixIcon: Icon(Icons.phone_outlined, size: 18, color: AppColors.textMuted),
                        isDense: true,
                      ),
                    ),
                    const SizedBox(height: 12),

                    const Text('Telegram Username', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: AppColors.textSecondary)),
                    const SizedBox(height: 6),
                    TextField(
                      controller: telegramCtrl,
                      decoration: const InputDecoration(
                        hintText: '@username (for delivery updates)',
                        prefixIcon: Icon(Icons.send_outlined, size: 18, color: AppColors.textMuted),
                        isDense: true,
                      ),
                    ),
                    const SizedBox(height: 12),

                    const Text('Delivery Address', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: AppColors.textSecondary)),
                    const SizedBox(height: 6),
                    TextField(
                      controller: addressCtrl,
                      maxLines: 2,
                      decoration: const InputDecoration(
                        hintText: 'Street, house number, city...',
                        prefixIcon: Padding(
                          padding: EdgeInsets.only(bottom: 18),
                          child: Icon(Icons.location_on_outlined, size: 18, color: AppColors.textMuted),
                        ),
                        isDense: true,
                      ),
                    ),
                    const SizedBox(height: 20),

                    Row(
                      children: [
                        Expanded(
                          child: OutlinedButton(
                            onPressed: saving ? null : () => Navigator.pop(ctx, false),
                            style: OutlinedButton.styleFrom(
                              padding: const EdgeInsets.symmetric(vertical: 13),
                            ),
                            child: const Text('Cancel'),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          flex: 2,
                          child: ElevatedButton(
                            onPressed: saving
                                ? null
                                : () async {
                                    setSheetState(() => saving = true);
                                    try {
                                      await auth.updateProfile(
                                        fullName: nameCtrl.text,
                                        phone: phoneCtrl.text,
                                        address: addressCtrl.text,
                                        telegram: telegramCtrl.text,
                                      );
                                      if (ctx.mounted) Navigator.pop(ctx, true);
                                    } catch (e) {
                                      setSheetState(() => saving = false);
                                      if (mounted) _showSnack(e.toString(), isError: true);
                                    }
                                  },
                            style: ElevatedButton.styleFrom(
                              padding: const EdgeInsets.symmetric(vertical: 13),
                            ),
                            child: saving
                                ? const SizedBox(
                                    width: 18,
                                    height: 18,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                      color: Colors.white,
                                    ),
                                  )
                                : const Text('Save Changes'),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );

    if (saved == true && mounted) {
      _showSnack('Profile details saved successfully!');
    }
    nameCtrl.dispose();
    emailCtrl.dispose();
    phoneCtrl.dispose();
    telegramCtrl.dispose();
    addressCtrl.dispose();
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
    final totalPages = filteredOrders.isEmpty
        ? 1
        : (filteredOrders.length / _itemsPerPage).ceil();
    final safePage = _currentPage.clamp(1, totalPages);
    final startIndex = (safePage - 1) * _itemsPerPage;
    final endIndex = (startIndex + _itemsPerPage).clamp(0, filteredOrders.length);
    final pageOrders = filteredOrders.isEmpty
        ? <Map<String, dynamic>>[]
        : filteredOrders.sublist(startIndex, endIndex);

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
                    GestureDetector(
                      onTap: _uploadingAvatar ? null : _pickAndUploadAvatar,
                      child: Stack(
                        clipBehavior: Clip.none,
                        children: [
                          Container(
                            width: 56,
                            height: 56,
                            clipBehavior: Clip.antiAlias,
                            decoration: BoxDecoration(
                              color: Colors.white.withValues(alpha: 0.14),
                              borderRadius: BorderRadius.circular(14),
                              border: Border.all(color: Colors.white24),
                            ),
                            alignment: Alignment.center,
                            child: _uploadingAvatar
                                ? const SizedBox(
                                    width: 20,
                                    height: 20,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                      color: Colors.white,
                                    ),
                                  )
                                : _buildAvatarContent(auth.user, fontSize: 22),
                          ),
                          Positioned(
                            bottom: -3,
                            right: -3,
                            child: Container(
                              width: 20,
                              height: 20,
                              decoration: BoxDecoration(
                                color: AppColors.surface,
                                shape: BoxShape.circle,
                                border: Border.all(color: AppColors.primary, width: 2),
                              ),
                              child: const Icon(
                                Icons.camera_alt_rounded,
                                size: 10,
                                color: AppColors.primary,
                              ),
                            ),
                          ),
                        ],
                      ),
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
                          subtitle: const Text('Name, phone, Telegram & address', style: TextStyle(fontSize: 11.5, color: AppColors.textMuted)),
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
                    onChanged: (_) => setState(() => _currentPage = 1),
                    decoration: InputDecoration(
                      hintText: 'Search order # or product...',
                      prefixIcon: const Icon(Icons.search, size: 18, color: AppColors.textMuted),
                      suffixIcon: _orderSearchCtrl.text.isNotEmpty
                          ? IconButton(
                              icon: const Icon(Icons.close, size: 16),
                              onPressed: () => setState(() {
                                _orderSearchCtrl.clear();
                                _currentPage = 1;
                              }),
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
                                    _currentPage = 1;
                                  });
                                },
                                child: const Text('Clear Filters', style: TextStyle(fontSize: 12)),
                              ),
                            ],
                          ],
                        ),
                      ),
                    )
                  else ...[
                    ...pageOrders.map((order) => _buildWebStyleOrderCard(order)),
                    if (totalPages > 1)
                      _buildPaginationBar(
                        currentPage: safePage,
                        totalPages: totalPages,
                        totalItems: filteredOrders.length,
                        startItem: startIndex + 1,
                        endItem: endIndex,
                      ),
                  ],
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
        checkmarkColor: Colors.white,
        backgroundColor: AppColors.surfaceAlt,
        side: BorderSide.none,
        labelStyle: TextStyle(
          fontSize: 12,
          fontWeight: FontWeight.w600,
          color: active ? Colors.white : AppColors.textPrimary,
        ),
        onSelected: (_) => setState(() {
          _orderFilter = value;
          _currentPage = 1;
        }),
      ),
    );
  }

  Widget _buildPaginationBar({
    required int currentPage,
    required int totalPages,
    required int totalItems,
    required int startItem,
    required int endItem,
  }) {
    return Container(
      margin: const EdgeInsets.only(top: 6),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        children: [
          Text.rich(
            TextSpan(
              style: const TextStyle(fontSize: 12, color: AppColors.textSecondary),
              children: [
                const TextSpan(text: 'Showing '),
                TextSpan(
                  text: '$startItem',
                  style: const TextStyle(fontWeight: FontWeight.w700, color: AppColors.textPrimary),
                ),
                const TextSpan(text: ' to '),
                TextSpan(
                  text: '$endItem',
                  style: const TextStyle(fontWeight: FontWeight.w700, color: AppColors.textPrimary),
                ),
                const TextSpan(text: ' of '),
                TextSpan(
                  text: '$totalItems',
                  style: const TextStyle(fontWeight: FontWeight.w700, color: AppColors.textPrimary),
                ),
                const TextSpan(text: ' orders'),
              ],
            ),
          ),
          const SizedBox(height: 10),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              _pageNavButton(
                icon: Icons.chevron_left_rounded,
                enabled: currentPage > 1,
                onTap: () => setState(() => _currentPage = currentPage - 1),
              ),
              const SizedBox(width: 6),
              Flexible(
                child: SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: List.generate(totalPages, (idx) {
                      final page = idx + 1;
                      final active = page == currentPage;
                      return Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 2),
                        child: InkWell(
                          borderRadius: BorderRadius.circular(8),
                          onTap: () => setState(() => _currentPage = page),
                          child: Container(
                            width: 32,
                            height: 32,
                            alignment: Alignment.center,
                            decoration: BoxDecoration(
                              color: active ? const Color(0xFF4F46E5) : Colors.transparent,
                              borderRadius: BorderRadius.circular(8),
                              border: active ? null : Border.all(color: AppColors.border),
                            ),
                            child: Text(
                              '$page',
                              style: TextStyle(
                                fontSize: 12.5,
                                fontWeight: FontWeight.w700,
                                color: active ? Colors.white : AppColors.textSecondary,
                              ),
                            ),
                          ),
                        ),
                      );
                    }),
                  ),
                ),
              ),
              const SizedBox(width: 6),
              _pageNavButton(
                icon: Icons.chevron_right_rounded,
                enabled: currentPage < totalPages,
                onTap: () => setState(() => _currentPage = currentPage + 1),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _pageNavButton({
    required IconData icon,
    required bool enabled,
    required VoidCallback onTap,
  }) {
    return InkWell(
      borderRadius: BorderRadius.circular(8),
      onTap: enabled ? onTap : null,
      child: Container(
        width: 32,
        height: 32,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: enabled ? AppColors.surface : AppColors.background,
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: AppColors.border),
        ),
        child: Icon(
          icon,
          size: 18,
          color: enabled ? AppColors.textPrimary : AppColors.textMuted,
        ),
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
