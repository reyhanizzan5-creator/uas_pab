import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';

import '../config/app_theme.dart';
import '../models/distribusi.dart';
import '../models/pesanan.dart';
import '../services/device_service.dart';
import '../services/supabase_service.dart';
import '../utils/ui_helpers.dart';
import '../widgets/v4_widgets.dart';

Future<Pesanan?> showJualOfflineSheet(
  BuildContext context, {
  required Distribusi distribusi,
}) {
  return showModalBottomSheet<Pesanan>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
    ),
    builder: (_) => _JualOfflineSheet(distribusi: distribusi),
  );
}

class _JualOfflineSheet extends StatefulWidget {
  final Distribusi distribusi;
  const _JualOfflineSheet({required this.distribusi});

  @override
  State<_JualOfflineSheet> createState() => _JualOfflineSheetState();
}

class _JualOfflineSheetState extends State<_JualOfflineSheet> {
  final _formKey = GlobalKey<FormState>();
  final _nama = TextEditingController();
  final _nik = TextEditingController();
  String _alasan = 'tidak_punya_hp';
  bool _saving = false;

  static const _opsiAlasan = [
    ('tidak_punya_hp', 'Tidak punya HP / smartphone'),
    ('gaptek', 'Kesulitan memakai aplikasi (gaptek)'),
    ('lansia', 'Lansia / prioritas warga sekitar'),
  ];

  @override
  void dispose() {
    _nama.dispose();
    _nik.dispose();
    super.dispose();
  }

  Future<void> _simpan() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _saving = true);
    try {
      final pesanan = await SupabaseService.instance.jualOfflineWarga(
        distribusiId: widget.distribusi.id,
        namaWarga: _nama.text,
        nikRaw: _nik.text,
        alasanOffline: _alasan,
      );
      if (mounted) Navigator.of(context).pop(pesanan);
    } catch (e) {
      if (mounted) showSnack(context, friendlyError(e), isError: true);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final bottom = MediaQuery.of(context).viewInsets.bottom;
    return Padding(
      padding: EdgeInsets.fromLTRB(20, 16, 20, bottom + 20),
      child: Form(
        key: _formKey,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Center(
                child: Container(
                  width: 40,
                  height: 4,
                  decoration: BoxDecoration(
                    color: AppTheme.garisHalus,
                    borderRadius: BorderRadius.circular(4),
                  ),
                ),
              ),
              const SizedBox(height: 14),
              Row(
                children: [
                  const Icon(Icons.diversity_3_rounded,
                      color: AppTheme.unguOffline),
                  const SizedBox(width: 8),
                  const Expanded(
                    child: Text(
                      'Layani Warga Offline / Gaptek',
                      style: TextStyle(
                          fontSize: 17, fontWeight: FontWeight.w800),
                    ),
                  ),
                  Text(
                    'Sisa: ${widget.distribusi.stokOfflineSisa}',
                    style: const TextStyle(
                      fontWeight: FontWeight.w800,
                      color: AppTheme.unguOffline,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              const InfoBanner(
                icon: Icons.verified_user_outlined,
                color: AppTheme.unguOffline,
                text:
                    'Stok diambil dari Kuota Khusus Offline. NIK warga langsung di-hash '
                    'dan dicek batas 1 tabung/hari agar tidak ganda dengan pesanan aplikasi.',
              ),
              const SizedBox(height: 14),
              TextFormField(
                controller: _nama,
                textCapitalization: TextCapitalization.words,
                decoration: const InputDecoration(
                  labelText: 'Nama warga (sesuai KTP)',
                  prefixIcon: Icon(Icons.person_outline),
                ),
                validator: (v) {
                  if ((v ?? '').trim().length < 3) {
                    return 'Nama wajib diisi (minimal 3 karakter)';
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
              const SizedBox(height: 6),
              DropdownButtonFormField<String>(
                initialValue: _alasan,
                decoration: const InputDecoration(
                  labelText: 'Kategori antrean offline',
                  prefixIcon: Icon(Icons.category_outlined),
                ),
                items: [
                  for (final o in _opsiAlasan)
                    DropdownMenuItem(value: o.$1, child: Text(o.$2)),
                ],
                onChanged: (v) {
                  if (v != null) setState(() => _alasan = v);
                },
              ),
              const SizedBox(height: 18),
              FilledButton.icon(
                style: FilledButton.styleFrom(
                    backgroundColor: AppTheme.unguOffline),
                onPressed: _saving || widget.distribusi.stokOfflineSisa <= 0
                    ? null
                    : _simpan,
                icon: _saving
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(
                            strokeWidth: 2, color: Colors.white))
                    : const Icon(Icons.check_circle_outline),
                label: const Text('Catat Penjualan 1 Tabung'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
