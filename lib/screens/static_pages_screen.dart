import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import '../theme/muciriz_theme.dart';
import '../utils/constants.dart';

enum StaticPageType { privacy, terms, about }

class StaticPagesScreen extends StatelessWidget {
  final StaticPageType pageType;
  const StaticPagesScreen({super.key, required this.pageType});

  String get _title {
    switch (pageType) {
      case StaticPageType.privacy:
        return 'Privacy Policy';
      case StaticPageType.terms:
        return 'Terms & Conditions';
      case StaticPageType.about:
        return 'About Muciriz';
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: MucirizTheme.surfaceLowest,
      appBar: AppBar(
        leading: IconButton(
          icon: const Icon(Icons.arrow_back),
          onPressed: () => context.go(Routes.settings),
        ),
        title: Text(_title, style: const TextStyle(color: MucirizTheme.onSurface)),
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(1.0),
          child: Container(color: Colors.grey.shade200, height: 1.0),
        ),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.symmetric(horizontal: 20.0, vertical: 24.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('EFFECTIVE DATE: JULY 19, 2026',
                style: TextStyle(
                    fontSize: 10,
                    fontWeight: FontWeight.bold,
                    color: MucirizTheme.outline,
                    letterSpacing: 1.2)),
            const SizedBox(height: 8),
            Text(_title,
                style: const TextStyle(
                    fontSize: 32,
                    fontWeight: FontWeight.bold,
                    color: MucirizTheme.onSurface,
                    letterSpacing: -0.5)),
            const SizedBox(height: 8),
            Container(
                width: 48,
                height: 4,
                decoration: BoxDecoration(
                    color: MucirizTheme.primaryContainer,
                    borderRadius: BorderRadius.circular(2))),
            const SizedBox(height: 24),
            _buildContent(),
          ],
        ),
      ),
    );
  }

  Widget _buildContent() {
    final sections = _sectionsForType();
    return Container(
      padding: const EdgeInsets.all(20.0),
      decoration: BoxDecoration(
        color: MucirizTheme.surfaceLowest,
        border: Border.all(color: Colors.grey.shade200),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          for (final section in sections) ...[
            _buildSectionHeader(section.$1),
            const SizedBox(height: 12),
            Text(section.$2,
                style: const TextStyle(
                    fontSize: 14,
                    color: MucirizTheme.onSurfaceVariant,
                    height: 1.5)),
            const SizedBox(height: 24),
          ],
        ],
      ),
    );
  }

  List<(String, String)> _sectionsForType() {
    switch (pageType) {
      case StaticPageType.privacy:
        return [
          (
            '1. Information We Collect',
            'We collect information you provide directly to us when you create an account, such as your name, delivery address, and mobile number. This ensures we can provide a personalized and efficient service tailored to your location.'
          ),
          (
            '2. How We Use Your Information',
            'We use your delivery address to fulfill orders and your mobile number for order updates and customer support. By using Muciriz, you consent to receive transactional communications regarding your purchases and account status.'
          ),
          (
            '3. Contact Us',
            'If you have any questions about this Privacy Policy, please contact our support team via the help center or our official channel.'
          ),
        ];
      case StaticPageType.terms:
        return [
          (
            '1. Acceptance of Terms',
            'By accessing and using Muciriz, you accept and agree to be bound by these terms and conditions. If you do not agree, please do not use the service.'
          ),
          (
            '2. Orders and Delivery',
            'All orders are subject to availability and confirmation. Delivery times are estimates. We reserve the right to refuse or cancel any order for reasons including product availability or errors in pricing.'
          ),
          (
            '3. Pricing and Payment',
            'All prices are listed in Indian Rupees and include applicable taxes. Payment can be made via UPI or Cash at the time of order fulfillment.'
          ),
        ];
      case StaticPageType.about:
        return [
          (
            'Our Mission',
            'Muciriz connects you directly to verified local fishermen, farmers, and producers, bringing the freshest seafood, meat, and organic produce straight to your doorstep.'
          ),
          (
            'Cold Chain Pledge',
            'We maintain a strict 100% chilled supply chain to ensure peak freshness for every item, from harbor to your kitchen.'
          ),
          (
            'Sustainability',
            'We partner with artisanal fishers and organic farming cooperatives who use sustainable, traceable practices that respect both people and the environment.'
          ),
        ];
    }
  }

  Widget _buildSectionHeader(String text) {
    return Row(
      children: [
        Container(
            width: 6,
            height: 20,
            decoration: BoxDecoration(
                color: MucirizTheme.primary,
                borderRadius: BorderRadius.circular(3))),
        const SizedBox(width: 8),
        Expanded(
          child: Text(text,
              style: const TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.bold,
                  color: MucirizTheme.onSurface)),
        ),
      ],
    );
  }
}
