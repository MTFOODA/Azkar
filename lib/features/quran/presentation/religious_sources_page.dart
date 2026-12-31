import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

/// Arabic documentation: يعرض مصادر النصوص والبيانات الدينية المستخدمة.
class ReligiousSourcesPage extends StatelessWidget {
  const ReligiousSourcesPage({super.key});

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('المصادر والمراجع')),
    body: ListView(
      padding: const EdgeInsets.all(20),
      children: [
        const ListTile(
          leading: Icon(Icons.menu_book_outlined),
          title: Text('نص القرآن الكريم — تنزيل'),
          subtitle: Text(
            'رواية حفص، النص العثماني. يعرض النص كما وُزّع دون تعديل. تسمح شروط تنزيل بالتوزيع الحرفي مع نسبة المصدر والرابط.',
          ),
        ),
        ListTile(
          leading: const Icon(Icons.open_in_new),
          title: const Text('مشروع تنزيل وشروط الاستخدام'),
          subtitle: const Text('النص العثماني وشروط نشره'),
          onTap: () =>
              launchUrl(Uri.parse('https://tanzil.net/pub/download/index.php')),
        ),
        const ListTile(
          leading: Icon(Icons.schedule_outlined),
          title: Text('مواقيت الصلاة — الهيئة المصرية العامة للمساحة'),
          subtitle: Text(
            'تُختار طريقة الحساب وفقًا لإعدادات الصلاة. قد تختلف الحسابات عن الجداول الرسمية لبعض المواقع.',
          ),
        ),
        ListTile(
          leading: const Icon(Icons.open_in_new),
          title: const Text('طرق حساب الصلاة لدى خدمة الأذان'),
          subtitle: const Text('تعرّف على طرق تحديد أوقات الصلاة'),
          onTap: () =>
              launchUrl(Uri.parse('https://aladhan.com/calculation-methods')),
        ),
        ListTile(
          leading: const Icon(Icons.open_in_new),
          title: const Text('الهيئة المصرية العامة للمساحة'),
          subtitle: const Text('اطّلع على جدول المواقيت الرسمي'),
          onTap: () =>
              launchUrl(Uri.parse('https://www.esa.gov.eg/praytimes.aspx')),
        ),
        for (final entry in const [
          (
            'موسوعة الأحاديث النبوية',
            'مجموعة الأحاديث المصنّفة ومراجعها',
            'https://hadeethenc.com/ar/home',
          ),
          (
            'حصن المسلم',
            'أذكار وأدعية من الكتاب والسنة',
            'https://www.hisnmuslim.com/',
          ),
          (
            'مختارات الكتب الستة',
            'ترقيم النسخة الإلكترونية من مكتبة الحديث. لا تتضمن نسخة الصحيحين حكمًا منفصلًا لكل رواية. تعرض السنن مختارات بدرجات صحيحة أو حسنة في الفهرس.',
            'https://github.com/fawazahmed0/hadith-api',
          ),
        ])
          ListTile(
            leading: const Icon(Icons.library_books_outlined),
            title: Text(entry.$1),
            subtitle: Text(entry.$2),
            onTap: () => launchUrl(Uri.parse(entry.$3)),
          ),
        ListTile(
          leading: const Icon(Icons.open_in_new),
          title: const Text('تفسير السعدي وابن كثير'),
          subtitle: const Text(
            'يظهر التفسير داخل المصحف عند الضغط المطوّل على الآية.',
          ),
          onTap: () =>
              launchUrl(Uri.parse('https://github.com/spa5k/tafsir_api')),
        ),
      ],
    ),
  );
}
