import 'package:flutter/material.dart';
import '../services/api.dart';
import '../theme.dart';
import 'branches.dart' show showSnack;
import 'owner_home.dart';

/// Pendaftaran pemilik usaha baru. Sekaligus membuat cabang pertama
/// (nama usaha), lalu langsung masuk ke dashboard pemilik.
/// Kasir tidak mendaftar di sini, tetapi memakai kode cabang dari pemilik.
class RegisterOwnerScreen extends StatefulWidget {
  const RegisterOwnerScreen({super.key});
  @override
  State<RegisterOwnerScreen> createState() => _RegisterOwnerScreenState();
}

class _RegisterOwnerScreenState extends State<RegisterOwnerScreen> {
  final _name = TextEditingController();
  final _email = TextEditingController();
  final _pass = TextEditingController();
  final _pass2 = TextEditingController();
  final _business = TextEditingController();
  final _address = TextEditingController();
  final _phone = TextEditingController();
  bool _sampleMenu = true;
  bool _hide = true;
  bool _loading = false;
  String? _error;

  Future<void> _submit() async {
    final name = _name.text.trim();
    final email = _email.text.trim();
    final business = _business.text.trim();
    // spasi di awal/akhir (mis. ikut tersalin) diabaikan, sama seperti saat login
    final pass = _pass.text.trim();
    String? err;
    if ([name, email, business, pass].any((s) => s.isEmpty)) {
      err = "Nama, email, password, dan nama usaha wajib diisi";
    } else if (!RegExp(r"^[^@\s]+@[^@\s]+\.[^@\s]+$").hasMatch(email)) {
      err = "Format email tidak valid";
    } else if (pass.length < 6) {
      err = "Password minimal 6 karakter";
    } else if (pass != _pass2.text.trim()) {
      err = "Konfirmasi password tidak sama";
    }
    if (err != null) {
      setState(() => _error = err);
      return;
    }
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final res = await Api.registerOwner(
        name: name,
        email: email,
        password: pass,
        businessName: business,
        address: _address.text.trim(),
        phone: _phone.text.trim(),
        sampleMenu: _sampleMenu,
      );
      if (!mounted) return;
      Navigator.of(context).pushAndRemoveUntil(
        MaterialPageRoute(builder: (_) => OwnerHome(name: res["user"]["name"])),
        (_) => false,
      );
      showSnack(context,
          "Selamat datang! Usaha \"$business\" sudah dibuat sebagai cabang pertama.");
    } catch (e) {
      setState(() => _error = e.toString().replaceAll("Exception: ", ""));
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  InputDecoration _dec(String label, IconData icon, {String? hint}) =>
      InputDecoration(prefixIcon: Icon(icon), labelText: label, hintText: hint);

  Widget _section(String t) => Padding(
        padding: const EdgeInsets.only(top: 8, bottom: 10),
        child: Text(t,
            style: const TextStyle(
                fontWeight: FontWeight.w700, color: AppColors.blueBottom)),
      );

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text("Daftar Pemilik Usaha"),
        backgroundColor: AppColors.blueBottom,
        foregroundColor: Colors.white,
      ),
      body: Bounded(
        maxWidth: 560,
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(20),
          child: AutofillGroup(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Text(
                    "Buat akun pemilik untuk mengelola usaha Anda. Setelah "
                    "mendaftar, Anda bisa menambah cabang, menu, stok, dan "
                    "mengundang kasir memakai kode cabang."),
                const SizedBox(height: 16),
                _section("Data pemilik"),
                TextField(
                  controller: _name,
                  textCapitalization: TextCapitalization.words,
                  autofillHints: const [AutofillHints.name],
                  decoration: _dec("Nama lengkap", Icons.person_outline),
                ),
                const SizedBox(height: 14),
                TextField(
                  controller: _email,
                  keyboardType: TextInputType.emailAddress,
                  autofillHints: const [AutofillHints.email],
                  decoration: _dec("Email (untuk login)", Icons.email_outlined),
                ),
                const SizedBox(height: 14),
                TextField(
                  controller: _pass,
                  obscureText: _hide,
                  autofillHints: const [AutofillHints.newPassword],
                  decoration:
                      _dec("Password (min. 6 karakter)", Icons.lock_outline)
                          .copyWith(
                    suffixIcon: IconButton(
                      tooltip: _hide ? "Tampilkan" : "Sembunyikan",
                      icon: Icon(_hide
                          ? Icons.visibility_outlined
                          : Icons.visibility_off_outlined),
                      onPressed: () => setState(() => _hide = !_hide),
                    ),
                  ),
                ),
                const SizedBox(height: 14),
                TextField(
                  controller: _pass2,
                  obscureText: _hide,
                  decoration:
                      _dec("Ulangi password", Icons.lock_reset_outlined),
                ),
                const SizedBox(height: 10),
                _section("Data usaha (cabang pertama)"),
                TextField(
                  controller: _business,
                  textCapitalization: TextCapitalization.words,
                  decoration: _dec("Nama usaha / cabang", Icons.storefront,
                      hint: "mis. Kopi Senja - Pusat"),
                ),
                const SizedBox(height: 14),
                TextField(
                  controller: _address,
                  textCapitalization: TextCapitalization.sentences,
                  decoration:
                      _dec("Alamat (opsional)", Icons.location_on_outlined),
                ),
                const SizedBox(height: 14),
                TextField(
                  controller: _phone,
                  keyboardType: TextInputType.phone,
                  decoration: _dec(
                      "No. telepon usaha (opsional)", Icons.phone_outlined),
                ),
                const SizedBox(height: 6),
                CheckboxListTile(
                  value: _sampleMenu,
                  onChanged: (v) => setState(() => _sampleMenu = v ?? false),
                  contentPadding: EdgeInsets.zero,
                  controlAffinity: ListTileControlAffinity.leading,
                  title: const Text("Isi menu & stok contoh (coffee shop)"),
                  subtitle: const Text(
                      "Bisa diubah atau dihapus nanti. Kosongkan bila jenis "
                      "usaha Anda berbeda."),
                ),
                if (_error != null) ...[
                  const SizedBox(height: 8),
                  Text(_error!, style: const TextStyle(color: AppColors.red)),
                ],
                const SizedBox(height: 18),
                SizedBox(
                  height: 50,
                  child: ElevatedButton(
                    onPressed: _loading ? null : _submit,
                    child: _loading
                        ? const SizedBox(
                            width: 22,
                            height: 22,
                            child: CircularProgressIndicator(
                                color: Colors.white, strokeWidth: 2.4))
                        : const Text("Daftar & Masuk",
                            style: TextStyle(fontSize: 16)),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
