import 'package:flutter/foundation.dart' show kDebugMode;
import 'package:flutter/material.dart';
import '../services/api.dart';
import '../theme.dart';
import 'cashier_home.dart';
import 'join_branch.dart';
import 'owner_home.dart';
import 'register_owner.dart';
import 'security.dart' show showTwoFactorLogin;

class LoginScreen extends StatefulWidget {
  /// Petunjuk akun demo; bawaan hanya tampil saat pengembangan (debug).
  final bool showDemoHint;
  const LoginScreen({super.key, this.showDemoHint = kDebugMode});
  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _email = TextEditingController();
  final _pass = TextEditingController();
  bool _loading = false;
  bool _hide = true;
  String? _error;

  Future<void> _login() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      var res = await Api.login(_email.text.trim(), _pass.text.trim());
      if (res["two_factor_required"] == true) {
        // Akun ber-2FA: minta kode 6 digit dari aplikasi autentikator
        if (!mounted) return;
        setState(() => _loading = false);
        final done = await showTwoFactorLogin(context, res["challenge"]);
        if (done == null) return;
        res = done;
      }
      final role = res["user"]["role"];
      if (!mounted) return;
      Navigator.pushReplacement(
        context,
        MaterialPageRoute(
          builder: (_) => role == "pemilik"
              ? OwnerHome(name: res["user"]["name"])
              : CashierHome(
                  name: res["user"]["name"],
                  branchName: res["user"]["branch_name"]),
        ),
      );
    } catch (e) {
      setState(() => _error = e.toString().replaceAll("Exception: ", ""));
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _openJoin() async {
    final email = await Navigator.push<String>(
        context, MaterialPageRoute(builder: (_) => const JoinBranchScreen()));
    if (email != null) _email.text = email;
  }

  void _openRegisterOwner() => Navigator.push(
      context, MaterialPageRoute(builder: (_) => const RegisterOwnerScreen()));

  @override
  Widget build(BuildContext context) {
    final wide = MediaQuery.sizeOf(context).width >= 900;
    final form = _formCard();
    return Scaffold(
      body: Container(
        constraints: const BoxConstraints.expand(),
        decoration: const BoxDecoration(gradient: kBlueGradient),
        child: Stack(children: [
          // ornamen lingkaran lembut di latar
          const Positioned(top: -80, right: -60, child: _Bubble(240)),
          const Positioned(bottom: -100, left: -70, child: _Bubble(280)),
          SafeArea(
            child: Center(
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(24),
                child: wide
                    // Laptop/web: panel identitas di kiri, form di kanan.
                    ? ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 980),
                        child: Row(children: [
                          const Expanded(child: _BrandPanel()),
                          const SizedBox(width: 48),
                          SizedBox(width: 420, child: form),
                        ]),
                      )
                    // HP: satu kolom.
                    : ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 440),
                        child: Column(children: [
                          const BrandLogo(size: 72),
                          const SizedBox(height: 14),
                          const Text("POS Cloud + CRM",
                              style: TextStyle(
                                  color: Colors.white,
                                  fontSize: 24,
                                  fontWeight: FontWeight.w800)),
                          const SizedBox(height: 4),
                          const Text("Kasir & manajemen multi-cabang",
                              style: TextStyle(color: Colors.white70)),
                          const SizedBox(height: 26),
                          form,
                        ]),
                      ),
              ),
            ),
          ),
        ]),
      ),
    );
  }

  Widget _formCard() => Column(children: [
        Container(
          padding: const EdgeInsets.fromLTRB(24, 26, 24, 18),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(22),
            boxShadow: [
              BoxShadow(
                  color: Colors.black.withValues(alpha: 0.18),
                  blurRadius: 30,
                  offset: const Offset(0, 14)),
            ],
          ),
          child: AutofillGroup(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text("Selamat datang",
                    style:
                        TextStyle(fontSize: 22, fontWeight: FontWeight.w800)),
                const SizedBox(height: 4),
                const Text("Masuk untuk melanjutkan ke akun Anda",
                    style: TextStyle(color: AppColors.muted)),
                const SizedBox(height: 22),
                TextField(
                  controller: _email,
                  keyboardType: TextInputType.emailAddress,
                  textInputAction: TextInputAction.next,
                  autofillHints: const [AutofillHints.email],
                  decoration: const InputDecoration(
                    prefixIcon: Icon(Icons.mail_outline_rounded),
                    labelText: "Email",
                  ),
                ),
                const SizedBox(height: 14),
                TextField(
                  controller: _pass,
                  obscureText: _hide,
                  autofillHints: const [AutofillHints.password],
                  onSubmitted: (_) {
                    if (!_loading) _login();
                  },
                  decoration: InputDecoration(
                    prefixIcon: const Icon(Icons.lock_outline_rounded),
                    labelText: "Password",
                    suffixIcon: IconButton(
                      tooltip: _hide ? "Tampilkan" : "Sembunyikan",
                      icon: Icon(_hide
                          ? Icons.visibility_outlined
                          : Icons.visibility_off_outlined),
                      onPressed: () => setState(() => _hide = !_hide),
                    ),
                  ),
                ),
                if (_error != null) ...[
                  const SizedBox(height: 14),
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: AppColors.red.withValues(alpha: 0.08),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Row(children: [
                      const Icon(Icons.error_outline,
                          color: AppColors.red, size: 20),
                      const SizedBox(width: 8),
                      Expanded(
                          child: Text(_error!,
                              style: const TextStyle(color: AppColors.red))),
                    ]),
                  ),
                ],
                const SizedBox(height: 22),
                SizedBox(
                  width: double.infinity,
                  height: 50,
                  child: ElevatedButton(
                    onPressed: _loading ? null : _login,
                    child: _loading
                        ? const SizedBox(
                            width: 22,
                            height: 22,
                            child: CircularProgressIndicator(
                                color: Colors.white, strokeWidth: 2.4))
                        : const Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                                Text("Masuk", style: TextStyle(fontSize: 16)),
                                SizedBox(width: 8),
                                Icon(Icons.arrow_forward_rounded, size: 20),
                              ]),
                  ),
                ),
                const SizedBox(height: 16),
                const Divider(),
                const SizedBox(height: 6),
                Center(
                  child: TextButton.icon(
                    onPressed: _openRegisterOwner,
                    icon: const Icon(Icons.storefront_outlined, size: 18),
                    label: const Text("Punya usaha? Daftar sebagai pemilik"),
                  ),
                ),
                Center(
                  child: TextButton.icon(
                    onPressed: _openJoin,
                    icon: const Icon(Icons.vpn_key_outlined, size: 18),
                    label: const Text("Kasir baru? Daftar dengan kode cabang"),
                  ),
                ),
              ],
            ),
          ),
        ),
        // Petunjuk akun demo hanya tampil saat pengembangan (debug),
        // tidak di APK/web yang dibagikan.
        if (widget.showDemoHint) ...[
          const SizedBox(height: 14),
          const Text(
            "Demo lokal: kasir@coffee.com / kasir123\natau pemilik@coffee.com / pemilik123",
            textAlign: TextAlign.center,
            style: TextStyle(color: Colors.white70, fontSize: 12),
          ),
        ],
      ]);
}

class _Bubble extends StatelessWidget {
  final double size;
  const _Bubble(this.size);
  @override
  Widget build(BuildContext context) => Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: Colors.white.withValues(alpha: 0.07)),
      );
}

/// Panel kiri (layar lebar): identitas & fitur utama aplikasi.
class _BrandPanel extends StatelessWidget {
  const _BrandPanel();

  Widget _feat(IconData i, String t, String s) => Padding(
        padding: const EdgeInsets.only(bottom: 18),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: 0.15),
                borderRadius: BorderRadius.circular(12)),
            child: Icon(i, color: Colors.white, size: 22),
          ),
          const SizedBox(width: 14),
          Expanded(
            child:
                Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(t,
                  style: const TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.w700,
                      fontSize: 15)),
              const SizedBox(height: 2),
              Text(s, style: const TextStyle(color: Colors.white70)),
            ]),
          ),
        ]),
      );

  @override
  Widget build(BuildContext context) => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Row(children: [
            BrandLogo(size: 56),
            SizedBox(width: 14),
            Text("POS Cloud + CRM",
                style: TextStyle(
                    color: Colors.white,
                    fontSize: 22,
                    fontWeight: FontWeight.w800)),
          ]),
          const SizedBox(height: 36),
          const Text("Kelola semua cabang\ndari satu tempat.",
              style: TextStyle(
                  color: Colors.white,
                  fontSize: 38,
                  height: 1.15,
                  fontWeight: FontWeight.w800)),
          const SizedBox(height: 14),
          const Text(
              "Sistem kasir berbasis cloud dengan manajemen pelanggan, "
              "stok bahan baku otomatis, dan laporan real-time.",
              style:
                  TextStyle(color: Colors.white70, fontSize: 15, height: 1.5)),
          const SizedBox(height: 32),
          _feat(Icons.storefront_rounded, "Multi-cabang",
              "Pantau pendapatan tiap cabang secara langsung"),
          _feat(Icons.inventory_2_rounded, "Stok otomatis",
              "Bahan baku berkurang sesuai resep setiap transaksi"),
          _feat(Icons.loyalty_rounded, "CRM & poin loyalitas",
              "Data pelanggan dan riwayat belanja tersimpan rapi"),
        ],
      );
}
