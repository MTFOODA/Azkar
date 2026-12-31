import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart';

import '../../core/config/app_config.dart';
import '../../core/design/app_palette.dart';
import '../../core/design/azkar_brand.dart';
import 'sharing_service.dart';

class AboutDeveloperPage extends StatelessWidget {
  const AboutDeveloperPage({super.key});

  static const linkedInUrl =
      'https://www.linkedin.com/in/mohamed-fooda-08b00132a';
  static const githubUrl = 'https://github.com/MTFOODA';

  @override
  Widget build(BuildContext context) {
    final download = AppConfig.androidApkDownloadUri;
    final theme = Theme.of(context);
    return SingleChildScrollView(
      padding: const EdgeInsets.all(AppPalette.spaceMd),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 600),
          child: Card(
            child: Padding(
              padding: const EdgeInsets.all(AppPalette.spaceLg),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const Center(child: AzkarBrandLockup()),
                  const SizedBox(height: AppPalette.spaceMd),
                  const Text(
                    'صدقة جارية نسأل الله أن يتقبّلها، وأن يكتب أجرها لكل من قرأ وشارك ودلّ على الخير.',
                    textAlign: TextAlign.center,
                  ),
                  if (kIsWeb && download != null) ...[
                    const Divider(height: 40),
                    FilledButton.icon(
                      onPressed: () => _open(context, download.toString()),
                      icon: const Icon(Icons.download_rounded),
                      label: const Text('تنزيل التطبيق لأندرويد'),
                    ),
                    if (download.host == 'github.com' &&
                        download.path.endsWith('-android.apk'))
                      ExpansionTile(
                        tilePadding: EdgeInsets.zero,
                        title: const Text('نسخ أصغر حسب نوع الجهاز'),
                        subtitle: const Text(
                          'إذا لم تعرف نوع جهازك، اختر التنزيل الشامل أعلاه.',
                        ),
                        children: [
                          for (final choice in const {
                            'arm64-v8a': 'معظم الهواتف الحديثة',
                            'armeabi-v7a': 'الهواتف الأقدم ذات ٣٢ بت',
                            'x86_64': 'أجهزة إنتل ذات ٦٤ بت',
                          }.entries)
                            ListTile(
                              leading: const Icon(Icons.download_outlined),
                              title: Text(choice.value),
                              onTap: () => _open(
                                context,
                                download
                                    .replace(
                                      path: download.path.replaceFirst(
                                        '-android.apk',
                                        '-${choice.key}.apk',
                                      ),
                                    )
                                    .toString(),
                              ),
                            ),
                        ],
                      ),
                  ],
                  const Divider(height: 40),
                  Text(
                    'تطوير محمد فودة',
                    style: theme.textTheme.titleMedium,
                    textAlign: TextAlign.center,
                  ),
                  Wrap(
                    alignment: WrapAlignment.center,
                    spacing: 8,
                    children: [
                      for (final profile in const {
                        linkedInUrl: 'لينكدإن',
                        githubUrl: 'جيت هب',
                      }.entries)
                        TextButton.icon(
                          onPressed: () => _open(context, profile.key),
                          icon: const Icon(Icons.open_in_new, size: 18),
                          label: Text(profile.value),
                        ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Future<void> _open(BuildContext context, String url) async {
    final opened = await SharingService.openExternal(url);
    if (!opened && context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('تعذّر فتح الرابط. حاول مرة أخرى.')),
      );
    }
  }
}
