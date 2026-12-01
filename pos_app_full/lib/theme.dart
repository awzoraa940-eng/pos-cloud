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

// ---------------- Tanggal & waktu ----------------
const _bulan = [
  "Jan",
  "Feb",
  "Mar",
  "Apr",
  "Mei",
  "Jun",
  "Jul",
  "Agu",
  "Sep",
  "Okt",
  "Nov",
  "Des"
];
const _bulanEn = {
  "Jan": 1,
  "Feb": 2,
  "Mar": 3,
  "Apr": 4,
  "May": 5,
  "Jun": 6,
  "Jul": 7,
  "Aug": 8,
  "Sep": 9,
  "Oct": 10,
  "Nov": 11,
  "Dec": 12
};

/// Waktu dari server: "Tue, 01 Dec 2026 14:05:00 GMT" (jam toko/WIB) atau ISO.
DateTime? parseServerTime(dynamic v) {
  if (v == null) return null;
  final s = v.toString();
  final m =
      RegExp(r"(\d{1,2}) (\w{3}) (\d{4})(?: (\d{2}):(\d{2}))?").firstMatch(s);
  if (m != null) {
    return DateTime(int.parse(m[3]!), _bulanEn[m[2]] ?? 1, int.parse(m[1]!),
        int.parse(m[4] ?? "0"), int.parse(m[5] ?? "0"));
  }
  return DateTime.tryParse(s);
}

String _two(int n) => n.toString().padLeft(2, "0");

/// 1 Des 2026
String fmtDate(dynamic v) {
  final d = v is DateTime ? v : parseServerTime(v);
  return d == null ? "-" : "${d.day} ${_bulan[d.month - 1]} ${d.year}";
}

/// 14:05
String fmtTime(dynamic v) {
  final d = v is DateTime ? v : parseServerTime(v);
  return d == null ? "-" : "${_two(d.hour)}:${_two(d.minute)}";
}

/// 1 Des 2026 14:05
String fmtDateTime(dynamic v) {
  final d = v is DateTime ? v : parseServerTime(v);
  return d == null ? "-" : "${fmtDate(d)} ${fmtTime(d)}";
}

/// Format tanggal untuk parameter API: 2026-12-01
String ymd(DateTime d) => "${d.year}-${_two(d.month)}-${_two(d.day)}";

bool sameDay(DateTime a, DateTime b) =>
    a.year == b.year && a.month == b.month && a.day == b.day;

const kMethodLabel = {
  "cash": "Tunai",
  "qris": "QRIS",
  "debit_kredit": "Debit/Kredit",
  "transfer_bank": "Transfer Bank",
};

String methodLabel(dynamic m) => kMethodLabel[m] ?? (m ?? "-").toString();

/// Angka tanpa ".0" berlebih: 2 -> "2", 0.018 -> "0.018"
String fmtQty(dynamic v) {
  final n = num.tryParse(v.toString()) ?? 0;
  if (n == n.roundToDouble()) return n.toInt().toString();
  return double.parse(n.toStringAsFixed(3)).toString();
}
