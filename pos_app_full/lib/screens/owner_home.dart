import 'package:flutter/material.dart';
import '../services/api.dart';
import '../theme.dart';
import 'login_screen.dart';
import 'branches.dart';
import 'catalog.dart';

class OwnerHome extends StatefulWidget {
  final String name;
  const OwnerHome({super.key, required this.name});
  @override
  State<OwnerHome> createState() => _OwnerHomeState();
}

class _OwnerHomeState extends State<OwnerHome> {
  int _tab = 0;

  void _logout() {
    Api.logout();
    Navigator.pushReplacement(
        context, MaterialPageRoute(builder: (_) => const LoginScreen()));
  }

  @override
  Widget build(BuildContext context) {
    final pages = [
      const _DashboardTab(),
      const BranchesTab(),
      const MenuTab(),
      const StockTab(),
    ];
    return Scaffold(
      appBar: AppBar(
        title: Text("Pemilik - ${widget.name}"),
        backgroundColor: AppColors.blueBottom,
        foregroundColor: Colors.white,
        actions: [
          IconButton(onPressed: _logout, icon: const Icon(Icons.logout)),
        ],
      ),
      body: pages[_tab],
      bottomNavigationBar: NavigationBar(
        selectedIndex: _tab,
        onDestinationSelected: (i) => setState(() => _tab = i),
        destinations: const [
          NavigationDestination(
              icon: Icon(Icons.dashboard_outlined), label: "Dashboard"),
          NavigationDestination(
              icon: Icon(Icons.storefront_outlined), label: "Cabang"),
          NavigationDestination(
              icon: Icon(Icons.restaurant_menu), label: "Menu"),
          NavigationDestination(
              icon: Icon(Icons.inventory_2_outlined), label: "Stok"),
        ],
      ),
    );
  }
}

// ---------------- Dashboard ----------------
class _DashboardTab extends StatefulWidget {
  const _DashboardTab();
  @override
  State<_DashboardTab> createState() => _DashboardTabState();
}

class _DashboardTabState extends State<_DashboardTab> {
  Map<String, dynamic>? _data;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final d = await Api.dailyReport();
      setState(() => _data = d);
    } catch (e) {
      setState(() => _error = e.toString().replaceAll("Exception: ", ""));
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_error != null) return Center(child: Text("Error: $_error"));
    if (_data == null) return const Center(child: CircularProgressIndicator());
    final revenue = double.parse(_data!["revenue"].toString());
    final products = (_data!["products_sold"] as List?) ?? [];
    return RefreshIndicator(
      onRefresh: _load,
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Card(
            color: AppColors.blueBottom,
            child: Padding(
              padding: const EdgeInsets.all(20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text("Total Pendapatan Harian (Semua Cabang)",
                      style: TextStyle(color: Colors.white70)),
                  const SizedBox(height: 6),
                  Text(rupiah(revenue),
                      style: const TextStyle(
                          color: Colors.white,
                          fontSize: 30,
                          fontWeight: FontWeight.bold)),
                  Text("${_data!["num_orders"]} transaksi",
                      style: const TextStyle(color: Colors.white70)),
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),
          const Text("Produk Terjual",
              style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
          const SizedBox(height: 8),
          if (products.isEmpty)
            const Padding(
              padding: EdgeInsets.all(16),
              child: Text("Belum ada penjualan hari ini."),
            )
          else
            ...products.map((p) => Card(
                  child: ListTile(
                    leading: const Icon(Icons.local_cafe),
                    title: Text(p["name"] ?? "-"),
                    trailing: Text("x${p["qty"]}",
                        style: const TextStyle(fontWeight: FontWeight.bold)),
                  ),
                )),
        ],
      ),
    );
  }
}
