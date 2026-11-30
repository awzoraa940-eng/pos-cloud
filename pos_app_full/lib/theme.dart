import 'package:flutter/material.dart';

/// Tema warna mengikuti rancangan antarmuka pada CD 3.4
/// (gradasi biru + tombol hijau).
class AppColors {
  static const blueTop = Color(0xFF4FC3E8);
  static const blueBottom = Color(0xFF1A3A6B);
  static const green = Color(0xFF3CC13B);
  static const card = Color(0xFFF2F4F7);
}

const kBlueGradient = LinearGradient(
  begin: Alignment.topCenter,
  end: Alignment.bottomCenter,
  colors: [AppColors.blueTop, AppColors.blueBottom],
);

String rupiah(num v) {
  final s = v.toInt().toString();
  final buf = StringBuffer();
  for (int i = 0; i < s.length; i++) {
    if (i > 0 && (s.length - i) % 3 == 0) buf.write('.');
    buf.write(s[i]);
  }
  return "Rp $buf";
}

/// Lebar minimum layar yang dianggap "lebar" (tablet / laptop).
const kWideBreakpoint = 720.0;

bool isWide(BuildContext context) =>
    MediaQuery.sizeOf(context).width >= kWideBreakpoint;

/// Membatasi lebar konten agar tetap nyaman dibaca di layar lebar (web/laptop),
/// sementara di HP konten tetap memenuhi layar.
class Bounded extends StatelessWidget {
  final Widget child;
  final double maxWidth;
  const Bounded({super.key, required this.child, this.maxWidth = 820});

  @override
  Widget build(BuildContext context) => Align(
        alignment: Alignment.topCenter,
        heightFactor: 1, // tinggi mengikuti isi (aman untuk bar bawah)
        child: ConstrainedBox(
          constraints: BoxConstraints(maxWidth: maxWidth),
          child: child,
        ),
      );
}
