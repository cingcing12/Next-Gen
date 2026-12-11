import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../models/models.dart';
import '../providers/store_provider.dart';
import '../theme/app_theme.dart';

class AboutScreen extends StatelessWidget {
  const AboutScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final about = context.watch<StoreProvider>().aboutPage;
    final heroTitle = (about['heroTitle'] ?? 'About Next-Gen').toString();
    final heroDesc = (about['heroDescription'] ??
            'We believe that style is a way to say who you are without having to speak. Our mission is to provide premium, accessible fashion for both men and women, tailored for perfection.')
        .toString();
    final heroImage = normalizeImageUrl((about['heroImage'] ??
            'https://images.unsplash.com/photo-1441986300917-64674bd600d8?auto=format&fit=crop&q=80&w=1400')
        .toString());
    final valuesTitle = (about['valuesTitle'] ?? 'Why Shop With Us?').toString();
    final valuesDesc = (about['valuesDescription'] ??
            'We are dedicated to providing the best shopping experience possible, focusing on quality, sustainability, and outstanding customer service.')
        .toString();

    final rawValues = about['values'] is List ? about['values'] as List : [];
    final values = rawValues.isNotEmpty
        ? rawValues
        : [
            {
              'title': 'Premium Quality',
              'description': 'Carefully selected fabrics crafted for comfort and durability.',
            },
            {
              'title': 'Bakong KHQR Instant Pay',
              'description': 'Fast, verified cashless checkout across all Cambodian banks.',
            },
            {
              'title': 'Express Delivery',
              'description': 'Same-day delivery in Phnom Penh and 24–48h nationwide.',
            },
            {
              'title': '30-Day Exchange',
              'description': 'Easy size exchanges with original tags attached.',
            },
          ];

    return Scaffold(
      appBar: AppBar(
        title: const Text('About Next-Gen', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
        bottom: const PreferredSize(
          preferredSize: Size.fromHeight(1),
          child: Divider(height: 1, color: AppColors.border),
        ),
      ),
      body: ListView(
        children: [
          // Hero Banner
          SizedBox(
            height: 240,
            child: Stack(
              fit: StackFit.expand,
              children: [
                Image.network(
                  heroImage,
                  fit: BoxFit.cover,
                  errorBuilder: (_, _, _) => Container(color: AppColors.primary),
                ),
                Container(
                  color: AppColors.primary.withValues(alpha: 0.72),
                ),
                Padding(
                  padding: const EdgeInsets.all(24),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Text(
                        heroTitle,
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 24,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const SizedBox(height: 10),
                      Text(
                        heroDesc,
                        textAlign: TextAlign.center,
                        maxLines: 4,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(color: Colors.white70, fontSize: 13, height: 1.45),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),

          // Values Section
          Padding(
            padding: const EdgeInsets.all(20),
            child: Column(
              children: [
                Text(
                  valuesTitle,
                  textAlign: TextAlign.center,
                  style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800),
                ),
                const SizedBox(height: 8),
                Text(
                  valuesDesc,
                  textAlign: TextAlign.center,
                  style: const TextStyle(fontSize: 13, color: AppColors.textSecondary, height: 1.45),
                ),
                const SizedBox(height: 20),
                ...values.map((raw) {
                  final v = raw is Map ? raw : {};
                  return Container(
                    width: double.infinity,
                    margin: const EdgeInsets.only(bottom: 12),
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: AppColors.surface,
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: AppColors.border),
                    ),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Container(
                          width: 40,
                          height: 40,
                          decoration: BoxDecoration(
                            color: AppColors.surfaceAlt,
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: const Icon(Icons.verified_outlined, color: AppColors.primary, size: 20),
                        ),
                        const SizedBox(width: 14),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                (v['title'] ?? '').toString(),
                                style: const TextStyle(fontSize: 14.5, fontWeight: FontWeight.w700),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                (v['description'] ?? '').toString(),
                                style: const TextStyle(fontSize: 12.5, color: AppColors.textSecondary, height: 1.4),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  );
                }),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
