import 'package:flutter/material.dart';
import '../services/api.dart';
import '../theme.dart';
import 'login_screen.dart';
import 'security.dart';
import 'branches.dart';
import 'catalog.dart';
import 'customers.dart';

class OwnerHome extends StatefulWidget {
  final String name;
  const OwnerHome({super.key, required this.name});
  @override
  State<OwnerHome> createState() => _OwnerHomeState();
}

class _OwnerHomeState extends State<OwnerHome> {
  int _tab = 0;

  static const _dest = [
    (Icons.dashboard_outlined, Icons.dashboard_rounded, "Dashboard"),
    (Icons.storefront_outlined, Icons.storefront_rounded, "Cabang"),
    (Icons.restaurant_menu_outlined, Icons.restaurant_menu_rounded, "Menu"),
    (Icons.inventory_2_outlined, Icons.inventory_2_rounded, "Stok"),
    (Icons.people_alt_outlined, Icons.people_alt_rounded, "Pelanggan"),
  ];

  Future<void> _logout() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        icon: const Icon(Icons.logout_rounded),
        title: const Text("Keluar dari akun?"),
        content: const Text("Anda perlu login lagi untuk masuk."),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(c, false),
              child: const Text("Batal")),
          FilledButton(
              onPressed: () => Navigator.pop(c, true),
              child: const Text("Keluar")),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    Api.logout();
    Navigator.pushReplacement(
        context, MaterialPageRoute(builder: (_) => const LoginScreen()));
  }

  @override
  Widget build(BuildContext context) {
    final pages = [
      _DashboardTab(name: widget.name),
      const BranchesTab(),
      const MenuTab(),
      const StockTab(),
      const CustomersTab(),
    ];
    final wide = isWide(context);
    final extended = MediaQuery.sizeOf(context).width >= 1100;
    return Scaffold(
      appBar: AppBar(
        titleSpacing: 16,
        title: Row(children: [
          const BrandLogo(size: 34),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(_dest[_tab].$3,
                    style: const TextStyle(
                        fontSize: 17, fontWeight: FontWeight.w700)),
                Text("Pemilik · ${widget.name}",
                    overflow: TextOverflow.ellipsis,
                    style:
                        const TextStyle(fontSize: 12, color: Colors.white70)),
              ],
            ),
          ),
        ]),
        actions: [
          IconButton(
              tooltip: "Keamanan akun",
              onPressed: () => Navigator.push(context,
                  MaterialPageRoute(builder: (_) => const SecurityScreen())),
              icon: const Icon(Icons.shield_outlined)),
          IconButton(
              tooltip: "Keluar",
              onPressed: _logout,
              icon: const Icon(Icons.logout_rounded)),
          const SizedBox(width: 4),
        ],
      ),
      // Layar lebar (web/laptop/tablet): menu di samping kiri.
      // Layar HP: menu di bawah.
      body: wide
          ? Row(
              children: [
                NavigationRail(
                  extended: extended,
                  minExtendedWidth: 210,
                  selectedIndex: _tab,
                  onDestinationSelected: (i) => setState(() => _tab = i),
                  labelType: extended
                      ? NavigationRailLabelType.none
                      : NavigationRailLabelType.all,
                  leading: const SizedBox(height: 8),
                  destinations: [
                    for (final d in _dest)
                      NavigationRailDestination(
                          icon: Icon(d.$1),
                          selectedIcon: Icon(d.$2),
                          label: Text(d.$3)),
                  ],
                ),
                const VerticalDivider(width: 1),
                Expanded(child: pages[_tab]),
              ],
            )
          : pages[_tab],
      bottomNavigationBar: wide
          ? null
          : NavigationBar(
              selectedIndex: _tab,
              onDestinationSelected: (i) => setState(() => _tab = i),
              destinations: [
                for (final d in _dest)
                  NavigationDestination(
                      icon: Icon(d.$1), selectedIcon: Icon(d.$2), label: d.$3),
              ],
            ),
    );
  }
}

// ---------------- Dashboard ----------------
class _DashboardTab extends StatefulWidget {
  final String name;
  const _DashboardTab({required this.name});
  @override
  State<_DashboardTab> createState() => _DashboardTabState();
}

class _DashboardTabState extends State<_DashboardTab> {
  Map<String, dynamic>? _data;
  List<dynamic> _branches = [];
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final d = await Api.dailyReport();
      List<dynamic> b = [];
      try {
        b = ((await Api.branchReport())["branches"] as List?) ?? [];
      } catch (_) {} // ringkasan cabang opsional
      if (!mounted) return;
      setState(() {
        _data = d;
        _branches = b;
        _error = null;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() => _error = e.toString().replaceAll("Exception: ", ""));
    }
  }

  String get _greeting {
    final h = DateTime.now().hour;
    if (h < 11) return "Selamat pagi";
    if (h < 15) return "Selamat siang";
    if (h < 18) return "Selamat sore";
    return "Selamat malam";
  }

  @override
  Widget build(BuildContext context) {
    if (_error != null) {
      return EmptyState(
        icon: Icons.cloud_off_rounded,
        title: "Gagal memuat dashboard",
        subtitle: _error,
        action: FilledButton.icon(
            onPressed: () {
              setState(() => _error = null);
              _load();
            },
            icon: const Icon(Icons.refresh),
            label: const Text("Coba lagi")),
      );
    }
    if (_data == null) return const Center(child: CircularProgressIndicator());
    final revenue = double.parse(_data!["revenue"].toString());
    final orders = (_data!["num_orders"] as num?)?.toInt() ?? 0;
    final products = (_data!["products_sold"] as List?) ?? [];
    final itemsSold = products.fold<num>(
        0, (a, p) => a + (num.tryParse(p["qty"].toString()) ?? 0));
    final avg = orders == 0 ? 0 : revenue / orders;
    final width = MediaQuery.sizeOf(context).width;
    final kpiCols = width >= 1000 ? 4 : 2;

    return RefreshIndicator(
      onRefresh: _load,
      child: Bounded(
          maxWidth: 1100,
          child: ListView(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
            children: [
              _hero(revenue, orders),
              const SizedBox(height: 14),
              GridView.count(
                crossAxisCount: kpiCols,
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                mainAxisSpacing: 10,
                crossAxisSpacing: 10,
                childAspectRatio: kpiCols == 4 ? 2.6 : 2.0,
                children: [
                  StatCard(
                      icon: Icons.receipt_long_rounded,
                      label: "Transaksi",
                      value: "$orders",
                      color: AppColors.blueMid),
                  StatCard(
                      icon: Icons.shopping_bag_rounded,
                      label: "Item terjual",
                      value: fmtQty(itemsSold),
                      color: const Color(0xFF7048E8)),
                  StatCard(
                      icon: Icons.trending_up_rounded,
                      label: "Rata-rata",
                      value: rupiah(avg),
                      color: AppColors.green),
                  StatCard(
                      icon: Icons.storefront_rounded,
                      label: "Cabang aktif",
                      value: "${_branches.length}",
                      color: AppColors.orange),
                ],
              ),
              LayoutBuilder(builder: (context, c) {
                final branchCard = _branchSection(revenue);
                final productCard = _productSection(products);
                if (c.maxWidth >= 860) {
                  return Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(child: branchCard),
                        const SizedBox(width: 14),
                        Expanded(child: productCard),
                      ]);
                }
                return Column(children: [branchCard, productCard]);
              }),
            ],
          )),
    );
  }

  Widget _hero(double revenue, int orders) => Container(
        padding: const EdgeInsets.all(22),
        decoration: BoxDecoration(
          gradient: kHeroGradient,
          borderRadius: BorderRadius.circular(20),
          boxShadow: [
            BoxShadow(
                color: AppColors.blueBottom.withValues(alpha: 0.25),
                blurRadius: 18,
                offset: const Offset(0, 8)),
          ],
        ),
        child: Stack(children: [
          Positioned(
            right: -10,
            bottom: -18,
            child: Icon(Icons.insights_rounded,
                size: 120, color: Colors.white.withValues(alpha: 0.08)),
          ),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text("$_greeting, ${widget.name.split(' ').first}!",
                  style: const TextStyle(
                      color: Colors.white,
                      fontSize: 18,
                      fontWeight: FontWeight.w700)),
              const SizedBox(height: 2),
              Text(fmtDate(DateTime.now()),
                  style: const TextStyle(color: Colors.white70)),
              const SizedBox(height: 18),
              const Text("Total pendapatan hari ini · semua cabang",
                  style: TextStyle(color: Colors.white70, fontSize: 13)),
              const SizedBox(height: 4),
              FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(rupiah(revenue),
                    style: const TextStyle(
                        color: Colors.white,
                        fontSize: 34,
                        fontWeight: FontWeight.w800)),
              ),
              const SizedBox(height: 10),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.16),
                    borderRadius: BorderRadius.circular(20)),
                child: Text("$orders transaksi lunas",
                    style: const TextStyle(
                        color: Colors.white,
                        fontSize: 12.5,
                        fontWeight: FontWeight.w600)),
              ),
            ],
          ),
        ]),
      );

  Widget _branchSection(double total) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const SectionTitle("Pendapatan per cabang"),
        Card(
          margin: EdgeInsets.zero,
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: _branches.isEmpty
                ? const Padding(
                    padding: EdgeInsets.all(8),
                    child: Text("Belum ada cabang.",
                        style: TextStyle(color: AppColors.muted)))
                : Column(children: [
                    for (final b in _branches)
                      _barRow(
                        icon: Icons.storefront_rounded,
                        title: b["name"] ?? "-",
                        trailing:
                            rupiah(num.tryParse(b["revenue"].toString()) ?? 0),
                        sub: "${b["num_orders"]} transaksi",
                        ratio: total <= 0
                            ? 0
                            : (num.tryParse(b["revenue"].toString()) ?? 0) /
                                total,
                        color: AppColors.blueMid,
                      ),
                  ]),
          ),
        ),
      ],
    );
  }

  Widget _productSection(List products) {
    final maxQty = products.isEmpty
        ? 1
        : products
            .map((p) => num.tryParse(p["qty"].toString()) ?? 0)
            .reduce((a, b) => a > b ? a : b);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const SectionTitle("Produk terlaris hari ini"),
        Card(
          margin: EdgeInsets.zero,
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: products.isEmpty
                ? const Padding(
                    padding: EdgeInsets.symmetric(vertical: 24),
                    child: Center(
                      child: Column(children: [
                        Icon(Icons.coffee_outlined,
                            size: 40, color: AppColors.muted),
                        SizedBox(height: 8),
                        Text("Belum ada penjualan hari ini.",
                            style: TextStyle(color: AppColors.muted)),
                      ]),
                    ),
                  )
                : Column(children: [
                    for (final (i, p) in products.take(8).indexed)
                      _barRow(
                        rank: i + 1,
                        title: p["name"] ?? "-",
                        trailing: "${fmtQty(p["qty"])} terjual",
                        ratio: maxQty <= 0
                            ? 0
                            : (num.tryParse(p["qty"].toString()) ?? 0) / maxQty,
                        color: AppColors.green,
                      ),
                  ]),
          ),
        ),
      ],
    );
  }

  Widget _barRow({
    IconData? icon,
    int? rank,
    required String title,
    required String trailing,
    String? sub,
    required num ratio,
    required Color color,
  }) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(children: [
        Container(
          width: 34,
          height: 34,
          alignment: Alignment.center,
          decoration: BoxDecoration(
              color: color.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(10)),
          child: rank != null
              ? Text("$rank",
                  style: TextStyle(color: color, fontWeight: FontWeight.w800))
              : Icon(icon, color: color, size: 18),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(children: [
                Expanded(
                    child: Text(title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontWeight: FontWeight.w600))),
                Text(trailing,
                    style: const TextStyle(
                        fontWeight: FontWeight.w700, fontSize: 13)),
              ]),
              const SizedBox(height: 6),
              ClipRRect(
                borderRadius: BorderRadius.circular(6),
                child: LinearProgressIndicator(
                  value: ratio.clamp(0, 1).toDouble(),
                  minHeight: 7,
                  color: color,
                  backgroundColor: color.withValues(alpha: 0.10),
                ),
              ),
              if (sub != null) ...[
                const SizedBox(height: 4),
                Text(sub,
                    style:
                        const TextStyle(color: AppColors.muted, fontSize: 12)),
              ],
            ],
          ),
        ),
      ]),
    );
  }
}
