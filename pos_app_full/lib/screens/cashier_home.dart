import 'package:flutter/material.dart';
import '../services/api.dart';
import '../theme.dart';
import 'customers.dart';
import 'login_screen.dart';
import 'orders.dart';

class CashierHome extends StatefulWidget {
  final String name;
  final String? branchName; // cabang tempat kasir bertugas
  const CashierHome({super.key, required this.name, this.branchName});
  @override
  State<CashierHome> createState() => _CashierHomeState();
}

/// Satu baris keranjang yang dikirim ke halaman pembayaran.
class CartLine {
  final int menuId;
  final String name;
  final num price;
  final int qty;
  const CartLine(this.menuId, this.name, this.price, this.qty);
  num get subtotal => price * qty;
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
      if (!mounted) return;
      setState(() {
        _menu = m;
        _loading = false;
        _error = null;
        // buang item keranjang yang menunya sudah tidak ada
        _cart.removeWhere((id, _) => !m.any((x) => x["id"] == id));
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e.toString().replaceAll("Exception: ", "");
        _loading = false;
      });
    }
  }

  /// Porsi yang masih bisa dibuat dari stok (null = menu tanpa resep).
  int? _portions(Map item) =>
      item["portions"] == null ? null : (item["portions"] as num).toInt();

  bool _available(Map item) =>
      item["is_available"] == 1 || item["is_available"] == true;

  List<CartLine> get _lines => [
        for (final item in _menu)
          if (_cart.containsKey(item["id"]))
            CartLine(item["id"], item["name"],
                num.parse(item["price"].toString()), _cart[item["id"]]!),
      ];

  num get _total => _lines.fold<num>(0, (a, l) => a + l.subtotal);

  int get _itemCount => _cart.values.fold(0, (a, b) => a + b);

  void _logout() {
    Api.logout();
    Navigator.pushReplacement(
        context, MaterialPageRoute(builder: (_) => const LoginScreen()));
  }

  Future<void> _checkout() async {
    final paid = await Navigator.push<bool>(
      context,
      MaterialPageRoute(builder: (_) => PaymentScreen(lines: _lines)),
    );
    // Keranjang dikosongkan hanya bila pembayaran berhasil
    if (paid == true && mounted) setState(() => _cart.clear());
    _load(); // stok/porsi berubah setelah transaksi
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
          IconButton(
            tooltip: "Riwayat transaksi",
            icon: const Icon(Icons.receipt_long),
            onPressed: () async {
              final changed = await Navigator.push<bool>(
                  context,
                  MaterialPageRoute(
                      builder: (_) => const OrderHistoryScreen()));
              if (changed == true) _load(); // pembatalan mengembalikan stok
            },
          ),
          IconButton(
            tooltip: "Pelanggan",
            icon: const Icon(Icons.people_alt_outlined),
            onPressed: () => Navigator.push(context,
                MaterialPageRoute(builder: (_) => const CustomersScreen())),
          ),
          IconButton(
              tooltip: "Keluar",
              onPressed: _logout,
              icon: const Icon(Icons.logout)),
        ],
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _error != null
              ? Center(child: Text("Error: $_error"))
              // Jumlah kolom menyesuaikan lebar layar: 2 di HP, lebih banyak
              // di tablet/laptop.
              : RefreshIndicator(
                  onRefresh: _load,
                  child: Bounded(
                      maxWidth: 1200,
                      child: GridView.builder(
                        padding: const EdgeInsets.all(12),
                        gridDelegate:
                            const SliverGridDelegateWithMaxCrossAxisExtent(
                          maxCrossAxisExtent: 230,
                          mainAxisExtent: 196,
                          crossAxisSpacing: 10,
                          mainAxisSpacing: 10,
                        ),
                        itemCount: _menu.length,
                        itemBuilder: (_, i) => _menuCard(_menu[i] as Map),
                      )),
                ),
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
                            TextButton(
                              onPressed: () => setState(() => _cart.clear()),
                              child: const Text("Kosongkan"),
                            ),
                            const SizedBox(width: 8),
                            ElevatedButton(
                              style: ElevatedButton.styleFrom(
                                  backgroundColor: AppColors.green,
                                  foregroundColor: Colors.white,
                                  padding: const EdgeInsets.symmetric(
                                      horizontal: 28, vertical: 14)),
                              onPressed: _checkout,
                              child: const Text("Bayar"),
                            ),
                          ],
                        ),
                      )))),
    );
  }

  Widget _menuCard(Map item) {
    final id = item["id"] as int;
    final qty = _cart[id] ?? 0;
    final portions = _portions(item);
    final soldOut = !_available(item) || (portions != null && portions <= 0);
    final canAdd = !soldOut && (portions == null || qty < portions);

    String? stockText;
    Color stockColor = Colors.orange.shade800;
    if (!_available(item)) {
      stockText = "Tidak tersedia";
      stockColor = Colors.red;
    } else if (portions != null && portions <= 0) {
      stockText = "Stok habis";
      stockColor = Colors.red;
    } else if (portions != null && portions <= 10) {
      stockText = "Sisa $portions porsi";
    }

    return Opacity(
      opacity: soldOut ? 0.55 : 1,
      child: Card(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Row(children: [
                const Icon(Icons.local_cafe,
                    size: 34, color: AppColors.blueBottom),
                const Spacer(),
                if (stockText != null)
                  Flexible(
                    child: Text(stockText,
                        textAlign: TextAlign.right,
                        style: TextStyle(
                            color: stockColor,
                            fontSize: 12,
                            fontWeight: FontWeight.w600)),
                  ),
              ]),
              Text(item["name"],
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontWeight: FontWeight.bold)),
              Text(rupiah(double.parse(item["price"].toString()))),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  IconButton(
                    tooltip: "Kurangi",
                    onPressed: qty > 0
                        ? () => setState(() {
                              if (_cart[id] == 1) {
                                _cart.remove(id);
                              } else {
                                _cart[id] = qty - 1;
                              }
                            })
                        : null,
                    icon: const Icon(Icons.remove_circle_outline),
                  ),
                  Text("$qty", style: const TextStyle(fontSize: 16)),
                  IconButton(
                    tooltip: "Tambah",
                    onPressed: canAdd
                        ? () => setState(() => _cart[id] = qty + 1)
                        : null,
                    icon: Icon(Icons.add_circle,
                        color: canAdd ? AppColors.green : Colors.grey),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// ============ Halaman Pembayaran ============
class PaymentScreen extends StatefulWidget {
  final List<CartLine> lines;
  const PaymentScreen({super.key, required this.lines});
  @override
  State<PaymentScreen> createState() => _PaymentScreenState();
}

class _PaymentScreenState extends State<PaymentScreen> {
  String _method = "cash";
  final _uang = TextEditingController();
  bool _loading = false;
  String? _error;
  Map<String, dynamic>? _customer; // null = pelanggan umum

  // Pesanan yang sudah dibuat tapi belum lunas (mis. uang kurang), dipakai
  // ulang saat mencoba lagi agar tidak ada pesanan ganda.
  int? _orderId;
  num? _orderTotal;
  int? _orderCustomerId;
  bool _paid = false;

  num get _subtotal => widget.lines.fold<num>(0, (a, l) => a + l.subtotal);
  num get _total => _orderTotal ?? _subtotal;

  @override
  void dispose() {
    // keluar tanpa membayar -> batalkan pesanan yang tertunda
    if (_orderId != null && !_paid) {
      Api.cancelOrder(_orderId!, "").catchError((_) {});
    }
    _uang.dispose();
    super.dispose();
  }

  num? _parseUang() =>
      num.tryParse(_uang.text.replaceAll(".", "").replaceAll(",", "").trim());

  Future<void> _process() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      num? amount;
      if (_method == "cash") {
        amount = _parseUang();
        if (amount == null) throw Exception("Masukkan jumlah uang diterima");
      }
      final cid = _customer?["id"] as int?;
      // pelanggan diganti setelah pesanan dibuat -> buat ulang pesanan
      if (_orderId != null && _orderCustomerId != cid) {
        await Api.cancelOrder(_orderId!, "").catchError((_) {});
        _orderId = null;
      }
      if (_orderId == null) {
        final order = await Api.createOrder([
          for (final l in widget.lines) {"menu_id": l.menuId, "qty": l.qty}
        ], customerId: cid);
        _orderId = order["order_id"] as int;
        _orderCustomerId = cid;
        setState(() => _orderTotal = num.parse(order["total"].toString()));
      }
      if (amount != null && amount < _total) {
        throw Exception("Uang kurang dari total ${rupiah(_total)}");
      }
      final pay =
          await Api.pay(_orderId!, _method, amountPaid: amount?.toDouble());
      _paid = true;
      if (!mounted) return;
      Navigator.pushReplacement(
        context,
        MaterialPageRoute(builder: (_) => SuccessScreen(payment: pay)),
        result: true, // beri tahu halaman kasir: pembayaran berhasil
      );
    } catch (e) {
      if (mounted) {
        setState(() => _error = e.toString().replaceAll("Exception: ", ""));
      }
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _chooseCustomer() async {
    final c = await pickCustomer(context);
    if (c != null) setState(() => _customer = c);
  }

  Widget _customerCard() {
    final c = _customer;
    return Card(
      child: ListTile(
        onTap: _chooseCustomer,
        leading: CircleAvatar(
          backgroundColor: c == null ? Colors.grey.shade300 : AppColors.green,
          foregroundColor: c == null ? Colors.black54 : Colors.white,
          child: Icon(c == null ? Icons.person_outline : Icons.person),
        ),
        title: Text(c == null ? "Pelanggan umum" : c["name"]),
        subtitle: Text(c == null
            ? "Ketuk untuk pilih / daftarkan member agar dapat poin"
            : "${c["phone"] ?? "-"} · ${c["loyalty_points"]} poin"),
        trailing: c == null
            ? const Icon(Icons.chevron_right)
            : IconButton(
                tooltip: "Hapus pelanggan",
                icon: const Icon(Icons.close),
                onPressed: () => setState(() => _customer = null),
              ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final quick =
        <num>{_total, 50000, 100000}.where((v) => v >= _total).toList()..sort();
    return Scaffold(
      appBar: AppBar(
        title: const Text("Pembayaran"),
        backgroundColor: AppColors.blueBottom,
        foregroundColor: Colors.white,
      ),
      body: Bounded(
          maxWidth: 520,
          child: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              // ---- ringkasan pesanan ----
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    children: [
                      for (final l in widget.lines)
                        Padding(
                          padding: const EdgeInsets.symmetric(vertical: 3),
                          child: Row(children: [
                            Expanded(child: Text("${l.qty} x ${l.name}")),
                            Text(rupiah(l.subtotal)),
                          ]),
                        ),
                      const Divider(height: 20),
                      Row(children: [
                        const Expanded(
                            child: Text("Total",
                                style: TextStyle(fontWeight: FontWeight.bold))),
                        Text(rupiah(_total),
                            style: const TextStyle(
                                fontSize: 20, fontWeight: FontWeight.bold)),
                      ]),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 4),
              _customerCard(),
              const SizedBox(height: 12),
              const Text("Metode pembayaran",
                  style: TextStyle(fontWeight: FontWeight.bold)),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final e in kMethodLabel.entries)
                    ChoiceChip(
                      label: Text(e.value),
                      selected: _method == e.key,
                      onSelected: (_) => setState(() => _method = e.key),
                    ),
                ],
              ),
              if (_method == "cash") ...[
                const SizedBox(height: 14),
                TextField(
                  controller: _uang,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(
                    labelText: "Uang diterima (Rp)",
                    border: OutlineInputBorder(),
                  ),
                  onChanged: (_) => setState(() {}),
                ),
                const SizedBox(height: 8),
                Wrap(spacing: 8, children: [
                  for (final v in quick)
                    ActionChip(
                      label: Text(v == _total ? "Uang pas" : rupiah(v)),
                      onPressed: () =>
                          setState(() => _uang.text = v.toInt().toString()),
                    ),
                ]),
                if ((_parseUang() ?? 0) >= _total) ...[
                  const SizedBox(height: 8),
                  Text("Kembalian: ${rupiah(_parseUang()! - _total)}",
                      style: const TextStyle(
                          color: AppColors.green, fontWeight: FontWeight.bold)),
                ],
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
    final customer = payment["customer"] as Map?;
    final lowStock = (payment["low_stock"] as List?) ?? [];

    return Scaffold(
      body: Container(
        constraints: const BoxConstraints.expand(), // latar penuh di layar besar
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
                            _row("Metode", methodLabel(payment["method"])),
                            const Divider(),
                            _row("Total", rupiah(total)),
                            _row("Uang", rupiah(paid)),
                            _row("Kembalian", rupiah(change)),
                            if (customer != null) ...[
                              const Divider(),
                              _row("Pelanggan", customer["name"]),
                              _row("Poin didapat", "+$points"),
                              _row("Total poin",
                                  "${customer["loyalty_points"]}"),
                            ],
                          ],
                        ),
                      ),
                    ),
                    if (lowStock.isNotEmpty)
                      Card(
                        color: Colors.orange.shade50,
                        child: ListTile(
                          leading: Icon(Icons.warning_amber,
                              color: Colors.orange.shade800),
                          title: const Text("Stok menipis"),
                          subtitle: Text(lowStock.join(", ")),
                        ),
                      ),
                    const SizedBox(height: 24),
                    SizedBox(
                      width: double.infinity,
                      height: 48,
                      child: OutlinedButton.icon(
                        style: OutlinedButton.styleFrom(
                            foregroundColor: Colors.white,
                            side: const BorderSide(color: Colors.white)),
                        onPressed: () =>
                            openOrderDetail(context, payment["order_id"]),
                        icon: const Icon(Icons.receipt_long),
                        label: const Text("Lihat Struk"),
                      ),
                    ),
                    const SizedBox(height: 12),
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
                        child: const Text("Transaksi Baru",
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
            const SizedBox(width: 12),
            Flexible(
                child: Text(b,
                    textAlign: TextAlign.right,
                    style: const TextStyle(fontWeight: FontWeight.bold))),
          ],
        ),
      );
}
