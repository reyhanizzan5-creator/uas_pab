import 'package:material_ui/material_ui.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';

import '../config/app_config.dart';
import '../config/app_theme.dart';
import '../models/distribusi.dart';
import '../models/pangkalan.dart';
import '../services/lokasi_service.dart';
import '../utils/ui_helpers.dart';
import 'common_widgets.dart';
import 'jalan_layer.dart';

/// Tile peta OpenStreetMap asli (tanpa API key) khusus wilayah Sungailiat, Kab. Bangka.
enum GayaPeta {
  osm('Detail Jalan', 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
      'OpenStreetMap contributors');

  final String label;
  final String url;
  final String atribusi;
  const GayaPeta(this.label, this.url, this.atribusi);
}

const String kUserAgentPackage = 'io.sigas.app';

/// Pusat & batas wilayah Kecamatan Sungailiat, Kab. Bangka, Kep. Bangka Belitung.
final LatLng kPusatDefault = AppConfig.pusatSungailiat;
final LatLngBounds kBatasWilayah = AppConfig.batasSungailiat;

/// Peta hanya bisa digeser dan di-zoom; rotasi dimatikan.
final InteractionOptions _tanpaRotasi = InteractionOptions(
  flags: InteractiveFlag.all & ~InteractiveFlag.rotate,
  cursorKeyboardRotationOptions: CursorKeyboardRotationOptions.disabled(),
);

Widget _tileLayer(GayaPeta gaya) => TileLayer(
      urlTemplate: gaya.url,
      userAgentPackageName: kUserAgentPackage,
      maxNativeZoom: 19,
      maxZoom: 20,
    );

/// Kredit sumber peta (diwajibkan OpenStreetMap), tanpa logo.
Widget _atribusi(GayaPeta gaya) => Align(
      alignment: Alignment.bottomRight,
      child: Container(
        color: Colors.white.withValues(alpha: 0.75),
        padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
        child: Text('© ${gaya.atribusi}',
            style: const TextStyle(fontSize: 9.5, color: AppTheme.teksSekunder)),
      ),
    );

// ---------------------------------------------------------------------------
// Foto pangkalan dengan placeholder
// ---------------------------------------------------------------------------
class PangkalanFoto extends StatelessWidget {
  final String? url;
  final double? width;
  final double height;
  final double radius;

  const PangkalanFoto({
    super.key,
    required this.url,
    this.width,
    this.height = 120,
    this.radius = 16,
  });

  Widget _placeholder(BuildContext context, {bool loading = false}) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      width: width,
      height: height,
      color: scheme.surfaceContainerHighest,
      alignment: Alignment.center,
      child: loading
          ? const SizedBox(
              width: 22,
              height: 22,
              child: CircularProgressIndicator(strokeWidth: 2.5))
          : Icon(Icons.storefront_rounded,
              size: (height * 0.4).clamp(20.0, 48.0).toDouble(),
              color: scheme.outline),
    );
  }

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(radius),
      child: url == null
          ? _placeholder(context)
          : Image.network(
              url!,
              width: width,
              height: height,
              fit: BoxFit.cover,
              loadingBuilder: (c, child, progress) =>
                  progress == null ? child : _placeholder(c, loading: true),
              errorBuilder: (c, _, __) => _placeholder(c),
            ),
    );
  }
}

// ---------------------------------------------------------------------------
// Peta kecil, hanya baca (satu pin) — boleh dipakai Agen untuk info pangkalannya
// ---------------------------------------------------------------------------
class MiniPeta extends StatelessWidget {
  final LatLng titik;
  final double height;
  const MiniPeta({super.key, required this.titik, this.height = 170});

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(18),
      child: SizedBox(
        height: height,
        child: FlutterMap(
          options: MapOptions(
            initialCenter: titik,
            initialZoom: 16,
            interactionOptions:
                const InteractionOptions(flags: InteractiveFlag.none),
          ),
          children: [
            _tileLayer(GayaPeta.osm),
            MarkerLayer(markers: [
              Marker(
                point: titik,
                width: 44,
                height: 44,
                alignment: Alignment.topCenter,
                child: const Icon(Icons.location_on,
                    size: 44, color: AppTheme.hijauPin),
              ),
            ]),
            _atribusi(GayaPeta.osm),
          ],
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Peta KHUSUS wilayah Sungailiat (HANYA Admin & Pelanggan)
// ---------------------------------------------------------------------------
class PetaPangkalanView extends StatefulWidget {
  final List<Pangkalan> pangkalan;
  final Map<String, Distribusi> distribusiTerbaru;
  final String aksiLabel;
  final void Function(Pangkalan p) onAksi;
  final LatLng? posisiSaya;
  final ValueChanged<LatLng>? onPosisiBaru;

  const PetaPangkalanView({
    super.key,
    required this.pangkalan,
    required this.distribusiTerbaru,
    required this.aksiLabel,
    required this.onAksi,
    this.posisiSaya,
    this.onPosisiBaru,
  });

  @override
  State<PetaPangkalanView> createState() => _PetaPangkalanViewState();
}

class _PetaPangkalanViewState extends State<PetaPangkalanView> {
  final MapController _controller = MapController();
  Pangkalan? _dipilih;
  LatLng? _posisi;
  bool _mencari = false;
  final GayaPeta _gaya = GayaPeta.osm;
  List<Jalan> _jalan = const [];
  String? _sorot;
  bool _muatJalan = false;

  Future<void> _cariJalan() async {
    setState(() => _muatJalan = true);
    try {
      final data = await JalanService.ambil();
      if (!mounted) return;
      setState(() => _jalan = data);
      final nama = await cariNamaJalan(context, data);
      if (nama == null || !mounted) return;
      setState(() => _sorot = nama);
      _controller.fitCamera(CameraFit.coordinates(
        coordinates: [
          for (final j in data)
            if (j.nama == nama) ...j.titik
        ],
        padding: const EdgeInsets.all(60),
        maxZoom: 18,
      ));
    } catch (e) {
      if (mounted) showSnack(context, friendlyError(e), isError: true);
    } finally {
      if (mounted) setState(() => _muatJalan = false);
    }
  }

  @override
  void initState() {
    super.initState();
    _posisi = widget.posisiSaya;
    if (_posisi == null) _cariPosisi(senyap: true);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  List<LatLng> get _titikSemua => [
        for (final p in widget.pangkalan)
          if (p.titik != null) p.titik!,
      ];

  Future<void> _cariPosisi({bool senyap = false}) async {
    if (_mencari) return;
    setState(() => _mencari = true);
    final hasil = await LokasiService.instance.ambilPosisi();
    if (!mounted) return;
    setState(() => _mencari = false);
    if (hasil.ok) {
      final pos = hasil.posisi!;
      setState(() => _posisi = pos);
      widget.onPosisiBaru?.call(pos);
      if (!senyap) {
        if (kBatasWilayah.contains(pos)) {
          _controller.move(pos, 16);
        } else {
          showSnack(
            context,
            'Posisi Anda di luar wilayah Sungailiat. Peta tetap difokuskan ke Sungailiat, Kab. Bangka.',
          );
          _controller.move(kPusatDefault, 13.5);
        }
      }
    } else if (!senyap) {
      showSnack(context, hasil.pesan ?? 'Posisi tidak tersedia.', isError: true);
    }
  }

  void _tampilkanSemua() {
    final titik = _titikSemua.where((t) => kBatasWilayah.contains(t)).toList();
    if (titik.isEmpty) {
      _controller.move(kPusatDefault, 13.5);
      return;
    }
    if (titik.length == 1) {
      _controller.move(titik.first, 16);
    } else {
      _controller.fitCamera(CameraFit.coordinates(
        coordinates: titik,
        padding: const EdgeInsets.all(72),
        maxZoom: 16.5,
      ));
    }
  }

  _LencanaStatus _lencana(Pangkalan p, {double ukuran = 18}) {
    final d = widget.distribusiTerbaru[p.id];
    if (!p.statusAktif) return _LencanaStatus.nonaktif(ukuran);
    if (d != null && d.dibuka) return _LencanaStatus.dibuka(ukuran);
    if (d != null && d.habis) return _LencanaStatus.habis(ukuran);
    return _LencanaStatus.belum(ukuran);
  }

  @override
  Widget build(BuildContext context) {
    final titik = _titikSemua;
    final options = MapOptions(
      initialCenter: kPusatDefault,
      initialZoom: 13.6,
      minZoom: 12.2,
      maxZoom: 20,
      // Kunci peta agar hanya menampilkan area Sungailiat, Kab. Bangka secara detail.
      cameraConstraint: CameraConstraint.contain(bounds: kBatasWilayah),
      interactionOptions: _tanpaRotasi,
      onTap: (_, __) => setState(() => _dipilih = null),
    );

    return Stack(
      children: [
        FlutterMap(
          mapController: _controller,
          options: options,
          children: [
            _tileLayer(_gaya),
            if (_jalan.isNotEmpty) layerJalan(_jalan, _sorot),
            MarkerLayer(markers: [
              for (final p in widget.pangkalan)
                if (p.titik != null)
                  Marker(
                    point: p.titik!,
                    width: 60,
                    height: 60,
                    alignment: Alignment.topCenter,
                    child: _PinPangkalan(
                      lencana: _lencana(p),
                      dipilih: _dipilih?.id == p.id,
                      buka: widget.distribusiTerbaru[p.id]?.dibuka ?? false,
                      onTap: () => setState(() => _dipilih = p),
                    ),
                  ),
            ]),
            if (_posisi != null && kBatasWilayah.contains(_posisi!))
              MarkerLayer(markers: [
                Marker(
                  point: _posisi!,
                  width: 44,
                  height: 44,
                  child: Container(
                    decoration: BoxDecoration(
                      color: AppTheme.biruPosisi.withValues(alpha: 0.2),
                      shape: BoxShape.circle,
                    ),
                    alignment: Alignment.center,
                    child: Container(
                      width: 18,
                      height: 18,
                      decoration: BoxDecoration(
                        color: AppTheme.biruPosisi,
                        shape: BoxShape.circle,
                        border: Border.all(color: Colors.white, width: 3),
                        boxShadow: const [
                          BoxShadow(color: Colors.black26, blurRadius: 4),
                        ],
                      ),
                    ),
                  ),
                ),
              ]),
            _atribusi(_gaya),
          ],
        ),

        // Lencana wilayah & legenda ringkas
        Positioned(
          top: 12,
          left: 12,
          child: Card(
            elevation: 3,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(Icons.location_city_rounded,
                          size: 14, color: AppTheme.hijauTabung),
                      const SizedBox(width: 5),
                      const Text('Sungailiat, Kab. Bangka',
                          style: TextStyle(
                              fontWeight: FontWeight.w800, fontSize: 12.5)),
                    ],
                  ),
                  Text('${titik.length} pangkalan terpetakan',
                      style: const TextStyle(
                          fontSize: 11, color: AppTheme.teksSekunder)),
                  const SizedBox(height: 6),
                  _legenda(const _LencanaStatus.dibuka(14), 'Gas dibuka'),
                  _legenda(
                      const _LencanaStatus.habis(14), 'Stok online habis'),
                  _legenda(const _LencanaStatus.belum(14), 'Belum dibuka'),
                  if (widget.pangkalan.any((p) => !p.statusAktif))
                    _legenda(const _LencanaStatus.nonaktif(14), 'Nonaktif'),
                  _legenda(
                      const SizedBox(
                        width: 14,
                        child: Icon(Icons.circle,
                            size: 10, color: AppTheme.biruPosisi),
                      ),
                      'Posisi Anda'),
                ],
              ),
            ),
          ),
        ),

        // Tombol kontrol peta (cari jalan, posisi saya, reset Sungailiat)
        Positioned(
          top: 12,
          right: 12,
          child: Column(
            children: [
              FloatingActionButton.small(
                heroTag: null,
                tooltip: 'Tampilkan & cari jalan',
                backgroundColor: Colors.white,
                foregroundColor: AppTheme.teksUtama,
                onPressed: _muatJalan ? null : _cariJalan,
                child: _muatJalan
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(strokeWidth: 2.5))
                    : const Icon(Icons.search_rounded),
              ),

              const SizedBox(height: 8),
              FloatingActionButton.small(
                heroTag: null,
                tooltip: 'Posisi saya',
                backgroundColor: Colors.white,
                foregroundColor: AppTheme.hijauPin,
                onPressed: _mencari ? null : () => _cariPosisi(),
                child: _mencari
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(strokeWidth: 2.5))
                    : const Icon(Icons.my_location_rounded),
              ),
              const SizedBox(height: 8),
              FloatingActionButton.small(
                heroTag: null,
                tooltip: 'Fokus semua pangkalan Sungailiat',
                backgroundColor: Colors.white,
                foregroundColor: AppTheme.hijauTabung,
                onPressed: _tampilkanSemua,
                child: const Icon(Icons.center_focus_strong_rounded),
              ),
            ],
          ),
        ),

        if (titik.isEmpty)
          const Positioned(
            left: 20,
            right: 20,
            bottom: 48,
            child: Card(
              child: Padding(
                padding: EdgeInsets.all(14),
                child: Text(
                  'Belum ada pangkalan dengan koordinat di Sungailiat. Admin dapat menambahkan lokasi di menu Pangkalan.',
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 13),
                ),
              ),
            ),
          ),

        if (_dipilih != null) _kartuPilihan(_dipilih!),
      ],
    );
  }

  Widget _legenda(Widget tanda, String teks) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 1.5),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            tanda,
            const SizedBox(width: 6),
            Text(teks, style: const TextStyle(fontSize: 11.5)),
          ],
        ),
      );

  Widget _kartuPilihan(Pangkalan p) {
    final d = widget.distribusiTerbaru[p.id];
    final jarak = (_posisi != null && p.titik != null)
        ? LokasiService.instance.jarakMeter(_posisi!, p.titik!)
        : null;
    return Positioned(
      left: 12,
      right: 12,
      bottom: 38,
      child: Card(
        elevation: 8,
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  PangkalanFoto(
                      url: p.fotoUrl, width: 82, height: 82, radius: 14),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(p.namaPangkalan,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                                fontWeight: FontWeight.w800, fontSize: 15.5)),
                        Text(p.alamat,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: Theme.of(context).textTheme.bodySmall),
                        const SizedBox(height: 6),
                        Wrap(
                          spacing: 6,
                          runSpacing: 4,
                          crossAxisAlignment: WrapCrossAlignment.center,
                          children: [
                            if (!p.statusAktif)
                              const StatusChip(
                                  label: 'Nonaktif',
                                  color: AppTheme.merahBatal)
                            else if (d != null)
                              StatusChip.distribusi(d.status),
                            if (d != null && (d.dibuka || d.habis))
                              Text('Online: ${d.stokSisa}',
                                  style: const TextStyle(
                                      fontWeight: FontWeight.w700,
                                      fontSize: 12,
                                      color: AppTheme.hijauTua)),
                            if (d != null && d.stokOfflineSisa > 0)
                              Text('Offline: ${d.stokOfflineSisa}',
                                  style: const TextStyle(
                                      fontWeight: FontWeight.w700,
                                      fontSize: 12,
                                      color: AppTheme.unguOffline)),
                            if (jarak != null)
                              Text(
                                  '• ${LokasiService.formatJarak(jarak)}',
                                  style: const TextStyle(fontSize: 12)),
                          ],
                        ),
                      ],
                    ),
                  ),
                  InkWell(
                    onTap: () => setState(() => _dipilih = null),
                    child: const Padding(
                      padding: EdgeInsets.all(2),
                      child: Icon(Icons.close_rounded, size: 20),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              FilledButton(
                style: FilledButton.styleFrom(
                    minimumSize: const Size.fromHeight(44)),
                onPressed: () => widget.onAksi(p),
                child: Text(widget.aksiLabel),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Semua pin berwarna hijau; status pangkalan ditunjukkan lencana kecil.
class _PinPangkalan extends StatelessWidget {
  final _LencanaStatus lencana;
  final bool dipilih;
  final bool buka;
  final VoidCallback onTap;

  const _PinPangkalan({
    required this.lencana,
    required this.dipilih,
    required this.buka,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final s = dipilih ? 54.0 : 44.0; // tinggi ikon di kotak marker 60x60
    final halo = s * 0.92;
    return GestureDetector(
      onTap: onTap,
      child: Stack(
        // Ujung pin menempel di titik lokasi (bawah kotak marker).
        alignment: Alignment.bottomCenter,
        children: [
          if (buka)
            Positioned(
              bottom: s * 0.625 - halo / 2,
              child: Container(
                width: halo,
                height: halo,
                decoration: BoxDecoration(
                  color: AppTheme.hijauPin.withValues(alpha: 0.28),
                  shape: BoxShape.circle,
                ),
              ),
            ),
          Icon(
            Icons.location_on,
            size: s,
            color: AppTheme.hijauPin,
            shadows: const [Shadow(color: Colors.black38, blurRadius: 6)],
          ),
          Positioned(top: 60 - s, left: 30 + s * 0.1, child: lencana),
        ],
      ),
    );
  }
}

class _LencanaStatus extends StatelessWidget {
  final Color warna;
  final IconData ikon;
  final double ukuran;

  const _LencanaStatus.dibuka(this.ukuran)
      : warna = AppTheme.hijauTua,
        ikon = Icons.check_rounded;
  const _LencanaStatus.habis(this.ukuran)
      : warna = AppTheme.jinggaApi,
        ikon = Icons.priority_high_rounded;
  const _LencanaStatus.belum(this.ukuran)
      : warna = AppTheme.abuNetral,
        ikon = Icons.schedule_rounded;
  const _LencanaStatus.nonaktif(this.ukuran)
      : warna = AppTheme.merahBatal,
        ikon = Icons.close_rounded;

  @override
  Widget build(BuildContext context) => Container(
        width: ukuran,
        height: ukuran,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: warna,
          shape: BoxShape.circle,
          border: Border.all(color: Colors.white, width: 1.5),
        ),
        child: Icon(ikon, size: ukuran * 0.62, color: Colors.white),
      );
}

// ---------------------------------------------------------------------------
// Admin memilih titik lokasi pangkalan (dikunci di area Sungailiat)
// ---------------------------------------------------------------------------
class PilihLokasiScreen extends StatefulWidget {
  final LatLng? awal;
  const PilihLokasiScreen({super.key, this.awal});

  @override
  State<PilihLokasiScreen> createState() => _PilihLokasiScreenState();
}

class _PilihLokasiScreenState extends State<PilihLokasiScreen> {
  final MapController _controller = MapController();
  LatLng? _titik;
  bool _mencari = false;

  @override
  void initState() {
    super.initState();
    _titik = widget.awal;
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _pakaiPosisiSaya() async {
    setState(() => _mencari = true);
    final hasil = await LokasiService.instance.ambilPosisi();
    if (!mounted) return;
    setState(() => _mencari = false);
    if (hasil.ok) {
      setState(() => _titik = hasil.posisi);
      _controller.move(hasil.posisi!, 17);
    } else {
      showSnack(context, hasil.pesan ?? 'Posisi tidak tersedia.', isError: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(title: const Text('Pilih lokasi (Sungailiat)')),
      body: Stack(
        children: [
          FlutterMap(
            mapController: _controller,
            options: MapOptions(
              initialCenter: widget.awal ?? kPusatDefault,
              initialZoom: widget.awal != null ? 17 : 13.8,
              minZoom: 12.2,
              maxZoom: 19,
              cameraConstraint: CameraConstraint.contain(bounds: kBatasWilayah),
              interactionOptions: _tanpaRotasi,
              onTap: (_, titik) => setState(() => _titik = titik),
            ),
            children: [
              _tileLayer(GayaPeta.osm),
              if (_titik != null)
                MarkerLayer(markers: [
                  Marker(
                    point: _titik!,
                    width: 56,
                    height: 56,
                    alignment: Alignment.topCenter,
                    child: const Icon(Icons.location_on,
                        size: 56,
                        color: AppTheme.hijauPin,
                        shadows: [Shadow(color: Colors.black38, blurRadius: 6)]),
                  ),
                ]),
              _atribusi(GayaPeta.osm),
            ],
          ),
          Positioned(
            left: 12,
            right: 12,
            bottom: 38,
            child: Card(
              elevation: 6,
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      _titik == null
                          ? 'Ketuk peta Sungailiat untuk menaruh pin pangkalan.'
                          : 'Lat ${_titik!.latitude.toStringAsFixed(6)}, '
                              'Lng ${_titik!.longitude.toStringAsFixed(6)}',
                      style: theme.textTheme.bodyMedium
                          ?.copyWith(fontWeight: FontWeight.w600),
                    ),
                    const SizedBox(height: 12),
                    OutlinedButton.icon(
                      onPressed: _mencari ? null : _pakaiPosisiSaya,
                      icon: _mencari
                          ? const SizedBox(
                              width: 18,
                              height: 18,
                              child: CircularProgressIndicator(strokeWidth: 2))
                          : const Icon(Icons.my_location_rounded),
                      label: const Text('Gunakan lokasi saya'),
                    ),
                    const SizedBox(height: 8),
                    FilledButton.icon(
                      onPressed: _titik == null
                          ? null
                          : () => Navigator.of(context).pop(_titik),
                      icon: const Icon(Icons.check_rounded),
                      label: const Text('Simpan lokasi'),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
