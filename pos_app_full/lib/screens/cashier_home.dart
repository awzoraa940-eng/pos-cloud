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

  String _query = "";
  String? _category; // null = semua kategori

  List<String> get _categories {
    final s = <String>{};
    for (final m in _menu) {
      final c = (m["category"] ?? "").toString().trim();
      if (c.isNotEmpty) s.add(c);
    }
    return s.toList()..sort();
  }

  List<dynamic> get _visibleMenu => _menu.where((m) {
        if (_category != null &&
            (m["category"] ?? "").toString() != _category) {
          return false;
        }
        if (_query.isEmpty) return true;
        return m["name"]
            .toString()
            .toLowerCase()
            .contains(_query.toLowerCase());
      }).toList();

  Future<void> _confirmLogout() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        icon: const Icon(Icons.logout_rounded),
        title: const Text("Keluar dari akun?"),
        content: Text(_itemCount > 0
            ? "Keranjang berisi $_itemCount item akan dikosongkan."
            : "Anda perlu login lagi untuk masuk."),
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
    if (ok == true && mounted) _logout();
  }

  @override
  Widget build(BuildContext context) {
    final cats = _categories;
    final visible = _visibleMenu;
    return Scaffold(
      appBar: AppBar(
        titleSpacing: 16,
        title: Row(children: [
          InitialAvatar(widget.name, radius: 18),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(widget.name,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                        fontSize: 16, fontWeight: FontWeight.w700)),
                Text(
                    widget.branchName == null
                        ? "Kasir"
                        : "Kasir · ${widget.branchName}",
                    overflow: TextOverflow.ellipsis,
                    style:
                        const TextStyle(fontSize: 12, color: Colors.white70)),
              ],
            ),
          ),
        ]),
        actions: [
          IconButton(
            tooltip: "Riwayat transaksi",
            icon: const Icon(Icons.receipt_long_rounded),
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
            icon: const Icon(Icons.people_alt_rounded),
            onPressed: () => Navigator.push(context,
                MaterialPageRoute(builder: (_) => const CustomersScreen())),
          ),
          IconButton(
              tooltip: "Keluar",
              onPressed: _confirmLogout,
              icon: const Icon(Icons.logout_rounded)),
          const SizedBox(width: 4),
        ],
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _error != null
              ? EmptyState(
                  icon: Icons.cloud_off_rounded,
                  title: "Gagal memuat menu",
                  subtitle: _error,
                  action: FilledButton.icon(
                      onPressed: () {
                        setState(() => _loading = true);
                        _load();
                      },
                      icon: const Icon(Icons.refresh),
                      label: const Text("Coba lagi")),
                )
              : Bounded(
                  maxWidth: 1200,
                  child: Column(children: [
                    // ---- pencarian & filter kategori ----
                    Padding(
                      padding: const EdgeInsets.fromLTRB(12, 12, 12, 4),
                      child: TextField(
                        onChanged: (v) => setState(() => _query = v.trim()),
                        decoration: const InputDecoration(
                          hintText: "Cari menu...",
                          prefixIcon: Icon(Icons.search_rounded),
                          fillColor: Colors.white,
                        ),
                      ),
                    ),
                    if (cats.length > 1)
                      SizedBox(
                        height: 48,
                        child: ListView(
                          scrollDirection: Axis.horizontal,
                          padding: const EdgeInsets.symmetric(
                              horizontal: 12, vertical: 6),
                          children: [
                            _catChip(null, "Semua"),
                            for (final c in cats) _catChip(c, c),
                          ],
                        ),
                      ),
                    Expanded(
                      // Jumlah kolom menyesuaikan lebar layar: 2 di HP, lebih
                      // banyak di tablet/laptop.
                      child: RefreshIndicator(
                        onRefresh: _load,
                        child: visible.isEmpty
                            ? ListView(children: const [
                                SizedBox(height: 60),
                                EmptyState(
                                    icon: Icons.search_off_rounded,
                                    title: "Menu tidak ditemukan",
                                    subtitle:
                                        "Coba kata kunci atau kategori lain."),
                              ])
                            : GridView.builder(
                                padding:
                                    const EdgeInsets.fromLTRB(12, 6, 12, 16),
                                gridDelegate:
                                    const SliverGridDelegateWithMaxCrossAxisExtent(
                                  maxCrossAxisExtent: 230,
                                  mainAxisExtent: 222,
                                  crossAxisSpacing: 10,
                                  mainAxisSpacing: 10,
                                ),
                                itemCount: visible.length,
                                itemBuilder: (_, i) =>
                                    _menuCard(visible[i] as Map),
                              ),
                      ),
                    ),
                  ]),
                ),
      bottomNavigationBar: AnimatedSwitcher(
        duration: const Duration(milliseconds: 220),
        transitionBuilder: (child, a) => SizeTransition(
            sizeFactor: a, alignment: Alignment.topCenter, child: child),
        child: _itemCount == 0 ? const SizedBox.shrink() : _cartBar(),
      ),
    );
  }

  Widget _catChip(String? value, String label) => Padding(
        padding: const EdgeInsets.only(right: 8),
        child: ChoiceChip(
          label: Text(label),
          selected: _category == value,
          showCheckmark: false,
          selectedColor: AppColors.blueBottom,
          backgroundColor: Colors.white,
          labelStyle: TextStyle(
              color: _category == value ? Colors.white : AppColors.text,
              fontWeight: FontWeight.w600),
          onSelected: (_) => setState(() => _category = value),
        ),
      );

  Widget _cartBar() => Container(
        decoration: BoxDecoration(
          color: Colors.white,
          boxShadow: [
            BoxShadow(
                color: Colors.black.withValues(alpha: 0.08),
                blurRadius: 16,
                offset: const Offset(0, -4)),
          ],
        ),
        child: SafeArea(
            child: Bounded(
                maxWidth: 1200,
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
                  child: Row(
                    children: [
                      Badge(
                        label: Text("$_itemCount"),
                        backgroundColor: AppColors.green,
                        child: Container(
                          padding: const EdgeInsets.all(10),
                          decoration: BoxDecoration(
                              color:
                                  AppColors.blueBottom.withValues(alpha: 0.08),
                              borderRadius: BorderRadius.circular(12)),
                          child: const Icon(Icons.shopping_basket_rounded,
                              color: AppColors.blueBottom),
                        ),
                      ),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text("$_itemCount item",
                                style: const TextStyle(
                                    color: AppColors.muted, fontSize: 12.5)),
                            FittedBox(
                              fit: BoxFit.scaleDown,
                              child: Text(rupiah(_total),
                                  style: const TextStyle(
                                      fontSize: 19,
                                      fontWeight: FontWeight.w800)),
                            ),
                          ],
                        ),
                      ),
                      IconButton(
                        tooltip: "Kosongkan keranjang",
                        onPressed: () => setState(() => _cart.clear()),
                        icon: const Icon(Icons.delete_outline_rounded,
                            color: AppColors.muted),
                      ),
                      const SizedBox(width: 4),
                      ElevatedButton.icon(
                        style: ElevatedButton.styleFrom(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 22, vertical: 14)),
                        onPressed: _checkout,
                        icon: const Icon(Icons.payments_rounded, size: 20),
                        label: const Text("Bayar"),
                      ),
                    ],
                  ),
                ))),
      );

  Widget _menuCard(Map item) {
    final id = item["id"] as int;
    final qty = _cart[id] ?? 0;
    final portions = _portions(item);
    final soldOut = !_available(item) || (portions != null && portions <= 0);
    final canAdd = !soldOut && (portions == null || qty < portions);
    final (icon, color) = categoryStyle(item["category"]);

    String? stockText;
    Color stockColor = AppColors.orange;
    if (!_available(item)) {
      stockText = "Tidak tersedia";
      stockColor = AppColors.red;
    } else if (portions != null && portions <= 0) {
      stockText = "Habis";
      stockColor = AppColors.red;
    } else if (portions != null && portions <= 10) {
      stockText = "Sisa $portions";
    }

    final selected = qty > 0;
    return Opacity(
      opacity: soldOut ? 0.5 : 1,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
              color: selected ? AppColors.green : AppColors.border,
              width: selected ? 2 : 1),
          boxShadow: selected
              ? [
                  BoxShadow(
                      color: AppColors.green.withValues(alpha: 0.18),
                      blurRadius: 12,
                      offset: const Offset(0, 4))
                ]
              : null,
        ),
        child: Material(
          type: MaterialType.transparency,
          child: InkWell(
            borderRadius: BorderRadius.circular(16),
            onTap: canAdd ? () => setState(() => _cart[id] = qty + 1) : null,
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Container(
                      width: 46,
                      height: 46,
                      decoration: BoxDecoration(
                          color: color.withValues(alpha: 0.12),
                          borderRadius: BorderRadius.circular(14)),
                      child: Icon(icon, color: color, size: 26),
                    ),
                    const SizedBox(width: 8),
                    if (stockText != null)
                      Expanded(
                        child: Align(
                          alignment: Alignment.topRight,
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 8, vertical: 3),
                            decoration: BoxDecoration(
                                color: stockColor.withValues(alpha: 0.12),
                                borderRadius: BorderRadius.circular(20)),
                            child: Text(stockText,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                    color: stockColor,
                                    fontSize: 11,
                                    fontWeight: FontWeight.w700)),
                          ),
                        ),
                      ),
                  ]),
                  const SizedBox(height: 10),
                  Text(item["name"],
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                          fontWeight: FontWeight.w700, fontSize: 14.5)),
                  if ((item["category"] ?? "").toString().isNotEmpty)
                    Text(item["category"].toString(),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                            color: AppColors.muted, fontSize: 12)),
                  const SizedBox(height: 4),
                  Text(rupiah(double.parse(item["price"].toString())),
                      style: const TextStyle(
                          color: AppColors.blueBottom,
                          fontWeight: FontWeight.w800,
                          fontSize: 15)),
                  const Spacer(),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.end,
                    children: [
                      if (qty > 0) ...[
                        _qtyBtn(Icons.remove_rounded, "Kurangi", () {
                          setState(() {
                            if (_cart[id] == 1) {
                              _cart.remove(id);
                            } else {
                              _cart[id] = qty - 1;
                            }
                          });
                        }, filled: false),
                        Expanded(
                          child: Text("$qty",
                              textAlign: TextAlign.center,
                              style: const TextStyle(
                                  fontSize: 16, fontWeight: FontWeight.w800)),
                        ),
                      ],
                      _qtyBtn(
                          Icons.add_rounded,
                          "Tambah",
                          canAdd
                              ? () => setState(() => _cart[id] = qty + 1)
                              : null),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _qtyBtn(IconData icon, String tip, VoidCallback? onTap,
      {bool filled = true}) {
    final enabled = onTap != null;
    return Tooltip(
      message: tip,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(10),
        child: Container(
          width: 32,
          height: 32,
          decoration: BoxDecoration(
            color: filled
                ? (enabled ? AppColors.green : AppColors.border)
                : Colors.white,
            borderRadius: BorderRadius.circular(10),
            border: filled ? null : Border.all(color: AppColors.border),
          ),
          child: Icon(icon,
              size: 20, color: filled ? Colors.white : AppColors.text),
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
        leading: c == null
            ? const CircleAvatar(
                backgroundColor: AppColors.card,
                foregroundColor: AppColors.muted,
                child: Icon(Icons.person_add_alt_1_rounded),
              )
            : InitialAvatar(c["name"].toString()),
        title: Text(c == null ? "Pelanggan umum" : c["name"],
            style: const TextStyle(fontWeight: FontWeight.w600)),
        subtitle: Text(c == null
            ? "Ketuk untuk pilih / daftarkan member agar dapat poin"
            : "${c["phone"] ?? "-"} · ${c["loyalty_points"]} poin"),
        trailing: c == null
            ? const Icon(Icons.chevron_right_rounded)
            : IconButton(
                tooltip: "Hapus pelanggan",
                icon: const Icon(Icons.close_rounded),
                onPressed: () => setState(() => _customer = null),
              ),
      ),
    );
  }

  static const _methodIcons = {
    "cash": Icons.payments_rounded,
    "qris": Icons.qr_code_2_rounded,
    "debit_kredit": Icons.credit_card_rounded,
    "transfer_bank": Icons.account_balance_rounded,
  };

  Widget _methodTile(String key, String label, {required bool compact}) {
    final sel = _method == key;
    final icon = Icon(_methodIcons[key] ?? Icons.payment_rounded,
        color: sel ? AppColors.blueBottom : AppColors.muted);
    final text = Text(label,
        textAlign: compact ? TextAlign.start : TextAlign.center,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: TextStyle(
            fontSize: 13,
            fontWeight: sel ? FontWeight.w700 : FontWeight.w500,
            color: sel ? AppColors.blueBottom : AppColors.text));
    return InkWell(
      borderRadius: BorderRadius.circular(14),
      onTap: () => setState(() => _method = key),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 160),
        padding: const EdgeInsets.symmetric(horizontal: 12),
        decoration: BoxDecoration(
          color:
              sel ? AppColors.blueBottom.withValues(alpha: 0.06) : Colors.white,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
              color: sel ? AppColors.blueBottom : AppColors.border,
              width: sel ? 2 : 1),
        ),
        child: compact
            ? Row(children: [
                icon,
                const SizedBox(width: 10),
                Expanded(child: text),
              ])
            : Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                icon,
                const SizedBox(height: 6),
                text,
              ]),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final quick = <num>{_total, 20000, 50000, 100000}
        .where((v) => v >= _total)
        .toList()
      ..sort();
    final uang = _parseUang() ?? 0;
    return Scaffold(
      appBar: AppBar(title: const Text("Pembayaran")),
      body: Bounded(
          maxWidth: 560,
          child: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              // ---- ringkasan pesanan ----
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(18),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Row(children: [
                        Icon(Icons.receipt_long_rounded,
                            color: AppColors.blueMid, size: 20),
                        SizedBox(width: 8),
                        Text("Ringkasan pesanan",
                            style: TextStyle(fontWeight: FontWeight.w700)),
                      ]),
                      const SizedBox(height: 12),
                      for (final l in widget.lines)
                        Padding(
                          padding: const EdgeInsets.symmetric(vertical: 5),
                          child: Row(children: [
                            Container(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 7, vertical: 2),
                              decoration: BoxDecoration(
                                  color: AppColors.card,
                                  borderRadius: BorderRadius.circular(6)),
                              child: Text("${l.qty}x",
                                  style: const TextStyle(
                                      fontWeight: FontWeight.w700,
                                      fontSize: 12.5)),
                            ),
                            const SizedBox(width: 10),
                            Expanded(child: Text(l.name)),
                            Text(rupiah(l.subtotal),
                                style: const TextStyle(
                                    fontWeight: FontWeight.w600)),
                          ]),
                        ),
                      const Padding(
                        padding: EdgeInsets.symmetric(vertical: 12),
                        child: Divider(),
                      ),
                      Row(children: [
                        const Expanded(
                            child: Text("Total bayar",
                                style: TextStyle(
                                    fontWeight: FontWeight.w600,
                                    color: AppColors.muted))),
                        Text(rupiah(_total),
                            style: const TextStyle(
                                fontSize: 24,
                                fontWeight: FontWeight.w800,
                                color: AppColors.blueBottom)),
                      ]),
                    ],
                  ),
                ),
              ),
              const SectionTitle("Pelanggan"),
              _customerCard(),
              const SectionTitle("Metode pembayaran"),
              LayoutBuilder(builder: (context, c) {
                final compact = c.maxWidth < 460;
                return GridView.count(
                  crossAxisCount: compact ? 2 : 4,
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  crossAxisSpacing: 8,
                  mainAxisSpacing: 8,
                  childAspectRatio: compact ? 3.0 : 1.25,
                  children: [
                    for (final e in kMethodLabel.entries)
                      _methodTile(e.key, e.value, compact: compact),
                  ],
                );
              }),
              if (_method == "cash") ...[
                const SizedBox(height: 16),
                TextField(
                  controller: _uang,
                  keyboardType: TextInputType.number,
                  style: const TextStyle(
                      fontSize: 18, fontWeight: FontWeight.w700),
                  decoration: const InputDecoration(
                    labelText: "Uang diterima",
                    prefixText: "Rp  ",
                    prefixIcon: Icon(Icons.payments_outlined),
                  ),
                  onChanged: (_) => setState(() {}),
                ),
                const SizedBox(height: 10),
                Wrap(spacing: 8, runSpacing: 8, children: [
                  for (final v in quick)
                    ActionChip(
                      avatar: v == _total
                          ? const Icon(Icons.check_rounded, size: 18)
                          : null,
                      label: Text(v == _total ? "Uang pas" : rupiah(v)),
                      onPressed: () =>
                          setState(() => _uang.text = v.toInt().toString()),
                    ),
                ]),
                if (uang >= _total) ...[
                  const SizedBox(height: 12),
                  Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                        color: AppColors.greenSoft,
                        borderRadius: BorderRadius.circular(12)),
                    child: Row(children: [
                      const Icon(Icons.change_circle_outlined,
                          color: AppColors.green),
                      const SizedBox(width: 10),
                      const Expanded(
                          child: Text("Kembalian",
                              style: TextStyle(fontWeight: FontWeight.w600))),
                      Text(rupiah(uang - _total),
                          style: const TextStyle(
                              color: AppColors.green,
                              fontSize: 18,
                              fontWeight: FontWeight.w800)),
                    ]),
                  ),
                ],
              ],
              if (_error != null) ...[
                const SizedBox(height: 12),
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: AppColors.red.withValues(alpha: 0.08),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Row(children: [
                    const Icon(Icons.error_outline,
                        color: AppColors.red, size: 20),
                    const SizedBox(width: 8),
                    Expanded(
                        child: Text(_error!,
                            style: const TextStyle(color: AppColors.red))),
                  ]),
                ),
              ],
              const SizedBox(height: 24),
              SizedBox(
                height: 54,
                child: ElevatedButton.icon(
                  onPressed: _loading ? null : _process,
                  icon: _loading
                      ? const SizedBox(
                          width: 20,
                          height: 20,
                          child: CircularProgressIndicator(
                              color: Colors.white, strokeWidth: 2.4))
                      : const Icon(Icons.check_circle_rounded),
                  label: Text(_loading ? "Memproses..." : "Konfirmasi & Bayar",
                      style: const TextStyle(fontSize: 16)),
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
        constraints:
            const BoxConstraints.expand(), // latar penuh di layar besar
        decoration: const BoxDecoration(gradient: kBlueGradient),
        child: SafeArea(
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(24),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 480),
                child: Column(
                  children: [
                    // ikon centang dengan animasi muncul
                    TweenAnimationBuilder<double>(
                      tween: Tween(begin: 0, end: 1),
                      duration: const Duration(milliseconds: 550),
                      curve: Curves.elasticOut,
                      builder: (_, v, child) =>
                          Transform.scale(scale: v, child: child),
                      child: Container(
                        padding: const EdgeInsets.all(14),
                        decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: Colors.white.withValues(alpha: 0.18)),
                        child: const CircleAvatar(
                          radius: 38,
                          backgroundColor: Colors.white,
                          child: Icon(Icons.check_rounded,
                              color: AppColors.green, size: 52),
                        ),
                      ),
                    ),
                    const SizedBox(height: 16),
                    const Text("Pembayaran Berhasil",
                        style: TextStyle(
                            color: Colors.white,
                            fontSize: 24,
                            fontWeight: FontWeight.w800)),
                    const SizedBox(height: 4),
                    Text(
                        "Order #${payment["order_id"]} · ${fmtDateTime(DateTime.now())}",
                        style: const TextStyle(color: Colors.white70)),
                    const SizedBox(height: 22),
                    Container(
                      padding: const EdgeInsets.all(20),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(20),
                        boxShadow: [
                          BoxShadow(
                              color: Colors.black.withValues(alpha: 0.15),
                              blurRadius: 24,
                              offset: const Offset(0, 10)),
                        ],
                      ),
                      child: Column(
                        children: [
                          const Text("Total dibayar",
                              style: TextStyle(color: AppColors.muted)),
                          const SizedBox(height: 4),
                          Text(rupiah(total),
                              style: const TextStyle(
                                  fontSize: 30,
                                  fontWeight: FontWeight.w800,
                                  color: AppColors.blueBottom)),
                          const SizedBox(height: 16),
                          const Divider(),
                          const SizedBox(height: 8),
                          _row("Metode", methodLabel(payment["method"])),
                          _row("Uang diterima", rupiah(paid)),
                          _row("Kembalian", rupiah(change),
                              color: AppColors.green),
                          if (customer != null) ...[
                            const SizedBox(height: 8),
                            const Divider(),
                            const SizedBox(height: 8),
                            _row("Pelanggan", customer["name"]),
                            _row("Poin didapat", "+$points",
                                color: AppColors.green),
                            _row("Total poin", "${customer["loyalty_points"]}"),
                          ],
                        ],
                      ),
                    ),
                    if (lowStock.isNotEmpty) ...[
                      const SizedBox(height: 12),
                      Container(
                        padding: const EdgeInsets.all(14),
                        decoration: BoxDecoration(
                            color: const Color(0xFFFFF4E6),
                            borderRadius: BorderRadius.circular(14)),
                        child: Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Icon(Icons.warning_amber_rounded,
                                  color: AppColors.orange),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    const Text("Stok bahan menipis",
                                        style: TextStyle(
                                            fontWeight: FontWeight.w700)),
                                    const SizedBox(height: 2),
                                    Text(lowStock.join(", "),
                                        style: const TextStyle(
                                            color: AppColors.muted)),
                                  ],
                                ),
                              ),
                            ]),
                      ),
                    ],
                    const SizedBox(height: 24),
                    Row(children: [
                      Expanded(
                        child: SizedBox(
                          height: 52,
                          child: OutlinedButton.icon(
                            style: OutlinedButton.styleFrom(
                                foregroundColor: Colors.white,
                                side: const BorderSide(color: Colors.white70)),
                            onPressed: () =>
                                openOrderDetail(context, payment["order_id"]),
                            icon: const Icon(Icons.receipt_long_rounded),
                            label: const Text("Lihat Struk"),
                          ),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: SizedBox(
                          height: 52,
                          child: ElevatedButton.icon(
                            // SuccessScreen menggantikan PaymentScreen, jadi
                            // cukup satu pop untuk kembali ke halaman kasir.
                            onPressed: () => Navigator.of(context).pop(),
                            icon: const Icon(Icons.add_shopping_cart_rounded),
                            label: const Text("Transaksi Baru"),
                          ),
                        ),
                      ),
                    ]),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _row(String a, String b, {Color? color}) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 5),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(a, style: const TextStyle(color: AppColors.muted)),
            const SizedBox(width: 12),
            Flexible(
                child: Text(b,
                    textAlign: TextAlign.right,
                    style:
                        TextStyle(fontWeight: FontWeight.w700, color: color))),
          ],
        ),
      );
}
