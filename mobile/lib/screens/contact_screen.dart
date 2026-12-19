import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../providers/auth_provider.dart';
import '../services/api_service.dart';
import '../theme/app_theme.dart';
import '../widgets/app_toast.dart';

class ContactScreen extends StatefulWidget {
  const ContactScreen({super.key});

  @override
  State<ContactScreen> createState() => _ContactScreenState();
}

class _ContactScreenState extends State<ContactScreen> {
  final _nameCtrl = TextEditingController();
  final _phoneCtrl = TextEditingController();
  final _emailCtrl = TextEditingController();
  final _msgCtrl = TextEditingController();

  String _selectedTopic = 'Order Status';
  bool _submitting = false;

  final List<String> _topics = const [
    'Order Status',
    'Bakong KHQR Payment',
    'Size & Fitting',
    'Returns & Exchange',
    'General Inquiry',
  ];

  final List<Map<String, dynamic>> _faqs = [
    {
      'q': 'How fast is delivery across Cambodia?',
      'a': 'Phnom Penh orders arrive within 2–4 hours or same-day. Provincial orders via Vireak Buntham Express or J&T Express arrive within 24–48 hours with tracking.',
      'open': true,
    },
    {
      'q': 'How does Bakong KHQR payment work?',
      'a': 'At checkout, a dynamic KHQR code is generated for your exact order total. Scan it with any Cambodian banking app (ABA, ACLEDA, Wing, Canadia, etc.) for instant verification.',
      'open': false,
    },
    {
      'q': 'What is your size exchange and return policy?',
      'a': 'We offer a 30-day exchange policy. Keep original tags attached and contact us with your Order ID to arrange a courier exchange.',
      'open': false,
    },
    {
      'q': 'Can I inspect items before paying Cash on Delivery?',
      'a': 'Yes. For Cash on Delivery (COD) orders in Phnom Penh, you may check the package with our rider before completing payment.',
      'open': false,
    },
  ];

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final user = context.read<AuthProvider>().user;
      if (user != null) {
        if (_nameCtrl.text.isEmpty && user.fullName.isNotEmpty) {
          _nameCtrl.text = user.fullName;
        }
        if (_emailCtrl.text.isEmpty && user.email.isNotEmpty) {
          _emailCtrl.text = user.email;
        }
        final contact = user.phone.isNotEmpty
            ? user.phone
            : user.telegramUsername;
        if (_phoneCtrl.text.isEmpty && contact.isNotEmpty) {
          _phoneCtrl.text = contact;
        }
      }
    });
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _phoneCtrl.dispose();
    _emailCtrl.dispose();
    _msgCtrl.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_nameCtrl.text.trim().isEmpty ||
        _emailCtrl.text.trim().isEmpty ||
        _msgCtrl.text.trim().isEmpty) {
      AppToast.error(context, 'Please fill out your name, email, and message.');
      return;
    }

    setState(() => _submitting = true);
    try {
      await ApiService.post(
        '/contact',
        {
          'topic': _selectedTopic,
          'name': _nameCtrl.text.trim(),
          'phone': _phoneCtrl.text.trim(),
          'email': _emailCtrl.text.trim(),
          'message': _msgCtrl.text.trim(),
          'source': 'mobile',
        },
        auth: true,
      );
      if (!mounted) return;
      setState(() {
        _nameCtrl.clear();
        _phoneCtrl.clear();
        _emailCtrl.clear();
        _msgCtrl.clear();
        _selectedTopic = 'Order Status';
      });
      AppToast.success(
        context,
        'Our team will respond within 1 hour.',
        title: 'Message sent',
      );
    } catch (e) {
      if (!mounted) return;
      AppToast.error(
        context,
        e is ApiException ? e.message : 'Failed to send message. Please try again.',
      );
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Contact & Support', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
        bottom: const PreferredSize(
          preferredSize: Size.fromHeight(1),
          child: Divider(height: 1, color: AppColors.border),
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          const Text(
            'Contact Us',
            style: TextStyle(fontSize: 22, fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 4),
          const Text(
            'Questions about sizing, delivery, or Bakong KHQR checkout? Reach our Phnom Penh team below.',
            style: TextStyle(fontSize: 13, color: AppColors.textSecondary, height: 1.4),
          ),
          const SizedBox(height: 16),

          // Direct Contact Cards
          _channelCard(Icons.chat_bubble_outline, 'Telegram', '@nextgen_support', 'Replies under 5 mins'),
          const SizedBox(height: 10),
          _channelCard(Icons.phone_outlined, 'Phone', '+855 12 345 678', 'Daily, 8:00 AM – 9:00 PM'),
          const SizedBox(height: 10),
          _channelCard(Icons.mail_outline, 'Email', 'support@nextgen.com', 'Orders & wholesale'),

          const SizedBox(height: 16),

          // Showroom & Delivery Partners
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: AppColors.surface,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: AppColors.border),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Row(
                  children: [
                    Icon(Icons.location_on_outlined, size: 18),
                    SizedBox(width: 8),
                    Text('Showroom & Pickup', style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700)),
                  ],
                ),
                const SizedBox(height: 6),
                const Text(
                  'Street 302, Boeung Keng Kang 1 (BKK1), Khan Chamkarmon, Phnom Penh 120102',
                  style: TextStyle(fontSize: 12.5, color: AppColors.textSecondary, height: 1.4),
                ),
                const Divider(height: 22, color: AppColors.border),
                const Text('Delivery partners', style: TextStyle(fontSize: 12, color: AppColors.textSecondary, fontWeight: FontWeight.w600)),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: const [
                    _TagChip('Vireak Buntham'),
                    _TagChip('J&T Express'),
                    _TagChip('GrabExpress'),
                  ],
                ),
              ],
            ),
          ),

          const SizedBox(height: 16),

          // FAQ Accordion
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: AppColors.surface,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: AppColors.border),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('Frequently Asked Questions', style: TextStyle(fontSize: 14.5, fontWeight: FontWeight.w700)),
                const SizedBox(height: 8),
                ...List.generate(_faqs.length, (i) {
                  final faq = _faqs[i];
                  final open = faq['open'] == true;
                  return Column(
                    children: [
                      if (i > 0) const Divider(height: 1, color: AppColors.border),
                      InkWell(
                        onTap: () => setState(() => faq['open'] = !open),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(vertical: 12),
                          child: Row(
                            children: [
                              Expanded(
                                child: Text(
                                  faq['q'].toString(),
                                  style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
                                ),
                              ),
                              Icon(open ? Icons.expand_less : Icons.expand_more, size: 18, color: AppColors.textSecondary),
                            ],
                          ),
                        ),
                      ),
                      if (open)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 12),
                          child: Text(
                            faq['a'].toString(),
                            style: const TextStyle(fontSize: 12.5, color: AppColors.textSecondary, height: 1.4),
                          ),
                        ),
                    ],
                  );
                }),
              ],
            ),
          ),

          const SizedBox(height: 16),

          // Send a message form
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: AppColors.surface,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: AppColors.border),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('Send a message', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
                const SizedBox(height: 4),
                const Text('Fill out the form below and our team will reply shortly.', style: TextStyle(fontSize: 12.5, color: AppColors.textSecondary)),
                const SizedBox(height: 14),
                const Text('Topic', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600)),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: _topics.map((t) {
                    final active = _selectedTopic == t;
                    return ChoiceChip(
                      label: Text(t),
                      selected: active,
                      selectedColor: AppColors.primary,
                      backgroundColor: AppColors.surfaceAlt,
                      side: BorderSide.none,
                      labelStyle: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: active ? Colors.white : AppColors.textPrimary,
                      ),
                      onSelected: (_) => setState(() => _selectedTopic = t),
                    );
                  }).toList(),
                ),
                const SizedBox(height: 14),
                TextField(
                  controller: _nameCtrl,
                  decoration: const InputDecoration(labelText: 'Full name *', hintText: 'Your full name'),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: _phoneCtrl,
                  decoration: const InputDecoration(labelText: 'Phone or Telegram', hintText: '+855 12 345 678'),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: _emailCtrl,
                  keyboardType: TextInputType.emailAddress,
                  decoration: const InputDecoration(labelText: 'Email *', hintText: 'name@example.com'),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: _msgCtrl,
                  maxLines: 4,
                  decoration: const InputDecoration(
                    labelText: 'Message *',
                    hintText: 'How can we help? Include your Order ID if asking about an order.',
                    alignLabelWithHint: true,
                  ),
                ),
                const SizedBox(height: 16),
                SizedBox(
                  width: double.infinity,
                  child: ElevatedButton(
                    onPressed: _submitting ? null : _submit,
                    child: _submitting
                        ? const SizedBox(
                            height: 18,
                            width: 18,
                            child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                          )
                        : const Text('Send message'),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _channelCard(IconData icon, String title, String value, String subtitle) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.border),
      ),
      child: Row(
        children: [
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              color: AppColors.surfaceAlt,
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(icon, size: 20, color: AppColors.primary),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w700)),
                Text(value, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: AppColors.textPrimary)),
                Text(subtitle, style: const TextStyle(fontSize: 11.5, color: AppColors.textMuted)),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _TagChip extends StatelessWidget {
  final String label;
  const _TagChip(this.label);

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: AppColors.surfaceAlt,
        borderRadius: BorderRadius.circular(6),
      ),
      child: Text(label, style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w600)),
    );
  }
}
