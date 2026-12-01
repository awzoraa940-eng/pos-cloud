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
                style: FilledButton.styleFrom(backgroundColor: AppColors.red),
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
      return EmptyState(
          icon: Icons.cloud_off_rounded,
          title: "Gagal memuat data",
          subtitle: error);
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
        leading: IconTile(categoryStyle(item["category"]).$1,
            color: available
                ? categoryStyle(item["category"]).$2
                : AppColors.muted),
        title: Text(item["name"],
            style: TextStyle(
                decoration: available ? null : TextDecoration.lineThrough)),
        subtitle: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
                "${item["category"] ?? "-"} · "
                "${rupiah(num.parse(item["price"].toString()))}"
                "${available ? "" : " · HABIS"}",
                maxLines: 1,
                overflow: TextOverflow.ellipsis),
            Text(_recipeInfo(item),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                    fontSize: 12,
                    color: (item["num_ingredients"] ?? 0) == 0
                        ? AppColors.orange
                        : Colors.black54)),
          ],
        ),
        isThreeLine: true,
        onTap: () => _edit(item),
        trailing: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            // Di layar lebar ada sakelar cepat; di HP lewat menu titik tiga.
            if (isWide(context))
              Switch(
                value: available,
                activeThumbColor: AppColors.green,
                onChanged: (on) => _setAvailable(item, on),
              ),
            PopupMenuButton<String>(
              onSelected: (v) async {
                if (v == "toggle") {
                  _setAvailable(item, !available);
                } else if (v == "edit") {
                  _edit(item);
                } else if (v == "recipe") {
                  final saved = await Navigator.push<bool>(
                      context,
                      MaterialPageRoute(
                          builder: (_) =>
                              RecipeScreen(menu: item, branchId: branchId!)));
                  if (saved == true) reload();
                } else if (v == "delete" && await confirmDelete(item["name"])) {
                  run(() => Api.deleteMenu(item["id"]), "Menu dihapus");
                }
              },
              itemBuilder: (_) => [
                PopupMenuItem(
                    value: "toggle",
                    child:
                        Text(available ? "Tandai habis" : "Tandai tersedia")),
                const PopupMenuItem(value: "edit", child: Text("Ubah menu")),
                const PopupMenuItem(value: "recipe", child: Text("Atur resep")),
                const PopupMenuItem(value: "delete", child: Text("Hapus")),
              ],
            ),
          ],
        ),
      ),
    );
  }

  void _setAvailable(Map item, bool on) => run(
      () => Api.updateMenu(item["id"], {"is_available": on ? 1 : 0}),
      on ? "Menu tersedia" : "Menu ditandai habis");

  String _recipeInfo(Map item) {
    final n = (item["num_ingredients"] as num?)?.toInt() ?? 0;
    if (n == 0) return "Belum ada resep";
    return "Stok cukup ${item["portions"]} porsi";
  }
}

// =====================================================================
// Resep menu: bahan baku per 1 porsi (stok berkurang otomatis saat terjual)
// =====================================================================
class RecipeScreen extends StatefulWidget {
  final Map menu;
  final int branchId;
  const RecipeScreen({super.key, required this.menu, required this.branchId});
  @override
  State<RecipeScreen> createState() => _RecipeScreenState();
}

class _RecipeScreenState extends State<RecipeScreen> {
  List<dynamic> _stock = [];
  // inventory_id -> isian jumlah per porsi
  final Map<int, TextEditingController> _rows = {};
  bool _loading = true;
  bool _saving = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    for (final c in _rows.values) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _load() async {
    try {
      final stock = await Api.getInventory(branchId: widget.branchId);
      final recipe = await Api.getRecipe(widget.menu["id"]);
      if (!mounted) return;
      setState(() {
        _stock = stock;
        for (final r in recipe) {
          _rows[r["inventory_id"] as int] =
              TextEditingController(text: _fmtNum(r["quantity"]));
        }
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

  Map? _inv(int id) {
    for (final s in _stock) {
      if (s["id"] == id) return s as Map;
    }
    return null;
  }

  num _price() => num.tryParse(widget.menu["price"].toString()) ?? 0;

  /// Biaya bahan (HPP) per porsi dari resep saat ini.
  num get _cost {
    num total = 0;
    _rows.forEach((id, c) {
      final q = _parseNum(c.text) ?? 0;
      total += q * (num.tryParse("${_inv(id)?["cost_per_unit"]}") ?? 0);
    });
    return total;
  }

  Future<void> _add() async {
    final free = _stock.where((s) => !_rows.containsKey(s["id"])).toList();
    if (free.isEmpty) {
      return showSnack(context, "Semua bahan sudah ada di resep ini");
    }
    final id = await showDialog<int>(
      context: context,
      builder: (ctx) => SimpleDialog(
        title: const Text("Pilih bahan"),
        children: [
          for (final s in free)
            SimpleDialogOption(
              onPressed: () => Navigator.pop(ctx, s["id"] as int),
              child: Text("${s["name"]} (${s["unit"] ?? "-"})"),
            ),
        ],
      ),
    );
    if (id != null) setState(() => _rows[id] = TextEditingController());
  }

  Future<void> _save() async {
    final items = <Map<String, dynamic>>[];
    for (final e in _rows.entries) {
      final q = _parseNum(e.value.text);
      if (q == null || q <= 0) {
        return showSnack(
            context, "Isi jumlah ${_inv(e.key)?["name"] ?? "bahan"} (> 0)",
            error: true);
      }
      items.add({"inventory_id": e.key, "quantity": q});
    }
    setState(() => _saving = true);
    try {
      await Api.saveRecipe(widget.menu["id"], items);
      if (!mounted) return;
      showSnack(context, "Resep ${widget.menu["name"]} disimpan");
      Navigator.pop(context, true);
    } catch (e) {
      if (mounted) showSnack(context, errText(e), error: true);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final cost = _cost;
    final price = _price();
    final margin = price > 0 ? ((price - cost) / price * 100) : 0;
    return Scaffold(
      appBar: AppBar(
        title: Text("Resep ${widget.menu["name"]}",
            overflow: TextOverflow.ellipsis),
        backgroundColor: AppColors.blueBottom,
        foregroundColor: Colors.white,
      ),
      floatingActionButton: _loading
          ? null
          : FloatingActionButton.extended(
              onPressed: _saving ? null : _save,
              backgroundColor: AppColors.green,
              foregroundColor: Colors.white,
              icon: const Icon(Icons.save),
              label: const Text("Simpan Resep"),
            ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _error != null
              ? EmptyState(
                  icon: Icons.cloud_off_rounded,
                  title: "Gagal memuat data",
                  subtitle: _error)
              : Bounded(
                  maxWidth: 640,
                  child: ListView(
                    padding: const EdgeInsets.fromLTRB(16, 16, 16, 96),
                    children: [
                      const Text(
                          "Bahan untuk 1 porsi. Saat menu ini terjual, stok "
                          "berkurang otomatis sebesar jumlah x porsi terjual.",
                          style: TextStyle(color: Colors.black54)),
                      const SizedBox(height: 12),
                      if (_rows.isEmpty)
                        const Card(
                          child: Padding(
                            padding: EdgeInsets.all(20),
                            child: Text(
                                "Belum ada bahan. Menu tanpa resep tidak "
                                "mengurangi stok.",
                                textAlign: TextAlign.center),
                          ),
                        ),
                      for (final e in _rows.entries)
                        _ingredientRow(e.key, e.value),
                      const SizedBox(height: 8),
                      OutlinedButton.icon(
                        onPressed: _add,
                        icon: const Icon(Icons.add),
                        label: const Text("Tambah bahan"),
                      ),
                      const SizedBox(height: 16),
                      Card(
                        color: AppColors.card,
                        child: Padding(
                          padding: const EdgeInsets.all(16),
                          child: Column(children: [
                            _kv("Harga jual", rupiah(price)),
                            _kv("Biaya bahan (HPP) / porsi", rupiah(cost)),
                            _kv("Margin kotor",
                                "${rupiah(price - cost)} (${margin.toStringAsFixed(0)}%)"),
                          ]),
                        ),
                      ),
                      const Padding(
                        padding: EdgeInsets.only(top: 8),
                        child: Text(
                            "Contoh: Matcha Latte = Susu 0.2 liter + Gula 0.015 kg.",
                            style:
                                TextStyle(color: Colors.black54, fontSize: 12)),
                      ),
                    ],
                  ),
                ),
    );
  }

  Widget _ingredientRow(int id, TextEditingController ctrl) {
    final inv = _inv(id);
    final unit = inv?["unit"]?.toString();
    return Card(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 8, 4, 8),
        child: Row(children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(inv?["name"] ?? "?",
                    style: const TextStyle(fontWeight: FontWeight.w600)),
                Text("Stok: ${_fmtNum(inv?["quantity"] ?? 0)} ${unit ?? ""}",
                    style:
                        const TextStyle(color: Colors.black54, fontSize: 12)),
              ],
            ),
          ),
          SizedBox(
            width: 120,
            child: TextField(
              controller: ctrl,
              keyboardType:
                  const TextInputType.numberWithOptions(decimal: true),
              decoration: InputDecoration(
                isDense: true,
                labelText: "Jumlah",
                suffixText: unit,
              ),
              onChanged: (_) => setState(() {}),
            ),
          ),
          IconButton(
            tooltip: "Hapus bahan",
            icon: const Icon(Icons.close),
            onPressed: () => setState(() => _rows.remove(id)?.dispose()),
          ),
        ]),
      ),
    );
  }

  Widget _kv(String k, String v) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 3),
        child: Row(children: [
          Expanded(
              child: Text(k, style: const TextStyle(color: Colors.black54))),
          Text(v, style: const TextStyle(fontWeight: FontWeight.w600)),
        ]),
      );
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
        leading: IconTile(
            low ? Icons.warning_amber_rounded : Icons.inventory_2_rounded,
            color: low ? AppColors.red : AppColors.blueMid),
        title: Text(item["name"]),
        subtitle: Text(
            low
                ? "Stok menipis! (minimum ${_fmtNum(item["minimum_stock"])})"
                : "Minimum ${_fmtNum(item["minimum_stock"])} ${item["unit"] ?? ""}",
            style: TextStyle(color: low ? AppColors.red : null)),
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
