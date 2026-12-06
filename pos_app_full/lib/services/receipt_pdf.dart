import 'dart:typed_data';

import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';

import '../theme.dart' show rupiah, fmtDateTime, methodLabel;

/// Cetak struk / invoice PDF dari data transaksi (respons GET /orders/<id>).
///
/// Dua format:
///  - [ReceiptFormat.thermal]: struk kertas gulung 58/80 mm (printer kasir).
///  - [ReceiptFormat.invoice]: invoice A4 untuk disimpan / dikirim sebagai PDF.
///
/// Mencetak memakai dialog cetak bawaan sistem (Android / browser), yang juga
/// menyediakan pilihan "Simpan sebagai PDF".
enum ReceiptFormat { thermal58, thermal80, invoice }

class ReceiptPdf {
  static num _n(dynamic v) => num.tryParse(v?.toString() ?? "") ?? 0;

  static String fileName(Map<String, dynamic> o, ReceiptFormat f) =>
      f == ReceiptFormat.invoice
          ? "Invoice-${o["id"]}.pdf"
          : "Struk-${o["id"]}.pdf";

  static Future<Uint8List> build(Map<String, dynamic> o, ReceiptFormat f) {
    switch (f) {
      case ReceiptFormat.thermal58:
        return _thermal(o, 58);
      case ReceiptFormat.thermal80:
        return _thermal(o, 80);
      case ReceiptFormat.invoice:
        return _invoice(o);
    }
  }

  /// Buka dialog cetak (pilih printer atau "Simpan sebagai PDF").
  static Future<void> printReceipt(
      Map<String, dynamic> o, ReceiptFormat f) async {
    await Printing.layoutPdf(
      name: fileName(o, f),
      format: _pageFormat(f),
      // Format halaman struk sudah tetap; abaikan ukuran kertas dari dialog.
      onLayout: (_) => build(o, f),
    );
  }

  /// Bagikan / unduh file PDF (WhatsApp, email, simpan ke perangkat).
  static Future<void> share(Map<String, dynamic> o, ReceiptFormat f) async {
    await Printing.sharePdf(bytes: await build(o, f), filename: fileName(o, f));
  }

  static PdfPageFormat _pageFormat(ReceiptFormat f) => switch (f) {
        ReceiptFormat.thermal58 => PdfPageFormat.roll57,
        ReceiptFormat.thermal80 => PdfPageFormat.roll80,
        ReceiptFormat.invoice => PdfPageFormat.a4,
      };

  // ------------------------------------------------------------------
  // Struk kertas gulung (thermal)
  // ------------------------------------------------------------------
  static Future<Uint8List> _thermal(Map<String, dynamic> o, int mm) async {
    final doc = pw.Document(title: "Struk #${o["id"]}");
    final small = mm < 70;
    final fs = small ? 7.0 : 8.5;
    final base = pw.TextStyle(fontSize: fs);
    final bold = pw.TextStyle(fontSize: fs, fontWeight: pw.FontWeight.bold);
    final p = o["payment"] as Map?;
    final cancelled = o["status"] == "cancelled";

    pw.Widget row(String a, String b, {pw.TextStyle? style}) => pw.Row(
          crossAxisAlignment: pw.CrossAxisAlignment.start,
          children: [
            pw.Expanded(child: pw.Text(a, style: style ?? base)),
            pw.Text(b, style: style ?? base),
          ],
        );
    pw.Widget dash() => pw.Padding(
          padding: const pw.EdgeInsets.symmetric(vertical: 3),
          child: pw.Divider(
              height: 1, thickness: 0.6, borderStyle: pw.BorderStyle.dashed),
        );

    doc.addPage(pw.Page(
      pageFormat: (small ? PdfPageFormat.roll57 : PdfPageFormat.roll80)
          .copyWith(
              marginLeft: 6, marginRight: 6, marginTop: 8, marginBottom: 12),
      build: (_) => pw.Column(
        crossAxisAlignment: pw.CrossAxisAlignment.stretch,
        children: [
          pw.Text(o["branch_name"] ?? "POS Cloud",
              textAlign: pw.TextAlign.center,
              style: pw.TextStyle(
                  fontSize: fs + 3, fontWeight: pw.FontWeight.bold)),
          if (o["branch_address"] != null)
            pw.Text(o["branch_address"],
                textAlign: pw.TextAlign.center, style: base),
          if (o["branch_phone"] != null)
            pw.Text("Telp. ${o["branch_phone"]}",
                textAlign: pw.TextAlign.center, style: base),
          dash(),
          row("No.", "#${o["id"]}"),
          row("Waktu", fmtDateTime(o["order_time"])),
          row("Kasir", "${o["cashier_name"] ?? "-"}"),
          row("Pelanggan", "${o["customer_name"] ?? "Umum"}"),
          dash(),
          for (final it in o["items"] as List) ...[
            pw.Text("${it["name"]}", style: base),
            row("  ${it["quantity"]} x ${rupiah(_n(it["price"]))}",
                rupiah(_n(it["subtotal"]))),
          ],
          dash(),
          if (_n(o["tax"]) > 0) ...[
            row("Subtotal", rupiah(_n(o["subtotal"]))),
            row("Pajak", rupiah(_n(o["tax"]))),
          ],
          row("TOTAL", rupiah(_n(o["total"])),
              style: bold.copyWith(fontSize: fs + 1.5)),
          if (p != null) ...[
            row("Bayar (${methodLabel(p["method"])})",
                rupiah(_n(p["amount_paid"]))),
            if (_n(p["change_amount"]) > 0)
              row("Kembalian", rupiah(_n(p["change_amount"]))),
          ],
          if (_n(o["points_added"]) > 0 && !cancelled) ...[
            dash(),
            row("Poin didapat", "+${o["points_added"]}"),
            if (o["customer_points"] != null)
              row("Total poin", "${o["customer_points"]}"),
          ],
          if (cancelled) ...[
            dash(),
            pw.Text("*** DIBATALKAN ***",
                textAlign: pw.TextAlign.center, style: bold),
            if (o["cancel_reason"] != null)
              pw.Text("${o["cancel_reason"]}",
                  textAlign: pw.TextAlign.center, style: base),
          ],
          dash(),
          pw.Text("Terima kasih atas kunjungan Anda",
              textAlign: pw.TextAlign.center, style: base),
        ],
      ),
    ));
    return doc.save();
  }

  // ------------------------------------------------------------------
  // Invoice A4
  // ------------------------------------------------------------------
  static Future<Uint8List> _invoice(Map<String, dynamic> o) async {
    final doc = pw.Document(title: "Invoice #${o["id"]}");
    const blue = PdfColor.fromInt(0xFF1E4FD8);
    const muted = PdfColor.fromInt(0xFF6B7280);
    final p = o["payment"] as Map?;
    final cancelled = o["status"] == "cancelled";
    final statusText = cancelled
        ? "DIBATALKAN"
        : o["status"] == "paid"
            ? "LUNAS"
            : "BELUM DIBAYAR";
    final statusColor = cancelled
        ? PdfColors.red700
        : o["status"] == "paid"
            ? PdfColors.green700
            : PdfColors.orange700;

    pw.Widget label(String t) =>
        pw.Text(t, style: const pw.TextStyle(color: muted, fontSize: 9));

    pw.Widget sumRow(String a, String b, {bool big = false}) => pw.Padding(
          padding: const pw.EdgeInsets.symmetric(vertical: 2),
          child: pw.Row(children: [
            pw.Expanded(
                child: pw.Text(a,
                    style: big
                        ? const pw.TextStyle(fontWeight: pw.FontWeight.bold)
                        : null)),
            pw.SizedBox(
                width: 120,
                child: pw.Text(b,
                    textAlign: pw.TextAlign.right,
                    style: big
                        ? const pw.TextStyle(
                            fontWeight: pw.FontWeight.bold,
                            fontSize: 13,
                            color: blue)
                        : null)),
          ]),
        );

    doc.addPage(pw.MultiPage(
      pageFormat: PdfPageFormat.a4,
      margin: const pw.EdgeInsets.all(40),
      crossAxisAlignment: pw.CrossAxisAlignment.start,
      footer: (ctx) => pw.Column(
        crossAxisAlignment: pw.CrossAxisAlignment.start,
        children: [
          pw.Divider(color: PdfColors.grey300),
          pw.Row(children: [
            pw.Expanded(
              child: pw.Text(
                  "Terima kasih atas kunjungan Anda. Invoice ini dibuat otomatis "
                  "oleh sistem POS Cloud dan sah tanpa tanda tangan.",
                  style: const pw.TextStyle(color: muted, fontSize: 9)),
            ),
            if (ctx.pagesCount > 1)
              pw.Text("Hal. ${ctx.pageNumber}/${ctx.pagesCount}",
                  style: const pw.TextStyle(color: muted, fontSize: 9)),
          ]),
        ],
      ),
      build: (_) => [
        // Kepala: identitas cabang & judul
        pw.Row(
          crossAxisAlignment: pw.CrossAxisAlignment.start,
          children: [
            pw.Expanded(
              child: pw.Column(
                crossAxisAlignment: pw.CrossAxisAlignment.start,
                children: [
                  pw.Text(o["branch_name"] ?? "POS Cloud",
                      style: const pw.TextStyle(
                          fontSize: 18, fontWeight: pw.FontWeight.bold)),
                  if (o["branch_address"] != null)
                    pw.Text(o["branch_address"],
                        style: const pw.TextStyle(color: muted)),
                  if (o["branch_phone"] != null)
                    pw.Text("Telp. ${o["branch_phone"]}",
                        style: const pw.TextStyle(color: muted)),
                ],
              ),
            ),
            pw.Column(
              crossAxisAlignment: pw.CrossAxisAlignment.end,
              children: [
                pw.Text("INVOICE",
                    style: const pw.TextStyle(
                        fontSize: 26,
                        fontWeight: pw.FontWeight.bold,
                        color: blue)),
                pw.Text("No. INV-${o["id"].toString().padLeft(6, "0")}"),
                pw.SizedBox(height: 6),
                pw.Container(
                  padding:
                      const pw.EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                  decoration: pw.BoxDecoration(
                      border: pw.Border.all(color: statusColor),
                      borderRadius: pw.BorderRadius.circular(4)),
                  child: pw.Text(statusText,
                      style: pw.TextStyle(
                          color: statusColor,
                          fontWeight: pw.FontWeight.bold,
                          fontSize: 9)),
                ),
              ],
            ),
          ],
        ),
        pw.SizedBox(height: 24),
        // Info transaksi
        pw.Row(children: [
          pw.Expanded(
            child: pw.Column(
                crossAxisAlignment: pw.CrossAxisAlignment.start,
                children: [
                  label("Ditagihkan kepada"),
                  pw.Text("${o["customer_name"] ?? "Pelanggan umum"}",
                      style:
                          const pw.TextStyle(fontWeight: pw.FontWeight.bold)),
                ]),
          ),
          pw.Expanded(
            child: pw.Column(
                crossAxisAlignment: pw.CrossAxisAlignment.start,
                children: [
                  label("Tanggal"),
                  pw.Text(fmtDateTime(o["order_time"])),
                ]),
          ),
          pw.Expanded(
            child: pw.Column(
                crossAxisAlignment: pw.CrossAxisAlignment.start,
                children: [
                  label("Kasir"),
                  pw.Text("${o["cashier_name"] ?? "-"}"),
                ]),
          ),
        ]),
        pw.SizedBox(height: 20),
        // Tabel item
        pw.TableHelper.fromTextArray(
          headers: ["No", "Item", "Qty", "Harga", "Subtotal"],
          data: [
            for (final (i, it) in (o["items"] as List).indexed)
              [
                "${i + 1}",
                "${it["name"]}",
                "${it["quantity"]}",
                rupiah(_n(it["price"])),
                rupiah(_n(it["subtotal"])),
              ],
          ],
          headerStyle: const pw.TextStyle(
              color: PdfColors.white, fontWeight: pw.FontWeight.bold),
          headerDecoration: const pw.BoxDecoration(color: blue),
          cellPadding:
              const pw.EdgeInsets.symmetric(horizontal: 8, vertical: 6),
          columnWidths: {
            0: const pw.FixedColumnWidth(36),
            1: const pw.FlexColumnWidth(),
            2: const pw.FixedColumnWidth(40),
            3: const pw.FixedColumnWidth(90),
            4: const pw.FixedColumnWidth(100),
          },
          headerAlignments: {
            0: pw.Alignment.center,
            1: pw.Alignment.centerLeft,
            2: pw.Alignment.center,
            3: pw.Alignment.centerRight,
            4: pw.Alignment.centerRight,
          },
          cellAlignments: {
            0: pw.Alignment.center,
            2: pw.Alignment.center,
            3: pw.Alignment.centerRight,
            4: pw.Alignment.centerRight,
          },
          border: null,
          rowDecoration: const pw.BoxDecoration(
              border:
                  pw.Border(bottom: pw.BorderSide(color: PdfColors.grey300))),
        ),
        pw.SizedBox(height: 12),
        // Ringkasan
        pw.Row(mainAxisAlignment: pw.MainAxisAlignment.end, children: [
          pw.SizedBox(
            width: 240,
            child: pw.Column(
              crossAxisAlignment: pw.CrossAxisAlignment.stretch,
              children: [
                sumRow("Subtotal", rupiah(_n(o["subtotal"]))),
                if (_n(o["tax"]) > 0) sumRow("Pajak", rupiah(_n(o["tax"]))),
                pw.Divider(),
                sumRow("TOTAL", rupiah(_n(o["total"])), big: true),
                if (p != null) ...[
                  pw.SizedBox(height: 6),
                  sumRow("Dibayar (${methodLabel(p["method"])})",
                      rupiah(_n(p["amount_paid"]))),
                  if (_n(p["change_amount"]) > 0)
                    sumRow("Kembalian", rupiah(_n(p["change_amount"]))),
                ],
              ],
            ),
          ),
        ]),
        if (_n(o["points_added"]) > 0 && !cancelled) ...[
          pw.SizedBox(height: 12),
          pw.Text("Poin loyalitas didapat: +${o["points_added"]}"
              "${o["customer_points"] != null ? " (total ${o["customer_points"]})" : ""}"),
        ],
        if (cancelled) ...[
          pw.SizedBox(height: 16),
          pw.Container(
            padding: const pw.EdgeInsets.all(10),
            decoration: pw.BoxDecoration(
                border: pw.Border.all(color: PdfColors.red700)),
            child: pw.Text(
                "Transaksi ini telah DIBATALKAN"
                "${o["cancel_reason"] != null ? ": ${o["cancel_reason"]}" : ""}",
                style: const pw.TextStyle(color: PdfColors.red700)),
          ),
        ],
      ],
    ));
    return doc.save();
  }
}
