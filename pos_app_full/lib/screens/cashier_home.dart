import 'package:flutter/material.dart';
import '../services/api.dart';
import '../theme.dart';
import 'login_screen.dart';

class CashierHome extends StatefulWidget {
  final String name;
  final String? branchName; // cabang tempat kasir bertugas
  const CashierHome({super.key, required this.name, this.branchName});
  @override
  State<CashierHome> createState() => _CashierHomeState();
}

class _CashierHomeState extends State<CashierHome> {
  List<dynamic> _menu = [];
  final Map<int, int> _cart = {}; // menuId -> qty
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final m = await Api.getMenu();
      setState(() {
        _menu = m;
        _loading = false;
      });
    } catch (e) {
      setState(() {
        _error = e.toString();
        _loading = false;
      });
    }
  }

  double get _total {
    double t = 0;
    for (final item in _menu) {
      final id = item["id"] as int;
      if (_cart.containsKey(id)) {
        t += double.parse(item["price"].toString()) * _cart[id]!;
      }
    }
    return t;
  }

  int get _itemCount => _cart.values.fold(0, (a, b) => a + b);

  void _logout() {
    Api.logout();
    Navigator.pushReplacement(
        context, MaterialPageRoute(builder: (_) => const LoginScreen()));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text("Kasir - ${widget.name}", overflow: TextOverflow.ellipsis),
            if (widget.branchName != null)
              Text(widget.branchName!,
                  style: const TextStyle(fontSize: 12, color: Colors.white70)),
          ],
        ),
        backgroundColor: AppColors.blueBottom,
        foregroundColor: Colors.white,
        actions: [
          IconButton(onPressed: _logout, icon: const Icon(Icons.logout)),
        ],
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _error != null
              ? Center(child: Text("Error: $_error"))
              // Jumlah kolom menyesuaikan lebar layar: 2 di HP, lebih banyak
              // di tablet/laptop.
              : Bounded(
                  maxWidth: 1200,
                  child: GridView.builder(
                    padding: const EdgeInsets.all(12),
                    gridDelegate:
                        const SliverGridDelegateWithMaxCrossAxisExtent(
                      maxCrossAxisExtent: 230,
                      mainAxisExtent: 184,
                      crossAxisSpacing: 10,
                      mainAxisSpacing: 10,
                    ),
                    itemCount: _menu.length,
                    itemBuilder: (_, i) {
                      final item = _menu[i];
                      final id = item["id"] as int;
                      final qty = _cart[id] ?? 0;
                      return Card(
                        shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(14)),
                        child: Padding(
                          padding: const EdgeInsets.all(12),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              const Icon(Icons.local_cafe,
                                  size: 34, color: AppColors.blueBottom),
                              Text(item["name"],
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                      fontWeight: FontWeight.bold)),
                              Text(rupiah(
                                  double.parse(item["price"].toString()))),
                              Row(
                                mainAxisAlignment:
                                    MainAxisAlignment.spaceBetween,
                                children: [
                                  IconButton(
                                    onPressed: qty > 0
                                        ? () => setState(() {
                                              if (_cart[id] == 1) {
                                                _cart.remove(id);
                                              } else {
                                                _cart[id] = qty - 1;
                                              }
                                            })
                                        : null,
                                    icon:
                                        const Icon(Icons.remove_circle_outline),
                                  ),
                                  Text("$qty",
                                      style: const TextStyle(fontSize: 16)),
                                  IconButton(
                                    onPressed: () =>
                                        setState(() => _cart[id] = qty + 1),
                                    icon: const Icon(Icons.add_circle,
                                        color: AppColors.green),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                      );
                    },
                  )),
      bottomNavigationBar: _itemCount == 0
          ? null
          : Material(
              elevation: 8,
              color: Colors.white,
              child: SafeArea(
                  child: Bounded(
                      maxWidth: 1200,
                      child: Padding(
                        padding: const EdgeInsets.all(16),
                        child: Row(
                          children: [
                            Expanded(
                              child: Column(
                                mainAxisSize: MainAxisSize.min,
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text("$_itemCount item"),
                                  Text(rupiah(_total),
                                      style: const TextStyle(
                                          fontSize: 18,
                                          fontWeight: FontWeight.bold)),
                                ],
                              ),
                            ),
                            ElevatedButton(
                              style: ElevatedButton.styleFrom(
                                  backgroundColor: AppColors.green,
                                  foregroundColor: Colors.white,
                                  padding: const EdgeInsets.symmetric(
                                      horizontal: 28, vertical: 14)),
                              onPressed: () async {
                                final items = _cart.entries
                                    .map((e) =>
                                        {"menu_id": e.key, "qty": e.value})
                                    .toList();
                                await Navigator.push(
                                  context,
                                  MaterialPageRoute(
                                    builder: (_) => PaymentScreen(items: items),
                                  ),
                                );
                                // Setelah kembali dari alur pembayaran, kosongkan keranjang
                                if (mounted) setState(() => _cart.clear());
                              },
                              child: const Text("Bayar"),
                            ),
                          ],
                        ),
                      )))),
    );
  }
}

// ============ Halaman Pembayaran ============
class PaymentScreen extends StatefulWidget {
  final List<Map<String, dynamic>> items;
  const PaymentScreen({super.key, required this.items});
  @override
  State<PaymentScreen> createState() => _PaymentScreenState();
}

class _PaymentScreenState extends State<PaymentScreen> {
  String _method = "cash";
  final _uang = TextEditingController();
  bool _loading = false;
  String? _error;

  final _methods = const {
    "cash": "CASH",
    "qris": "QRIS",
    "debit_kredit": "DEBIT/KREDIT",
    "transfer_bank": "TRANSFER BANK",
  };

  Future<void> _process() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final order = await Api.createOrder(widget.items);
      final orderId = order["order_id"] as int;
      double? amount;
      if (_method == "cash") {
        amount = double.tryParse(_uang.text);
        if (amount == null) throw Exception("Masukkan jumlah uang");
      }
      final pay = await Api.pay(orderId, _method, amountPaid: amount);
      if (!mounted) return;
      Navigator.pushReplacement(
        context,
        MaterialPageRoute(builder: (_) => SuccessScreen(payment: pay)),
      );
    } catch (e) {
      setState(() => _error = e.toString().replaceAll("Exception: ", ""));
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text("Metode Pembayaran"),
        backgroundColor: AppColors.blueBottom,
        foregroundColor: Colors.white,
      ),
      body: Bounded(
          maxWidth: 520,
          child: ListView(
            padding: const EdgeInsets.all(20),
            children: [
              ..._methods.entries.map((e) => Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: OutlinedButton(
                      style: OutlinedButton.styleFrom(
                        backgroundColor: _method == e.key
                            ? AppColors.blueBottom
                            : Colors.white,
                        foregroundColor:
                            _method == e.key ? Colors.white : Colors.black87,
                        padding: const EdgeInsets.symmetric(vertical: 16),
                      ),
                      onPressed: () => setState(() => _method = e.key),
                      child: Text(e.value),
                    ),
                  )),
              if (_method == "cash") ...[
                const SizedBox(height: 8),
                TextField(
                  controller: _uang,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(
                    labelText: "Uang diterima (Rp)",
                    border: OutlineInputBorder(),
                  ),
                ),
              ],
              if (_error != null) ...[
                const SizedBox(height: 12),
                Text(_error!, style: const TextStyle(color: Colors.red)),
              ],
              const SizedBox(height: 24),
              SizedBox(
                height: 50,
                child: ElevatedButton(
                  style: ElevatedButton.styleFrom(
                      backgroundColor: AppColors.green,
                      foregroundColor: Colors.white),
                  onPressed: _loading ? null : _process,
                  child: _loading
                      ? const CircularProgressIndicator(color: Colors.white)
                      : const Text("Konfirmasi & Bayar",
                          style: TextStyle(fontSize: 16)),
                ),
              ),
            ],
          )),
    );
  }
}

// ============ Halaman Pembayaran Sukses ============
class SuccessScreen extends StatelessWidget {
  final Map<String, dynamic> payment;
  const SuccessScreen({super.key, required this.payment});

  @override
  Widget build(BuildContext context) {
    final total = double.parse(payment["total"].toString());
    final paid = double.parse(payment["amount_paid"].toString());
    final change = double.parse(payment["change"].toString());
    final points = payment["loyalty_points_added"] ?? 0;

    return Scaffold(
      body: Container(
        decoration: const BoxDecoration(gradient: kBlueGradient),
        child: SafeArea(
          child: Bounded(
              maxWidth: 520,
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(24),
                child: Column(
                  children: [
                    const SizedBox(height: 30),
                    const Icon(Icons.check_circle,
                        color: Colors.white, size: 80),
                    const SizedBox(height: 10),
                    const Text("PEMBAYARAN SUKSES",
                        style: TextStyle(
                            color: Colors.white,
                            fontSize: 22,
                            fontWeight: FontWeight.bold)),
                    const SizedBox(height: 24),
                    Card(
                      color: Colors.white,
                      child: Padding(
                        padding: const EdgeInsets.all(20),
                        child: Column(
                          children: [
                            _row("Metode",
                                payment["method"].toString().toUpperCase()),
                            const Divider(),
                            _row("Total", rupiah(total)),
                            _row("Uang", rupiah(paid)),
                            _row("Kembalian", rupiah(change)),
                            const Divider(),
                            _row("Poin loyalitas +", "$points"),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 32),
                    SizedBox(
                      width: double.infinity,
                      height: 50,
                      child: ElevatedButton(
                        style: ElevatedButton.styleFrom(
                            backgroundColor: AppColors.green,
                            foregroundColor: Colors.white),
                        onPressed: () {
                          // SuccessScreen menggantikan PaymentScreen, jadi cukup
                          // satu pop untuk kembali ke halaman kasir.
                          Navigator.of(context).pop();
                        },
                        child: const Text("Selesai",
                            style: TextStyle(fontSize: 16)),
                      ),
                    ),
                  ],
                ),
              )),
        ),
      ),
    );
  }

  Widget _row(String a, String b) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(a, style: const TextStyle(color: Colors.black54)),
            Text(b, style: const TextStyle(fontWeight: FontWeight.bold)),
          ],
        ),
      );
}
