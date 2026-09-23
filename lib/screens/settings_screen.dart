import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import '../theme/muciriz_theme.dart';
import '../utils/constants.dart';

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  bool _pushNotifications = true;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: MucirizTheme.background,
      appBar: AppBar(
        leading: IconButton(
          icon: const Icon(Icons.arrow_back),
          onPressed: () {
            if (context.canPop()) {
              context.pop();
            } else {
              context.go(Routes.profile);
            }
          },
        ),
        title: const Text('Settings',
            style: TextStyle(color: MucirizTheme.primary)),
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(1.0),
          child: Container(color: Colors.grey.shade200, height: 1.0),
        ),
      ),
      body: ListView(
        children: [
          _buildNotificationsSection(),
          _buildLegalSection(),
          _buildFooter(),
        ],
      ),
    );
  }

  Widget _buildNotificationsSection() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Padding(
          padding: EdgeInsets.only(left: 20.0, top: 16.0, bottom: 8.0),
          child: Text('NOTIFICATIONS',
              style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.bold,
                  color: MucirizTheme.primary,
                  letterSpacing: 0.5)),
        ),
        Container(
          color: MucirizTheme.surfaceLowest,
          padding: const EdgeInsets.symmetric(horizontal: 20.0, vertical: 12.0),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Row(
                children: [
                  Icon(Icons.notifications_none,
                      color: MucirizTheme.onSurfaceVariant),
                  SizedBox(width: 16),
                  Text('Push Notifications',
                      style: TextStyle(
                          fontSize: 16, color: MucirizTheme.onSurface)),
                ],
              ),
              Switch(
                value: _pushNotifications,
                onChanged: (val) => setState(() => _pushNotifications = val),
                activeColor: MucirizTheme.primaryContainer,
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildLegalSection() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Padding(
          padding: EdgeInsets.only(left: 20.0, top: 24.0, bottom: 8.0),
          child: Text('LEGAL',
              style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.bold,
                  color: MucirizTheme.primary,
                  letterSpacing: 0.5)),
        ),
        Container(
          color: MucirizTheme.surfaceLowest,
          child: Column(
            children: [
              _buildLegalRow(Icons.privacy_tip, 'Privacy Policy',
                  () => context.go(Routes.privacy)),
              const Divider(indent: 20, height: 1),
              _buildLegalRow(Icons.description, 'Terms & Conditions',
                  () => context.go(Routes.terms)),
              const Divider(indent: 20, height: 1),
              _buildLegalRow(Icons.info_outline, 'About Muciriz',
                  () => context.go(Routes.about)),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildLegalRow(IconData icon, String title, VoidCallback onTap) {
    return ListTile(
      leading: Icon(icon, color: MucirizTheme.onSurfaceVariant),
      title: Text(title,
          style: const TextStyle(fontSize: 16, color: MucirizTheme.onSurface)),
      trailing:
          const Icon(Icons.chevron_right, color: MucirizTheme.outline),
      onTap: onTap,
    );
  }



  Widget _buildFooter() {
    return const Padding(
      padding: EdgeInsets.symmetric(vertical: 32.0),
      child: Column(
        children: [
          Text('Muciriz',
              style: TextStyle(fontSize: 24, fontWeight: FontWeight.bold)),
          SizedBox(height: 4),
          Text('Version 1.0.0 (Build 12)',
              style: TextStyle(
                  fontSize: 12,
                  color: MucirizTheme.outline,
                  fontWeight: FontWeight.w500)),
        ],
      ),
    );
  }
}
