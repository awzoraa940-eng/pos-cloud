import 'dart:convert';
import 'package:http/http.dart' as http;

/// Layanan komunikasi dengan backend Flask.
///
/// Default: server cloud (Aiven Runtime). Untuk menguji backend di laptop,
/// timpa lewat --dart-define=API_URL=... (tanpa perlu mengubah kode):
///   flutter run --dart-define=API_URL=http://10.0.2.2:5000   (emulator)
/// Catatan: alamat http:// (bukan https) hanya bisa dipakai di build debug.
class Api {
  static const String baseUrl = String.fromEnvironment("API_URL",
      defaultValue: "https://surely-mint-pelican.eur-1.aiven.app");

  static String? _token; // token JWT setelah login
  static String? get token => _token;
  static Map<String, dynamic>? user; // data user yang login (termasuk cabang)

  static Map<String, String> _headers({bool auth = true}) {
    final h = {"Content-Type": "application/json"};
    if (auth && _token != null) h["Authorization"] = "Bearer $_token";
    return h;
  }

  // ---------------- AUTH ----------------
  /// Login langkah 1. Bila akun memakai autentikasi dua faktor, respons berisi
  /// `two_factor_required: true` dan `challenge`; lanjutkan dengan [login2fa].
  static Future<Map<String, dynamic>> login(
      String email, String password) async {
    final r = await http.post(
      Uri.parse("$baseUrl/auth/login"),
      headers: _headers(auth: false),
      body: jsonEncode({"email": email, "password": password}),
    );
    final data = jsonDecode(r.body);
    if (r.statusCode == 200) {
      if (data["two_factor_required"] == true) {
        return Map<String, dynamic>.from(data);
      }
      _token = data["token"];
      user = Map<String, dynamic>.from(data["user"]);
      return data;
    }
    throw Exception(data["error"] ?? "Login gagal");
  }

  /// Login langkah 2: kode 6 digit dari aplikasi autentikator.
  static Future<Map<String, dynamic>> login2fa(
      String challenge, String code) async {
    final r = await http.post(
      Uri.parse("$baseUrl/auth/login/verify"),
      headers: _headers(auth: false),
      body: jsonEncode({"challenge": challenge, "code": code.trim()}),
    );
    final data = jsonDecode(r.body);
    if (r.statusCode == 200) {
      _token = data["token"];
      user = Map<String, dynamic>.from(data["user"]);
      return data;
    }
    throw Exception(data["error"] ?? "Verifikasi gagal");
  }

  // ---------------- AUTENTIKASI DUA FAKTOR (pemilik) ----------------
  static Future<bool> twoFactorEnabled() async =>
      (await _get(
          "/auth/two-factor", "Gagal memuat status keamanan"))["enabled"] ==
      true;

  /// Kunci baru (belum aktif): {secret, otpauth_uri} untuk QR code.
  static Future<Map<String, dynamic>> twoFactorSetup() async =>
      Map<String, dynamic>.from(await _send(
          "POST", "/auth/two-factor/setup", {}, "Gagal memulai pengaturan"));

  static Future<void> twoFactorEnable(String code) async => await _send("POST",
      "/auth/two-factor/enable", {"code": code.trim()}, "Gagal mengaktifkan");

  static Future<void> twoFactorDisable(String password, String code) async =>
      await _send(
          "POST",
          "/auth/two-factor/disable",
          {"password": password.trim(), "code": code.trim()},
          "Gagal mematikan");

  /// Kasir mendaftar sendiri memakai kode cabang dari pemilik.
  /// Mengembalikan nama cabang; akun baru menunggu persetujuan pemilik.
  static Future<String> joinBranch(
      String name, String email, String password, String code) async {
    final r = await http.post(
      Uri.parse("$baseUrl/auth/join"),
      headers: _headers(auth: false),
      body: jsonEncode({
        "name": name,
        "email": email,
        "password": password,
        "join_code": code,
      }),
    );
    final data = jsonDecode(r.body);
    if (r.statusCode == 201) return data["branch_name"] ?? "";
    throw Exception(data["error"] ?? "Pendaftaran gagal");
  }

  /// Pemilik usaha mendaftar sendiri + cabang pertama. Langsung login.
  /// sampleMenu: isi menu & stok contoh coffee shop di cabang pertama.
  static Future<Map<String, dynamic>> registerOwner({
    required String name,
    required String email,
    required String password,
    required String businessName,
    String? address,
    String? phone,
    bool sampleMenu = false,
  }) async {
    final r = await http.post(
      Uri.parse("$baseUrl/auth/register-owner"),
      headers: _headers(auth: false),
      body: jsonEncode({
        "name": name,
        "email": email,
        "password": password,
        "business_name": businessName,
        "address": address,
        "phone": phone,
        "sample_menu": sampleMenu,
      }),
    );
    final data = jsonDecode(r.body);
    if (r.statusCode == 201) {
      _token = data["token"];
      user = Map<String, dynamic>.from(data["user"]);
      return data;
    }
    throw Exception(data["error"] ?? "Pendaftaran gagal");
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

  static Future<dynamic> _send(
      String method, String path, Map<String, dynamic> body, String err) async {
    final req = http.Request(method, _uri(path))
      ..headers.addAll(_headers())
      ..body = jsonEncode(body);
    final res = await http.Response.fromStream(await req.send());
    return _handle(res, err);
  }

  // ---------------- MENU ----------------
  /// Kasir: menu cabangnya. Pemilik: semua cabang, atau satu cabang (branchId).
  static Future<List<dynamic>> getMenu({int? branchId}) async =>
      await _get("/menu", "Gagal memuat menu", {"branch_id": branchId});

  /// body: branch_id, name, category, price, description, is_available
  static Future<void> createMenu(Map<String, dynamic> body) async =>
      await _send("POST", "/menu", body, "Gagal menambah menu");

  static Future<void> updateMenu(int id, Map<String, dynamic> body) async =>
      await _send("PUT", "/menu/$id", body, "Gagal memperbarui menu");

  static Future<void> deleteMenu(int id) async =>
      await _send("DELETE", "/menu/$id", {}, "Gagal menghapus menu");

  // ---------------- ORDERS ----------------
  static Future<Map<String, dynamic>> createOrder(
      List<Map<String, dynamic>> items,
      {int? customerId}) async {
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
  static Future<List<dynamic>> getInventory({int? branchId}) async =>
      await _get("/inventory", "Gagal memuat stok", {"branch_id": branchId});

  /// body: branch_id, name, quantity, unit, minimum_stock, cost_per_unit
  static Future<void> createInventory(Map<String, dynamic> body) async =>
      await _send("POST", "/inventory", body, "Gagal menambah bahan");

  static Future<void> updateInventory(
          int id, Map<String, dynamic> body) async =>
      await _send("PUT", "/inventory/$id", body, "Gagal memperbarui stok");

  static Future<void> deleteInventory(int id) async =>
      await _send("DELETE", "/inventory/$id", {}, "Gagal menghapus bahan");

  // ---------------- REPORTS ----------------
  static Future<Map<String, dynamic>> dailyReport({int? branchId}) async =>
      await _get(
          "/reports/daily", "Gagal memuat laporan", {"branch_id": branchId});

  /// Ringkasan semua cabang (pendapatan & transaksi hari ini per cabang).
  static Future<Map<String, dynamic>> branchReport() async =>
      await _get("/reports/branches", "Gagal memuat laporan cabang");

  // ---------------- CABANG (MULTI-CABANG) ----------------
  static Future<List<dynamic>> getBranches() async =>
      await _get("/branches", "Gagal memuat cabang");

  /// copyFromBranchId: salin menu & stok dari cabang lain (null = mulai kosong)
  static Future<void> createBranch(String name,
          {String? address, String? phone, int? copyFromBranchId}) async =>
      await _send(
          "POST",
          "/branches",
          {
            "name": name,
            "address": address,
            "phone": phone,
            "copy_from_branch_id": copyFromBranchId,
          },
          "Gagal menambah cabang");

  /// Detail cabang, termasuk kode cabang (join_code) untuk pendaftaran kasir.
  static Future<Map<String, dynamic>> getBranch(int id) async =>
      Map<String, dynamic>.from(
          await _get("/branches/$id", "Gagal memuat cabang"));

  /// Ganti kode cabang; kode lama langsung tidak berlaku.
  static Future<String> regenerateJoinCode(int branchId) async => (await _send(
      "POST",
      "/branches/$branchId/join-code",
      {},
      "Gagal mengganti kode"))["join_code"];

  static Future<void> approveCashier(int branchId, int userId) async =>
      await _send("POST", "/branches/$branchId/cashiers/$userId/approve", {},
          "Gagal menyetujui kasir");

  static Future<void> rejectCashier(int branchId, int userId) async =>
      await _send("DELETE", "/branches/$branchId/cashiers/$userId", {},
          "Gagal menolak pendaftaran");

  static Future<void> updateBranch(int id, Map<String, dynamic> body) async =>
      await _send("PUT", "/branches/$id", body, "Gagal memperbarui cabang");

  static Future<void> deleteBranch(int id) async =>
      await _send("DELETE", "/branches/$id", {}, "Gagal menghapus cabang");

  /// Daftar kasir cabang + penjualan masing-masing hari ini.
  static Future<List<dynamic>> getCashiers(int branchId) async =>
      await _get("/branches/$branchId/cashiers", "Gagal memuat kasir");

  static Future<void> createCashier(
          int branchId, String name, String email, String password) async =>
      await _send(
          "POST",
          "/branches/$branchId/cashiers",
          {"name": name, "email": email, "password": password},
          "Gagal membuat akun kasir");

  /// body boleh berisi: name, password, is_active, branch_id (pindah cabang)
  static Future<void> updateCashier(
          int branchId, int userId, Map<String, dynamic> body) async =>
      await _send("PUT", "/branches/$branchId/cashiers/$userId", body,
          "Gagal memperbarui kasir");

  /// Daftar transaksi per tanggal (default hari ini), bisa difilter per
  /// cabang / per kasir. date: "YYYY-MM-DD".
  static Future<List<dynamic>> getOrders(
          {int? branchId, int? userId, String? date}) async =>
      await _get("/orders", "Gagal memuat transaksi",
          {"branch_id": branchId, "user_id": userId, "date": date});

  /// Detail transaksi untuk struk: item, pembayaran, pelanggan, info batal.
  static Future<Map<String, dynamic>> getOrder(int id) async =>
      Map<String, dynamic>.from(
          await _get("/orders/$id", "Gagal memuat transaksi"));

  /// Batalkan transaksi. Transaksi lunas wajib diberi alasan; stok bahan
  /// dikembalikan & poin pelanggan ditarik kembali.
  static Future<void> cancelOrder(int id, String reason) async => await _send(
      "POST", "/orders/$id/cancel", {"reason": reason}, "Gagal membatalkan");

  // ---------------- RESEP MENU ----------------
  static Future<List<dynamic>> getRecipe(int menuId) async =>
      await _get("/menu/$menuId/recipe", "Gagal memuat resep");

  /// items: [{"inventory_id": 1, "quantity": 0.018}, ...]
  static Future<void> saveRecipe(
          int menuId, List<Map<String, dynamic>> items) async =>
      await _send("PUT", "/menu/$menuId/recipe", {"items": items},
          "Gagal menyimpan resep");

  // ---------------- CUSTOMERS (CRM) ----------------
  /// Daftar pelanggan + statistik (kunjungan, total belanja). q: nama / no. HP
  static Future<List<dynamic>> getCustomers({String? q}) async => await _get(
      "/customers",
      "Gagal memuat pelanggan",
      {"q": (q == null || q.isEmpty) ? null : q});

  static Future<Map<String, dynamic>> getCustomer(int id) async =>
      Map<String, dynamic>.from(
          await _get("/customers/$id", "Gagal memuat pelanggan"));

  /// body: name, phone, email. Mengembalikan data pelanggan baru.
  static Future<Map<String, dynamic>> createCustomer(
          Map<String, dynamic> body) async =>
      Map<String, dynamic>.from((await _send(
          "POST", "/customers", body, "Gagal menambah pelanggan"))["customer"]);

  static Future<void> updateCustomer(int id, Map<String, dynamic> body) async =>
      await _send("PUT", "/customers/$id", body, "Gagal memperbarui pelanggan");

  /// Riwayat belanja pelanggan di semua cabang.
  static Future<List<dynamic>> customerHistory(int id) async =>
      await _get("/customers/$id/history", "Gagal memuat riwayat");
}
