import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import '../theme/muciriz_theme.dart';
import '../utils/constants.dart';

class ErrorStatesScreen extends StatefulWidget {
  const ErrorStatesScreen({super.key});

  @override
  State<ErrorStatesScreen> createState() => _ErrorStatesScreenState();
}

class _ErrorStatesScreenState extends State<ErrorStatesScreen> {
  bool _isRetrying = false;

  void _handleRetry() {
    setState(() => _isRetrying = true);
    Future.delayed(const Duration(milliseconds: 1200), () {
      if (!mounted) return;
      setState(() => _isRetrying = false);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
            content: Text(
                'Still unable to connect. Verify your Wi-Fi or cellular settings.')),
      );
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: MucirizTheme.background,
      appBar: AppBar(
        leading: IconButton(
          icon: const Icon(Icons.arrow_back),
          onPressed: () =>
              context.canPop() ? context.pop() : context.go(Routes.home),
        ),
        title: const Text('Connection Error',
            style: TextStyle(color: MucirizTheme.primary)),
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(1.0),
          child: Container(color: Colors.grey.shade200, height: 1.0),
        ),
      ),
      body: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.symmetric(horizontal: 24.0),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Stack(
                alignment: Alignment.center,
                children: [
                  Container(
                    width: 224,
                    height: 224,
                    decoration: BoxDecoration(
                      color: MucirizTheme.primary.withValues(alpha: 0.05),
                      shape: BoxShape.circle,
                    ),
                  ),
                  const Icon(Icons.cloud_off,
                      color: MucirizTheme.primary, size: 96),
                ],
              ),
              const SizedBox(height: 24),
              const Text('Oops! Something went wrong',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.bold,
                      color: MucirizTheme.onSurface)),
              const SizedBox(height: 8),
              const Text("Page couldn't be loaded. Check your connection.",
                  textAlign: TextAlign.center,
                  style: TextStyle(
                      fontSize: 14, color: MucirizTheme.onSurfaceVariant)),
              const SizedBox(height: 32),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton.icon(
                  onPressed: _isRetrying ? null : _handleRetry,
                  icon: _isRetrying
                      ? const SizedBox(
                          width: 16,
                          height: 16,
                          child: CircularProgressIndicator(
                              strokeWidth: 2, color: Colors.white))
                      : const Icon(Icons.refresh),
                  label: Text(_isRetrying ? 'Retrying...' : 'Retry'),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: MucirizTheme.primary,
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(vertical: 16),
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(8)),
                  ),
                ),
              ),
              const SizedBox(height: 12),
              SizedBox(
                width: double.infinity,
                child: OutlinedButton(
                  onPressed: () => context.go(Routes.home),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: MucirizTheme.primary,
                    side: const BorderSide(color: MucirizTheme.primary),
                    padding: const EdgeInsets.symmetric(vertical: 16),
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(8)),
                  ),
                  child: const Text('Back to Home',
                      style: TextStyle(fontWeight: FontWeight.bold)),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
