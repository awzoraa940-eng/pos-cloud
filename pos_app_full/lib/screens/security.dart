import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:qr_flutter/qr_flutter.dart';

import '../services/api.dart';
import '../theme.dart';
import 'branches.dart' show errText, showSnack;

/// Kolom kode 6 digit dari aplikasi autentikator.
class OtpField extends StatelessWidget {
  final TextEditingController controller;
  final ValueChanged<String>? onSubmitted;
  final bool autofocus;
  const OtpField(
      {super.key,
      required this.controller,
      this.onSubmitted,
      this.autofocus = false});

  @override
  Widget build(BuildContext context) => TextField(
        controller: controller,
        autofocus: autofocus,
        keyboardType: TextInputType.number,
        maxLength: 6,
        textAlign: TextAlign.center,
        autofillHints: const [AutofillHints.oneTimeCode],
        inputFormatters: [FilteringTextInputFormatter.digitsOnly],
        style: const TextStyle(
            fontSize: 26, letterSpacing: 10, fontWeight: FontWeight.w700),
        decoration: const InputDecoration(
            counterText: "", hintText: "000000", labelText: "Kode 6 digit"),
        onSubmitted: onSubmitted,
      );
}

// =====================================================================
// Login langkah 2: kode verifikasi
// =====================================================================
/// Mengembalikan respons login (token & user) bila kode benar, atau null.
Future<Map<String, dynamic>?> showTwoFactorLogin(
        BuildContext context, String challenge) =>
    showDialog<Map<String, dynamic>>(
      context: context,
      barrierDismissible: false,
      builder: (_) => TwoFactorLoginDialog(challenge: challenge),
    );

class TwoFactorLoginDialog extends StatefulWidget {
  final String challenge;
  const TwoFactorLoginDialog({super.key, required this.challenge});
  @override
  State<TwoFactorLoginDialog> createState() => _TwoFactorLoginDialogState();
}

class _TwoFactorLoginDialogState extends State<TwoFactorLoginDialog> {
  final _code = TextEditingController();
  bool _loading = false;
  String? _error;

  Future<void> _verify() async {
    if (_code.text.length != 6) {
      setState(() => _error = "Masukkan 6 digit kode");
      return;
    }
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final res = await Api.login2fa(widget.challenge, _code.text);
      if (mounted) Navigator.pop(context, res);
    } catch (e) {
      setState(() {
        _error = errText(e);
        _code.clear();
      });
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
        icon: const Icon(Icons.verified_user_rounded,
            size: 40, color: AppColors.blueBottom),
        title: const Text("Verifikasi dua langkah"),
        content: SizedBox(
          width: 340,
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            const Text(
                "Buka aplikasi autentikator di HP Anda, lalu masukkan kode "
                "6 digit untuk POS Cloud.",
                textAlign: TextAlign.center),
            const SizedBox(height: 16),
            OtpField(
                controller: _code,
                autofocus: true,
                onSubmitted: (_) {
                  if (!_loading) _verify();
                }),
            if (_error != null) ...[
              const SizedBox(height: 10),
              Text(_error!,
                  textAlign: TextAlign.center,
                  style: const TextStyle(color: AppColors.red)),
            ],
          ]),
        ),
        actions: [
          TextButton(
              onPressed: _loading ? null : () => Navigator.pop(context),
              child: const Text("Batal")),
          FilledButton(
            onPressed: _loading ? null : _verify,
            child: _loading
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(
                        strokeWidth: 2, color: Colors.white))
                : const Text("Verifikasi"),
          ),
        ],
      );
}

// =====================================================================
// Halaman Keamanan Akun (pemilik)
// =====================================================================
class SecurityScreen extends StatefulWidget {
  const SecurityScreen({super.key});
  @override
  State<SecurityScreen> createState() => _SecurityScreenState();
}

class _SecurityScreenState extends State<SecurityScreen> {
  bool? _enabled;
  Map<String, dynamic>? _setup; // {secret, otpauth_uri} saat pengaturan
  final _code = TextEditingController();
  bool _busy = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final e = await Api.twoFactorEnabled();
      if (mounted) setState(() => _enabled = e);
    } catch (e) {
      if (mounted) setState(() => _error = errText(e));
    }
  }

  Future<void> _run(Future<void> Function() f) async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await f();
    } catch (e) {
      if (mounted) setState(() => _error = errText(e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _start() => _run(() async {
        final s = await Api.twoFactorSetup();
        setState(() => _setup = s);
      });

  Future<void> _enable() => _run(() async {
        if (_code.text.length != 6) throw Exception("Masukkan 6 digit kode");
        await Api.twoFactorEnable(_code.text);
        _code.clear();
        setState(() {
          _enabled = true;
          _setup = null;
        });
        if (mounted) {
          showSnack(context,
              "Autentikasi dua faktor aktif. Login berikutnya memerlukan kode.");
        }
      });

  Future<void> _disable() async {
    final pass = TextEditingController();
    final code = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text("Matikan autentikasi dua faktor?"),
        content: SizedBox(
          width: 340,
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            const Text(
                "Login hanya akan memakai password. Masukkan password dan "
                "kode dari aplikasi autentikator untuk konfirmasi."),
            const SizedBox(height: 14),
            TextField(
                controller: pass,
                obscureText: true,
                decoration: const InputDecoration(
                    labelText: "Password",
                    prefixIcon: Icon(Icons.lock_outline))),
            const SizedBox(height: 12),
            OtpField(controller: code),
          ]),
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text("Batal")),
          FilledButton(
              style: FilledButton.styleFrom(backgroundColor: AppColors.red),
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text("Matikan")),
        ],
      ),
    );
    if (ok != true) return;
    await _run(() async {
      await Api.twoFactorDisable(pass.text, code.text);
      setState(() => _enabled = false);
      if (mounted) showSnack(context, "Autentikasi dua faktor dimatikan");
    });
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(
          title: const Text("Keamanan Akun"),
          backgroundColor: AppColors.blueBottom,
          foregroundColor: Colors.white,
        ),
        body: _enabled == null && _error == null
            ? const Center(child: CircularProgressIndicator())
            : Bounded(
                maxWidth: 560,
                child: ListView(padding: const EdgeInsets.all(16), children: [
                  _statusCard(),
                  if (_setup != null) _setupCard(),
                  if (_error != null)
                    Padding(
                      padding: const EdgeInsets.only(top: 12),
                      child: Text(_error!,
                          textAlign: TextAlign.center,
                          style: const TextStyle(color: AppColors.red)),
                    ),
                ]),
              ),
      );

  Widget _statusCard() {
    final on = _enabled == true;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(18),
        child:
            Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Row(children: [
            IconTile(on ? Icons.verified_user_rounded : Icons.shield_outlined,
                color: on ? AppColors.green : AppColors.orange),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text("Autentikasi dua faktor",
                        style: TextStyle(
                            fontWeight: FontWeight.w700, fontSize: 16)),
                    Text(on ? "Aktif" : "Belum aktif",
                        style: TextStyle(
                            color: on ? AppColors.green : AppColors.orange,
                            fontWeight: FontWeight.w600)),
                  ]),
            ),
          ]),
          const SizedBox(height: 12),
          Text(
            on
                ? "Setiap login ke akun pemilik memerlukan password dan kode "
                    "6 digit dari aplikasi autentikator di HP Anda."
                : "Lindungi akun pemilik dengan lapisan kedua: selain "
                    "password, login juga memerlukan kode 6 digit yang berubah "
                    "setiap 30 detik di aplikasi autentikator (mis. Google "
                    "Authenticator atau Microsoft Authenticator).",
            style: const TextStyle(color: AppColors.muted),
          ),
          if (_setup == null) ...[
            const SizedBox(height: 16),
            on
                ? OutlinedButton.icon(
                    style: OutlinedButton.styleFrom(
                        foregroundColor: AppColors.red),
                    onPressed: _busy ? null : _disable,
                    icon: const Icon(Icons.remove_moderator_outlined),
                    label: const Text("Matikan autentikasi dua faktor"))
                : ElevatedButton.icon(
                    onPressed: _busy ? null : _start,
                    icon: const Icon(Icons.add_moderator_outlined),
                    label: const Text("Aktifkan autentikasi dua faktor")),
          ],
        ]),
      ),
    );
  }

  Widget _step(String n, String text) => Padding(
        padding: const EdgeInsets.only(top: 14, bottom: 8),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          CircleAvatar(
              radius: 12,
              backgroundColor: AppColors.blueBottom,
              child: Text(n,
                  style: const TextStyle(color: Colors.white, fontSize: 12))),
          const SizedBox(width: 10),
          Expanded(child: Text(text)),
        ]),
      );

  Widget _setupCard() {
    final secret = _setup!["secret"] as String;
    final grouped = [
      for (var i = 0; i < secret.length; i += 4)
        secret.substring(i, i + 4 > secret.length ? secret.length : i + 4)
    ].join(" ");
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(18),
        child:
            Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          const Text("Pengaturan",
              style: TextStyle(fontWeight: FontWeight.w700, fontSize: 16)),
          _step("1",
              "Pasang aplikasi autentikator di HP (Google Authenticator / Microsoft Authenticator)."),
          _step("2", "Pindai QR code berikut dengan aplikasi tersebut."),
          Center(
            child: Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                  color: Colors.white,
                  border: Border.all(color: AppColors.border),
                  borderRadius: BorderRadius.circular(12)),
              child: QrImageView(
                  data: _setup!["otpauth_uri"] as String,
                  size: 190,
                  backgroundColor: Colors.white),
            ),
          ),
          const SizedBox(height: 8),
          const Text("Tidak bisa memindai? Masukkan kunci ini secara manual:",
              textAlign: TextAlign.center,
              style: TextStyle(color: AppColors.muted, fontSize: 12)),
          Row(mainAxisAlignment: MainAxisAlignment.center, children: [
            Flexible(
              child: SelectableText(grouped,
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                      fontWeight: FontWeight.w700,
                      letterSpacing: 1.5,
                      fontSize: 15)),
            ),
            IconButton(
                tooltip: "Salin kunci",
                icon: const Icon(Icons.copy, size: 18),
                onPressed: () {
                  Clipboard.setData(ClipboardData(text: secret));
                  showSnack(context, "Kunci disalin");
                }),
          ]),
          _step("3", "Masukkan kode 6 digit yang muncul di aplikasi."),
          OtpField(
              controller: _code,
              onSubmitted: (_) {
                if (!_busy) _enable();
              }),
          const SizedBox(height: 14),
          ElevatedButton(
              onPressed: _busy ? null : _enable,
              child: const Text("Verifikasi & Aktifkan")),
          TextButton(
              onPressed: _busy ? null : () => setState(() => _setup = null),
              child: const Text("Batal")),
        ]),
      ),
    );
  }
}
