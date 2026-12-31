import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/design/app_palette.dart';
import '../../../../core/providers/app_providers.dart';
import '../../../../core/widgets/state_views.dart';
import '../../dashboard/presentation/admin_shell.dart';

/// Operational settings and diagnostics. Secrets are deliberately never shown.
class AdminSettingsPage extends ConsumerWidget {
  const AdminSettingsPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return SingleChildScrollView(
      child: AdminPageContent(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const SectionHeader(
              title: 'الإعدادات',
              subtitle: 'الحساب والخصوصية',
            ),
            const SizedBox(height: AppPalette.spaceLg),
            const Card(
              child: ListTile(
                leading: Icon(Icons.privacy_tip_outlined),
                title: Text('خصوصية الحساب'),
                subtitle: Text(
                  'تُحفظ عدّادات التسبيح على هذا الجهاز. سجّل الخروج عند الانتهاء إذا كنت تستخدم جهازًا مشتركًا.',
                ),
              ),
            ),
            const SizedBox(height: AppPalette.spaceLg),
            FilledButton.icon(
              onPressed: () =>
                  ref.read(adminSessionProvider.notifier).signOut(),
              icon: const Icon(Icons.logout_outlined),
              label: const Text('تسجيل الخروج'),
            ),
          ],
        ),
      ),
    );
  }
}
