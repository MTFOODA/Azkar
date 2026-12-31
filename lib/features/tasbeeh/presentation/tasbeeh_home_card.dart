import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../data/electronic_tasbeeh_store.dart';

/// Arabic documentation: يعرض مجموع التسبيح المحفوظ ويفتح العداد الكامل.
class TasbeehHomeCard extends StatelessWidget {
  const TasbeehHomeCard({super.key, this.showDetails = true});

  final bool showDetails;

  @override
  Widget build(BuildContext context) => FutureBuilder<(int, int)>(
    future: ElectronicTasbeehStore().readCounts(DateTime.now(), 'subhan_allah'),
    builder: (context, snapshot) => Card(
      child: ListTile(
        leading: const Icon(Icons.spa_outlined),
        title: const Text('التسبيح الإلكتروني'),
        subtitle: showDetails
            ? Text('مجموع اليوم: ${snapshot.data?.$2 ?? 0}')
            : null,
        trailing: const Icon(Icons.arrow_forward_ios_rounded, size: 16),
        onTap: () => context.push('/tasbeeh'),
      ),
    ),
  );
}
