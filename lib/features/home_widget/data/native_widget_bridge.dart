import 'dart:convert';

import 'package:crypto/crypto.dart';
import 'package:flutter/services.dart';

import '../../mobile_platform/domain/mobile_runtime.dart';

/// Arabic documentation: يرسل لقطات العرض وأوامر الإعداد للودجات الأصلية فقط.
class NativeWidgetBridge {
  NativeWidgetBridge({required this.runtime, this.channel = defaultChannel});

  static const defaultChannel = MethodChannel('azkar/feature_widgets');
  final MobileRuntime runtime;
  final MethodChannel channel;

  bool get isSupported => runtime.platform == MobileRuntimePlatform.android;

  /// يفحص دعم المشغّل قبل عرض نافذة التثبيت.
  Future<bool> supportsPin() async =>
      isSupported && (await channel.invokeMethod<bool>('supportsPin') ?? false);

  /// Arabic documentation: يغيّر مساحة العرض الحالية ويمسح لقطات الحساب السابق.
  Future<void> selectNamespace(String namespace) async {
    if (!isSupported) return;
    final ownerNamespace = sha256
        .convert(utf8.encode(namespace))
        .toString()
        .substring(0, 24);
    await channel.invokeMethod<void>('selectFeatureNamespace', ownerNamespace);
  }

  /// Arabic documentation: يحدّث لقطة محلية مختصرة دون بيانات حساب أو إحداثيات.
  Future<void> updateSnapshot({
    required String key,
    required String title,
    required String primary,
    required String secondary,
    required String route,
    required String namespace,
    String? dhikrId,
    double? progress,
    Map<String, Object?>? details,
  }) async {
    if (!isSupported) return;
    final ownerNamespace = sha256
        .convert(utf8.encode(namespace))
        .toString()
        .substring(0, 24);

    final snapshot = <String, Object?>{
      'version': 1,
      'updatedAt': DateTime.now().millisecondsSinceEpoch,
      'details': ?details,
      'title': title,
      'primary': primary,
      'secondary': secondary,
      'route': route,
      'ownerNamespace': ownerNamespace,
      'dhikrId': dhikrId,
      if (progress case final value?) 'progress': value.clamp(0, 1),
    };
    await channel.invokeMethod<void>('updateFeatureSnapshot', {
      'key': key,
      'snapshot': jsonEncode(snapshot),
    });
  }

  /// Arabic documentation: يطلب تثبيت نوع مدعوم من واجهة أندرويد الرسمية.
  Future<bool> requestPin(String key) async {
    if (!isSupported) return false;
    final method = switch (key) {
      'prayer' => 'requestPin',
      'remembrance' => 'requestPinRemembrance',
      _ => 'requestPinFeature',
    };
    return await channel.invokeMethod<bool>(method, {'key': key}) ?? false;
  }

  /// Arabic documentation: يقرأ الودجات الموجودة دون افتراض نجاح التثبيت.
  Future<List<Map<String, Object?>>> instances() async {
    if (!isSupported) return const [];
    final rows = await channel.invokeListMethod<Object?>(
      'getFeatureWidgetInstances',
    );
    return [
      for (final row in rows ?? const [])
        if (row is Map) Map<String, Object?>.from(row),
    ];
  }

  /// Arabic documentation: يحفظ إعدادات نسخة أصلية محددة بمعرّف أندرويد.
  Future<Uint8List?> previewInstance(int id, Map<String, Object?> settings) =>
      channel.invokeMethod<Uint8List>('previewInstance', {
        'id': id,
        'settings': jsonEncode(settings),
      });

  /// معاينة الودجت قبل تثبيتها من دون تغيير أي نسخة على الشاشة.
  Future<Uint8List?> previewCatalog(String key, String size) =>
      channel.invokeMethod<Uint8List>('previewInstance', {
        'id': 0,
        'catalogKey': key,
        'settings': jsonEncode({
          'size': size,
          if (key == 'prayer' || key == 'remembrance') 'theme': 'dark',
        }),
      });

  /// يحفظ مظهر النسخة المطلوبة فقط.
  Future<void> saveInstance(int id, Map<String, Object?> settings) async {
    if (!isSupported) return;
    await channel.invokeMethod<void>('saveFeatureWidgetInstance', {
      'id': id,
      'settings': jsonEncode(settings),
    });
  }

  /// Arabic documentation: يسحب زيادات المسبحة المعلقة من قائمة أندرويد المحلية.
  Future<List<Map<String, Object?>>> drainTasbeehActions() async {
    if (!isSupported) return const [];
    final rows = await channel.invokeListMethod<Object?>(
      'drainTasbeehWidgetActions',
    );
    return [
      for (final row in rows ?? const [])
        if (row is Map) Map<String, Object?>.from(row),
    ];
  }

  /// Arabic documentation: يؤكد حفظ الزيادات حتى لا تعاد بعد تشغيل التطبيق.
  Future<void> acknowledgeTasbeehActions(List<String> ids) async {
    if (!isSupported || ids.isEmpty) return;
    await channel.invokeMethod<void>('ackTasbeehWidgetActions', ids);
  }
}
