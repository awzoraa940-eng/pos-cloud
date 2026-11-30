import 'package:flutter/foundation.dart' show kDebugMode;
import 'package:flutter/material.dart';
import '../services/api.dart';
import '../theme.dart';
import 'cashier_home.dart';
import 'join_branch.dart';
import 'owner_home.dart';

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});
  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _email = TextEditingController();
  final _pass = TextEditingController();
  bool _loading = false;
  String? _error;

  Future<void> _login() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final res = await Api.login(_email.text.trim(), _pass.text);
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

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Container(
        decoration: const BoxDecoration(gradient: kBlueGradient),
        child: SafeArea(
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(28),
              child: Column(
                children: [
                  const SizedBox(height: 20),
                  const Icon(Icons.shopping_cart_checkout,
                      size: 72, color: Colors.white),
                  const SizedBox(height: 8),
                  const Text("POS Cloud + CRM",
                      style: TextStyle(
                          color: Colors.white,
                          fontSize: 22,
                          fontWeight: FontWeight.bold)),
                  const SizedBox(height: 28),
                  ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 420),
                      child: Card(
                        color: Colors.white,
                        shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(16)),
                        child: Padding(
                          padding: const EdgeInsets.all(20),
                          child: Column(
                            children: [
                              TextField(
                                controller: _email,
                                decoration: const InputDecoration(
                                  prefixIcon: Icon(Icons.person_outline),
                                  labelText: "Email",
                                  border: OutlineInputBorder(),
                                ),
                              ),
                              const SizedBox(height: 14),
                              TextField(
                                controller: _pass,
                                obscureText: true,
                                decoration: const InputDecoration(
                                  prefixIcon: Icon(Icons.lock_outline),
                                  labelText: "Password",
                                  border: OutlineInputBorder(),
                                ),
                              ),
                              if (_error != null) ...[
                                const SizedBox(height: 12),
                                Text(_error!,
                                    style: const TextStyle(color: Colors.red)),
                              ],
                              const SizedBox(height: 18),
                              SizedBox(
                                width: double.infinity,
                                height: 48,
                                child: ElevatedButton(
                                  onPressed: _loading ? null : _login,
                                  style: ElevatedButton.styleFrom(
                                    backgroundColor: AppColors.green,
                                    foregroundColor: Colors.white,
                                    shape: RoundedRectangleBorder(
                                        borderRadius:
                                            BorderRadius.circular(24)),
                                  ),
                                  child: _loading
                                      ? const SizedBox(
                                          width: 22,
                                          height: 22,
                                          child: CircularProgressIndicator(
                                              color: Colors.white,
                                              strokeWidth: 2))
                                      : const Text("Login",
                                          style: TextStyle(fontSize: 16)),
                                ),
                              ),
                            ],
                          ),
                        ),
                      )),
                  const SizedBox(height: 12),
                  TextButton.icon(
                    onPressed: () async {
                      final email = await Navigator.push<String>(
                          context,
                          MaterialPageRoute(
                              builder: (_) => const JoinBranchScreen()));
                      if (email != null) _email.text = email;
                    },
                    style: TextButton.styleFrom(foregroundColor: Colors.white),
                    icon: const Icon(Icons.vpn_key_outlined),
                    label: const Text("Kasir baru? Daftar dengan kode cabang"),
                  ),
                  // Petunjuk akun demo hanya tampil saat pengembangan (debug),
                  // tidak di APK/web yang dibagikan.
                  if (kDebugMode) ...[
                    const SizedBox(height: 8),
                    const Text(
                      "Demo lokal: kasir@coffee.com / kasir123\natau pemilik@coffee.com / pemilik123",
                      textAlign: TextAlign.center,
                      style: TextStyle(color: Colors.white70, fontSize: 12),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
