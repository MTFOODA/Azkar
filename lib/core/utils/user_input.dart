import 'package:flutter/services.dart';

import 'app_exception.dart';

/// Limits are applied before expensive processing. Keep text as data and let
/// the SDK bind values. Passwords must never be trimmed, rewritten or logged.
abstract final class UserInput {
  static final _unsafe = RegExp(
    r'[\x00-\x1f\x7f-\x9f\u2028-\u202e\u2066-\u2069]',
  );
  static final _mailbox = RegExp(r"^[a-zA-Z0-9.!#$%&'*+/=?^_\x60{|}~-]+$");
  static final _label = RegExp(
    r'^[a-zA-Z0-9](?:[a-zA-Z0-9-]{0,61}[a-zA-Z0-9])?$',
  );
  static String? emailError(String? value) {
    const invalid = 'أدخل بريدًا إلكترونيًا صحيحًا.';
    final raw = value ?? '';
    if (raw.length > 320 || _unsafe.hasMatch(raw)) return invalid;
    final email = raw.trim();
    final parts = email.split('@');
    if (email.length > 254 || parts.length != 2) return invalid;
    final local = parts.first;
    final labels = parts.last.split('.');
    if (local.length > 64 ||
        local.startsWith('.') ||
        local.endsWith('.') ||
        local.contains('..') ||
        !_mailbox.hasMatch(local) ||
        labels.length < 2 ||
        labels.any((s) => !_label.hasMatch(s))) {
      return invalid;
    }
    return null;
  }

  static String? nameError(String? value) {
    final name = value ?? '';
    if (name.length > 160) return 'يجب ألا يتجاوز الاسم 160 حرفًا.';
    if (name.trim().isEmpty ||
        _unsafe.hasMatch(name) ||
        name.contains(RegExp('[<>]'))) {
      return 'أدخل اسمًا صحيحًا.';
    }
    return null;
  }

  static String? passwordError(String? value, {bool create = false}) {
    final password = value ?? '';
    if (password.isEmpty && !create) return 'أدخل كلمة المرور.';
    if (password.length > 1024 || password.contains('\x00')) {
      return 'كلمة المرور غير صالحة أو طويلة جدًا.';
    }
    if (create) {
      if (password.length < 8) return 'استخدم 8 أحرف على الأقل.';
      if (!RegExp(r'[A-Za-z]').hasMatch(password) ||
          !RegExp(r'\d').hasMatch(password)) {
        return 'يجب أن تحتوي كلمة المرور على حرف واحد ورقم واحد على الأقل.';
      }
    }
    return null;
  }

  static void requireValid(String? error) {
    if (error != null) throw AppException(error);
  }

  static final searchFormatters = <TextInputFormatter>[
    FilteringTextInputFormatter.deny(_unsafe),
    LengthLimitingTextInputFormatter(128),
  ];
}
