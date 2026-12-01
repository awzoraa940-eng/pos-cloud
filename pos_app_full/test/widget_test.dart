import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:pos_app/main.dart';
import 'package:pos_app/theme.dart';

void main() {
  testWidgets('Halaman login tampil (HP)', (tester) async {
    tester.view.physicalSize = const Size(400, 860);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(const PosApp());
    expect(find.text('Selamat datang'), findsOneWidget);
    expect(find.text('Masuk'), findsOneWidget);
    expect(find.byType(TextField), findsNWidgets(2));
  });

  testWidgets('Halaman login tampil (laptop)', (tester) async {
    tester.view.physicalSize = const Size(1366, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(const PosApp());
    expect(find.text('Kelola semua cabang\ndari satu tempat.'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  test('Format rupiah', () {
    expect(rupiah(1500000), 'Rp 1.500.000');
    expect(rupiah(0), 'Rp 0');
  });
}
