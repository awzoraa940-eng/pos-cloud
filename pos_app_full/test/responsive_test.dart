// Tes tata letak responsif: setiap layar dirender pada ukuran HP, tablet,
// dan laptop. Tes gagal bila ada tampilan yang meluap (overflow).
// Data API diambil dari test/fixtures.json (contoh respons backend asli).
//
//   flutter test test/responsive_test.dart
// Gambar tiap layar disimpan di test/goldens/ (tidak ikut git).
import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:pos_app/screens/branches.dart';
import 'package:pos_app/screens/cashier_home.dart';
import 'package:pos_app/screens/join_branch.dart';
import 'package:pos_app/screens/login_screen.dart';
import 'package:pos_app/screens/owner_home.dart';

final _fixtures =
    jsonDecode(File('test/fixtures.json').readAsStringSync()) as Map;

final _mock = MockClient((req) async {
  var path = req.url.path;
  if (RegExp(r'^/branches/\d+$').hasMatch(path)) path = '/branches/1';
  if (RegExp(r'^/branches/\d+/cashiers$').hasMatch(path)) {
    path = '/branches/1/cashiers';
  }
  var body = _fixtures[path];
  if (body == null) return http.Response('{"error":"tidak ada"}', 404);
  if (path == '/menu') {
    // satu menu bernama panjang untuk menguji teks yang terpotong rapi
    body = [...body as List];
    body.add({
      ...body.first as Map,
      'id': 999,
      'name': 'Es Kopi Susu Gula Aren Spesial Ukuran Besar'
    });
  }
  return http.Response(jsonEncode(body), 200,
      headers: {'content-type': 'application/json'});
});

const _sizes = {
  'hp': Size(360, 740),
  'tablet': Size(800, 1200),
  'laptop': Size(1440, 900),
};

Future<void> _loadFonts() async {
  final dir = '${Platform.environment['FLUTTER_ROOT'] ?? 'C:/flutter'}'
      '/bin/cache/artifacts/material_fonts';
  Future<ByteData> f(String n) async =>
      ByteData.sublistView(File('$dir/$n').readAsBytesSync());
  final roboto = FontLoader('Roboto')
    ..addFont(f('roboto-regular.ttf'))
    ..addFont(f('roboto-bold.ttf'))
    ..addFont(f('roboto-medium.ttf'));
  await roboto.load();
  await (FontLoader('MaterialIcons')..addFont(f('materialicons-regular.otf')))
      .load();
}

void main() {
  // Selalu tulis ulang gambar; tes hanya gagal bila ada overflow/error.
  autoUpdateGoldenFiles = true;
  setUpAll(_loadFonts);

  final screens = <String, Widget Function()>{
    'login': () => const LoginScreen(),
    'daftar_kode': () => const JoinBranchScreen(),
    'pemilik_dashboard': () => const OwnerHome(name: 'Pemilik Coffee'),
    'cabang_detail': () =>
        const BranchDetailScreen(branchId: 1, name: 'Cabang 1 - Pusat'),
    'kasir': () =>
        const CashierHome(name: 'Kasir Satu', branchName: 'Cabang 1 - Pusat'),
    'pembayaran': () => const PaymentScreen(items: [
          {'menu_id': 1, 'qty': 2}
        ]),
    'sukses': () => const SuccessScreen(payment: {
          'method': 'cash',
          'total': 72000,
          'amount_paid': 100000,
          'change': 28000,
          'loyalty_points_added': 72,
        }),
  };

  for (final s in _sizes.entries) {
    for (final sc in screens.entries) {
      testWidgets('${sc.key} @ ${s.key}', (tester) async {
        tester.view.physicalSize = s.value;
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.reset);
        await http.runWithClient(() async {
          await tester.pumpWidget(MaterialApp(
            debugShowCheckedModeBanner: false,
            theme: ThemeData(
                useMaterial3: true,
                colorSchemeSeed: const Color(0xFF1A3A6B),
                fontFamily: 'Roboto'),
            home: sc.value(),
          ));
          await tester.pumpAndSettle();
        }, () => _mock);

        if (sc.key == 'kasir') {
          // tambah satu item agar bar total & tombol Bayar muncul
          await tester.tap(find.byIcon(Icons.add_circle).first);
          await tester.pumpAndSettle();
        }
        await expectLater(find.byType(MaterialApp),
            matchesGoldenFile('goldens/${sc.key}_${s.key}.png'));

        if (sc.key == 'pemilik_dashboard') {
          // tab lain milik pemilik: Cabang, Menu, Stok
          for (final tab in ['Cabang', 'Menu', 'Stok']) {
            await http.runWithClient(() async {
              await tester.tap(find.text(tab).last);
              await tester.pumpAndSettle();
            }, () => _mock);
            await expectLater(
                find.byType(MaterialApp),
                matchesGoldenFile(
                    'goldens/pemilik_${tab.toLowerCase()}_${s.key}.png'));
          }
        }
      });
    }
  }
}
