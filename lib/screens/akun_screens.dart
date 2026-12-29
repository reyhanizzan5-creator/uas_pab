import 'package:image_picker/image_picker.dart';
import 'package:material_ui/material_ui.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../config/app_theme.dart';
import '../models/app_user.dart';
import '../services/auth_service.dart';
import '../services/foto_service.dart';
import '../services/supabase_service.dart';
import '../utils/ui_helpers.dart';
import '../widgets/avatar_pengguna.dart';
import '../widgets/common_widgets.dart';

Widget _halaman(String judul, List<Widget> isi) => Scaffold(
      appBar: AppBar(title: Text(judul)),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 480),
          child: ListView(padding: const EdgeInsets.all(20), children: isi),
        ),
      ),
    );

Widget _isian(TextEditingController c, String label, {bool sandi = true}) =>
    Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: TextField(
        controller: c,
        obscureText: sandi,
        keyboardType: sandi ? null : TextInputType.emailAddress,
        decoration: InputDecoration(labelText: label),
      ),
    );

class LupaSandiScreen extends StatefulWidget {
  final String email;
  const LupaSandiScreen({super.key, this.email = ''});
  @override
  State<LupaSandiScreen> createState() => _LupaSandiState();
}

class _LupaSandiState extends State<LupaSandiScreen> {
  late final _email = TextEditingController(text: widget.email);
  bool _proses = false;

  @override
  void dispose() {
    _email.dispose();
    super.dispose();
  }

  Future<void> _kirim() async {
    if (!_email.text.contains('@')) {
      showSnack(context, 'Masukkan email yang valid.', isError: true);
      return;
    }
    setState(() => _proses = true);
    try {
      await AuthService.instance.resetSandi(_email.text);
      if (mounted) {
        showSnack(context,
            'Jika email terdaftar, tautan reset sudah dikirim. Buka di HP ini.');
      }
    } catch (e) {
      if (mounted) showSnack(context, friendlyError(e), isError: true);
    } finally {
      if (mounted) setState(() => _proses = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        backgroundColor: AppTheme.latar,
        appBar: AppBar(title: const Text('Lupa kata sandi')),
        body: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(20),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 440),
              child: Card(
                elevation: 4,
                shadowColor: Colors.black12,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(24),
                ),
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Center(
                        child: Container(
                          width: 64,
                          height: 64,
                          decoration: const BoxDecoration(
                            color: AppTheme.hijauLembut,
                            shape: BoxShape.circle,
                          ),
                          child: const Icon(
                            Icons.lock_reset_rounded,
                            size: 32,
                            color: AppTheme.hijauTua,
                          ),
                        ),
                      ),
                      const SizedBox(height: 14),
                      const Text(
                        'Reset Password',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontSize: 22,
                          fontWeight: FontWeight.w800,
                          color: AppTheme.teksUtama,
                        ),
                      ),
                      const SizedBox(height: 20),
                      TextField(
                        controller: _email,
                        keyboardType: TextInputType.emailAddress,
                        decoration: const InputDecoration(
                          labelText: 'Email',
                          prefixIcon: Icon(Icons.email_outlined),
                        ),
                      ),
                      const SizedBox(height: 18),
                      FilledButton(
                        onPressed: _proses ? null : _kirim,
                        child: Text(_proses ? 'Mengirim…' : 'Kirim tautan'),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      );
}

/// Dipakai untuk ubah sandi (dari Akun) dan pemulihan (dari tautan email).
class SandiBaruScreen extends StatefulWidget {
  final VoidCallback? onSelesai; // terisi = mode pemulihan
  const SandiBaruScreen({super.key, this.onSelesai});
  @override
  State<SandiBaruScreen> createState() => _SandiBaruState();
}

class _SandiBaruState extends State<SandiBaruScreen> {
  final _lama = TextEditingController();
  final _baru = TextEditingController();
  final _ulang = TextEditingController();
  bool _proses = false;

  @override
  void dispose() {
    _lama.dispose();
    _baru.dispose();
    _ulang.dispose();
    super.dispose();
  }

  Future<void> _simpan() async {
    if (_baru.text.length < 8 || _baru.text != _ulang.text) {
      showSnack(context, 'Sandi baru minimal 8 karakter dan harus sama.',
          isError: true);
      return;
    }
    setState(() => _proses = true);
    try {
      final auth = AuthService.instance;
      if (widget.onSelesai == null) {
        await auth.signIn(
            email: auth.currentUser!.email!, password: _lama.text);
      }
      await auth.ubahSandi(_baru.text);
      if (!mounted) return;
      showSnack(context, 'Kata sandi berhasil diubah.');
      if (widget.onSelesai != null) {
        widget.onSelesai!();
      } else {
        Navigator.of(context).pop();
      }
    } on AuthException catch (e) {
      if (mounted) showSnack(context, friendlyError(e), isError: true);
    } catch (e) {
      if (mounted) showSnack(context, friendlyError(e), isError: true);
    } finally {
      if (mounted) setState(() => _proses = false);
    }
  }

  @override
  Widget build(BuildContext context) => _halaman('Kata sandi baru', [
        if (widget.onSelesai == null) _isian(_lama, 'Kata sandi lama'),
        _isian(_baru, 'Kata sandi baru'),
        _isian(_ulang, 'Ulangi kata sandi baru'),
        FilledButton(
            onPressed: _proses ? null : _simpan,
            child: Text(_proses ? 'Menyimpan…' : 'Simpan')),
        if (widget.onSelesai != null)
          TextButton(
              onPressed: AuthService.instance.signOut,
              child: const Text('Batal dan keluar')),
      ]);
}

class AkunScreen extends StatefulWidget {
  const AkunScreen({super.key});

  @override
  State<AkunScreen> createState() => _AkunState();
}

class _AkunState extends State<AkunScreen> {
  bool _prosesFoto = false;

  Future<void> _keluar() async {
    final nav = Navigator.of(context);
    final ok = await confirmDialog(context,
        title: 'Keluar dari SiGas?',
        message: 'Anda akan keluar dari akun ini.',
        confirmLabel: 'Keluar');
    if (!ok) return;
    try {
      await AuthService.instance.signOut();
      nav.popUntil((r) => r.isFirst);
    } catch (e) {
      if (mounted) showSnack(context, friendlyError(e), isError: true);
    }
  }

  Future<void> _aturFoto(AppUser user) async {
    final pilihan = await showModalBottomSheet<String>(
      context: context,
      showDragHandle: true,
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.photo_camera_outlined),
              title: const Text('Ambil foto'),
              onTap: () => Navigator.of(ctx).pop('kamera'),
            ),
            ListTile(
              leading: const Icon(Icons.photo_library_outlined),
              title: const Text('Pilih dari galeri'),
              onTap: () => Navigator.of(ctx).pop('galeri'),
            ),
            if (user.fotoPath != null)
              ListTile(
                leading: const Icon(Icons.delete_outline,
                    color: AppTheme.merahBatal),
                title: const Text('Hapus foto'),
                onTap: () => Navigator.of(ctx).pop('hapus'),
              ),
          ],
        ),
      ),
    );
    if (pilihan == null || !mounted) return;
    setState(() => _prosesFoto = true);
    try {
      final svc = SupabaseService.instance;
      if (pilihan == 'hapus') {
        await svc.hapusFotoProfil();
        if (mounted) showSnack(context, 'Foto profil dihapus.');
      } else {
        final foto = await FotoService.pilih(
            pilihan == 'kamera' ? ImageSource.camera : ImageSource.gallery,
            maksSisi: 720);
        if (foto == null) return;
        await svc.gantiFotoProfil(foto.bytes, foto.ext, foto.contentType);
        if (mounted) showSnack(context, 'Foto profil diperbarui.');
      }
    } catch (e) {
      if (mounted) {
        showSnack(
            context,
            '$e'.contains('Bucket not found')
                ? 'Penyimpanan foto belum disiapkan. Jalankan migrasi_foto_profil.sql di Supabase.'
                : friendlyError(e),
            isError: true);
      }
    } finally {
      if (mounted) setState(() => _prosesFoto = false);
    }
  }

  Widget _kartuProfil(AppUser? user) {
    final nama = user?.nama ??
        '${AuthService.instance.currentUser?.userMetadata?['nama'] ?? 'Pengguna'}';
    final bolehFoto = user != null && (user.isAgen || user.isPelanggan);
    return Card(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 22, 16, 14),
        child: Column(
          children: [
            Stack(
              alignment: Alignment.bottomRight,
              children: [
                AvatarPengguna(url: user?.fotoUrl, nama: nama, radius: 52),
                if (_prosesFoto)
                  const Positioned.fill(child: CircularProgressIndicator()),
                if (bolehFoto)
                  IconButton.filled(
                    tooltip: 'Atur foto profil',
                    onPressed: _prosesFoto ? null : () => _aturFoto(user),
                    icon: const Icon(Icons.photo_camera_rounded, size: 18),
                  ),
              ],
            ),
            const SizedBox(height: 12),
            Text(nama,
                textAlign: TextAlign.center,
                style:
                    const TextStyle(fontSize: 19, fontWeight: FontWeight.w800)),
            Text(AuthService.instance.currentUser?.email ?? '-',
                style: const TextStyle(color: AppTheme.teksSekunder)),
            if (user != null) ...[
              const SizedBox(height: 10),
              StatusChip(label: user.role, color: AppTheme.hijauTabung),
              const SizedBox(height: 10),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                decoration: BoxDecoration(
                  color: AppTheme.latar,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: AppTheme.garisHalus),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(Icons.badge_outlined,
                        size: 16, color: AppTheme.hijauTua),
                    const SizedBox(width: 6),
                    Text(
                      (user.nikLast4 != null && user.nikLast4!.isNotEmpty)
                          ? 'NIK: ••••••••••••${user.nikLast4}'
                          : 'NIK: Belum terdaftar',
                      style: const TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                        color: AppTheme.teksUtama,
                        fontFeatures: [FontFeature.tabularFigures()],
                      ),
                    ),
                  ],
                ),
              ),
            ],
            if (bolehFoto)
              TextButton(
                onPressed: _prosesFoto ? null : () => _aturFoto(user),
                child: Text(user.fotoPath == null
                    ? 'Tambah foto profil'
                    : 'Ganti foto profil'),
              ),
          ],
        ),
      ),
    );
  }

  Widget _menu(IconData i, String t, VoidCallback f) => Card(
      child: ListTile(
          leading: Icon(i, color: AppTheme.hijauTabung),
          title: Text(t),
          trailing: const Icon(Icons.chevron_right),
          onTap: f));

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<AppUser?>(
      valueListenable: SupabaseService.instance.profilSaya,
      builder: (context, user, _) => _halaman('Akun', [
        _kartuProfil(user),
        const SizedBox(height: 8),
        _menu(Icons.lock_reset, 'Ubah kata sandi', () {
          Navigator.of(context).push(
              MaterialPageRoute(builder: (_) => const SandiBaruScreen()));
        }),
        _menu(Icons.logout_rounded, 'Keluar', _keluar),
      ]),
    );
  }
}
