// Screenshot setiap halaman untuk laporan Tugas Akhir.
// Memakai font asli (Roboto + Material Icons), tema aplikasi, dan data contoh
// dari test/fixtures.json. Hasil: docs/screenshots/hp/ dan docs/screenshots/laptop/
//
//   flutter test test/screenshot_laporan_test.dart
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
import 'package:pos_app/screens/register_owner.dart';
import 'package:pos_app/screens/security.dart';
import 'package:pos_app/theme.dart';

final _fixtures =
    jsonDecode(File('test/fixtures.json').readAsStringSync()) as Map;

/// Respons galat paksa untuk screenshot bukti pengujian: path -> (status, error).
final Map<String, (int, String)> _forced = {};

final _mock = MockClient((req) async {
  final f = _forced[req.url.path];
  if (f != null) {
    return http.Response(jsonEncode({'error': f.$2}), f.$1,
        headers: {'content-type': 'application/json'});
  }
  final raw = req.url.path;
  final path = raw.replaceAll(RegExp(r'/\d+'), '/:id');
  dynamic body = _fixtures[path];
  if (body == null) return http.Response('{"error":"tidak ada"}', 404);
  if (path == '/menu') {
    body = [for (final m in body as List) Map.of(m as Map)];
    // variasi stok: satu menu habis, satu tinggal sedikit
    body[1]['portions'] = 0;
    body[2]['portions'] = 3;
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

// Ukuran fisik gambar (piksel) & rasio piksel: tajam untuk dicetak di laporan.
//   HP     : 1080 x 2220 px (layar logis 360 x 740)
//   Laptop : 2160 x 1350 px (layar logis 1440 x 900)
const _devices = {
  'hp': (Size(1080, 2220), 3.0),
  'tablet': (Size(1600, 2400), 2.0),
  'laptop': (Size(2160, 1350), 1.5),
};

Future<void> _loadFonts() async {
  final dir = '${Platform.environment['FLUTTER_ROOT'] ?? 'C:/flutter'}'
      '/bin/cache/artifacts/material_fonts';
  Future<ByteData> f(String n) async =>
      ByteData.sublistView(File('$dir/$n').readAsBytesSync());
  final roboto = FontLoader('Roboto')
    ..addFont(f('roboto-regular.ttf'))
    ..addFont(f('roboto-medium.ttf'))
    ..addFont(f('roboto-bold.ttf'))
    ..addFont(f('roboto-black.ttf'));
  await roboto.load();
  await (FontLoader('MaterialIcons')..addFont(f('materialicons-regular.otf')))
      .load();
}

/// Langkah tambahan setelah layar tampil (mis. memilih item / pindah tab).
typedef _Step = Future<void> Function(WidgetTester t);

class _Shot {
  final String file;
  final Widget Function() build;
  final _Step? before;
  const _Shot(this.file, this.build, {this.before});
}

Future<void> _tap(WidgetTester t, Finder f) async {
  await http.runWithClient(() async {
    await t.tap(f);
    await t.pumpAndSettle();
  }, () => _mock);
}

Future<void> _ownerTab(WidgetTester t, String tab) =>
    _tap(t, find.text(tab).last);

Future<void> _fillOwnerForm(WidgetTester t) async {
  final v = [
    'Rina Wulandari',
    'rina@kopisenja.id',
    'rahasia1',
    'rahasia1',
    'Kopi Senja - Pusat',
    'Jl. Melati No. 12, Bandung',
    '0812-7788-9900'
  ];
  for (var i = 0; i < v.length; i++) {
    await t.enterText(find.byType(TextField).at(i), v[i]);
  }
  FocusManager.instance.primaryFocus?.unfocus();
  await t.pumpAndSettle();
}

void main() {
  autoUpdateGoldenFiles = true; // selalu tulis ulang gambar
  setUpAll(_loadFonts);

  Widget owner() => const OwnerHome(name: 'Pemilik Coffee');
  Widget cashier() =>
      const CashierHome(name: 'Kasir Satu', branchName: 'Cabang 1 - Pusat');
  Widget payment() => const PaymentScreen(lines: [
        CartLine(1, 'Matcha Latte', 25000, 2),
        CartLine(2, 'Espresso', 18000, 1),
      ]);

  final shots = <_Shot>[
    _Shot('01_login', () => const LoginScreen(showDemoHint: false)),
    _Shot('02_daftar_kasir_kode_cabang', () => const JoinBranchScreen()),
    // ---- pemilik ----
    _Shot('03_pemilik_dashboard', owner),
    _Shot('04_pemilik_cabang', owner, before: (t) => _ownerTab(t, 'Cabang')),
    _Shot('05_pemilik_detail_cabang',
        () => const BranchDetailScreen(branchId: 1, name: 'Cabang 1 - Pusat')),
    _Shot('06_pemilik_menu', owner, before: (t) => _ownerTab(t, 'Menu')),
    _Shot(
        '07_pemilik_resep_menu',
        () => RecipeScreen(
            menu: (_fixtures['/menu'] as List)
                .firstWhere((m) => m['name'] == 'Matcha Latte') as Map,
            branchId: 1)),
    _Shot('08_pemilik_stok_bahan', owner, before: (t) => _ownerTab(t, 'Stok')),
    _Shot('09_pemilik_pelanggan', owner,
        before: (t) => _ownerTab(t, 'Pelanggan')),
    _Shot(
        '10_detail_pelanggan', () => const CustomerDetailScreen(customerId: 1)),
    // ---- kasir ----
    _Shot('11_kasir_menu', cashier),
    _Shot('12_kasir_keranjang', cashier, before: (t) async {
      await _tap(t, find.byTooltip('Tambah').first);
      await _tap(t, find.byTooltip('Tambah').first);
      await _tap(t, find.byTooltip('Tambah').at(2));
    }),
    _Shot('13_pembayaran', payment, before: (t) async {
      await t.enterText(find.byType(TextField).first, '100000');
      await t.pumpAndSettle();
    }),
    _Shot('14_pilih_pelanggan', payment,
        before: (t) => _tap(t, find.text('Pelanggan umum'))),
    _Shot(
        '15_pembayaran_berhasil',
        () => const SuccessScreen(payment: {
              'order_id': 1,
              'method': 'cash',
              'total': 68000,
              'amount_paid': 100000,
              'change': 32000,
              'loyalty_points_added': 68,
              'customer': {
                'id': 1,
                'name': 'Budi Santoso',
                'loyalty_points': 168
              },
              'low_stock': ['Susu', 'Gula'],
            })),
    _Shot('16_struk', () => const OrderDetailScreen(orderId: 1)),
    _Shot('17_riwayat_transaksi', () => const OrderHistoryScreen()),
    _Shot('18_struk_dibatalkan', () => const OrderDetailScreen(orderId: 2)),
    _Shot('19_kasir_pelanggan', () => const CustomersScreen()),
    // ---- bukti pengujian (respons galat dari server) ----
    _Shot('20_uji_login_gagal', () => const LoginScreen(showDemoHint: false),
        before: (t) async {
      _forced['/auth/login'] = (401, 'Email atau password salah');
      await t.enterText(find.byType(TextField).at(0), 'kasir@coffee.com');
      await t.enterText(find.byType(TextField).at(1), 'salah123');
      await _tap(t, find.text('Masuk'));
      _forced.clear();
    }),
    _Shot('21_uji_stok_tidak_cukup', payment, before: (t) async {
      _forced['/orders'] = (
        400,
        'Stok bahan tidak cukup: Bubuk Matcha (butuh 0.04 kg, sisa 0.02 kg)'
      );
      await t.enterText(find.byType(TextField).first, '100000');
      await t.pumpAndSettle();
      await t.scrollUntilVisible(find.text('Konfirmasi & Bayar'), 300,
          scrollable: find.byType(Scrollable).first);
      await _tap(t, find.text('Konfirmasi & Bayar'));
      _forced.clear();
    }),
    // ---- v1.4: pendaftaran pemilik & cetak struk ----
    _Shot('22_daftar_pemilik', () => const RegisterOwnerScreen(),
        before: _fillOwnerForm),
    _Shot('22b_daftar_pemilik_bawah', () => const RegisterOwnerScreen(),
        before: (t) async {
      await _fillOwnerForm(t);
      await t.drag(find.byType(Scrollable).first, const Offset(0, -900));
      await t.pumpAndSettle();
    }),
    _Shot('23_cetak_struk_pilihan', () => const OrderDetailScreen(orderId: 1),
        before: (t) => _tap(t, find.byTooltip('Cetak / PDF'))),
    // ---- v1.5: autentikasi dua faktor (pemilik) ----
    _Shot('24_keamanan_akun', () => const SecurityScreen()),
    _Shot('25_aktifkan_2fa', () => const SecurityScreen(), before: (t) async {
      await _tap(t, find.text('Aktifkan autentikasi dua faktor'));
      await t.enterText(find.byType(TextField).last, '482913');
      FocusManager.instance.primaryFocus?.unfocus();
      await t.pumpAndSettle();
    }),
    _Shot('26_login_kode_2fa', () => const LoginScreen(showDemoHint: false),
        before: (t) async {
      await t.enterText(find.byType(TextField).at(0), 'pemilik@coffee.com');
      await t.enterText(find.byType(TextField).at(1), 'rahasia123');
      await _tap(t, find.text('Masuk'));
      await t.enterText(find.byType(TextField).last, '482913');
      await t.pumpAndSettle();
    }),
  ];

  for (final d in _devices.entries) {
    for (final s in shots) {
      testWidgets('${s.file} @ ${d.key}', (tester) async {
        tester.view.physicalSize = d.value.$1;
        tester.view.devicePixelRatio = d.value.$2;
        addTearDown(tester.view.reset);
        // bayangan digambar halus seperti di perangkat asli
        debugDisableShadows = false;
        await http.runWithClient(() async {
          await tester.pumpWidget(MaterialApp(
            debugShowCheckedModeBanner: false,
            theme: buildAppTheme(),
            home: s.build(),
          ));
          await tester.pumpAndSettle();
        }, () => _mock);
        if (s.before != null) await s.before!(tester);
        await expectLater(find.byType(MaterialApp),
            matchesGoldenFile('../../docs/screenshots/${d.key}/${s.file}.png'));
        debugDisableShadows = true;
      });
    }
  }
}
