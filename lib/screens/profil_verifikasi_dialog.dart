import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';

import '../config/app_theme.dart';
import '../models/app_user.dart';
import '../services/device_service.dart';
import '../services/supabase_service.dart';
import '../utils/ui_helpers.dart';

Future<AppUser?> showVerifikasiIdentitasDialog(
  BuildContext context, {
  AppUser? user,
}) {
  return showDialog<AppUser>(
    context: context,
    barrierDismissible: false,
    builder: (_) => _VerifikasiIdentitasDialog(user: user),
  );
}

class _VerifikasiIdentitasDialog extends StatefulWidget {
  final AppUser? user;
  const _VerifikasiIdentitasDialog({this.user});

  @override
  State<_VerifikasiIdentitasDialog> createState() =>
      _VerifikasiIdentitasDialogState();
}

class _VerifikasiIdentitasDialogState
    extends State<_VerifikasiIdentitasDialog> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _hp;
  final _nik = TextEditingController();
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _hp = TextEditingController(text: widget.user?.noHp ?? '');
  }

  @override
  void dispose() {
    _hp.dispose();
    _nik.dispose();
    super.dispose();
  }

  Future<void> _simpan() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _saving = true);
    try {
      final updated = await SupabaseService.instance.simpanIdentitasWarga(
        noHpRaw: _hp.text,
        nikRaw: _nik.text,
      );
      if (mounted) Navigator.of(context).pop(updated);
    } catch (e) {
      if (mounted) showSnack(context, friendlyError(e), isError: true);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Row(
        children: [
          Icon(Icons.shield_outlined, color: AppTheme.hijauTabung),
          SizedBox(width: 8),
          Expanded(child: Text('Verifikasi Kuota Warga')),
        ],
      ),
      content: Form(
        key: _formKey,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Untuk menjaga pembagian adil (1 tabung per hari per orang), '
                'isi Nomor HP aktif dan NIK KTP sekali saja.\n\n'
                'Keamanan: NIK Anda langsung di-hash (terenkripsi satu arah) di HP '
                'sebelum dikirim. Server hanya menyimpan kode hash dan 4 digit akhir.',
                style: TextStyle(
                    fontSize: 12.5, height: 1.4, color: AppTheme.teksSekunder),
              ),
              const SizedBox(height: 16),
              TextFormField(
                controller: _hp,
                keyboardType: TextInputType.phone,
                inputFormatters: [
                  FilteringTextInputFormatter.allow(RegExp(r'[0-9+]')),
                ],
                decoration: const InputDecoration(
                  labelText: 'Nomor HP (aktif)',
                  hintText: '0812xxxxxxxx',
                  prefixIcon: Icon(Icons.phone_outlined),
                ),
                validator: (v) {
                  if (!DeviceService.isValidPhone(v ?? '')) {
                    return 'Nomor HP tidak valid';
                  }
                  return null;
                },
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _nik,
                keyboardType: TextInputType.number,
                maxLength: 16,
                inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                decoration: const InputDecoration(
                  labelText: 'NIK KTP (16 digit)',
                  prefixIcon: Icon(Icons.badge_outlined),
                ),
                validator: (v) {
                  if (!DeviceService.isValidNik(v ?? '')) {
                    return 'NIK harus tepat 16 digit angka';
                  }
                  return null;
                },
              ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: _saving ? null : () => Navigator.of(context).pop(),
          child: const Text('Nanti'),
        ),
        FilledButton(
          style: FilledButton.styleFrom(minimumSize: const Size(120, 44)),
          onPressed: _saving ? null : _simpan,
          child: _saving
              ? const SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(
                      strokeWidth: 2, color: Colors.white))
              : const Text('Simpan'),
        ),
      ],
    );
  }
}
