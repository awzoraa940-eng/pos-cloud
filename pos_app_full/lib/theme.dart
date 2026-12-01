import 'package:flutter/material.dart';

/// Tema warna mengikuti rancangan antarmuka pada CD 3.4
/// (gradasi biru + tombol hijau).
class AppColors {
  static const blueTop = Color(0xFF4FC3E8);
  static const blueMid = Color(0xFF2A6FB0);
  static const blueBottom = Color(0xFF1A3A6B);
  static const green = Color(0xFF2FB344);
  static const greenSoft = Color(0xFFE6F7EA);
  static const card = Color(0xFFF2F4F7);
  static const bg = Color(0xFFF4F6FA);
  static const border = Color(0xFFE3E8EF);
  static const text = Color(0xFF1B2433);
  static const muted = Color(0xFF6B7687);
  static const orange = Color(0xFFF08C00);
  static const red = Color(0xFFE03131);
}

const kBlueGradient = LinearGradient(
  begin: Alignment.topCenter,
  end: Alignment.bottomCenter,
  colors: [AppColors.blueTop, AppColors.blueBottom],
);

/// Gradasi diagonal untuk kartu ringkasan / header.
const kHeroGradient = LinearGradient(
  begin: Alignment.topLeft,
  end: Alignment.bottomRight,
  colors: [AppColors.blueBottom, AppColors.blueMid],
);

/// Tema global aplikasi: semua halaman otomatis memakai gaya yang seragam
/// (kartu, input, tombol, navigasi, chip, dialog).
/// Font aplikasi (sama dengan bawaan Android & web Flutter).
const kFont = 'Roboto';

ThemeData buildAppTheme() {
  final scheme = ColorScheme.fromSeed(
    seedColor: AppColors.blueBottom,
    primary: AppColors.blueBottom,
    secondary: AppColors.green,
    surface: Colors.white,
  );
  final radius = BorderRadius.circular(14);
  OutlineInputBorder inBorder(Color c, [double w = 1]) => OutlineInputBorder(
      borderRadius: BorderRadius.circular(12),
      borderSide: BorderSide(color: c, width: w));
  final base =
      ThemeData(useMaterial3: true, colorScheme: scheme, fontFamily: kFont);
  return base.copyWith(
    scaffoldBackgroundColor: AppColors.bg,
    textTheme: base.textTheme
        .apply(bodyColor: AppColors.text, displayColor: AppColors.text),
    appBarTheme: const AppBarTheme(
      backgroundColor: AppColors.blueBottom,
      foregroundColor: Colors.white,
      elevation: 0,
      scrolledUnderElevation: 2,
      centerTitle: false,
      titleTextStyle: TextStyle(
          fontFamily: kFont,
          color: Colors.white,
          fontSize: 18,
          fontWeight: FontWeight.w600),
    ),
    cardTheme: CardThemeData(
      color: Colors.white,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      margin: const EdgeInsets.symmetric(vertical: 5),
      shape: RoundedRectangleBorder(
          borderRadius: radius,
          side: const BorderSide(color: AppColors.border)),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: const Color(0xFFF8FAFC),
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
      border: inBorder(AppColors.border),
      enabledBorder: inBorder(AppColors.border),
      focusedBorder: inBorder(AppColors.blueMid, 1.6),
      errorBorder: inBorder(AppColors.red),
      focusedErrorBorder: inBorder(AppColors.red, 1.6),
      prefixIconColor: AppColors.muted,
      labelStyle: const TextStyle(fontFamily: kFont, color: AppColors.muted),
    ),
    elevatedButtonTheme: ElevatedButtonThemeData(
      style: ElevatedButton.styleFrom(
        backgroundColor: AppColors.green,
        foregroundColor: Colors.white,
        elevation: 0,
        minimumSize: const Size(64, 46),
        textStyle: const TextStyle(
            fontFamily: kFont, fontWeight: FontWeight.w600, fontSize: 15),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      ),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        minimumSize: const Size(64, 46),
        textStyle:
            const TextStyle(fontFamily: kFont, fontWeight: FontWeight.w600),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        minimumSize: const Size(64, 46),
        textStyle:
            const TextStyle(fontFamily: kFont, fontWeight: FontWeight.w600),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(
          textStyle:
              const TextStyle(fontFamily: kFont, fontWeight: FontWeight.w600)),
    ),
    floatingActionButtonTheme: FloatingActionButtonThemeData(
      backgroundColor: AppColors.green,
      foregroundColor: Colors.white,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
    ),
    chipTheme: base.chipTheme.copyWith(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
      side: const BorderSide(color: AppColors.border),
      selectedColor: AppColors.blueBottom.withValues(alpha: 0.12),
      labelStyle: const TextStyle(
          fontFamily: kFont,
          color: AppColors.text,
          fontWeight: FontWeight.w500),
    ),
    listTileTheme: const ListTileThemeData(
      iconColor: AppColors.blueMid,
      contentPadding: EdgeInsets.symmetric(horizontal: 16, vertical: 2),
    ),
    dividerTheme: const DividerThemeData(color: AppColors.border, space: 1),
    navigationBarTheme: NavigationBarThemeData(
      backgroundColor: Colors.white,
      surfaceTintColor: Colors.transparent,
      elevation: 3,
      height: 68,
      indicatorColor: AppColors.blueBottom.withValues(alpha: 0.12),
      labelTextStyle: WidgetStateProperty.resolveWith((s) => TextStyle(
          fontFamily: kFont,
          fontSize: 12,
          fontWeight: s.contains(WidgetState.selected)
              ? FontWeight.w700
              : FontWeight.w500,
          color: s.contains(WidgetState.selected)
              ? AppColors.blueBottom
              : AppColors.muted)),
      iconTheme: WidgetStateProperty.resolveWith((s) => IconThemeData(
          color: s.contains(WidgetState.selected)
              ? AppColors.blueBottom
              : AppColors.muted)),
    ),
    navigationRailTheme: NavigationRailThemeData(
      backgroundColor: Colors.white,
      indicatorColor: AppColors.blueBottom.withValues(alpha: 0.12),
      selectedIconTheme: const IconThemeData(color: AppColors.blueBottom),
      unselectedIconTheme: const IconThemeData(color: AppColors.muted),
      selectedLabelTextStyle: const TextStyle(
          fontFamily: kFont,
          color: AppColors.blueBottom,
          fontWeight: FontWeight.w700),
      unselectedLabelTextStyle:
          const TextStyle(fontFamily: kFont, color: AppColors.muted),
    ),
    dialogTheme: DialogThemeData(
      backgroundColor: Colors.white,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
    ),
    bottomSheetTheme: const BottomSheetThemeData(
      backgroundColor: Colors.white,
      surfaceTintColor: Colors.transparent,
      showDragHandle: true,
      shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
    ),
    snackBarTheme: SnackBarThemeData(
      behavior: SnackBarBehavior.floating,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
    ),
    tabBarTheme: const TabBarThemeData(
      labelColor: Colors.white,
      unselectedLabelColor: Colors.white70,
      indicatorColor: Colors.white,
    ),
    pageTransitionsTheme: const PageTransitionsTheme(builders: {
      TargetPlatform.android: FadeForwardsPageTransitionsBuilder(),
      TargetPlatform.windows: FadeForwardsPageTransitionsBuilder(),
      TargetPlatform.linux: FadeForwardsPageTransitionsBuilder(),
    }),
  );
}

// ---------------- Widget bersama ----------------

/// Logo aplikasi: ikon dalam kotak membulat.
class BrandLogo extends StatelessWidget {
  final double size;
  final bool light; // true = untuk latar gelap
  const BrandLogo({super.key, this.size = 64, this.light = true});

  @override
  Widget build(BuildContext context) => Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          color: light ? Colors.white.withValues(alpha: 0.18) : null,
          gradient: light ? null : kHeroGradient,
          borderRadius: BorderRadius.circular(size * 0.3),
          border: light
              ? Border.all(color: Colors.white.withValues(alpha: 0.35))
              : null,
        ),
        child: Icon(Icons.point_of_sale_rounded,
            color: Colors.white, size: size * 0.52),
      );
}

/// Kartu angka ringkas (KPI) dengan ikon berwarna.
class StatCard extends StatelessWidget {
  final IconData icon;
  final String label;
  final String value;
  final Color color;
  const StatCard(
      {super.key,
      required this.icon,
      required this.label,
      required this.value,
      this.color = AppColors.blueMid});

  @override
  Widget build(BuildContext context) => Card(
        margin: EdgeInsets.zero,
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Row(children: [
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                  color: color.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(12)),
              child: Icon(icon, color: color, size: 22),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                          color: AppColors.muted, fontSize: 12.5)),
                  const SizedBox(height: 2),
                  FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: Alignment.centerLeft,
                    child: Text(value,
                        style: const TextStyle(
                            fontSize: 18, fontWeight: FontWeight.w700)),
                  ),
                ],
              ),
            ),
          ]),
        ),
      );
}

/// Judul bagian dengan aksi opsional di kanan.
class SectionTitle extends StatelessWidget {
  final String text;
  final Widget? trailing;
  const SectionTitle(this.text, {super.key, this.trailing});

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.fromLTRB(2, 18, 2, 8),
        child: Row(children: [
          Expanded(
            child: Text(text,
                style:
                    const TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
          ),
          if (trailing != null) trailing!,
        ]),
      );
}

/// Tampilan kosong / galat yang ramah.
class EmptyState extends StatelessWidget {
  final IconData icon;
  final String title;
  final String? subtitle;
  final Widget? action;
  const EmptyState(
      {super.key,
      required this.icon,
      required this.title,
      this.subtitle,
      this.action});

  @override
  Widget build(BuildContext context) => Center(
        child: Padding(
          padding: const EdgeInsets.all(32),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Container(
              padding: const EdgeInsets.all(18),
              decoration: BoxDecoration(
                  color: AppColors.blueMid.withValues(alpha: 0.08),
                  shape: BoxShape.circle),
              child: Icon(icon, size: 40, color: AppColors.blueMid),
            ),
            const SizedBox(height: 14),
            Text(title,
                textAlign: TextAlign.center,
                style:
                    const TextStyle(fontSize: 16, fontWeight: FontWeight.w600)),
            if (subtitle != null) ...[
              const SizedBox(height: 6),
              Text(subtitle!,
                  textAlign: TextAlign.center,
                  style: const TextStyle(color: AppColors.muted)),
            ],
            if (action != null) ...[const SizedBox(height: 16), action!],
          ]),
        ),
      );
}

/// Ikon & warna per kategori menu.
(IconData, Color) categoryStyle(dynamic category) {
  final c = (category ?? "").toString().toLowerCase();
  if (c.contains("kopi") || c.contains("coffee")) {
    return (Icons.coffee_rounded, const Color(0xFF8D5A3B));
  }
  if (c.contains("non") ||
      c.contains("teh") ||
      c.contains("tea") ||
      c.contains("minum") ||
      c.contains("drink") ||
      c.contains("jus")) {
    return (Icons.local_drink_rounded, const Color(0xFF1C7ED6));
  }
  if (c.contains("makan") ||
      c.contains("food") ||
      c.contains("mie") ||
      c.contains("nasi")) {
    return (Icons.restaurant_rounded, const Color(0xFFE8590C));
  }
  if (c.contains("snack") ||
      c.contains("cemil") ||
      c.contains("kue") ||
      c.contains("dessert") ||
      c.contains("roti")) {
    return (Icons.bakery_dining_rounded, const Color(0xFFD6336C));
  }
  return (Icons.local_cafe_rounded, AppColors.blueMid);
}

/// Avatar inisial nama.
class InitialAvatar extends StatelessWidget {
  final String name;
  final double radius;
  const InitialAvatar(this.name, {super.key, this.radius = 20});

  @override
  Widget build(BuildContext context) {
    final parts = name.trim().split(RegExp(r"\s+"));
    final init =
        parts.where((p) => p.isNotEmpty).take(2).map((p) => p[0]).join();
    const palette = [
      Color(0xFF1C7ED6),
      Color(0xFF2FB344),
      Color(0xFFE8590C),
      Color(0xFF7048E8),
      Color(0xFFD6336C),
      Color(0xFF0CA678),
    ];
    final color = palette[name.hashCode.abs() % palette.length];
    return CircleAvatar(
      radius: radius,
      backgroundColor: color.withValues(alpha: 0.15),
      foregroundColor: color,
      child: Text(init.toUpperCase(),
          style:
              TextStyle(fontWeight: FontWeight.w700, fontSize: radius * 0.75)),
    );
  }
}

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

/// Ikon dalam kotak membulat berwarna lembut (untuk leading daftar).
class IconTile extends StatelessWidget {
  final IconData icon;
  final Color color;
  final double size;
  const IconTile(this.icon,
      {super.key, this.color = AppColors.blueMid, this.size = 42});

  @override
  Widget build(BuildContext context) => Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
            color: color.withValues(alpha: 0.12),
            borderRadius: BorderRadius.circular(size * 0.3)),
        child: Icon(icon, color: color, size: size * 0.55),
      );
}

/// Kartu ringkasan bergradasi biru (pengganti Card berwarna polos).
class HeroCard extends StatelessWidget {
  final Widget child;
  const HeroCard({super.key, required this.child});

  @override
  Widget build(BuildContext context) => Container(
        margin: const EdgeInsets.symmetric(vertical: 5),
        decoration: BoxDecoration(
          gradient: kHeroGradient,
          borderRadius: BorderRadius.circular(18),
          boxShadow: [
            BoxShadow(
                color: AppColors.blueBottom.withValues(alpha: 0.22),
                blurRadius: 16,
                offset: const Offset(0, 6)),
          ],
        ),
        child: child,
      );
}
