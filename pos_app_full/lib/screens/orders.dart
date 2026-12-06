import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../services/api.dart';
import '../services/receipt_pdf.dart';
import '../theme.dart';
import 'branches.dart' show errText, showSnack;

/// Riwayat transaksi, struk, dan pembatalan transaksi.

Color statusColor(dynamic s) => s == "paid"
    ? AppColors.green
    : s == "cancelled"
        ? AppColors.red
        : AppColors.orange;

String statusLabel(dynamic s) => s == "paid"
    ? "Lunas"
    : s == "cancelled"
        ? "Dibatalkan"
        : "Belum dibayar";

class StatusChip extends StatelessWidget {
  final dynamic status;
  const StatusChip(this.status, {super.key});
  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
        decoration: BoxDecoration(
          color: statusColor(status).withValues(alpha: 0.12),
          borderRadius: BorderRadius.circular(10),
        ),
        child: Text(statusLabel(status),
            style: TextStyle(
                color: statusColor(status),
                fontSize: 12,
                fontWeight: FontWeight.w600)),
      );
}

/// Satu baris transaksi di daftar riwayat.
class OrderTile extends StatelessWidget {
  final Map order;
  final VoidCallback onTap;
  final bool showCashier;
  const OrderTile(
      {super.key,
      required this.order,
      required this.onTap,
      this.showCashier = false});

  @override
  Widget build(BuildContext context) {
    final o = order;
    final cancelled = o["status"] == "cancelled";
    final info = [
      fmtTime(o["order_time"]),
      if (showCashier) (o["cashier_name"] ?? "-").toString(),
      if (o["customer_name"] != null) o["customer_name"].toString(),
      if (o["payment_method"] != null && !cancelled)
        methodLabel(o["payment_method"]),
    ].join(" · ");
    return Card(
      child: ListTile(
        onTap: onTap,
        leading: IconTile(Icons.receipt_long_rounded,
            color: statusColor(o["status"])),
        title: Row(children: [
          Text("#${o["id"]}",
              style: const TextStyle(fontWeight: FontWeight.bold)),
          const SizedBox(width: 8),
          StatusChip(o["status"]),
        ]),
        subtitle: Text(info, maxLines: 1, overflow: TextOverflow.ellipsis),
        trailing: Text(rupiah(num.parse(o["total"].toString())),
            style: TextStyle(
                fontWeight: FontWeight.bold,
                decoration: cancelled ? TextDecoration.lineThrough : null,
                color: cancelled ? Colors.grey : null)),
      ),
    );
  }
}

// =====================================================================
// Riwayat transaksi (kasir: cabangnya sendiri)
// =====================================================================
class OrderHistoryScreen extends StatefulWidget {
  const OrderHistoryScreen({super.key});
  @override
  State<OrderHistoryScreen> createState() => _OrderHistoryScreenState();
}

class _OrderHistoryScreenState extends State<OrderHistoryScreen> {
  DateTime _date = DateTime.now();
  List<dynamic>? _orders;
  String? _error;
  bool _changed =
      false; // ada transaksi yang dibatalkan -> menu perlu dimuat ulang

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _error = null);
    try {
      final o = await Api.getOrders(date: ymd(_date));
      if (mounted) setState(() => _orders = o);
    } catch (e) {
      if (mounted) setState(() => _error = errText(e));
    }
  }

  Future<void> _pickDate() async {
    final now = DateTime.now();
    final d = await showDatePicker(
      context: context,
      initialDate: _date,
      firstDate: DateTime(now.year - 2),
      lastDate: now,
      helpText: "Pilih tanggal transaksi",
    );
    if (d != null) {
      setState(() {
        _date = d;
        _orders = null;
      });
      _load();
    }
  }

  void _shiftDay(int days) {
    final d = _date.add(Duration(days: days));
    if (d.isAfter(DateTime.now())) return;
    setState(() {
      _date = d;
      _orders = null;
    });
    _load();
  }

  @override
  Widget build(BuildContext context) {
    final orders = _orders ?? [];
    final paid = orders.where((o) => o["status"] == "paid");
    final revenue =
        paid.fold<num>(0, (a, o) => a + num.parse(o["total"].toString()));
    final isToday = sameDay(_date, DateTime.now());

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) Navigator.pop(context, _changed);
      },
      child: Scaffold(
        appBar: AppBar(
          title: const Text("Riwayat Transaksi"),
          backgroundColor: AppColors.blueBottom,
          foregroundColor: Colors.white,
        ),
        body: Bounded(
          child: Column(
            children: [
              // ---- pemilih tanggal ----
              Container(
                color: AppColors.card,
                padding: const EdgeInsets.symmetric(horizontal: 4),
                child: Row(
                  children: [
                    IconButton(
                        tooltip: "Hari sebelumnya",
                        onPressed: () => _shiftDay(-1),
                        icon: const Icon(Icons.chevron_left)),
                    Expanded(
                      child: TextButton.icon(
                        onPressed: _pickDate,
                        icon: const Icon(Icons.calendar_today, size: 18),
                        label: Text(isToday
                            ? "Hari ini · ${fmtDate(_date)}"
                            : fmtDate(_date)),
                      ),
                    ),
                    IconButton(
                        tooltip: "Hari berikutnya",
                        onPressed: isToday ? null : () => _shiftDay(1),
                        icon: const Icon(Icons.chevron_right)),
                  ],
                ),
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
                      : _orders == null
                          ? const Center(child: CircularProgressIndicator())
                          : ListView(
                              padding: const EdgeInsets.all(12),
                              children: [
                                HeroCard(
                                  child: Padding(
                                    padding: const EdgeInsets.all(16),
                                    child: Row(
                                      children: [
                                        Expanded(
                                          child: Column(
                                            crossAxisAlignment:
                                                CrossAxisAlignment.start,
                                            children: [
                                              const Text("Penjualan lunas",
                                                  style: TextStyle(
                                                      color: Colors.white70)),
                                              Text(rupiah(revenue),
                                                  style: const TextStyle(
                                                      color: Colors.white,
                                                      fontSize: 24,
                                                      fontWeight:
                                                          FontWeight.bold)),
                                            ],
                                          ),
                                        ),
                                        Text(
                                            "${paid.length} lunas\n"
                                            "${orders.length - paid.length} lainnya",
                                            textAlign: TextAlign.right,
                                            style: const TextStyle(
                                                color: Colors.white70)),
                                      ],
                                    ),
                                  ),
                                ),
                                const SizedBox(height: 8),
                                if (orders.isEmpty)
                                  const Padding(
                                    padding: EdgeInsets.all(24),
                                    child: Text(
                                        "Tidak ada transaksi pada tanggal ini.",
                                        textAlign: TextAlign.center),
                                  ),
                                for (final o in orders)
                                  OrderTile(
                                    order: o,
                                    showCashier: true,
                                    onTap: () async {
                                      final changed = await openOrderDetail(
                                          context, o["id"]);
                                      if (changed) {
                                        _changed = true;
                                        _load();
                                      }
                                    },
                                  ),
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

/// Buka struk/detail transaksi. Mengembalikan true bila transaksi dibatalkan.
Future<bool> openOrderDetail(BuildContext context, int orderId) async =>
    await Navigator.push<bool>(
        context,
        MaterialPageRoute(
            builder: (_) => OrderDetailScreen(orderId: orderId))) ??
    false;

// =====================================================================
// Struk / detail transaksi
// =====================================================================
class OrderDetailScreen extends StatefulWidget {
  final int orderId;
  const OrderDetailScreen({super.key, required this.orderId});
  @override
  State<OrderDetailScreen> createState() => _OrderDetailScreenState();
}

class _OrderDetailScreenState extends State<OrderDetailScreen> {
  Map<String, dynamic>? _o;
  String? _error;
  bool _changed = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final o = await Api.getOrder(widget.orderId);
      if (mounted) setState(() => _o = o);
    } catch (e) {
      if (mounted) setState(() => _error = errText(e));
    }
  }

  num _n(dynamic v) => num.tryParse(v?.toString() ?? "") ?? 0;

  /// Teks struk untuk disalin / dikirim lewat WhatsApp.
  String _receiptText() {
    final o = _o!;
    final p = o["payment"] as Map?;
    final b = StringBuffer()
      ..writeln(o["branch_name"] ?? "POS Cloud")
      ..writeln("Struk #${o["id"]} · ${fmtDateTime(o["order_time"])}")
      ..writeln("Kasir: ${o["cashier_name"] ?? "-"}");
    if (o["customer_name"] != null) {
      b.writeln("Pelanggan: ${o["customer_name"]}");
    }
    b.writeln("------------------------------");
    for (final it in o["items"] as List) {
      b.writeln("${it["name"]}");
      b.writeln("  ${it["quantity"]} x ${rupiah(_n(it["price"]))}"
          " = ${rupiah(_n(it["subtotal"]))}");
    }
    b.writeln("------------------------------");
    if (_n(o["tax"]) > 0) {
      b.writeln("Subtotal: ${rupiah(_n(o["subtotal"]))}");
      b.writeln("Pajak: ${rupiah(_n(o["tax"]))}");
    }
    b.writeln("TOTAL: ${rupiah(_n(o["total"]))}");
    if (p != null) {
      b.writeln("Bayar (${methodLabel(p["method"])}): "
          "${rupiah(_n(p["amount_paid"]))}");
      if (_n(p["change_amount"]) > 0) {
        b.writeln("Kembalian: ${rupiah(_n(p["change_amount"]))}");
      }
    }
    if (_n(o["points_added"]) > 0 && o["status"] == "paid") {
      b.writeln("Poin didapat: +${o["points_added"]}"
          " (total ${o["customer_points"]})");
    }
    if (o["status"] == "cancelled") {
      b.writeln("*** DIBATALKAN *** ${o["cancel_reason"] ?? ""}");
    }
    b.write("Terima kasih!");
    return b.toString();
  }

  Future<void> _copy() async {
    await Clipboard.setData(ClipboardData(text: _receiptText()));
    if (mounted) {
      showSnack(context, "Struk disalin. Tempel di WhatsApp atau catatan.");
    }
  }

  /// Pilih format lalu cetak (dialog cetak sistem juga bisa "Simpan sebagai
  /// PDF") atau bagikan file PDF-nya.
  Future<void> _print() async {
    final choice = await showModalBottomSheet<(ReceiptFormat, bool)>(
      context: context,
      showDragHandle: true,
      builder: (ctx) => SafeArea(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          const Padding(
            padding: EdgeInsets.fromLTRB(20, 0, 20, 8),
            child: Align(
              alignment: Alignment.centerLeft,
              child: Text("Cetak / unduh struk",
                  style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700)),
            ),
          ),
          ListTile(
            leading: const Icon(Icons.receipt_long_rounded),
            title: const Text("Struk printer kasir 58 mm"),
            subtitle: const Text("Kertas thermal kecil"),
            onTap: () => Navigator.pop(ctx, (ReceiptFormat.thermal58, false)),
          ),
          ListTile(
            leading: const Icon(Icons.receipt_rounded),
            title: const Text("Struk printer kasir 80 mm"),
            subtitle: const Text("Kertas thermal lebar"),
            onTap: () => Navigator.pop(ctx, (ReceiptFormat.thermal80, false)),
          ),
          ListTile(
            leading: const Icon(Icons.print_rounded),
            title: const Text("Cetak invoice A4"),
            subtitle:
                const Text("Printer biasa, atau pilih \"Simpan sebagai PDF\""),
            onTap: () => Navigator.pop(ctx, (ReceiptFormat.invoice, false)),
          ),
          ListTile(
            leading: const Icon(Icons.picture_as_pdf_rounded),
            title: const Text("Unduh / bagikan invoice PDF"),
            subtitle: const Text("Kirim lewat WhatsApp, email, atau simpan"),
            onTap: () => Navigator.pop(ctx, (ReceiptFormat.invoice, true)),
          ),
          const SizedBox(height: 8),
        ]),
      ),
    );
    if (choice == null || !mounted) return;
    final (format, share) = choice;
    try {
      if (share) {
        await ReceiptPdf.share(_o!, format);
      } else {
        await ReceiptPdf.printReceipt(_o!, format);
      }
    } catch (e) {
      if (mounted) {
        showSnack(context, "Gagal membuat PDF: ${errText(e)}", error: true);
      }
    }
  }

  Future<void> _cancel() async {
    final o = _o!;
    final paid = o["status"] == "paid";
    final reasonCtrl = TextEditingController();
    final reasons = ["Salah input menu", "Pelanggan batal", "Pembayaran ganda"];
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setS) => AlertDialog(
          title: Text("Batalkan transaksi #${o["id"]}?"),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (paid)
                  const Text(
                      "Stok bahan akan dikembalikan dan poin pelanggan "
                      "ditarik kembali. Uang dikembalikan ke pelanggan "
                      "secara manual.",
                      style: TextStyle(fontSize: 13)),
                const SizedBox(height: 12),
                Wrap(spacing: 6, runSpacing: 6, children: [
                  for (final r in reasons)
                    ActionChip(
                      label: Text(r),
                      onPressed: () => setS(() => reasonCtrl.text = r),
                    ),
                ]),
                const SizedBox(height: 8),
                TextField(
                  controller: reasonCtrl,
                  maxLength: 255,
                  decoration: InputDecoration(
                    labelText: paid ? "Alasan (wajib)" : "Alasan (opsional)",
                  ),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
                onPressed: () => Navigator.pop(ctx, false),
                child: const Text("Tidak")),
            FilledButton(
              style: FilledButton.styleFrom(backgroundColor: AppColors.red),
              onPressed: () {
                if (paid && reasonCtrl.text.trim().isEmpty) return;
                Navigator.pop(ctx, true);
              },
              child: const Text("Ya, batalkan"),
            ),
          ],
        ),
      ),
    );
    if (ok != true || !mounted) return;
    try {
      await Api.cancelOrder(o["id"], reasonCtrl.text.trim());
      _changed = true;
      if (mounted) showSnack(context, "Transaksi #${o["id"]} dibatalkan");
      _load();
    } catch (e) {
      if (mounted) showSnack(context, errText(e), error: true);
    }
  }

  Widget _row(String a, String b, {bool bold = false, Color? color}) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 3),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(a,
                style: TextStyle(
                    color: color ?? Colors.black54,
                    fontWeight: bold ? FontWeight.bold : null)),
            const SizedBox(width: 12),
            Flexible(
              child: Text(b,
                  textAlign: TextAlign.right,
                  style: TextStyle(
                      color: color,
                      fontWeight: bold ? FontWeight.bold : FontWeight.w500,
                      fontSize: bold ? 17 : null)),
            ),
          ],
        ),
      );

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) Navigator.pop(context, _changed);
      },
      child: Scaffold(
        appBar: AppBar(
          title: Text("Struk #${widget.orderId}"),
          backgroundColor: AppColors.blueBottom,
          foregroundColor: Colors.white,
          actions: [
            if (_o != null)
              IconButton(
                  tooltip: "Cetak / PDF",
                  onPressed: _print,
                  icon: const Icon(Icons.print_rounded)),
            if (_o != null)
              IconButton(
                  tooltip: "Salin struk",
                  onPressed: _copy,
                  icon: const Icon(Icons.copy)),
          ],
        ),
        body: _error != null
            ? EmptyState(
                icon: Icons.cloud_off_rounded,
                title: "Gagal memuat data",
                subtitle: _error)
            : _o == null
                ? const Center(child: CircularProgressIndicator())
                : Bounded(maxWidth: 560, child: _body()),
      ),
    );
  }

  Widget _body() {
    final o = _o!;
    final p = o["payment"] as Map?;
    final cancelled = o["status"] == "cancelled";
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Card(
          child: Padding(
            padding: const EdgeInsets.all(18),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(o["branch_name"] ?? "-",
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                        fontWeight: FontWeight.bold, fontSize: 17)),
                if (o["branch_address"] != null)
                  Text(o["branch_address"],
                      textAlign: TextAlign.center,
                      style:
                          const TextStyle(color: Colors.black54, fontSize: 12)),
                const SizedBox(height: 8),
                Center(child: StatusChip(o["status"])),
                const Divider(height: 24),
                _row("Waktu", fmtDateTime(o["order_time"])),
                _row("Kasir", o["cashier_name"] ?? "-"),
                _row("Pelanggan", o["customer_name"] ?? "Umum"),
                const Divider(height: 24),
                for (final it in o["items"] as List)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 4),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(it["name"],
                                  style: const TextStyle(
                                      fontWeight: FontWeight.w600)),
                              Text(
                                  "${it["quantity"]} x ${rupiah(_n(it["price"]))}",
                                  style: const TextStyle(
                                      color: Colors.black54, fontSize: 13)),
                            ],
                          ),
                        ),
                        Text(rupiah(_n(it["subtotal"]))),
                      ],
                    ),
                  ),
                const Divider(height: 24),
                if (_n(o["tax"]) > 0) ...[
                  _row("Subtotal", rupiah(_n(o["subtotal"]))),
                  _row("Pajak", rupiah(_n(o["tax"]))),
                ],
                _row("TOTAL", rupiah(_n(o["total"])),
                    bold: true, color: Colors.black87),
                if (p != null) ...[
                  _row("Bayar (${methodLabel(p["method"])})",
                      rupiah(_n(p["amount_paid"]))),
                  if (_n(p["change_amount"]) > 0)
                    _row("Kembalian", rupiah(_n(p["change_amount"]))),
                ],
                if (_n(o["points_added"]) > 0) ...[
                  const Divider(height: 24),
                  _row(cancelled ? "Poin (ditarik kembali)" : "Poin didapat",
                      "+${o["points_added"]}",
                      color: cancelled ? Colors.grey : AppColors.green),
                ],
              ],
            ),
          ),
        ),
        if (cancelled)
          Card(
            color: AppColors.red.withValues(alpha: 0.08),
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text("Transaksi dibatalkan",
                      style: TextStyle(
                          color: AppColors.red, fontWeight: FontWeight.bold)),
                  const SizedBox(height: 4),
                  Text("Alasan: ${o["cancel_reason"] ?? "-"}"),
                  Text(
                      "Oleh ${o["cancelled_by_name"] ?? "-"} · "
                      "${fmtDateTime(o["cancelled_at"])}",
                      style: const TextStyle(color: Colors.black54)),
                ],
              ),
            ),
          ),
        const SizedBox(height: 12),
        ElevatedButton.icon(
          onPressed: _print,
          icon: const Icon(Icons.print_rounded),
          label: const Text("Cetak struk / invoice PDF"),
        ),
        const SizedBox(height: 8),
        OutlinedButton.icon(
          onPressed: _copy,
          icon: const Icon(Icons.copy),
          label: const Text("Salin struk (untuk WhatsApp)"),
        ),
        if (!cancelled) ...[
          const SizedBox(height: 8),
          if (o["can_cancel"] == true)
            OutlinedButton.icon(
              style: OutlinedButton.styleFrom(foregroundColor: AppColors.red),
              onPressed: _cancel,
              icon: const Icon(Icons.cancel_outlined),
              label: const Text("Batalkan transaksi"),
            )
          else if (o["cancel_block_reason"] != null)
            Text(o["cancel_block_reason"],
                textAlign: TextAlign.center,
                style: const TextStyle(color: Colors.black54, fontSize: 12)),
        ],
      ],
    );
  }
}
