import 'dart:convert';

import 'package:azkar/core/utils/app_exception.dart';
import 'package:azkar/core/utils/user_input.dart';
import 'package:azkar/features/account/data/supabase_account_auth_service.dart';
import 'package:azkar/features/quran/data/verse_tafsir.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

void main() {
  test('limits reject control characters while accepting common name and mailbox punctuation', () {
    expect(UserInput.nameError("سارة O'Neil"), isNull);
    expect(UserInput.nameError('أحمد\u202Eعنوان'), isNotNull);
    expect(UserInput.nameError('م' * 161), isNotNull);
    expect(UserInput.emailError("o'neil+mail@example.test"), isNull);
    for (final s in [
      'a@x',
      'a@example..org',
      'a@a.test\n',
      'a@ b.org',
      'a' * 320,
    ]) {
      expect(UserInput.emailError(s), isNotNull);
    }
    expect(UserInput.passwordError("a'&;% + 90", create: true), isNull);
    expect(UserInput.passwordError('a' * 1025), isNotNull);
  });
  test('invalid account inputs never reach the network, valid passwords pass unchanged', () async {
    var calls = 0;
    const password = " safe & private'123 ";
    final transport = MockClient((request) async {
      calls++;
      expect(request.url.path, '/auth/v1/token');
      expect(jsonDecode(request.body)['password'], password);
      return http.Response(
        '{"message":"invalid credentials"}',
        400,
        headers: {'content-type': 'application/json'},
      );
    });
    final client = SupabaseClient(
      'https://test-project.supabase.co',
      'test-key',
      httpClient: transport,
    );
    addTearDown(client.dispose);
    final auth = SupabaseAccountAuthService(client);
    await expectLater(
      auth.signIn(email: 'a\n@invalid', password: password),
      throwsA(isA<AppException>()),
    );
    await expectLater(
      auth.register(
        displayName: 'a\u0000b',
        email: 'user@example.test',
        password: password,
      ),
      throwsA(isA<AppException>()),
    );
    expect(calls, 0);
    await expectLater(
      auth.signIn(email: 'user@example.test', password: password),
      throwsA(isA<AppException>()),
    );
    expect(calls, 1);
  });
  test(
    'verse lookup is bound to the selected book and verse and cached by key',
    () async {
      var calls = 0;
      final repo = VerseTafsir(
        client: MockClient((request) async {
          expect(request.url.host, 'cdn.jsdelivr.net');
          expect(request.url.scheme, 'https');
          expect(request.headers.containsKey('Authorization'), isFalse);
          expect(request.url.path, endsWith('/2/3.json'));
          calls++;
          return http.Response.bytes(
            utf8.encode(
              jsonEncode({'surah': 2, 'ayah': 3, 'text': 'نص للاختبار'}),
            ),
            200,
          );
        }),
      );
      for (final book in ['katheer', 'saadi', 'katheer']) {
        expect(await repo.read(book, 2, 3), 'نص للاختبار');
      }
      await expectLater(repo.read('unknown', 2, 3), throwsFormatException);
      await expectLater(repo.read('saadi', 115, 3), throwsFormatException);
      expect(calls, 2);
    },
  );
  test(
    'mismatches and oversized commentaries are rejected and never cached',
    () async {
      var calls = 0;
      final repo = VerseTafsir(
        client: MockClient((request) async {
          calls++;
          return http.Response.bytes(
            utf8.encode(
              jsonEncode({
                'surah': 1,
                'ayah': calls == 1 ? 2 : 1,
                'text': calls == 2 ? 'م' * VerseTafsir.maxBytes : 'اختبار',
              }),
            ),
            200,
          );
        }),
      );
      await expectLater(repo.read('saadi', 1, 1), throwsFormatException);
      await expectLater(repo.read('saadi', 1, 1), throwsFormatException);
      expect(await repo.read('saadi', 1, 1), 'اختبار');
      expect(calls, 3);
    },
  );
}
