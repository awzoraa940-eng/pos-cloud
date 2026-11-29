import 'dart:convert';
import 'package:http/http.dart' as http;

/// Layanan komunikasi dengan backend Flask.
///
/// Alamat server diatur saat build/run lewat --dart-define=API_URL=...
/// (tanpa perlu mengubah kode):
/// - Emulator Android (default) : http://10.0.2.2:5000  (alias laptop/host)
/// - HP fisik, server di laptop : http://<IP-laptop-di-WiFi>:5000
/// - Server cloud               : https://<domain-backend-anda>
///
/// Contoh:
///   flutter run --dart-define=API_URL=http://192.168.100.215:5000
///   flutter build apk --release --dart-define=API_URL=https://pos.example.com
class Api {
  static const String baseUrl =
      String.fromEnvironment("API_URL", defaultValue: "http://10.0.2.2:5000");

  static String? _token; // token JWT setelah login
  static String? get token => _token;
  static Map<String, dynamic>? user; // data user yang login (termasuk cabang)

  static Map<String, String> _headers({bool auth = true}) {
    final h = {"Content-Type": "application/json"};
    if (auth && _token != null) h["Authorization"] = "Bearer $_token";
    return h;
  }

  // ---------------- AUTH ----------------
  static Future<Map<String, dynamic>> login(String email, String password) async {
    final r = await http.post(
      Uri.parse("$baseUrl/auth/login"),
      headers: _headers(auth: false),
      body: jsonEncode({"email": email, "password": password}),
    );
    final data = jsonDecode(r.body);
    if (r.statusCode == 200) {
      _token = data["token"];
      user = Map<String, dynamic>.from(data["user"]);
      return data;
    }
    throw Exception(data["error"] ?? "Login gagal");
  }

  static void logout() {
    _token = null;
    user = null;
  }

  // ---------------- HELPER ----------------
  static Uri _uri(String path, [Map<String, dynamic>? q]) {
    final params = <String, String>{};
    q?.forEach((k, v) {
      if (v != null) params[k] = v.toString();
    });
    return Uri.parse("$baseUrl$path")
        .replace(queryParameters: params.isEmpty ? null : params);
  }

  static dynamic _handle(http.Response r, String fallbackError) {
    final data = r.body.isEmpty ? null : jsonDecode(r.body);
    if (r.statusCode >= 200 && r.statusCode < 300) return data;
    throw Exception((data is Map ? data["error"] : null) ?? fallbackError);
  }

  static Future<dynamic> _get(String path, String err,
          [Map<String, dynamic>? q]) async =>
      _handle(await http.get(_uri(path, q), headers: _headers()), err);

  static Future<dynamic> _send(String method, String path,
      Map<String, dynamic> body, String err) async {
    final req = http.Request(method, _uri(path))
      ..headers.addAll(_headers())
      ..body = jsonEncode(body);
    final res = await http.Response.fromStream(await req.send());
    return _handle(res, err);
  }

  // ---------------- MENU ----------------
  static Future<List<dynamic>> getMenu() async {
    final r = await http.get(Uri.parse("$baseUrl/menu"), headers: _headers());
    if (r.statusCode == 200) return jsonDecode(r.body);
    throw Exception("Gagal memuat menu");
  }

  // ---------------- ORDERS ----------------
  static Future<Map<String, dynamic>> createOrder(
      List<Map<String, dynamic>> items, {int? customerId}) async {
    final Map<String, dynamic> body = {"items": items};
    if (customerId != null) body["customer_id"] = customerId;
    final r = await http.post(
      Uri.parse("$baseUrl/orders"),
      headers: _headers(),
      body: jsonEncode(body),
    );
    final data = jsonDecode(r.body);
    if (r.statusCode == 201) return data;
    throw Exception(data["error"] ?? "Gagal membuat pesanan");
  }

  // ---------------- PAYMENTS ----------------
  static Future<Map<String, dynamic>> pay(int orderId, String method,
      {double? amountPaid}) async {
    final Map<String, dynamic> body = {"order_id": orderId, "method": method};
    if (amountPaid != null) body["amount_paid"] = amountPaid;
    final r = await http.post(
      Uri.parse("$baseUrl/payments"),
      headers: _headers(),
      body: jsonEncode(body),
    );
    final data = jsonDecode(r.body);
    if (r.statusCode == 201) return data;
    throw Exception(data["error"] ?? "Pembayaran gagal");
  }

  // ---------------- INVENTORY ----------------
  static Future<List<dynamic>> getInventory() async {
    final r = await http.get(Uri.parse("$baseUrl/inventory"), headers: _headers());
    if (r.statusCode == 200) return jsonDecode(r.body);
    throw Exception("Gagal memuat stok");
  }

  // ---------------- REPORTS ----------------
  static Future<Map<String, dynamic>> dailyReport({int? branchId}) async =>
      await _get("/reports/daily", "Gagal memuat laporan",
          {"branch_id": branchId});

  /// Ringkasan semua cabang (pendapatan & transaksi hari ini per cabang).
  static Future<Map<String, dynamic>> branchReport() async =>
      await _get("/reports/branches", "Gagal memuat laporan cabang");

  // ---------------- CABANG (MULTI-CABANG) ----------------
  static Future<List<dynamic>> getBranches() async =>
      await _get("/branches", "Gagal memuat cabang");

  static Future<void> createBranch(String name,
          {String? address, String? phone}) async =>
      await _send("POST", "/branches",
          {"name": name, "address": address, "phone": phone},
          "Gagal menambah cabang");

  static Future<void> updateBranch(int id, Map<String, dynamic> body) async =>
      await _send("PUT", "/branches/$id", body, "Gagal memperbarui cabang");

  static Future<void> deleteBranch(int id) async =>
      await _send("DELETE", "/branches/$id", {}, "Gagal menghapus cabang");

  /// Daftar kasir cabang + penjualan masing-masing hari ini.
  static Future<List<dynamic>> getCashiers(int branchId) async =>
      await _get("/branches/$branchId/cashiers", "Gagal memuat kasir");

  static Future<void> createCashier(
          int branchId, String name, String email, String password) async =>
      await _send("POST", "/branches/$branchId/cashiers",
          {"name": name, "email": email, "password": password},
          "Gagal membuat akun kasir");

  /// body boleh berisi: name, password, is_active, branch_id (pindah cabang)
  static Future<void> updateCashier(
          int branchId, int userId, Map<String, dynamic> body) async =>
      await _send("PUT", "/branches/$branchId/cashiers/$userId", body,
          "Gagal memperbarui kasir");

  /// Daftar transaksi hari ini (bisa difilter per cabang / per kasir).
  static Future<List<dynamic>> getOrders({int? branchId, int? userId}) async =>
      await _get("/orders", "Gagal memuat transaksi",
          {"branch_id": branchId, "user_id": userId});

  // ---------------- CUSTOMERS (CRM) ----------------
  static Future<List<dynamic>> getCustomers() async {
    final r = await http.get(Uri.parse("$baseUrl/customers"), headers: _headers());
    if (r.statusCode == 200) return jsonDecode(r.body);
    throw Exception("Gagal memuat pelanggan");
  }
}
