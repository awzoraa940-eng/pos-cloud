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
import 'package:pos_app/screens/catalog.dart';
import 'package:pos_app/screens/customers.dart';
import 'package:pos_app/screens/orders.dart';
import 'package:pos_app/screens/join_branch.dart';
import 'package:pos_app/screens/login_screen.dart';
import 'package:pos_app/screens/owner_home.dart';

final _fixtures =
    jsonDecode(File('test/fixtures.json').readAsStringSync()) as Map;

final _mock = MockClient((req) async {
  final raw = req.url.path;
  final path = raw.replaceAll(RegExp(r'/\d+'), '/:id');
  dynamic body = _fixtures[path];
  if (body == null) return http.Response('{"error":"tidak ada"}', 404);
  if (path == '/menu') {
    body = [for (final m in body as List) Map.of(m as Map)];
    // variasi stok: satu menu habis, satu tinggal sedikit
    body[1]['portions'] = 0;
    body[2]['portions'] = 3;
    // satu menu bernama panjang untuk menguji teks yang terpotong rapi
    body.add({
      ...body.first,
      'id': 999,
      'name': 'Es Kopi Susu Gula Aren Spesial Ukuran Besar'
    });
  }
  if (raw == '/orders/2') {
    // contoh struk transaksi yang dibatalkan
    body = {
      ...body as Map,
      'id': 2,
      'status': 'cancelled',
      'cancel_reason': 'Salah input menu',
      'cancelled_by_name': 'Kasir Demo',
      'cancelled_at': body['order_time'],
      'can_cancel': false,
    };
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
    'pembayaran': () => const PaymentScreen(lines: [
          CartLine(1, 'Matcha Latte', 25000, 2),
          CartLine(2, 'Es Kopi Susu Gula Aren Spesial Ukuran Besar', 22000, 1),
        ]),
    'sukses': () => const SuccessScreen(payment: {
          'order_id': 1,
          'method': 'cash',
          'total': 72000,
          'amount_paid': 100000,
          'change': 28000,
          'loyalty_points_added': 72,
          'customer': {'id': 1, 'name': 'Budi Santoso', 'loyalty_points': 172},
          'low_stock': ['Susu', 'Gula'],
        }),
    'riwayat': () => const OrderHistoryScreen(),
    'struk': () => const OrderDetailScreen(orderId: 1),
    'struk_batal': () => const OrderDetailScreen(orderId: 2),
    'pelanggan': () => const CustomersScreen(),
    'pelanggan_detail': () => const CustomerDetailScreen(customerId: 1),
    'resep': () => RecipeScreen(
        menu: (_fixtures['/menu'] as List)
            .firstWhere((m) => m['name'] == 'Matcha Latte') as Map,
        branchId: 1),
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
          await tester.tap(find.byTooltip('Tambah').first);
          await tester.pumpAndSettle();
        }
        await expectLater(find.byType(MaterialApp),
            matchesGoldenFile('goldens/${sc.key}_${s.key}.png'));

        if (sc.key == 'pemilik_dashboard') {
          // tab lain milik pemilik
          for (final tab in ['Cabang', 'Menu', 'Stok', 'Pelanggan']) {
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

        if (sc.key == 'pembayaran') {
          // lembar pemilihan pelanggan
          await http.runWithClient(() async {
            await tester.tap(find.text('Pelanggan umum'));
            await tester.pumpAndSettle();
          }, () => _mock);
          await expectLater(find.byType(MaterialApp),
              matchesGoldenFile('goldens/pilih_pelanggan_${s.key}.png'));
        }
      });
    }
  }
}
