// Pengujian fitur v1.4: struk/invoice PDF dan pendaftaran pemilik usaha.
import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pos_app/screens/register_owner.dart';
import 'package:pos_app/services/receipt_pdf.dart';

void main() {
  final order = Map<String, dynamic>.from(
      jsonDecode(File('test/fixtures.json').readAsStringSync())['/orders/:id']);

  for (final f in ReceiptFormat.values) {
    test('PDF ${f.name} berhasil dibuat', () async {
      final bytes = await ReceiptPdf.build(order, f);
      expect(utf8.decode(bytes.sublist(0, 5), allowMalformed: true), '%PDF-');
      expect(bytes.length, greaterThan(1000));
    });
  }

  test('PDF transaksi dibatalkan & banyak item (invoice multi-halaman)',
      () async {
    final o = {
      ...order,
      'status': 'cancelled',
      'cancel_reason': 'Salah input menu',
      'items': [
        for (var i = 0; i < 60; i++)
          {'name': 'Item $i', 'quantity': 1, 'price': 1000, 'subtotal': 1000}
      ],
    };
    for (final f in ReceiptFormat.values) {
      expect((await ReceiptPdf.build(o, f)).length, greaterThan(1000));
    }
  });

  test('nama file PDF', () {
    expect(ReceiptPdf.fileName(order, ReceiptFormat.invoice),
        'Invoice-${order["id"]}.pdf');
    expect(ReceiptPdf.fileName(order, ReceiptFormat.thermal58),
        'Struk-${order["id"]}.pdf');
  });

  Future<void> fill(WidgetTester t, List<String> v) async {
    final fields = find.byType(TextField);
    for (var i = 0; i < v.length; i++) {
      await t.enterText(fields.at(i), v[i]);
    }
    await t.tap(find.text('Daftar & Masuk'));
    await t.pump();
  }

  Future<void> open(WidgetTester t) async {
    t.view.physicalSize = const Size(1080, 4200);
    t.view.devicePixelRatio = 3;
    addTearDown(t.view.reset);
    await t.pumpWidget(const MaterialApp(home: RegisterOwnerScreen()));
  }

  testWidgets('daftar pemilik: kolom wajib kosong ditolak', (t) async {
    await open(t);
    await fill(t, []);
    expect(find.text('Nama, email, password, dan nama usaha wajib diisi'),
        findsOneWidget);
  });

  testWidgets('daftar pemilik: format email salah ditolak', (t) async {
    await open(t);
    await fill(t, ['Budi', 'budi-at-mail', '123456', '123456', 'Kopi Senja']);
    expect(find.text('Format email tidak valid'), findsOneWidget);
  });

  testWidgets('daftar pemilik: password terlalu pendek ditolak', (t) async {
    await open(t);
    await fill(t, ['Budi', 'budi@mail.com', '123', '123', 'Kopi Senja']);
    expect(find.text('Password minimal 6 karakter'), findsOneWidget);
  });

  testWidgets('daftar pemilik: konfirmasi password berbeda ditolak', (t) async {
    await open(t);
    await fill(t, ['Budi', 'budi@mail.com', '123456', '654321', 'Kopi Senja']);
    expect(find.text('Konfirmasi password tidak sama'), findsOneWidget);
  });
}
