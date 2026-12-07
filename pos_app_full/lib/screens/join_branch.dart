import 'package:flutter/material.dart';
import '../services/api.dart';
import '../theme.dart';

/// Pendaftaran kasir memakai kode cabang dari pemilik.
/// Setelah mendaftar, akun menunggu persetujuan pemilik sebelum bisa login.
class JoinBranchScreen extends StatefulWidget {
  const JoinBranchScreen({super.key});
  @override
  State<JoinBranchScreen> createState() => _JoinBranchScreenState();
}

class _JoinBranchScreenState extends State<JoinBranchScreen> {
  final _code = TextEditingController();
  final _name = TextEditingController();
  final _email = TextEditingController();
  final _pass = TextEditingController();
  bool _loading = false;
  String? _error;

  Future<void> _submit() async {
    final code = _code.text.trim();
    final name = _name.text.trim();
    final email = _email.text.trim();
    // spasi di awal/akhir (mis. ikut tersalin) diabaikan, sama seperti saat login
    final pass = _pass.text.trim();
    if ([code, name, email, pass].any((s) => s.isEmpty)) {
      setState(() => _error = "Semua kolom wajib diisi");
      return;
    }
    if (pass.length < 6) {
      setState(() => _error = "Password minimal 6 karakter");
      return;
    }
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final branch = await Api.joinBranch(name, email, pass, code);
      if (!mounted) return;
      await showDialog<void>(
        context: context,
        builder: (ctx) => AlertDialog(
          icon:
              const Icon(Icons.hourglass_top, color: AppColors.green, size: 40),
          title: const Text("Pendaftaran terkirim"),
          content: Text("Anda mendaftar sebagai kasir di \"$branch\".\n\n"
              "Minta pemilik membuka cabang tersebut di aplikasinya dan "
              "menekan \"Setujui\". Setelah itu Anda bisa login dengan "
              "email $email."),
          actions: [
            FilledButton(
                onPressed: () => Navigator.pop(ctx), child: const Text("OK")),
          ],
        ),
      );
      if (mounted) Navigator.pop(context, email);
    } catch (e) {
      setState(() => _error = e.toString().replaceAll("Exception: ", ""));
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  InputDecoration _dec(String label, IconData icon, {String? hint}) =>
      InputDecoration(
        prefixIcon: Icon(icon),
        labelText: label,
        hintText: hint,
      );

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text("Daftar Kasir"),
        backgroundColor: AppColors.blueBottom,
        foregroundColor: Colors.white,
      ),
      body: Bounded(
          maxWidth: 520,
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Text(
                  "Minta kode cabang ke pemilik usaha, lalu isi data di bawah. "
                  "Akun Anda bisa dipakai setelah disetujui pemilik.",
                ),
                const SizedBox(height: 20),
                TextField(
                  controller: _code,
                  textCapitalization: TextCapitalization.characters,
                  style: const TextStyle(
                      letterSpacing: 2, fontWeight: FontWeight.bold),
                  decoration: _dec("Kode cabang", Icons.vpn_key_outlined,
                      hint: "mis. AB7K-M2QX"),
                ),
                const SizedBox(height: 14),
                TextField(
                  controller: _name,
                  textCapitalization: TextCapitalization.words,
                  decoration: _dec("Nama lengkap", Icons.person_outline),
                ),
                const SizedBox(height: 14),
                TextField(
                  controller: _email,
                  keyboardType: TextInputType.emailAddress,
                  decoration: _dec("Email (untuk login)", Icons.email_outlined),
                ),
                const SizedBox(height: 14),
                TextField(
                  controller: _pass,
                  obscureText: true,
                  decoration:
                      _dec("Password (min. 6 karakter)", Icons.lock_outline),
                ),
                if (_error != null) ...[
                  const SizedBox(height: 12),
                  Text(_error!, style: const TextStyle(color: AppColors.red)),
                ],
                const SizedBox(height: 20),
                SizedBox(
                  height: 48,
                  child: ElevatedButton(
                    onPressed: _loading ? null : _submit,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppColors.green,
                      foregroundColor: Colors.white,
                      shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(24)),
                    ),
                    child: _loading
                        ? const SizedBox(
                            width: 22,
                            height: 22,
                            child: CircularProgressIndicator(
                                color: Colors.white, strokeWidth: 2))
                        : const Text("Daftar", style: TextStyle(fontSize: 16)),
                  ),
                ),
              ],
            ),
          )),
    );
  }
}
