import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../services/api.dart';
import '../theme.dart';

/// Multi-cabang: pemilik memantau seluruh cabang & akun kasir tiap cabang.
///
/// Pemilik ──< Cabang ──< Kasir
/// Setiap transaksi kasir otomatis tercatat ke cabangnya.

String errText(Object e) => e.toString().replaceAll("Exception: ", "");

String _time(dynamic v) {
  if (v == null) return "-";
  final s = v.toString();
  // format dari server: "Fri, 28 Nov 2026 14:05:00 GMT" atau ISO
  final m = RegExp(r"(\d{2}):(\d{2})").firstMatch(s);
  return m == null ? s : "${m.group(1)}:${m.group(2)}";
}

void showSnack(BuildContext context, String msg, {bool error = false}) {
  ScaffoldMessenger.of(context).showSnackBar(SnackBar(
    content: Text(msg),
    backgroundColor: error ? Colors.red : null,
  ));
}

/// Dialog form sederhana. Mengembalikan nilai tiap field, atau null bila batal.
Future<Map<String, String>?> formDialog(
  BuildContext context, {
  required String title,
  required List<(String key, String label, bool obscure, String initial)>
      fields,
  String submit = "Simpan",
}) {
  final ctrls = {
    for (final f in fields) f.$1: TextEditingController(text: f.$4)
  };
  return showDialog<Map<String, String>>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: Text(title),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (final f in fields)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: TextField(
                  controller: ctrls[f.$1],
                  obscureText: f.$3,
                  decoration: InputDecoration(labelText: f.$2),
                ),
              ),
          ],
        ),
      ),
      actions: [
        TextButton(
            onPressed: () => Navigator.pop(ctx), child: const Text("Batal")),
        FilledButton(
          onPressed: () => Navigator.pop(
              ctx, {for (final e in ctrls.entries) e.key: e.value.text.trim()}),
          child: Text(submit),
        ),
      ],
    ),
  );
}

// =====================================================================
// Tab daftar cabang
// =====================================================================
class BranchesTab extends StatefulWidget {
  const BranchesTab({super.key});
  @override
  State<BranchesTab> createState() => _BranchesTabState();
}

class _BranchesTabState extends State<BranchesTab> {
  Map<String, dynamic>? _data;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final d = await Api.branchReport();
      if (mounted) {
        setState(() {
          _data = d;
          _error = null;
        });
      }
    } catch (e) {
      if (mounted) setState(() => _error = errText(e));
    }
  }

  Future<void> _addBranch() async {
    final v = await formDialog(context, title: "Tambah Cabang", fields: [
      ("name", "Nama cabang", false, ""),
      ("address", "Alamat", false, ""),
      ("phone", "No. telepon", false, ""),
    ]);
    if (v == null || !mounted) return;
    if (v["name"]!.isEmpty) {
      return showSnack(context, "Nama cabang wajib diisi", error: true);
    }

    // Menu & stok cabang baru: salin dari cabang sejenis, atau mulai kosong
    // (untuk usaha yang berbeda jenis). -1 = mulai kosong, null = batal.
    final existing = (_data?["branches"] as List?) ?? [];
    int? copyFrom = -1;
    if (existing.isNotEmpty) {
      copyFrom = await showDialog<int>(
        context: context,
        builder: (ctx) => SimpleDialog(
          title: const Text("Menu & stok cabang baru"),
          children: [
            SimpleDialogOption(
              onPressed: () => Navigator.pop(ctx, -1),
              child: const ListTile(
                leading: Icon(Icons.add_box_outlined),
                title: Text("Mulai kosong"),
                subtitle: Text("Untuk usaha yang berbeda jenis"),
              ),
            ),
            const Divider(),
            for (final b in existing)
              SimpleDialogOption(
                onPressed: () => Navigator.pop(ctx, b["id"] as int),
                child: ListTile(
                  leading: const Icon(Icons.copy),
                  title: Text("Salin dari ${b["name"]}"),
                  subtitle: const Text("Untuk cabang usaha yang sejenis"),
                ),
              ),
          ],
        ),
      );
      if (copyFrom == null || !mounted) return;
    }
    try {
      await Api.createBranch(v["name"]!,
          address: v["address"]!.isEmpty ? null : v["address"],
          phone: v["phone"]!.isEmpty ? null : v["phone"],
          copyFromBranchId: copyFrom == -1 ? null : copyFrom);
      if (mounted) {
        showSnack(
            context,
            copyFrom == -1
                ? "Cabang ditambahkan. Isi menunya di tab Menu."
                : "Cabang ditambahkan beserta salinan menu & stok");
      }
      _load();
    } catch (e) {
      if (mounted) showSnack(context, errText(e), error: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_error != null) {
      return Center(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Text("Error: $_error"),
          TextButton(onPressed: _load, child: const Text("Coba lagi")),
        ]),
      );
    }
    if (_data == null) return const Center(child: CircularProgressIndicator());
    final branches = (_data!["branches"] as List?) ?? [];

    return Scaffold(
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _addBranch,
        backgroundColor: AppColors.green,
        foregroundColor: Colors.white,
        icon: const Icon(Icons.add_business),
        label: const Text("Tambah Cabang"),
      ),
      body: RefreshIndicator(
        onRefresh: _load,
        child: Bounded(
            child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 88),
          children: [
            Card(
              color: AppColors.blueBottom,
              child: Padding(
                padding: const EdgeInsets.all(20),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text("Pendapatan Hari Ini - ${branches.length} Cabang",
                        style: const TextStyle(color: Colors.white70)),
                    const SizedBox(height: 6),
                    Text(rupiah(num.parse(_data!["total_revenue"].toString())),
                        style: const TextStyle(
                            color: Colors.white,
                            fontSize: 28,
                            fontWeight: FontWeight.bold)),
                    Text("${_data!["total_orders"]} transaksi",
                        style: const TextStyle(color: Colors.white70)),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 12),
            if (branches.isEmpty)
              const Padding(
                padding: EdgeInsets.all(24),
                child: Text("Belum ada cabang. Tekan \"Tambah Cabang\".",
                    textAlign: TextAlign.center),
              ),
            ...branches.map((b) => Card(
                  child: ListTile(
                    leading: const CircleAvatar(
                      backgroundColor: AppColors.blueBottom,
                      foregroundColor: Colors.white,
                      child: Icon(Icons.storefront),
                    ),
                    title: Text(b["name"],
                        style: const TextStyle(fontWeight: FontWeight.bold)),
                    subtitle: Text.rich(TextSpan(children: [
                      TextSpan(
                          text:
                              "${b["num_orders"]} transaksi · ${b["active_cashiers"]} kasir aktif"
                              "${b["last_transaction"] != null ? " · terakhir ${_time(b["last_transaction"])}" : ""}"),
                      if ((b["pending_cashiers"] ?? 0) > 0)
                        TextSpan(
                            text:
                                "\n${b["pending_cashiers"]} kasir menunggu persetujuan",
                            style: const TextStyle(
                                color: Colors.orange,
                                fontWeight: FontWeight.bold)),
                    ])),
                    trailing: Text(rupiah(num.parse(b["revenue"].toString())),
                        style: const TextStyle(
                            fontWeight: FontWeight.bold,
                            color: AppColors.blueBottom)),
                    onTap: () async {
                      await Navigator.push(
                          context,
                          MaterialPageRoute(
                              builder: (_) => BranchDetailScreen(
                                  branchId: b["id"], name: b["name"])));
                      _load();
                    },
                  ),
                )),
          ],
        )),
      ),
    );
  }
}

// =====================================================================
// Detail cabang: ringkasan, akun kasir, dan transaksi hari ini
// =====================================================================
class BranchDetailScreen extends StatefulWidget {
  final int branchId;
  final String name;
  const BranchDetailScreen(
      {super.key, required this.branchId, required this.name});
  @override
  State<BranchDetailScreen> createState() => _BranchDetailScreenState();
}

class _BranchDetailScreenState extends State<BranchDetailScreen> {
  late String _name = widget.name;
  String? _joinCode; // kode cabang untuk pendaftaran kasir
  Map<String, dynamic>? _report;
  List<dynamic> _cashiers = [];
  List<dynamic> _orders = [];
  int? _filterCashier; // filter transaksi per kasir
  String? _error;
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final res = await Future.wait([
        Api.dailyReport(branchId: widget.branchId),
        Api.getCashiers(widget.branchId),
        Api.getOrders(branchId: widget.branchId, userId: _filterCashier),
        Api.getBranch(widget.branchId),
      ]);
      if (!mounted) return;
      setState(() {
        _report = res[0] as Map<String, dynamic>;
        _cashiers = res[1] as List;
        _orders = res[2] as List;
        _joinCode = (res[3] as Map)["join_code"];
        _error = null;
        _loading = false;
      });
    } catch (e) {
      if (mounted) {
        setState(() {
          _error = errText(e);
          _loading = false;
        });
      }
    }
  }

  Future<void> _run(Future<void> Function() action, String ok) async {
    try {
      await action();
      if (mounted) showSnack(context, ok);
      _load();
    } catch (e) {
      if (mounted) showSnack(context, errText(e), error: true);
    }
  }

  Future<void> _addCashier() async {
    final v = await formDialog(context,
        title: "Akun Kasir Baru - $_name",
        submit: "Buat Akun",
        fields: [
          ("name", "Nama kasir", false, ""),
          ("email", "Email (untuk login)", false, ""),
          ("password", "Password (min. 6 karakter)", true, ""),
        ]);
    if (v == null) return;
    await _run(
        () => Api.createCashier(
            widget.branchId, v["name"]!, v["email"]!, v["password"]!),
        "Akun kasir dibuat. Kasir bisa login dengan ${v["email"]}");
  }

  Future<void> _resetPassword(Map k) async {
    final v = await formDialog(context,
        title: "Reset Password - ${k["name"]}",
        fields: [("password", "Password baru (min. 6 karakter)", true, "")]);
    if (v == null) return;
    await _run(
        () => Api.updateCashier(
            widget.branchId, k["id"], {"password": v["password"]}),
        "Password diperbarui");
  }

  Future<void> _moveCashier(Map k) async {
    final branches = await Api.getBranches();
    if (!mounted) return;
    final target = await showDialog<int>(
      context: context,
      builder: (ctx) => SimpleDialog(
        title: Text("Pindahkan ${k["name"]} ke"),
        children: [
          for (final b in branches.where((b) => b["id"] != widget.branchId))
            SimpleDialogOption(
              onPressed: () => Navigator.pop(ctx, b["id"] as int),
              child: Text(b["name"]),
            ),
        ],
      ),
    );
    if (target == null) return;
    await _run(
        () =>
            Api.updateCashier(widget.branchId, k["id"], {"branch_id": target}),
        "Kasir dipindahkan");
  }

  Future<void> _regenerateCode() async {
    final yes = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text("Ganti kode cabang?"),
        content: const Text("Kode lama langsung tidak bisa dipakai untuk "
            "mendaftar. Kasir yang sudah terdaftar tidak terpengaruh."),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text("Batal")),
          FilledButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text("Ganti")),
        ],
      ),
    );
    if (yes != true) return;
    await _run(() async {
      final c = await Api.regenerateJoinCode(widget.branchId);
      if (mounted) setState(() => _joinCode = c);
    }, "Kode cabang diganti");
  }

  Future<void> _rejectCashier(Map k) async {
    final yes = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text("Tolak pendaftaran?"),
        content: Text("Pendaftaran ${k["name"]} (${k["email"]}) akan dihapus."),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text("Batal")),
          FilledButton(
              style: FilledButton.styleFrom(backgroundColor: Colors.red),
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text("Tolak")),
        ],
      ),
    );
    if (yes != true) return;
    await _run(() => Api.rejectCashier(widget.branchId, k["id"]),
        "Pendaftaran ditolak");
  }

  Widget _joinCodeCard() {
    return Card(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 12, 8, 12),
        child: Row(
          children: [
            const Icon(Icons.vpn_key, color: AppColors.blueBottom),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text("Kode cabang untuk kasir baru",
                      style: TextStyle(fontSize: 12, color: Colors.black54)),
                  SelectableText(_joinCode ?? "-",
                      style: const TextStyle(
                          fontSize: 22,
                          fontWeight: FontWeight.bold,
                          letterSpacing: 2)),
                ],
              ),
            ),
            IconButton(
              tooltip: "Salin kode",
              icon: const Icon(Icons.copy),
              onPressed: _joinCode == null
                  ? null
                  : () {
                      Clipboard.setData(ClipboardData(text: _joinCode!));
                      showSnack(context,
                          "Kode disalin. Bagikan ke kasir, lalu setujui pendaftarannya di sini.");
                    },
            ),
            IconButton(
              tooltip: "Ganti kode",
              icon: const Icon(Icons.refresh),
              onPressed: _regenerateCode,
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _editBranch() async {
    final v = await formDialog(context,
        title: "Ubah Cabang", fields: [("name", "Nama cabang", false, _name)]);
    if (v == null || v["name"]!.isEmpty) return;
    await _run(() => Api.updateBranch(widget.branchId, {"name": v["name"]}),
        "Cabang diperbarui");
    if (mounted) setState(() => _name = v["name"]!);
  }

  Future<void> _deleteBranch() async {
    final yes = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text("Hapus cabang?"),
        content: Text("Cabang \"$_name\" akan dihapus. Cabang yang sudah "
            "punya transaksi atau kasir tidak bisa dihapus."),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text("Batal")),
          FilledButton(
              style: FilledButton.styleFrom(backgroundColor: Colors.red),
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text("Hapus")),
        ],
      ),
    );
    if (yes != true) return;
    try {
      await Api.deleteBranch(widget.branchId);
      if (mounted) Navigator.pop(context);
    } catch (e) {
      if (mounted) showSnack(context, errText(e), error: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(_name, overflow: TextOverflow.ellipsis),
        backgroundColor: AppColors.blueBottom,
        foregroundColor: Colors.white,
        actions: [
          PopupMenuButton<String>(
            onSelected: (v) => v == "edit" ? _editBranch() : _deleteBranch(),
            itemBuilder: (_) => const [
              PopupMenuItem(value: "edit", child: Text("Ubah nama cabang")),
              PopupMenuItem(value: "delete", child: Text("Hapus cabang")),
            ],
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _addCashier,
        backgroundColor: AppColors.green,
        foregroundColor: Colors.white,
        icon: const Icon(Icons.person_add),
        label: const Text("Tambah Kasir"),
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _error != null
              ? Center(child: Text("Error: $_error"))
              : RefreshIndicator(onRefresh: _load, child: _body()),
    );
  }

  Widget _body() {
    final revenue = num.parse(_report!["revenue"].toString());
    final products = (_report!["products_sold"] as List?) ?? [];
    return Bounded(
        child: ListView(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 88),
      children: [
        // ---------- Ringkasan cabang ----------
        Card(
          color: AppColors.blueBottom,
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text("Pendapatan Hari Ini",
                    style: TextStyle(color: Colors.white70)),
                const SizedBox(height: 6),
                Text(rupiah(revenue),
                    style: const TextStyle(
                        color: Colors.white,
                        fontSize: 28,
                        fontWeight: FontWeight.bold)),
                Text("${_report!["num_orders"]} transaksi",
                    style: const TextStyle(color: Colors.white70)),
                if (products.isNotEmpty) ...[
                  const SizedBox(height: 8),
                  Text(
                      "Terlaris: ${products.first["name"]} (x${products.first["qty"]})",
                      style: const TextStyle(color: Colors.white)),
                ],
              ],
            ),
          ),
        ),
        const SizedBox(height: 16),

        // ---------- Akun kasir ----------
        _joinCodeCard(),
        const SizedBox(height: 12),
        Text("Akun Kasir (${_cashiers.length})",
            style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
        const SizedBox(height: 8),
        if (_cashiers.isEmpty)
          const Padding(
            padding: EdgeInsets.all(12),
            child: Text("Belum ada kasir. Tekan \"Tambah Kasir\", atau "
                "bagikan kode cabang di atas ke kasir."),
          ),
        ..._cashiers.map((k) {
          final active = k["is_active"] == 1 || k["is_active"] == true;
          final pending = k["is_pending"] == 1 || k["is_pending"] == true;
          if (pending) {
            return Card(
              color: Colors.orange.shade50,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(0, 4, 8, 8),
                child: Column(
                  children: [
                    ListTile(
                      leading: const CircleAvatar(
                        backgroundColor: Colors.orange,
                        foregroundColor: Colors.white,
                        child: Icon(Icons.hourglass_top),
                      ),
                      title: Text(k["name"]),
                      subtitle: Text("${k["email"]}\n"
                          "Mendaftar dengan kode cabang · menunggu persetujuan"),
                      isThreeLine: true,
                    ),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.end,
                      children: [
                        TextButton(
                          onPressed: () => _rejectCashier(k),
                          style:
                              TextButton.styleFrom(foregroundColor: Colors.red),
                          child: const Text("Tolak"),
                        ),
                        const SizedBox(width: 8),
                        FilledButton.icon(
                          onPressed: () => _run(
                              () =>
                                  Api.approveCashier(widget.branchId, k["id"]),
                              "${k["name"]} disetujui dan sudah bisa login"),
                          style: FilledButton.styleFrom(
                              backgroundColor: AppColors.green),
                          icon: const Icon(Icons.check),
                          label: const Text("Setujui"),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            );
          }
          return Card(
            child: ListTile(
              leading: CircleAvatar(
                backgroundColor: active ? AppColors.green : Colors.grey,
                foregroundColor: Colors.white,
                child: const Icon(Icons.person),
              ),
              title: Text(k["name"],
                  style: TextStyle(
                      decoration: active ? null : TextDecoration.lineThrough)),
              subtitle: Text("${k["email"]}\n"
                  "Hari ini: ${rupiah(num.parse(k["revenue"].toString()))} · "
                  "${k["num_orders"]} trx"
                  "${active ? "" : " · NONAKTIF"}"),
              isThreeLine: true,
              trailing: PopupMenuButton<String>(
                onSelected: (v) {
                  switch (v) {
                    case "toggle":
                      _run(
                          () => Api.updateCashier(widget.branchId, k["id"],
                              {"is_active": active ? 0 : 1}),
                          active ? "Kasir dinonaktifkan" : "Kasir diaktifkan");
                    case "password":
                      _resetPassword(k);
                    case "move":
                      _moveCashier(k);
                    case "filter":
                      setState(() => _filterCashier = k["id"]);
                      _load();
                  }
                },
                itemBuilder: (_) => [
                  const PopupMenuItem(
                      value: "filter", child: Text("Lihat transaksinya")),
                  PopupMenuItem(
                      value: "toggle",
                      child:
                          Text(active ? "Nonaktifkan akun" : "Aktifkan akun")),
                  const PopupMenuItem(
                      value: "password", child: Text("Reset password")),
                  const PopupMenuItem(
                      value: "move", child: Text("Pindah cabang")),
                ],
              ),
            ),
          );
        }),
        const SizedBox(height: 16),

        // ---------- Transaksi hari ini ----------
        Row(
          children: [
            const Expanded(
              child: Text("Transaksi Hari Ini",
                  style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
            ),
            if (_filterCashier != null)
              InputChip(
                label: Text(_cashiers
                        .where((k) => k["id"] == _filterCashier)
                        .map((k) => k["name"].toString())
                        .firstOrNull ??
                    "Kasir"),
                onDeleted: () {
                  setState(() => _filterCashier = null);
                  _load();
                },
              ),
          ],
        ),
        const SizedBox(height: 8),
        if (_orders.isEmpty)
          const Padding(
            padding: EdgeInsets.all(12),
            child: Text("Belum ada transaksi hari ini."),
          ),
        ..._orders.map((o) {
          final status = o["status"];
          final color = status == "paid"
              ? AppColors.green
              : status == "cancelled"
                  ? Colors.red
                  : Colors.orange;
          return Card(
            child: ListTile(
              dense: true,
              leading: Icon(Icons.receipt_long, color: color),
              title: Text("#${o["id"]} · ${o["cashier_name"] ?? "-"}"),
              subtitle: Text("${_time(o["order_time"])} · "
                  "${o["payment_method"] ?? status}"),
              trailing: Text(rupiah(num.parse(o["total"].toString())),
                  style: const TextStyle(fontWeight: FontWeight.bold)),
            ),
          );
        }),
      ],
    ));
  }
}
