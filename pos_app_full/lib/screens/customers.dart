import 'dart:async';

import 'package:flutter/material.dart';
import '../services/api.dart';
import '../theme.dart';
import 'branches.dart' show errText, showSnack, formDialog;
import 'orders.dart' show StatusChip, openOrderDetail;

/// Modul CRM: data pelanggan, poin loyalitas, dan riwayat belanja.
/// Pelanggan berlaku di semua cabang.

/// Form tambah / ubah pelanggan. Mengembalikan data pelanggan (baru/diubah)
/// atau null bila dibatalkan.
Future<Map<String, dynamic>?> customerForm(BuildContext context,
    {Map? existing, String initialName = ""}) async {
  final v = await formDialog(context,
      title: existing == null ? "Pelanggan Baru" : "Ubah Pelanggan",
      fields: [
        ("name", "Nama", false, existing?["name"] ?? initialName),
        ("phone", "No. HP (untuk mencari)", false, existing?["phone"] ?? ""),
        ("email", "Email (opsional)", false, existing?["email"] ?? ""),
      ]);
  if (v == null || !context.mounted) return null;
  final body = {
    "name": v["name"],
    "phone": v["phone"]!.isEmpty ? null : v["phone"],
    "email": v["email"]!.isEmpty ? null : v["email"],
  };
  try {
    if (existing == null) {
      final c = await Api.createCustomer(body);
      if (context.mounted) {
        showSnack(context, "Pelanggan ${c["name"]} terdaftar");
      }
      return c;
    }
    await Api.updateCustomer(existing["id"], body);
    if (context.mounted) showSnack(context, "Data pelanggan diperbarui");
    return {...existing, ...body};
  } catch (e) {
    if (context.mounted) showSnack(context, errText(e), error: true);
    return null;
  }
}

/// Lembar pemilihan pelanggan saat transaksi (cari nama / no. HP,
/// atau daftarkan pelanggan baru). Mengembalikan pelanggan terpilih.
Future<Map<String, dynamic>?> pickCustomer(BuildContext context) =>
    showModalBottomSheet<Map<String, dynamic>>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      constraints: const BoxConstraints(maxWidth: 640),
      builder: (_) => const FractionallySizedBox(
          heightFactor: 0.85, child: _CustomerPicker()),
    );

class _CustomerPicker extends StatefulWidget {
  const _CustomerPicker();
  @override
  State<_CustomerPicker> createState() => _CustomerPickerState();
}

class _CustomerPickerState extends State<_CustomerPicker> {
  final _q = TextEditingController();
  List<dynamic>? _list;
  String? _error;
  Timer? _debounce;

  @override
  void initState() {
    super.initState();
    _search();
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _q.dispose();
    super.dispose();
  }

  Future<void> _search() async {
    final q = _q.text.trim();
    try {
      final l = await Api.getCustomers(q: q);
      if (mounted && q == _q.text.trim()) {
        setState(() {
          _list = l;
          _error = null;
        });
      }
    } catch (e) {
      if (mounted) setState(() => _error = errText(e));
    }
  }

  Future<void> _addNew() async {
    // nama terisi otomatis dari kotak cari bila yang diketik bukan nomor HP
    final typed = _q.text.trim();
    final isPhone = RegExp(r"^[0-9+ -]+$").hasMatch(typed);
    final c = await customerForm(context, initialName: isPhone ? "" : typed);
    if (c != null && mounted) Navigator.pop(context, c);
  }

  @override
  Widget build(BuildContext context) {
    final list = _list ?? [];
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: Column(
        children: [
          const SizedBox(height: 8),
          Container(
              width: 40,
              height: 4,
              decoration: BoxDecoration(
                  color: Colors.black26,
                  borderRadius: BorderRadius.circular(2))),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
            child: Row(children: [
              const Expanded(
                child: Text("Pilih Pelanggan",
                    style:
                        TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
              ),
              FilledButton.icon(
                onPressed: _addNew,
                style: FilledButton.styleFrom(backgroundColor: AppColors.green),
                icon: const Icon(Icons.person_add, size: 18),
                label: const Text("Baru"),
              ),
            ]),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: TextField(
              controller: _q,
              autofocus: true,
              decoration: const InputDecoration(
                prefixIcon: Icon(Icons.search),
                hintText: "Cari nama atau no. HP",
                border: OutlineInputBorder(),
                isDense: true,
              ),
              onChanged: (_) {
                _debounce?.cancel();
                _debounce = Timer(const Duration(milliseconds: 300), _search);
              },
            ),
          ),
          const SizedBox(height: 8),
          Expanded(
            child: _error != null
                ? Center(child: Text("Error: $_error"))
                : _list == null
                    ? const Center(child: CircularProgressIndicator())
                    : list.isEmpty
                        ? Center(
                            child: Padding(
                              padding: const EdgeInsets.all(24),
                              child: Column(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  const Text("Pelanggan tidak ditemukan."),
                                  const SizedBox(height: 8),
                                  TextButton.icon(
                                    onPressed: _addNew,
                                    icon: const Icon(Icons.person_add),
                                    label:
                                        const Text("Daftarkan pelanggan baru"),
                                  ),
                                ],
                              ),
                            ),
                          )
                        : ListView.builder(
                            itemCount: list.length,
                            itemBuilder: (_, i) {
                              final c = list[i] as Map;
                              return ListTile(
                                leading: CircleAvatar(
                                  backgroundColor: AppColors.blueBottom,
                                  foregroundColor: Colors.white,
                                  child: Text(_initial(c["name"])),
                                ),
                                title: Text(c["name"]),
                                subtitle: Text(c["phone"] ?? "-"),
                                trailing: _PointsBadge(c["loyalty_points"]),
                                onTap: () => Navigator.pop(
                                    context, Map<String, dynamic>.from(c)),
                              );
                            },
                          ),
          ),
        ],
      ),
    );
  }
}

String _initial(dynamic name) {
  final s = (name ?? "?").toString().trim();
  return s.isEmpty ? "?" : s[0].toUpperCase();
}

class _PointsBadge extends StatelessWidget {
  final dynamic points;
  const _PointsBadge(this.points);
  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
        decoration: BoxDecoration(
            color: Colors.amber.shade100,
            borderRadius: BorderRadius.circular(12)),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          Icon(Icons.stars, size: 16, color: Colors.amber.shade800),
          const SizedBox(width: 4),
          Text("${points ?? 0}",
              style: TextStyle(
                  fontWeight: FontWeight.bold, color: Colors.amber.shade900)),
        ]),
      );
}

// =====================================================================
// Daftar pelanggan (tab pemilik / halaman kasir)
// =====================================================================
class CustomersTab extends StatefulWidget {
  const CustomersTab({super.key});
  @override
  State<CustomersTab> createState() => _CustomersTabState();
}

class _CustomersTabState extends State<CustomersTab> {
  final _q = TextEditingController();
  List<dynamic>? _list;
  String? _error;
  Timer? _debounce;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _q.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    final q = _q.text.trim();
    try {
      final l = await Api.getCustomers(q: q);
      if (mounted && q == _q.text.trim()) {
        setState(() {
          _list = l;
          _error = null;
        });
      }
    } catch (e) {
      if (mounted) setState(() => _error = errText(e));
    }
  }

  Future<void> _open(Map c) async {
    await Navigator.push(
        context,
        MaterialPageRoute(
            builder: (_) => CustomerDetailScreen(customerId: c["id"])));
    _load();
  }

  @override
  Widget build(BuildContext context) {
    final list = _list ?? [];
    final totalPoints = list.fold<num>(
        0, (a, c) => a + (num.tryParse("${c["loyalty_points"]}") ?? 0));
    return Scaffold(
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () async {
          final c = await customerForm(context);
          if (c != null) _load();
        },
        backgroundColor: AppColors.green,
        foregroundColor: Colors.white,
        icon: const Icon(Icons.person_add),
        label: const Text("Tambah Pelanggan"),
      ),
      body: Bounded(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
              child: TextField(
                controller: _q,
                decoration: const InputDecoration(
                  prefixIcon: Icon(Icons.search),
                  hintText: "Cari nama atau no. HP",
                  border: OutlineInputBorder(),
                  isDense: true,
                ),
                onChanged: (_) {
                  _debounce?.cancel();
                  _debounce = Timer(const Duration(milliseconds: 300), _load);
                },
              ),
            ),
            if (_list != null && _q.text.isEmpty)
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: Text(
                    "${list.length} pelanggan · $totalPoints poin beredar",
                    style: const TextStyle(color: Colors.black54)),
              ),
            Expanded(
              child: RefreshIndicator(
                onRefresh: _load,
                child: _error != null
                    ? ListView(children: [
                        Padding(
                            padding: const EdgeInsets.all(24),
                            child: Text("Error: $_error"))
                      ])
                    : _list == null
                        ? const Center(child: CircularProgressIndicator())
                        : list.isEmpty
                            ? ListView(children: const [
                                Padding(
                                  padding: EdgeInsets.all(32),
                                  child: Text("Belum ada pelanggan.",
                                      textAlign: TextAlign.center),
                                )
                              ])
                            : ListView.builder(
                                padding:
                                    const EdgeInsets.fromLTRB(12, 8, 12, 88),
                                itemCount: list.length,
                                itemBuilder: (_, i) {
                                  final c = list[i] as Map;
                                  final visits = c["visits"] ?? 0;
                                  return Card(
                                    child: ListTile(
                                      onTap: () => _open(c),
                                      leading: CircleAvatar(
                                        backgroundColor: AppColors.blueBottom,
                                        foregroundColor: Colors.white,
                                        child: Text(_initial(c["name"])),
                                      ),
                                      title: Text(c["name"]),
                                      subtitle: Text(
                                          "${c["phone"] ?? "-"}\n"
                                          "$visits kunjungan · "
                                          "${rupiah(num.tryParse("${c["total_spent"]}") ?? 0)}",
                                          maxLines: 2,
                                          overflow: TextOverflow.ellipsis),
                                      isThreeLine: true,
                                      trailing:
                                          _PointsBadge(c["loyalty_points"]),
                                    ),
                                  );
                                },
                              ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Halaman pelanggan untuk kasir (dengan AppBar sendiri).
class CustomersScreen extends StatelessWidget {
  const CustomersScreen({super.key});
  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(
          title: const Text("Pelanggan"),
          backgroundColor: AppColors.blueBottom,
          foregroundColor: Colors.white,
        ),
        body: const CustomersTab(),
      );
}

// =====================================================================
// Detail pelanggan: poin, statistik, riwayat belanja
// =====================================================================
class CustomerDetailScreen extends StatefulWidget {
  final int customerId;
  const CustomerDetailScreen({super.key, required this.customerId});
  @override
  State<CustomerDetailScreen> createState() => _CustomerDetailScreenState();
}

class _CustomerDetailScreenState extends State<CustomerDetailScreen> {
  Map<String, dynamic>? _c;
  List<dynamic> _history = [];
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final c = await Api.getCustomer(widget.customerId);
      final h = await Api.customerHistory(widget.customerId);
      if (mounted) {
        setState(() {
          _c = c;
          _history = h;
          _error = null;
        });
      }
    } catch (e) {
      if (mounted) setState(() => _error = errText(e));
    }
  }

  Widget _stat(String label, String value) => Expanded(
        child: Column(children: [
          Text(value,
              style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
              textAlign: TextAlign.center),
          Text(label,
              style: const TextStyle(color: Colors.black54, fontSize: 12)),
        ]),
      );

  @override
  Widget build(BuildContext context) {
    final c = _c;
    return Scaffold(
      appBar: AppBar(
        title: Text(c?["name"] ?? "Pelanggan", overflow: TextOverflow.ellipsis),
        backgroundColor: AppColors.blueBottom,
        foregroundColor: Colors.white,
        actions: [
          if (c != null)
            IconButton(
              tooltip: "Ubah data",
              icon: const Icon(Icons.edit),
              onPressed: () async {
                if (await customerForm(context, existing: c) != null) _load();
              },
            ),
        ],
      ),
      body: _error != null
          ? Center(child: Text("Error: $_error"))
          : c == null
              ? const Center(child: CircularProgressIndicator())
              : RefreshIndicator(
                  onRefresh: _load,
                  child: Bounded(
                    child: ListView(
                      padding: const EdgeInsets.all(16),
                      children: [
                        Card(
                          color: AppColors.blueBottom,
                          child: Padding(
                            padding: const EdgeInsets.all(20),
                            child: Row(children: [
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    const Text("Poin loyalitas",
                                        style:
                                            TextStyle(color: Colors.white70)),
                                    Text("${c["loyalty_points"]}",
                                        style: const TextStyle(
                                            color: Colors.white,
                                            fontSize: 34,
                                            fontWeight: FontWeight.bold)),
                                    const Text(
                                        "1 poin tiap belanja Rp 1.000 · "
                                        "berlaku di semua cabang",
                                        style: TextStyle(
                                            color: Colors.white70,
                                            fontSize: 12)),
                                  ],
                                ),
                              ),
                              const Icon(Icons.stars,
                                  color: Colors.amber, size: 48),
                            ]),
                          ),
                        ),
                        Card(
                          child: Padding(
                            padding: const EdgeInsets.all(16),
                            child: Column(children: [
                              Row(children: [
                                _stat("Kunjungan", "${c["visits"] ?? 0}"),
                                _stat(
                                    "Total belanja",
                                    rupiah(
                                        num.tryParse("${c["total_spent"]}") ??
                                            0)),
                                _stat(
                                    "Terakhir",
                                    c["last_visit"] == null
                                        ? "-"
                                        : fmtDate(c["last_visit"])),
                              ]),
                              const Divider(height: 24),
                              ListTile(
                                dense: true,
                                contentPadding: EdgeInsets.zero,
                                leading: const Icon(Icons.phone),
                                title: Text(c["phone"] ?? "-"),
                              ),
                              ListTile(
                                dense: true,
                                contentPadding: EdgeInsets.zero,
                                leading: const Icon(Icons.email_outlined),
                                title: Text(c["email"] ?? "-"),
                              ),
                              ListTile(
                                dense: true,
                                contentPadding: EdgeInsets.zero,
                                leading: const Icon(Icons.event),
                                title: Text(
                                    "Terdaftar ${fmtDate(c["created_at"])}"),
                              ),
                            ]),
                          ),
                        ),
                        const Padding(
                          padding: EdgeInsets.fromLTRB(4, 12, 4, 8),
                          child: Text("Riwayat Belanja",
                              style: TextStyle(
                                  fontWeight: FontWeight.bold, fontSize: 16)),
                        ),
                        if (_history.isEmpty)
                          const Padding(
                            padding: EdgeInsets.all(12),
                            child: Text("Belum ada transaksi."),
                          ),
                        for (final o in _history)
                          Card(
                            child: ListTile(
                              onTap: () async {
                                if (await openOrderDetail(context, o["id"])) {
                                  _load();
                                }
                              },
                              title: Row(children: [
                                Text("#${o["id"]}",
                                    style: const TextStyle(
                                        fontWeight: FontWeight.bold)),
                                const SizedBox(width: 8),
                                StatusChip(o["status"]),
                              ]),
                              subtitle: Text(
                                  "${fmtDateTime(o["order_time"])} · "
                                  "${o["branch_name"] ?? "-"} · "
                                  "${fmtQty(o["num_items"])} item",
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis),
                              trailing: Column(
                                mainAxisAlignment: MainAxisAlignment.center,
                                crossAxisAlignment: CrossAxisAlignment.end,
                                children: [
                                  Text(
                                      rupiah(
                                          num.tryParse("${o["total"]}") ?? 0),
                                      style: const TextStyle(
                                          fontWeight: FontWeight.bold)),
                                  if (o["status"] == "paid" &&
                                      (o["points_added"] ?? 0) > 0)
                                    Text("+${o["points_added"]} poin",
                                        style: const TextStyle(
                                            color: AppColors.green,
                                            fontSize: 12)),
                                ],
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
    );
  }
}
