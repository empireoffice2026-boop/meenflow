import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/auth/auth_service.dart';
import '../../core/theme/app_theme.dart';

/// Shown while access is being checked, or when a login has no company access.
class NoAccessScreen extends StatelessWidget {
  const NoAccessScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthService>();
    final checking = auth.status == AuthStatus.loading;
    return Scaffold(
      backgroundColor: AppTheme.seafoamBg,
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Image.asset('assets/images/meenflow_logo.png',
                  height: 110,
                  filterQuality: FilterQuality.medium,
                  semanticLabel: 'MeenFlow'),
              const SizedBox(height: 24),
              if (checking)
                const CircularProgressIndicator()
              else ...[
                const Icon(Icons.lock_outline,
                    size: 48, color: AppTheme.deepTeal),
                const SizedBox(height: 12),
                Text(
                  '${auth.email} does not have access. '
                  'Ask the owner to add or enable you.',
                  textAlign: TextAlign.center,
                ),
              ],
              if (auth.email.isNotEmpty) ...[
                const SizedBox(height: 16),
                TextButton(
                    onPressed: auth.signOut, child: const Text('Sign Out')),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
