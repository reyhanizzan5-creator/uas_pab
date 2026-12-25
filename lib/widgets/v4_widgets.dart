import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../config/app_theme.dart';
import '../models/pesanan.dart';

class DualPoolMeter extends StatelessWidget {
  final int onlineSisa;
  final int onlineAwal;
  final int offlineSisa;
  final int offlineAwal;

  const DualPoolMeter({
    super.key,
    required this.onlineSisa,
    required this.onlineAwal,
    required this.offlineSisa,
    required this.offlineAwal,
  });

  @override
  Widget build(BuildContext context) {
    final totalAwal = (onlineAwal + offlineAwal).clamp(1, 999999);
    final onlineRatio = onlineAwal <= 0 ? 0.0 : (onlineSisa / onlineAwal).clamp(0.0, 1.0);
    final offlineRatio = offlineAwal <= 0 ? 0.0 : (offlineSisa / offlineAwal).clamp(0.0, 1.0);
    final persenOffline = ((offlineAwal / totalAwal) * 100).round();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _baris(
          context,
          label: 'Kuota Aplikasi (Online)',
          sisa: onlineSisa,
          awal: onlineAwal,
          ratio: onlineRatio,
          warna: onlineSisa == 0 ? AppTheme.jinggaApi : AppTheme.hijauTabung,
          icon: Icons.smartphone_rounded,
        ),
        if (offlineAwal > 0) ...[
          const SizedBox(height: 12),
          _baris(
            context,
            label: 'Khusus Warga Offline / Gaptek ($persenOffline%)',
            sisa: offlineSisa,
            awal: offlineAwal,
            ratio: offlineRatio,
            warna: AppTheme.unguOffline,
            icon: Icons.diversity_3_rounded,
          ),
        ],
      ],
    );
  }

  Widget _baris(
    BuildContext context, {
    required String label,
    required int sisa,
    required int awal,
    required double ratio,
    required Color warna,
    required IconData icon,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Icon(icon, size: 15, color: warna),
            const SizedBox(width: 6),
            Expanded(
              child: Text(label,
                  style: const TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w700,
                      color: AppTheme.teksUtama)),
            ),
            Text('$sisa / $awal tabung',
                style: TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w800,
                  color: warna,
                  fontFeatures: const [FontFeature.tabularFigures()],
                )),
          ],
        ),
        const SizedBox(height: 6),
        ClipRRect(
          borderRadius: BorderRadius.circular(8),
          child: LinearProgressIndicator(
            value: ratio,
            minHeight: 8,
            backgroundColor: warna.withValues(alpha: 0.12),
            valueColor: AlwaysStoppedAnimation<Color>(warna),
          ),
        ),
      ],
    );
  }
}

class LiveCountdownBadge extends StatefulWidget {
  final Pesanan pesanan;
  final bool besar;

  const LiveCountdownBadge({
    super.key,
    required this.pesanan,
    this.besar = false,
  });

  @override
  State<LiveCountdownBadge> createState() => _LiveCountdownBadgeState();
}

class _LiveCountdownBadgeState extends State<LiveCountdownBadge> {
  Timer? _timer;
  late Duration _sisa;

  @override
  void initState() {
    super.initState();
    _sisa = widget.pesanan.sisaWaktu();
    _startTimer();
  }

  @override
  void didUpdateWidget(covariant LiveCountdownBadge oldWidget) {
    super.didUpdateWidget(oldWidget);
    _sisa = widget.pesanan.sisaWaktu();
  }

  void _startTimer() {
    _timer?.cancel();
    if (!widget.pesanan.sedangOtw) return;
    _timer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (!mounted) return;
      final baru = widget.pesanan.sisaWaktu();
      setState(() => _sisa = baru);
      if (baru == Duration.zero) _timer?.cancel();
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (!widget.pesanan.sedangOtw) return const SizedBox.shrink();

    final habis = _sisa == Duration.zero;
    final menit = _sisa.inMinutes.toString().padLeft(2, '0');
    final detik = (_sisa.inSeconds % 60).toString().padLeft(2, '0');
    final Color warna;
    if (habis || _sisa.inMinutes < 5) {
      warna = AppTheme.merahBatal;
    } else if (_sisa.inMinutes < 10) {
      warna = AppTheme.jinggaApi;
    } else {
      warna = AppTheme.hijauTabung;
    }

    if (widget.besar) {
      return Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        decoration: BoxDecoration(
          color: warna.withValues(alpha: 0.1),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: warna.withValues(alpha: 0.35)),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              habis ? Icons.timer_off_rounded : Icons.timer_rounded,
              size: 20,
              color: warna,
            ),
            const SizedBox(width: 8),
            Text(
              habis ? 'WAKTU HABIS (30 MENIT)' : 'Sisa waktu: $menit:$detik',
              style: TextStyle(
                color: warna,
                fontWeight: FontWeight.w900,
                fontSize: 16,
                letterSpacing: 0.4,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
          ],
        ),
      );
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: warna.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(habis ? Icons.timer_off_rounded : Icons.timer_outlined,
              size: 13, color: warna),
          const SizedBox(width: 4),
          Text(
            habis ? 'Lewat batas' : '$menit:$detik',
            style: TextStyle(
              color: warna,
              fontSize: 11.5,
              fontWeight: FontWeight.w800,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
        ],
      ),
    );
  }
}

class InfoBanner extends StatelessWidget {
  final IconData icon;
  final String text;
  final Color color;
  final Widget? trailing;

  const InfoBanner({
    super.key,
    required this.icon,
    required this.text,
    this.color = AppTheme.hijauTabung,
    this.trailing,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: color.withValues(alpha: 0.22)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 19, color: color),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              text,
              style: TextStyle(
                fontSize: 12.5,
                height: 1.4,
                color: AppTheme.teksUtama,
                fontWeight: FontWeight.w500,
              ),
            ),
          ),
          if (trailing != null) ...[
            const SizedBox(width: 8),
            trailing!,
          ],
        ],
      ),
    );
  }
}

class BatchStatusChip extends StatelessWidget {
  final String status;
  const BatchStatusChip(this.status, {super.key});

  @override
  Widget build(BuildContext context) {
    final Color warna;
    final String label;
    final IconData icon;
    switch (status) {
      case 'aktif':
        warna = AppTheme.hijauTabung;
        label = 'Aktif';
        icon = Icons.local_shipping_outlined;
        break;
      case 'perlu_audit':
        warna = AppTheme.merahBatal;
        label = 'Perlu Audit';
        icon = Icons.warning_amber_rounded;
        break;
      default:
        warna = AppTheme.abuNetral;
        label = 'Selesai';
        icon = Icons.verified_outlined;
    }
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: warna.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 14, color: warna),
          const SizedBox(width: 5),
          Text(label,
              style: TextStyle(
                  color: warna, fontWeight: FontWeight.w700, fontSize: 12)),
        ],
      ),
    );
  }
}
