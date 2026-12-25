import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../config/app_theme.dart';
import '../services/auth_service.dart';
import '../utils/ui_helpers.dart';
import '../widgets/tabung_gas.dart';
import 'akun_screens.dart';
import 'register_screen.dart';

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _formKey = GlobalKey<FormState>();
  final _email = TextEditingController();
  final _password = TextEditingController();
  bool _loading = false;
  bool _obscure = true;

  @override
  void dispose() {
    _email.dispose();
    _password.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    FocusScope.of(context).unfocus();
    setState(() => _loading = true);
    try {
      await AuthService.instance
          .signIn(email: _email.text, password: _password.text);

    } catch (e) {
      if (mounted) showSnack(context, friendlyError(e), isError: true);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: Scaffold(
        body: SingleChildScrollView(
          child: Column(
            children: [
              _kepala(),
              Transform.translate(
                offset: const Offset(0, -36),
                child: Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 460),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 20),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          _kartuMasuk(),
                          const SizedBox(height: 20),
                          _ajakanDaftar(),
                          const SizedBox(height: 6),
                          Center(
                            child: TextButton(
                              onPressed: () => Navigator.of(context).push(
                                  MaterialPageRoute(
                                      builder: (_) => LupaSandiScreen(
                                          email: _email.text))),
                              child: const Text('Lupa kata sandi?'),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _kepala() => Container(
        width: double.infinity,
        decoration: const BoxDecoration(
          gradient: AppTheme.gradien,
          borderRadius: BorderRadius.vertical(bottom: Radius.circular(36)),
        ),
        child: const SafeArea(
          bottom: false,
          child: Padding(
            padding: EdgeInsets.fromLTRB(28, 24, 28, 60),
            child: Column(
              children: [
                TabungGas(tinggi: 96),
                SizedBox(height: 12),
                Text(
                  'SiGas',
                  style: TextStyle(
                      color: Colors.white,
                      fontSize: 34,
                      fontWeight: FontWeight.w800,
                      letterSpacing: -0.5),
                ),
                SizedBox(height: 4),
                Text(
                  'Tahu kapan gas elpiji dibagikan, amankan jatah sebelum berangkat.',
                  textAlign: TextAlign.center,
                  style: TextStyle(color: Colors.white70, height: 1.4),
                ),
              ],
            ),
          ),
        ),
      );

  Widget _kartuMasuk() => Card(
        margin: EdgeInsets.zero,
        elevation: 6,
        shadowColor: Colors.black26,
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Form(
            key: _formKey,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Text('Masuk ke akun Anda',
                    style:
                        TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
                const SizedBox(height: 16),
                TextFormField(
                  controller: _email,
                  keyboardType: TextInputType.emailAddress,
                  autofillHints: const [AutofillHints.email],
                  textInputAction: TextInputAction.next,
                  decoration: const InputDecoration(
                    labelText: 'Email',
                    prefixIcon: Icon(Icons.email_outlined),
                  ),
                  validator: (v) {
                    final s = (v ?? '').trim();
                    if (s.isEmpty) return 'Email wajib diisi';
                    if (!RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(s)) {
                      return 'Format email tidak valid';
                    }
                    return null;
                  },
                ),
                const SizedBox(height: 14),
                TextFormField(
                  controller: _password,
                  obscureText: _obscure,
                  autofillHints: const [AutofillHints.password],
                  textInputAction: TextInputAction.done,
                  onFieldSubmitted: (_) => _submit(),
                  decoration: InputDecoration(
                    labelText: 'Kata sandi',
                    prefixIcon: const Icon(Icons.lock_outline),
                    suffixIcon: IconButton(
                      tooltip: _obscure
                          ? 'Tampilkan kata sandi'
                          : 'Sembunyikan kata sandi',
                      icon: Icon(_obscure
                          ? Icons.visibility_off_outlined
                          : Icons.visibility_outlined),
                      onPressed: () => setState(() => _obscure = !_obscure),
                    ),
                  ),
                  validator: (v) {
                    if ((v ?? '').isEmpty) return 'Kata sandi wajib diisi';
                    if (v!.length < 6) return 'Minimal 6 karakter';
                    return null;
                  },
                ),
                const SizedBox(height: 20),
                FilledButton(
                  onPressed: _loading ? null : _submit,
                  child: _loading
                      ? const SizedBox(
                          height: 22,
                          width: 22,
                          child: CircularProgressIndicator(
                              strokeWidth: 2.5, color: Colors.white))
                      : const Text('Masuk'),
                ),
              ],
            ),
          ),
        ),
      );

  Widget _ajakanDaftar() => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Text('Belum punya akun?',
              textAlign: TextAlign.center,
              style: TextStyle(color: AppTheme.teksSekunder)),
          const SizedBox(height: 8),
          OutlinedButton.icon(
            style: OutlinedButton.styleFrom(
              foregroundColor: const Color(0xFFA34F00),
              backgroundColor: AppTheme.jinggaLembut,
              side: const BorderSide(color: AppTheme.jinggaApi, width: 1.6),
            ),
            onPressed: _loading
                ? null
                : () => Navigator.of(context).push(
                    MaterialPageRoute(builder: (_) => const RegisterScreen())),
            icon: const Icon(Icons.person_add_alt_1_rounded),
            label: const Text('Daftar akun baru'),
          ),
        ],
      );
}
