// Pengujian fitur v1.5: autentikasi dua faktor (TOTP) untuk akun pemilik.
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:pos_app/screens/security.dart';
import 'package:pos_app/services/api.dart';

void main() {
  late List<http.Request> sent;
  late Map<String, (int, Object)> replies;

  final mock = MockClient((req) async {
    sent.add(req);
    final r = replies[req.url.path] ?? (404, {'error': 'tidak ada'});
    return http.Response(jsonEncode(r.$2), r.$1,
        headers: {'content-type': 'application/json'});
  });

  setUp(() {
    sent = [];
    replies = {};
    Api.logout();
  });

  Future<void> run(Future<void> Function() f) =>
      http.runWithClient(f, () => mock);

  Future<void> pumpApp(WidgetTester t, Widget w) async {
    t.view.physicalSize = const Size(1080, 3600);
    t.view.devicePixelRatio = 3;
    addTearDown(t.view.reset);
    await t.pumpWidget(MaterialApp(home: w));
    await t.pumpAndSettle();
  }

  test('login akun ber-2FA mengembalikan tantangan tanpa token', () async {
    replies['/auth/login'] =
        (200, {'two_factor_required': true, 'challenge': 'abc', 'name': 'P'});
    await run(() async {
      final r = await Api.login('p@x.com', 'rahasia1');
      expect(r['two_factor_required'], true);
      expect(Api.token, isNull);
    });
  });

  test('login langkah 2 menyimpan token', () async {
    replies['/auth/login/verify'] = (
      200,
      {
        'token': 'tok',
        'user': {'id': 1, 'name': 'P', 'role': 'pemilik', 'totp_enabled': true}
      }
    );
    await run(() async {
      await Api.login2fa('abc', ' 123456 ');
      expect(Api.token, 'tok');
      expect(
          jsonDecode(sent.single.body), {'challenge': 'abc', 'code': '123456'});
    });
  });

  test('kode salah memunculkan pesan dari server', () async {
    replies['/auth/login/verify'] =
        (401, {'error': 'Kode verifikasi salah atau sudah kedaluwarsa'});
    await run(() async {
      expect(() => Api.login2fa('abc', '000000'),
          throwsA(predicate((e) => '$e'.contains('Kode verifikasi salah'))));
    });
  });

  testWidgets('kolom kode hanya menerima 6 angka', (t) async {
    final c = TextEditingController();
    await pumpApp(t, Scaffold(body: OtpField(controller: c)));
    await t.enterText(find.byType(TextField), '12ab34-5678');
    expect(c.text, '123456');
  });

  testWidgets('dialog verifikasi menolak kode kurang dari 6 digit', (t) async {
    await pumpApp(
        t, const Scaffold(body: TwoFactorLoginDialog(challenge: 'x')));
    await t.enterText(find.byType(TextField), '123');
    await t.tap(find.text('Verifikasi'));
    await t.pump();
    expect(find.text('Masukkan 6 digit kode'), findsOneWidget);
  });

  testWidgets('aktifkan 2FA: QR tampil lalu kode dikirim ke server', (t) async {
    replies['/auth/two-factor'] = (200, {'enabled': false});
    replies['/auth/two-factor/setup'] = (
      200,
      {
        'secret': 'JBSWY3DPEHPK3PXP',
        'otpauth_uri':
            'otpauth://totp/POS%20Cloud:p@x.com?secret=JBSWY3DPEHPK3PXP'
      }
    );
    replies['/auth/two-factor/enable'] = (200, {'enabled': true});
    await run(() async {
      await pumpApp(t, const SecurityScreen());
      expect(find.text('Belum aktif'), findsOneWidget);
      await t.tap(find.text('Aktifkan autentikasi dua faktor'));
      await t.pumpAndSettle();
      expect(find.text('JBSW Y3DP EHPK 3PXP'), findsOneWidget);
      await t.enterText(find.byType(TextField).last, '654321');
      await t.ensureVisible(find.text('Verifikasi & Aktifkan'));
      await t.pumpAndSettle();
      await t.tap(find.text('Verifikasi & Aktifkan'));
      await t.pumpAndSettle();
      expect(find.text('Aktif'), findsOneWidget);
      expect(jsonDecode(sent.last.body), {'code': '654321'});
    });
  });
}
