import 'package:flutter/material.dart';
import '../services/api.dart';
import '../theme.dart';
import 'branches.dart' show errText, showSnack, formDialog;

/// Menu & stok bahan baku PER CABANG (pemilik).
/// Tiap cabang/usaha punya daftar menu dan stoknya sendiri, sehingga usaha
/// yang berbeda jenis (mis. coffee shop & warung makan) tidak tercampur.

/// Angka dari input pengguna: "15.000" / "15000" / "2,5" -> num
num? _parseNum(String s, {bool integer = false}) {
  var t = s.trim().replaceAll(" ", "");
  if (t.isEmpty) return null;
  if (integer) {
    t = t.replaceAll(".", "").replaceAll(",", "");
    return int.tryParse(t);
  }
  return double.tryParse(t.replaceAll(",", "."));
}

String _fmtNum(dynamic v) {
  final n = num.tryParse(v.toString()) ?? 0;
  return n == n.toInt() ? n.toInt().toString() : n.toString();
}

/// Dropdown pemilihan cabang di bagian atas tab Menu/Stok.
class _BranchBar extends StatelessWidget {
  final List<dynamic> branches;
  final int? selected;
  final ValueChanged<int> onChanged;
  const _BranchBar(
      {required this.branches,
      required this.selected,
      required this.onChanged});

  @override
  Widget build(BuildContext context) {
    return Container(
      color: AppColors.card,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
      child: Row(
        children: [
          const Icon(Icons.storefront, color: AppColors.blueBottom),
          const SizedBox(width: 12),
          Expanded(
            child: DropdownButtonHideUnderline(
              child: DropdownButton<int>(
                isExpanded: true,
                value: selected,
                items: [
                  for (final b in branches)
                    DropdownMenuItem(
                        value: b["id"] as int, child: Text(b["name"])),
                ],
                onChanged: (v) => v == null ? null : onChanged(v),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Kerangka bersama tab Menu & Stok: pilih cabang -> muat daftar item.
abstract class _CatalogState<T extends StatefulWidget> extends State<T> {
  List<dynamic> branches = [];
  int? branchId;
  List<dynamic> items = [];
  String? error;
  bool loading = true;

  Future<List<dynamic>> fetchItems(int branchId);

  @override
  void initState() {
    super.initState();
    _init();
  }

  Future<void> _init() async {
    try {
      final b = await Api.getBranches();
      if (!mounted) return;
      setState(() {
        branches = b;
        branchId = b.isNotEmpty ? b.first["id"] as int : null;
      });
      await reload();
    } catch (e) {
      if (mounted) {
        setState(() {
          error = errText(e);
          loading = false;
        });
      }
    }
  }

  Future<void> reload() async {
    if (branchId == null) {
      setState(() => loading = false);
      return;
    }
    try {
      final list = await fetchItems(branchId!);
      if (mounted) {
        setState(() {
          items = list;
          error = null;
          loading = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          error = errText(e);
          loading = false;
        });
      }
    }
  }

  Future<void> run(Future<void> Function() action, String ok) async {
    try {
      await action();
      if (mounted) showSnack(context, ok);
      reload();
    } catch (e) {
      if (mounted) showSnack(context, errText(e), error: true);
    }
  }

  Future<bool> confirmDelete(String name) async =>
      await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text("Hapus?"),
          content: Text("\"$name\" akan dihapus dari cabang ini."),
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
      ) ==
      true;

  String get addLabel;
  VoidCallback get onAdd;
  String get emptyText;
  Widget buildItem(Map item);

  @override
  Widget build(BuildContext context) {
    if (error != null && branches.isEmpty) {
      return Center(child: Text("Error: $error"));
    }
    if (loading) return const Center(child: CircularProgressIndicator());
    if (branches.isEmpty) {
      return const Center(
          child: Text("Belum ada cabang. Tambahkan cabang di tab Cabang."));
    }
    return Scaffold(
      floatingActionButton: FloatingActionButton.extended(
        onPressed: onAdd,
        backgroundColor: AppColors.green,
        foregroundColor: Colors.white,
        icon: const Icon(Icons.add),
        label: Text(addLabel),
      ),
      body: Bounded(
          child: Column(
        children: [
          _BranchBar(
            branches: branches,
            selected: branchId,
            onChanged: (id) {
              setState(() {
                branchId = id;
                loading = true;
              });
              reload();
            },
          ),
          Expanded(
            child: RefreshIndicator(
              onRefresh: reload,
              child: error != null
                  ? ListView(children: [
                      Padding(
                          padding: const EdgeInsets.all(24),
                          child: Text("Error: $error"))
                    ])
                  : items.isEmpty
                      ? ListView(children: [
                          Padding(
                            padding: const EdgeInsets.all(32),
                            child: Text(emptyText, textAlign: TextAlign.center),
                          )
                        ])
                      : ListView.builder(
                          padding: const EdgeInsets.fromLTRB(12, 12, 12, 88),
                          itemCount: items.length,
                          itemBuilder: (_, i) => buildItem(items[i] as Map),
                        ),
            ),
          ),
        ],
      )),
    );
  }
}

// =====================================================================
// Tab Menu
// =====================================================================
class MenuTab extends StatefulWidget {
  const MenuTab({super.key});
  @override
  State<MenuTab> createState() => _MenuTabState();
}

class _MenuTabState extends _CatalogState<MenuTab> {
  @override
  Future<List<dynamic>> fetchItems(int branchId) =>
      Api.getMenu(branchId: branchId);

  @override
  String get addLabel => "Tambah Menu";
  @override
  String get emptyText =>
      "Belum ada menu di cabang ini.\nTekan \"Tambah Menu\".";
  @override
  VoidCallback get onAdd => () => _edit(null);

  Future<void> _edit(Map? item) async {
    final v = await formDialog(context,
        title: item == null ? "Tambah Menu" : "Ubah Menu",
        fields: [
          ("name", "Nama menu", false, item?["name"] ?? ""),
          (
            "category",
            "Kategori (mis. Minuman)",
            false,
            item?["category"] ?? ""
          ),
          (
            "price",
            "Harga (Rp)",
            false,
            item == null ? "" : _fmtNum(item["price"])
          ),
          (
            "description",
            "Keterangan (opsional)",
            false,
            item?["description"] ?? ""
          ),
        ]);
    if (v == null || !mounted) return;
    final price = _parseNum(v["price"]!, integer: true);
    if (v["name"]!.isEmpty || price == null) {
      return showSnack(context, "Nama dan harga wajib diisi dengan benar",
          error: true);
    }
    final body = {
      "name": v["name"],
      "category": v["category"]!.isEmpty ? null : v["category"],
      "price": price,
      "description": v["description"]!.isEmpty ? null : v["description"],
    };
    if (item == null) {
      await run(() => Api.createMenu({...body, "branch_id": branchId}),
          "Menu ditambahkan");
    } else {
      await run(() => Api.updateMenu(item["id"], body), "Menu diperbarui");
    }
  }

  @override
  Widget buildItem(Map item) {
    final available = item["is_available"] == 1 || item["is_available"] == true;
    return Card(
      child: ListTile(
        leading: Icon(Icons.local_cafe,
            color: available ? AppColors.blueBottom : Colors.grey),
        title: Text(item["name"],
            style: TextStyle(
                decoration: available ? null : TextDecoration.lineThrough)),
        subtitle: Text("${item["category"] ?? "-"} · "
            "${rupiah(num.parse(item["price"].toString()))}"
            "${available ? "" : " · HABIS"}"),
        onTap: () => _edit(item),
        trailing: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Switch(
              value: available,
              activeThumbColor: AppColors.green,
              onChanged: (on) => run(
                  () =>
                      Api.updateMenu(item["id"], {"is_available": on ? 1 : 0}),
                  on ? "Menu tersedia" : "Menu ditandai habis"),
            ),
            IconButton(
              icon: const Icon(Icons.delete_outline),
              onPressed: () async {
                if (await confirmDelete(item["name"])) {
                  run(() => Api.deleteMenu(item["id"]), "Menu dihapus");
                }
              },
            ),
          ],
        ),
      ),
    );
  }
}

// =====================================================================
// Tab Stok bahan baku
// =====================================================================
class StockTab extends StatefulWidget {
  const StockTab({super.key});
  @override
  State<StockTab> createState() => _StockTabState();
}

class _StockTabState extends _CatalogState<StockTab> {
  @override
  Future<List<dynamic>> fetchItems(int branchId) =>
      Api.getInventory(branchId: branchId);

  @override
  String get addLabel => "Tambah Bahan";
  @override
  String get emptyText =>
      "Belum ada bahan baku di cabang ini.\nTekan \"Tambah Bahan\".";
  @override
  VoidCallback get onAdd => () => _edit(null);

  Future<void> _edit(Map? item) async {
    final v = await formDialog(context,
        title: item == null ? "Tambah Bahan" : "Ubah Stok - ${item["name"]}",
        fields: [
          ("name", "Nama bahan", false, item?["name"] ?? ""),
          (
            "quantity",
            "Jumlah stok",
            false,
            item == null ? "" : _fmtNum(item["quantity"])
          ),
          ("unit", "Satuan (kg, liter, pcs)", false, item?["unit"] ?? ""),
          (
            "minimum_stock",
            "Batas minimum (peringatan)",
            false,
            item == null ? "" : _fmtNum(item["minimum_stock"])
          ),
          (
            "cost_per_unit",
            "Harga per satuan (Rp)",
            false,
            item == null ? "" : _fmtNum(item["cost_per_unit"])
          ),
        ]);
    if (v == null || !mounted) return;
    final qty = _parseNum(v["quantity"]!) ?? 0;
    final minimum = _parseNum(v["minimum_stock"]!) ?? 0;
    final cost = _parseNum(v["cost_per_unit"]!, integer: true) ?? 0;
    if (v["name"]!.isEmpty) {
      return showSnack(context, "Nama bahan wajib diisi", error: true);
    }
    final body = {
      "name": v["name"],
      "quantity": qty,
      "unit": v["unit"]!.isEmpty ? null : v["unit"],
      "minimum_stock": minimum,
      "cost_per_unit": cost,
    };
    if (item == null) {
      await run(() => Api.createInventory({...body, "branch_id": branchId}),
          "Bahan ditambahkan");
    } else {
      await run(() => Api.updateInventory(item["id"], body), "Stok diperbarui");
    }
  }

  @override
  Widget buildItem(Map item) {
    final low = item["low_stock"] == true;
    return Card(
      child: ListTile(
        leading: Icon(Icons.inventory_2,
            color: low ? Colors.red : AppColors.blueBottom),
        title: Text(item["name"]),
        subtitle: Text(
            low
                ? "Stok menipis! (minimum ${_fmtNum(item["minimum_stock"])})"
                : "Minimum ${_fmtNum(item["minimum_stock"])} ${item["unit"] ?? ""}",
            style: TextStyle(color: low ? Colors.red : null)),
        onTap: () => _edit(item),
        trailing: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text("${_fmtNum(item["quantity"])} ${item["unit"] ?? ""}",
                style: const TextStyle(fontWeight: FontWeight.bold)),
            IconButton(
              icon: const Icon(Icons.delete_outline),
              onPressed: () async {
                if (await confirmDelete(item["name"])) {
                  run(() => Api.deleteInventory(item["id"]), "Bahan dihapus");
                }
              },
            ),
          ],
        ),
      ),
    );
  }
}
