import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';
import 'package:provider/provider.dart';
import '../models/models.dart';
import '../providers/auth_provider.dart';
import '../providers/store_provider.dart';
import '../providers/theme_provider.dart';
import '../theme/app_theme.dart';
import '../widgets/app_toast.dart';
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
    if (isError) {
      AppToast.error(context, msg);
    } else {
      AppToast.success(context, msg);
    }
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

  Future<void> _openColorCustomizer() async {
    final themeProv = context.read<ThemeProvider>();
    Color draftColor = themeProv.accentColor;
    HSLColor hsl = HSLColor.fromColor(draftColor);
    final hexCtrl = TextEditingController(text: themeProv.hexCode);

    String toHex(Color c) =>
        '#${c.toARGB32().toRadixString(16).padLeft(8, '0').substring(2).toUpperCase()}';

    final selectedColor = await showModalBottomSheet<Color>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheetState) {
          final previewOnPrimary =
              draftColor.computeLuminance() > 0.55 ? AppColors.textPrimary : Colors.white;

          void applyDraft(Color c) {
            setSheetState(() {
              draftColor = c;
              hsl = HSLColor.fromColor(c);
              hexCtrl.text = toHex(c);
            });
          }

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
                          color: draftColor.withValues(alpha: 0.12),
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Icon(Icons.palette_outlined, size: 19, color: draftColor),
                      ),
                      const SizedBox(width: 10),
                      const Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Customize Button Color',
                              style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
                            ),
                            Text(
                              'Change all buttons & accent color across the app',
                              style: TextStyle(fontSize: 11.5, color: AppColors.textMuted),
                            ),
                          ],
                        ),
                      ),
                      IconButton(
                        onPressed: () => Navigator.pop(ctx),
                        icon: const Icon(Icons.close, size: 20, color: AppColors.textMuted),
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  const Divider(height: 1, color: AppColors.border),
                  const SizedBox(height: 16),

                  // Preset Swatches
                  const Text(
                    'PRESET COLORS',
                    style: TextStyle(
                      fontSize: 10.5,
                      fontWeight: FontWeight.w700,
                      color: AppColors.textMuted,
                      letterSpacing: 0.7,
                    ),
                  ),
                  const SizedBox(height: 10),
                  Wrap(
                    spacing: 10,
                    runSpacing: 10,
                    children: ThemeProvider.presets.map((preset) {
                      final active = preset.color.toARGB32() == draftColor.toARGB32();
                      return GestureDetector(
                        onTap: () => applyDraft(preset.color),
                        child: Tooltip(
                          message: preset.name,
                          child: Container(
                            width: 38,
                            height: 38,
                            decoration: BoxDecoration(
                              color: preset.color,
                              shape: BoxShape.circle,
                              border: Border.all(
                                color: active ? AppColors.textPrimary : Colors.white,
                                width: active ? 2.5 : 1.5,
                              ),
                              boxShadow: [
                                BoxShadow(
                                  color: preset.color.withValues(alpha: 0.35),
                                  blurRadius: active ? 8 : 3,
                                  offset: const Offset(0, 2),
                                ),
                              ],
                            ),
                            child: active
                                ? const Icon(Icons.check_rounded, size: 18, color: Colors.white)
                                : null,
                          ),
                        ),
                      );
                    }).toList(),
                  ),
                  const SizedBox(height: 18),

                  // Custom Sliders
                  const Text(
                    'CUSTOM COLOR PICKER',
                    style: TextStyle(
                      fontSize: 10.5,
                      fontWeight: FontWeight.w700,
                      color: AppColors.textMuted,
                      letterSpacing: 0.7,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      const SizedBox(
                        width: 68,
                        child: Text('Hue', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600)),
                      ),
                      Expanded(
                        child: Slider(
                          value: hsl.hue,
                          min: 0,
                          max: 360,
                          activeColor: draftColor,
                          onChanged: (v) => applyDraft(hsl.withHue(v).toColor()),
                        ),
                      ),
                    ],
                  ),
                  Row(
                    children: [
                      const SizedBox(
                        width: 68,
                        child: Text('Vividness', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600)),
                      ),
                      Expanded(
                        child: Slider(
                          value: hsl.saturation,
                          min: 0,
                          max: 1,
                          activeColor: draftColor,
                          onChanged: (v) => applyDraft(hsl.withSaturation(v).toColor()),
                        ),
                      ),
                    ],
                  ),
                  Row(
                    children: [
                      const SizedBox(
                        width: 68,
                        child: Text('Brightness', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600)),
                      ),
                      Expanded(
                        child: Slider(
                          value: hsl.lightness.clamp(0.12, 0.8),
                          min: 0.12,
                          max: 0.8,
                          activeColor: draftColor,
                          onChanged: (v) => applyDraft(hsl.withLightness(v).toColor()),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),

                  // Hex input + Live preview button
                  Row(
                    children: [
                      SizedBox(
                        width: 130,
                        child: TextField(
                          controller: hexCtrl,
                          maxLength: 7,
                          decoration: const InputDecoration(
                            labelText: 'Hex Code',
                            counterText: '',
                            isDense: true,
                          ),
                          onChanged: (val) {
                            final clean = val.trim().replaceFirst('#', '');
                            if (clean.length == 6) {
                              final parsed = int.tryParse(clean, radix: 16);
                              if (parsed != null) {
                                setSheetState(() {
                                  draftColor = Color(0xFF000000 | parsed);
                                  hsl = HSLColor.fromColor(draftColor);
                                });
                              }
                            }
                          },
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Container(
                          height: 44,
                          alignment: Alignment.center,
                          decoration: BoxDecoration(
                            color: draftColor,
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: Text(
                            'Preview Button',
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w700,
                              color: previewOnPrimary,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 20),

                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton(
                          onPressed: () => Navigator.pop(ctx, ThemeProvider.defaultColor),
                          style: OutlinedButton.styleFrom(
                            padding: const EdgeInsets.symmetric(vertical: 13),
                          ),
                          child: const Text('Reset'),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        flex: 2,
                        child: ElevatedButton(
                          onPressed: () => Navigator.pop(ctx, draftColor),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: draftColor,
                            foregroundColor: previewOnPrimary,
                            padding: const EdgeInsets.symmetric(vertical: 13),
                          ),
                          child: const Text('Apply Color'),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
    hexCtrl.dispose();
    if (selectedColor != null && mounted) {
      // Wait for the modal bottom sheet exit animation to finish unmounting
      await Future.delayed(const Duration(milliseconds: 280));
      if (!mounted) return;
      await themeProv.setAccentColor(selectedColor);
      if (mounted) {
        _showSnack(
          selectedColor.toARGB32() == ThemeProvider.defaultColor.toARGB32()
              ? 'Theme color reset to default'
              : 'Button color updated!',
        );
      }
    }
  }

  Future<void> _confirmLogout() async {
    final confirmed = await AppAlert.confirm(
      context,
      title: 'Sign out',
      message: 'Are you sure you want to sign out of your Next-Gen account?',
      confirmText: 'Sign out',
      icon: Icons.logout_rounded,
      isDanger: true,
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
                        Consumer<ThemeProvider>(
                          builder: (_, themeProv, _) => ListTile(
                            leading: const Icon(Icons.palette_outlined, size: 20, color: AppColors.textPrimary),
                            title: const Text('Button & Theme Color', style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600)),
                            subtitle: Text('Current: ${themeProv.hexCode}', style: const TextStyle(fontSize: 11.5, color: AppColors.textMuted)),
                            trailing: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Container(
                                  width: 18,
                                  height: 18,
                                  decoration: BoxDecoration(
                                    color: themeProv.accentColor,
                                    shape: BoxShape.circle,
                                    border: Border.all(color: AppColors.border),
                                  ),
                                ),
                                const SizedBox(width: 6),
                                const Icon(Icons.chevron_right, size: 18, color: AppColors.textMuted),
                              ],
                            ),
                            onTap: _openColorCustomizer,
                          ),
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
    final accent = Theme.of(context).colorScheme.primary;
    final onAccent = Theme.of(context).colorScheme.onPrimary;
    return GestureDetector(
      onTap: () => setState(() => _activeTab = index),
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 12),
        decoration: BoxDecoration(
          border: Border(
            bottom: BorderSide(
              color: active ? accent : Colors.transparent,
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
                color: active ? accent : AppColors.textSecondary,
              ),
            ),
            if (count != null) ...[
              const SizedBox(width: 6),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1.5),
                decoration: BoxDecoration(
                  color: active ? accent : AppColors.surfaceAlt,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Text(
                  '$count',
                  style: TextStyle(
                    fontSize: 10,
                    fontWeight: FontWeight.w700,
                    color: active ? onAccent : AppColors.textSecondary,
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
    final accent = Theme.of(context).colorScheme.primary;
    final onAccent = Theme.of(context).colorScheme.onPrimary;
    return Padding(
      padding: const EdgeInsets.only(right: 8),
      child: ChoiceChip(
        label: Text(label),
        selected: active,
        selectedColor: accent,
        checkmarkColor: onAccent,
        backgroundColor: AppColors.surfaceAlt,
        side: BorderSide.none,
        labelStyle: TextStyle(
          fontSize: 12,
          fontWeight: FontWeight.w600,
          color: active ? onAccent : AppColors.textPrimary,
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
                              color: active ? Theme.of(context).colorScheme.primary : Colors.transparent,
                              borderRadius: BorderRadius.circular(8),
                              border: active ? null : Border.all(color: AppColors.border),
                            ),
                            child: Text(
                              '$page',
                              style: TextStyle(
                                fontSize: 12.5,
                                fontWeight: FontWeight.w700,
                                color: active ? Theme.of(context).colorScheme.onPrimary : AppColors.textSecondary,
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

  void _showTrackModal(Map<String, dynamic> order) {
    const indigo = Color(0xFF4F46E5);
    final id = (order['_id'] ?? '').toString();
    final shortId = id.length >= 8 ? id.substring(id.length - 8).toUpperCase() : id;
    final isPaid = order['isPaid'] == true;
    final isDelivered = order['isDelivered'] == true;
    final courier = (order['deliveryCompany'] ?? 'Standard').toString();
    final createdAt = _formatOrderDate((order['createdAt'] ?? '').toString());
    final paidAt = _formatOrderDate((order['paidAt'] ?? '').toString());
    final deliveredAt = _formatOrderDate((order['deliveredAt'] ?? '').toString());

    showDialog(
      context: context,
      builder: (ctx) => Dialog(
        backgroundColor: AppColors.surface,
        insetPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(22, 20, 22, 22),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'Track Order Delivery',
                          style: TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.w700,
                            color: AppColors.textPrimary,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          '#$shortId',
                          style: const TextStyle(
                            fontSize: 12,
                            color: AppColors.textMuted,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    onPressed: () => Navigator.pop(ctx),
                    icon: const Icon(Icons.close_rounded, size: 22, color: AppColors.textMuted),
                    padding: EdgeInsets.zero,
                    constraints: const BoxConstraints(),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              const Divider(height: 1, color: Color(0xFFF1F5F9)),
              const SizedBox(height: 20),

              _trackStep(
                title: 'Order Placed',
                subtitle: 'Order received and logged in system.',
                timestamp: createdAt,
                completed: true,
                icon: Icons.check_rounded,
                showLine: true,
                lineActive: isPaid,
              ),
              _trackStep(
                title: 'Payment Confirmed',
                subtitle: isPaid ? 'Transaction verified.' : 'Awaiting payment verification.',
                timestamp: isPaid ? paidAt : '',
                completed: isPaid,
                icon: isPaid ? Icons.check_rounded : Icons.schedule_rounded,
                showLine: true,
                lineActive: isDelivered,
              ),
              _trackStep(
                title: 'Dispatched via $courier',
                subtitle: 'Package handed over to delivery branch.',
                timestamp: '',
                completed: isDelivered,
                icon: Icons.local_shipping_outlined,
                showLine: true,
                lineActive: isDelivered,
              ),
              _trackStep(
                title: isDelivered ? 'Delivered' : 'Out For Delivery',
                subtitle: isDelivered ? 'Package delivered to recipient.' : 'Courier is en route.',
                timestamp: isDelivered ? deliveredAt : '',
                completed: isDelivered,
                icon: isDelivered ? Icons.check_rounded : Icons.check_circle_outline_rounded,
                showLine: false,
                lineActive: false,
              ),

              const SizedBox(height: 22),
              SizedBox(
                width: double.infinity,
                height: 46,
                child: ElevatedButton(
                  onPressed: () => Navigator.pop(ctx),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: indigo,
                    foregroundColor: Colors.white,
                    elevation: 0,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  child: const Text(
                    'Got It',
                    style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _trackStep({
    required String title,
    required String subtitle,
    required String timestamp,
    required bool completed,
    required IconData icon,
    required bool showLine,
    required bool lineActive,
  }) {
    const indigo = Color(0xFF4F46E5);
    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Column(
            children: [
              Container(
                width: 32,
                height: 32,
                decoration: BoxDecoration(
                  color: completed ? indigo : AppColors.surface,
                  shape: BoxShape.circle,
                  border: completed
                      ? null
                      : Border.all(color: const Color(0xFFCBD5E1), width: 1.5),
                ),
                child: Icon(
                  icon,
                  size: 16,
                  color: completed ? Colors.white : const Color(0xFF94A3B8),
                ),
              ),
              if (showLine)
                Expanded(
                  child: Container(
                    width: 2.5,
                    margin: const EdgeInsets.symmetric(vertical: 4),
                    color: lineActive ? indigo : const Color(0xFFE2E8F0),
                  ),
                ),
            ],
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Padding(
              padding: EdgeInsets.only(bottom: showLine ? 22 : 0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: const TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w700,
                      color: AppColors.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    subtitle,
                    style: const TextStyle(
                      fontSize: 12,
                      color: AppColors.textSecondary,
                    ),
                  ),
                  if (timestamp.isNotEmpty) ...[
                    const SizedBox(height: 3),
                    Text(
                      timestamp,
                      style: const TextStyle(
                        fontSize: 11,
                        color: AppColors.textMuted,
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  String _formatOrderDate(String raw) {
    final dt = DateTime.tryParse(raw)?.toLocal();
    if (dt == null) return raw.length >= 10 ? raw.substring(0, 10) : '';
    const months = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];
    final hour12 = (dt.hour % 12 == 0 ? 12 : dt.hour % 12).toString().padLeft(2, '0');
    final min = dt.minute.toString().padLeft(2, '0');
    final ampm = dt.hour >= 12 ? 'PM' : 'AM';
    return '${months[dt.month - 1]} ${dt.day}, ${dt.year}, $hour12:$min $ampm';
  }

  Color _dotColor(String name) {
    final n = name.trim().toLowerCase();
    const map = {
      'black': Color(0xFF0F172A),
      'white': Color(0xFFF8FAFC),
      'brown': Color(0xFF5C3A21),
      'beige': Color(0xFFD6C5B3),
      'gray': Color(0xFF64748B),
      'grey': Color(0xFF64748B),
      'navy': Color(0xFF1E3A8A),
      'blue': Color(0xFF2563EB),
      'red': Color(0xFFDC2626),
      'green': Color(0xFF16A34A),
      'pink': Color(0xFFEC4899),
      'purple': Color(0xFF7C3AED),
      'yellow': Color(0xFFEAB308),
    };
    return map[n] ?? const Color(0xFF94A3B8);
  }

  Widget _buildWebStyleOrderCard(Map<String, dynamic> order) {
    const indigo = Color(0xFF4F46E5);
    const indigoBg = Color(0xFFEEF2FF);

    final id = (order['_id'] ?? '').toString();
    final shortId = id.length >= 8 ? id.substring(id.length - 8).toUpperCase() : id;
    final isPaid = order['isPaid'] == true;
    final isDelivered = order['isDelivered'] == true;
    final total = double.tryParse((order['totalPrice'] ?? 0).toString()) ?? 0;
    final items = order['orderItems'] is List ? order['orderItems'] as List : [];
    final createdAt = (order['createdAt'] ?? '').toString();
    final dateLabel = _formatOrderDate(createdAt);
    final courier = (order['deliveryCompany'] ?? 'Standard').toString().toUpperCase();
    final statusLabel = isDelivered ? 'DELIVERED' : 'TRANSIT';
    final shipping = order['shippingAddress'] is Map ? order['shippingAddress'] as Map : const {};
    final recipientName = (shipping['fullName'] ?? '').toString();
    final recipientPhone = (shipping['phone'] ?? '').toString();
    final recipientAddress = (shipping['address'] ?? '').toString();

    return Container(
      margin: const EdgeInsets.only(bottom: 14),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: const Color(0xFFF1F5F9)),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF0F172A).withValues(alpha: 0.03),
            blurRadius: 16,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Top Header: Icon + Order ID + Copy + Timestamp
          Padding(
            padding: const EdgeInsets.fromLTRB(18, 18, 18, 12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      width: 38,
                      height: 38,
                      decoration: BoxDecoration(
                        color: indigoBg.withValues(alpha: 0.7),
                        shape: BoxShape.circle,
                        border: Border.all(color: const Color(0xFFE0E7FF), width: 0.8),
                      ),
                      child: const Icon(Icons.shopping_bag_outlined, size: 17, color: indigo),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Text(
                                '#$shortId',
                                style: const TextStyle(
                                  fontSize: 13.5,
                                  fontWeight: FontWeight.w700,
                                  color: AppColors.textPrimary,
                                  letterSpacing: 0.3,
                                ),
                              ),
                              const SizedBox(width: 6),
                              GestureDetector(
                                onTap: () {
                                  Clipboard.setData(ClipboardData(text: id));
                                  _showSnack('Order ID copied');
                                },
                                child: const Icon(
                                  Icons.copy_rounded,
                                  size: 13.5,
                                  color: AppColors.textMuted,
                                ),
                              ),
                            ],
                          ),
                          if (dateLabel.isNotEmpty) ...[
                            const SizedBox(height: 2),
                            Row(
                              children: [
                                const Icon(Icons.access_time_rounded, size: 12, color: AppColors.textMuted),
                                const SizedBox(width: 4),
                                Text(
                                  dateLabel,
                                  style: const TextStyle(
                                    fontSize: 11,
                                    color: AppColors.textSecondary,
                                    fontWeight: FontWeight.w400,
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),

                // Status Line: Truck + Courier • PAID/PENDING • TRANSIT/DELIVERED
                Wrap(
                  crossAxisAlignment: WrapCrossAlignment.center,
                  spacing: 7,
                  runSpacing: 4,
                  children: [
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(Icons.local_shipping_outlined, size: 13, color: AppColors.textMuted),
                        const SizedBox(width: 5),
                        Text(
                          courier,
                          style: const TextStyle(
                            fontSize: 10,
                            fontWeight: FontWeight.w600,
                            color: AppColors.textSecondary,
                            letterSpacing: 0.5,
                          ),
                        ),
                      ],
                    ),
                    _dotStatus(
                      isPaid ? 'PAID' : 'PENDING',
                      isPaid ? AppColors.success : AppColors.warning,
                    ),
                    _dotStatus(
                      statusLabel,
                      isDelivered ? AppColors.success : AppColors.textMuted,
                    ),
                  ],
                ),
              ],
            ),
          ),

          // Order Items
          if (items.isNotEmpty)
            Padding(
              padding: const EdgeInsets.fromLTRB(18, 2, 18, 16),
              child: Column(
                children: items.whereType<Map>().take(2).map((item) {
                  final thumb = normalizeImageUrl((item['image'] ?? '').toString());
                  final qty = int.tryParse((item['qty'] ?? 1).toString()) ?? 1;
                  final price = double.tryParse((item['price'] ?? 0).toString()) ?? 0;
                  final linePrice = price * qty;
                  final size = (item['size'] ?? '').toString();
                  final color = (item['color'] ?? '').toString();
                  return Padding(
                    padding: const EdgeInsets.only(top: 6),
                    child: Row(
                      children: [
                        ClipRRect(
                          borderRadius: BorderRadius.circular(10),
                          child: Container(
                            width: 54,
                            height: 54,
                            color: AppColors.surfaceAlt,
                            child: thumb.isNotEmpty
                                ? Image.network(
                                    thumb,
                                    fit: BoxFit.cover,
                                    errorBuilder: (_, _, _) =>
                                        const Icon(Icons.shopping_bag_outlined, size: 20),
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
                                (item['name'] ?? '').toString(),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  fontSize: 12.5,
                                  fontWeight: FontWeight.w700,
                                  color: AppColors.textPrimary,
                                  letterSpacing: 0.1,
                                ),
                              ),
                              const SizedBox(height: 4),
                              Wrap(
                                crossAxisAlignment: WrapCrossAlignment.center,
                                spacing: 6,
                                children: [
                                  Text(
                                    'Qty: $qty',
                                    style: const TextStyle(fontSize: 11, color: AppColors.textSecondary),
                                  ),
                                  if (size.isNotEmpty) ...[
                                    const Text('|', style: TextStyle(fontSize: 10, color: AppColors.border)),
                                    Text(
                                      size,
                                      style: const TextStyle(fontSize: 11, color: AppColors.textSecondary),
                                    ),
                                  ],
                                  if (color.isNotEmpty && color.toLowerCase() != 'default') ...[
                                    const Text('|', style: TextStyle(fontSize: 10, color: AppColors.border)),
                                    Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        Container(
                                          width: 8.5,
                                          height: 8.5,
                                          decoration: BoxDecoration(
                                            color: _dotColor(color),
                                            shape: BoxShape.circle,
                                            border: Border.all(color: AppColors.border, width: 0.8),
                                          ),
                                        ),
                                        const SizedBox(width: 4),
                                        Text(
                                          color,
                                          style: const TextStyle(fontSize: 11, color: AppColors.textSecondary),
                                        ),
                                      ],
                                    ),
                                  ],
                                ],
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 8),
                        Text(
                          '\$${linePrice.toStringAsFixed(2)}',
                          style: const TextStyle(
                            fontSize: 13.5,
                            fontWeight: FontWeight.w700,
                            color: AppColors.textPrimary,
                          ),
                        ),
                      ],
                    ),
                  );
                }).toList(),
              ),
            ),

          if (items.length > 2)
            Padding(
              padding: const EdgeInsets.fromLTRB(18, 0, 18, 12),
              child: Text(
                '+${items.length - 2} more item(s)',
                style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: indigo),
              ),
            ),

          const Divider(height: 1, color: Color(0xFFF1F5F9)),

          // Shipping Address Row
          if (recipientName.isNotEmpty || recipientAddress.isNotEmpty)
            Padding(
              padding: const EdgeInsets.fromLTRB(18, 14, 18, 2),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Padding(
                    padding: EdgeInsets.only(top: 1),
                    child: Icon(Icons.location_on_outlined, size: 15, color: AppColors.textMuted),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text.rich(
                          TextSpan(
                            children: [
                              TextSpan(
                                text: recipientName.isNotEmpty ? recipientName : 'Customer',
                                style: const TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w600,
                                  color: AppColors.textPrimary,
                                ),
                              ),
                              if (recipientPhone.isNotEmpty)
                                TextSpan(
                                  text: ' ($recipientPhone)',
                                  style: const TextStyle(
                                    fontSize: 11.5,
                                    fontWeight: FontWeight.w400,
                                    color: AppColors.textMuted,
                                  ),
                                ),
                            ],
                          ),
                        ),
                        if (recipientAddress.isNotEmpty) ...[
                          const SizedBox(height: 2),
                          Text(
                            recipientAddress,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(fontSize: 11, color: AppColors.textMuted),
                          ),
                        ],
                      ],
                    ),
                  ),
                ],
              ),
            ),

          // Footer: Total + Track & Open Invoice Buttons
          Padding(
            padding: const EdgeInsets.fromLTRB(18, 14, 18, 16),
            child: Row(
              children: [
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      isPaid ? 'TOTAL PAID' : 'TOTAL DUE',
                      style: const TextStyle(
                        fontSize: 9,
                        fontWeight: FontWeight.w600,
                        color: AppColors.textMuted,
                        letterSpacing: 0.7,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '\$${total.toStringAsFixed(2)}',
                      style: const TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w700,
                        color: AppColors.textPrimary,
                      ),
                    ),
                  ],
                ),
                const Spacer(),
                InkWell(
                  borderRadius: BorderRadius.circular(9),
                  onTap: () => _showTrackModal(order),
                  child: Container(
                    height: 34,
                    padding: const EdgeInsets.symmetric(horizontal: 14),
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: AppColors.surface,
                      borderRadius: BorderRadius.circular(9),
                      border: Border.all(color: const Color(0xFFE2E8F0)),
                    ),
                    child: const Text(
                      'Track',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: AppColors.textPrimary,
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                InkWell(
                  borderRadius: BorderRadius.circular(9),
                  onTap: () {
                    Navigator.push(
                      context,
                      MaterialPageRoute(builder: (_) => OrderDetailScreen(order: order)),
                    );
                  },
                  child: Container(
                    width: 36,
                    height: 34,
                    decoration: BoxDecoration(
                      color: Theme.of(context).colorScheme.primary,
                      borderRadius: BorderRadius.circular(9),
                    ),
                    child: Icon(Icons.open_in_new_rounded, size: 16, color: Theme.of(context).colorScheme.onPrimary),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _dotStatus(String label, Color color) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 5.5,
          height: 5.5,
          decoration: BoxDecoration(color: color, shape: BoxShape.circle),
        ),
        const SizedBox(width: 4),
        Text(
          label,
          style: TextStyle(
            fontSize: 10.5,
            fontWeight: FontWeight.w700,
            color: color,
            letterSpacing: 0.4,
          ),
        ),
      ],
    );
  }
}
