import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';
import 'package:google_fonts/google_fonts.dart';
import '../theme/muciriz_theme.dart';
import '../state/auth_notifier.dart';
import '../utils/api_service.dart';
import '../utils/constants.dart';

class ProfileScreen extends StatefulWidget {
  const ProfileScreen({super.key});

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  bool _hasActiveMembership = false;
  String? _lastToken;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final auth = Provider.of<AuthNotifier>(context);
    if (auth.token != _lastToken) {
      _lastToken = auth.token;
      if (_lastToken != null && _lastToken!.isNotEmpty) {
        _loadMembership();
      } else {
        setState(() {
          _hasActiveMembership = false;
        });
      }
    }
  }

  Future<void> _loadMembership() async {
    if (!mounted) return;
    try {
      final res = await ApiService.getActiveMembership(_lastToken!);
      if (res != null && res['active'] == true) {
        if (mounted) {
          setState(() {
            _hasActiveMembership = true;
          });
        }
      } else {
        if (mounted) {
          setState(() {
            _hasActiveMembership = false;
          });
        }
      }
    } catch (e) {
      debugPrint('Error loading membership in profile screen: $e');
    }
  }

  void _showLogoutConfirmation(BuildContext context) {
    showDialog(
      context: context,
      builder: (BuildContext context) {
        return Dialog(
          shape: const RoundedRectangleBorder(
            borderRadius: BorderRadius.all(Radius.circular(12.0)),
          ),
          backgroundColor: Colors.white,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Padding(
                padding: EdgeInsets.all(24.0),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Logout',
                      style: TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.bold,
                        color: MucirizTheme.onSurface,
                      ),
                    ),
                    SizedBox(height: 12),
                    Text(
                      'Are you sure you want to logout?',
                      style: TextStyle(
                        fontSize: 14,
                        color: MucirizTheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
              const Divider(height: 1, thickness: 1),
              Row(
                children: [
                  Expanded(
                    child: TextButton(
                      onPressed: () => Navigator.of(context).pop(),
                      style: TextButton.styleFrom(
                        padding: const EdgeInsets.symmetric(vertical: 16),
                        shape: const RoundedRectangleBorder(
                          borderRadius: BorderRadius.only(
                            bottomLeft: Radius.circular(12),
                          ),
                        ),
                      ),
                      child: const Text(
                        'Cancel',
                        style: TextStyle(
                          fontSize: 16,
                          color: MucirizTheme.onSurfaceVariant,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ),
                  ),
                  Container(
                    width: 1,
                    height: 48,
                    color: MucirizTheme.outlineVariant.withValues(alpha: 0.5),
                  ),
                  Expanded(
                    child: TextButton(
                      onPressed: () {
                        Navigator.of(context).pop();
                        context.read<AuthNotifier>().logout();
                        context.go(Routes.splash);
                      },
                      style: TextButton.styleFrom(
                        padding: const EdgeInsets.symmetric(vertical: 16),
                        shape: const RoundedRectangleBorder(
                          borderRadius: BorderRadius.only(
                            bottomRight: Radius.circular(12),
                          ),
                        ),
                      ),
                      child: const Text(
                        'Logout',
                        style: TextStyle(
                          fontSize: 16,
                          color: MucirizTheme.error,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthNotifier>();
    return Scaffold(
      appBar: AppBar(
        automaticallyImplyLeading: false,
        title: const Text('Profile',
            style: TextStyle(color: MucirizTheme.primary, fontSize: 24)),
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
            _buildProfileCard(auth),
            const SizedBox(height: 24),
            const Text('Account Activity',
                style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.bold,
                    color: MucirizTheme.onSurfaceVariant)),
            const SizedBox(height: 12),
            _buildActivityButton(
              icon: Icons.receipt_long,
              title: 'Order History',
              color: MucirizTheme.primary,
              onTap: () => context.go(Routes.orders),
            ),
            _buildActivityButton(
              icon: Icons.notifications_none,
              title: 'Notifications',
              color: Colors.grey.shade600,
              onTap: () => context.push(Routes.notifications),
            ),
            _buildActivityButton(
              icon: Icons.settings,
              title: 'Settings',
              color: Colors.grey.shade600,
              onTap: () => context.push(Routes.settings),
            ),
            const SizedBox(height: 32),
            Center(
              child: Column(
                children: [
                  TextButton(
                    onPressed: () => _showLogoutConfirmation(context),
                    child: const Text('Logout',
                        style: TextStyle(
                            color: MucirizTheme.error,
                            fontWeight: FontWeight.bold,
                            fontSize: 14)),
                  ),
                  const SizedBox(height: 8),
                  const Text('App Version 2.4.1',
                       style: TextStyle(
                          fontSize: 11,
                          color: MucirizTheme.outline,
                          fontWeight: FontWeight.w600)),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildProfileCard(AuthNotifier auth) {
    return Container(
      padding: const EdgeInsets.all(20.0),
      decoration: BoxDecoration(
        color: MucirizTheme.surfaceLowest,
        border: Border.all(color: Colors.grey.shade200),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 72,
                height: 72,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  border: Border.all(color: const Color(0xFFDCDCDC)),
                  color: const Color(0xFFEAEAEA),
                ),
                alignment: Alignment.center,
                child: Text(
                  (() {
                    final name = auth.userName.trim();
                    if (name.isEmpty) return 'C';
                    return name[0].toUpperCase();
                  }()),
                  style: const TextStyle(
                    color: MucirizTheme.primary,
                    fontSize: 28,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(auth.userName.isEmpty ? 'Customer' : auth.userName,
                        style: const TextStyle(
                            fontSize: 20, fontWeight: FontWeight.bold)),
                    const SizedBox(height: 4),
                    Row(
                      children: [
                        const Icon(Icons.phone,
                            size: 14, color: MucirizTheme.onSurfaceVariant),
                        const SizedBox(width: 6),
                        Text(
                            auth.userPhone.isEmpty
                                ? '+91 98765 43210'
                                : auth.userPhone,
                            style: const TextStyle(
                                fontSize: 14,
                                color: MucirizTheme.onSurfaceVariant)),
                      ],
                    ),
                    if (_hasActiveMembership) ...[
                      const SizedBox(height: 8),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                        decoration: BoxDecoration(
                          gradient: const LinearGradient(
                            colors: [Color(0xFF00626A), Color(0xFF0E7C86)],
                            begin: Alignment.topLeft,
                            end: Alignment.bottomRight,
                          ),
                          borderRadius: BorderRadius.circular(30),
                          border: Border.all(color: const Color(0xFFFFD700), width: 1.5),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(
                              Icons.stars_rounded,
                              size: 14,
                              color: Color(0xFFFFD700),
                            ),
                            const SizedBox(width: 6),
                            Text(
                              'GOLD MEMBER',
                              style: GoogleFonts.hankenGrotesk(
                                fontSize: 10,
                                fontWeight: FontWeight.w900,
                                color: Colors.white,
                                letterSpacing: 1.0,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ),
          const Divider(height: 32),
          _buildAddressRow(
            icon: Icons.home_mini,
            title: 'SERVICE LOCATION',
            content: auth.selectedLocation,
          ),
        ],
      ),
    );
  }

  Widget _buildAddressRow({
    required IconData icon,
    required String title,
    required String content,
  }) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, color: MucirizTheme.primary, size: 24),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(title,
                  style: const TextStyle(
                      fontSize: 10,
                      fontWeight: FontWeight.bold,
                      color: MucirizTheme.outline,
                      letterSpacing: 0.5)),
              const SizedBox(height: 4),
              Text(content,
                  style: const TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                      color: MucirizTheme.onSurface)),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildActivityButton({
    required IconData icon,
    required String title,
    required Color color,
    required VoidCallback onTap,
  }) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12.0),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: Ink(
          padding: const EdgeInsets.all(16.0),
          decoration: BoxDecoration(
            color: MucirizTheme.surfaceLowest,
            border: Border.all(color: Colors.grey.shade200),
            borderRadius: BorderRadius.circular(12),
          ),
          child: Row(
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: color.withValues(alpha: 0.1),
                  shape: BoxShape.circle,
                ),
                child: Icon(icon, color: color),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Text(title,
                    style: const TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                        color: MucirizTheme.onSurface)),
              ),
              const Icon(Icons.chevron_right, color: MucirizTheme.outline),
            ],
          ),
        ),
      ),
    );
  }
}

