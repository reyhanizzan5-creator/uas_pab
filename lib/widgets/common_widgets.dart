import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:intl/intl.dart';

import '../config/app_theme.dart';
import '../models/dashboard_stats.dart';

class StatusChip extends StatelessWidget {
  final String label;
  final Color color;
  final IconData? icon;

  const StatusChip({
    super.key,
    required this.label,
    required this.color,
    this.icon,
  });

  factory StatusChip.distribusi(String status) {
    switch (status) {
      case 'dijadwalkan':
        return const StatusChip(
            label: 'Dijadwalkan',
            color: Color(0xFF6B7280),
            icon: Icons.schedule_rounded);
      case 'dibuka':
        return const StatusChip(
            label: 'Dibuka',
            color: AppTheme.hijauTabung,
            icon: Icons.campaign_rounded);
      case 'habis':
        return const StatusChip(
            label: 'Stok habis',
            color: AppTheme.jinggaApi,
            icon: Icons.inventory_2_outlined);
      case 'selesai':
        return const StatusChip(
            label: 'Selesai',
            color: Color(0xFF6B7280),
            icon: Icons.check_circle_outline);
      default:
        return StatusChip(label: status, color: Colors.grey);
    }
  }

  factory StatusChip.pesanan(String status) {
    switch (status) {
      case 'sedang_otw':
        return const StatusChip(
            label: 'Sedang OTW',
            color: AppTheme.jinggaApi,
            icon: Icons.directions_walk_rounded);
      case 'sudah_diambil':
        return const StatusChip(
            label: 'Sudah Diambil',
            color: AppTheme.hijauTabung,
            icon: Icons.check_circle_rounded);
      case 'dibatalkan':
        return const StatusChip(
            label: 'Dibatalkan',
            color: AppTheme.merahBatal,
            icon: Icons.cancel_rounded);
      case 'kedaluwarsa':
        return const StatusChip(
            label: 'Kedaluwarsa',
            color: AppTheme.abuNetral,
            icon: Icons.timer_off_rounded);
      default:
        return StatusChip(label: status, color: Colors.grey);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            Icon(icon, size: 15, color: color),
            const SizedBox(width: 5),
          ],
          Text(
            label,
            style: TextStyle(
                color: color, fontWeight: FontWeight.w600, fontSize: 12.5),
          ),
        ],
      ),
    );
  }
}

class StokMeter extends StatelessWidget {
  final int sisa;
  final int awal;

  const StokMeter({super.key, required this.sisa, required this.awal});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final ratio = awal <= 0 ? 0.0 : (sisa / awal).clamp(0.0, 1.0).toDouble();
    final warna = sisa == 0
        ? AppTheme.merahBatal
        : (ratio <= 0.25 ? AppTheme.jinggaApi : AppTheme.hijauTabung);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.baseline,
          textBaseline: TextBaseline.alphabetic,
          children: [
            Text(
              '$sisa',
              style: theme.textTheme.displayMedium
                  ?.copyWith(fontWeight: FontWeight.w800, color: warna),
            ),
            const SizedBox(width: 8),
            Text('dari $awal tabung tersisa',
                style: theme.textTheme.bodyMedium),
          ],
        ),
        const SizedBox(height: 8),
        ClipRRect(
          borderRadius: BorderRadius.circular(8),
          child: LinearProgressIndicator(
            value: ratio,
            minHeight: 10,
            color: warna,
            backgroundColor: warna.withValues(alpha: 0.15),
          ),
        ),
      ],
    );
  }
}

class EmptyState extends StatelessWidget {
  final IconData icon;
  final String title;
  final String message;
  final Widget? action;

  const EmptyState({
    super.key,
    required this.icon,
    required this.title,
    required this.message,
    this.action,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 84,
              height: 84,
              decoration: const BoxDecoration(
                color: AppTheme.hijauLembut,
                shape: BoxShape.circle,
              ),
              child: Icon(icon, size: 40, color: AppTheme.hijauTabung),
            ),
            const SizedBox(height: 18),
            Text(title,
                textAlign: TextAlign.center,
                style: theme.textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.w800,
                  color: AppTheme.teksUtama,
                )),
            const SizedBox(height: 8),
            Text(message,
                textAlign: TextAlign.center,
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: AppTheme.teksSekunder,
                  height: 1.45,
                )),
            if (action != null) ...[const SizedBox(height: 20), action!],
          ],
        ),
      ),
    );
  }
}

class ErrorState extends StatelessWidget {
  final String message;
  final VoidCallback? onRetry;

  const ErrorState({super.key, required this.message, this.onRetry});

  @override
  Widget build(BuildContext context) {
    return EmptyState(
      icon: Icons.cloud_off_rounded,
      title: 'Terjadi kendala',
      message: message,
      action: onRetry == null
          ? null
          : OutlinedButton.icon(
              style: OutlinedButton.styleFrom(
                  minimumSize: const Size(160, 44)),
              onPressed: onRetry,
              icon: const Icon(Icons.refresh_rounded),
              label: const Text('Coba lagi'),
            ),
    );
  }
}

class SectionTitle extends StatelessWidget {
  final String text;
  final Widget? trailing;

  const SectionTitle(this.text, {super.key, this.trailing});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(4, 16, 4, 8),
      child: Row(
        children: [
          Expanded(
            child: Text(
              text,
              style: Theme.of(context)
                  .textTheme
                  .titleMedium
                  ?.copyWith(fontWeight: FontWeight.w700),
            ),
          ),
          if (trailing != null) trailing!,
        ],
      ),
    );
  }
}

class GradientHeader extends StatelessWidget {
  final String judul;
  final String? subjudul;
  final IconData icon;
  final Widget? bawah;

  const GradientHeader({
    super.key,
    required this.judul,
    this.subjudul,
    this.icon = Icons.propane_tank_rounded,
    this.bawah,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        gradient: AppTheme.gradien,
        borderRadius: BorderRadius.circular(24),
        boxShadow: [
          BoxShadow(
            color: AppTheme.hijauTabung.withValues(alpha: 0.28),
            blurRadius: 18,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(judul,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.titleLarge?.copyWith(
                            color: Colors.white, fontWeight: FontWeight.w800)),
                    if (subjudul != null) ...[
                      const SizedBox(height: 4),
                      Text(subjudul!,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.bodyMedium
                              ?.copyWith(color: Colors.white70)),
                    ],
                  ],
                ),
              ),
              const SizedBox(width: 12),
              CircleAvatar(
                radius: 26,
                backgroundColor: Colors.white24,
                child: Icon(icon, color: Colors.white, size: 28),
              ),
            ],
          ),
          if (bawah != null) ...[const SizedBox(height: 16), bawah!],
        ],
      ),
    );
  }
}

class HeaderStat extends StatelessWidget {
  final String nilai;
  final String label;
  const HeaderStat({super.key, required this.nilai, required this.label});

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 12),
        decoration: BoxDecoration(
          color: Colors.white.withValues(alpha: 0.16),
          borderRadius: BorderRadius.circular(14),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            Text(nilai,
                style: const TextStyle(
                    color: Colors.white,
                    fontSize: 22,
                    fontWeight: FontWeight.w800)),
            Text(label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(color: Colors.white70, fontSize: 12)),
          ],
        ),
      ),
    );
  }
}

class StatCard extends StatelessWidget {
  final IconData icon;
  final String nilai;
  final String label;
  final Color warna;
  final String? catatan;

  const StatCard({
    super.key,
    required this.icon,
    required this.nilai,
    required this.label,
    required this.warna,
    this.catatan,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: warna.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: warna.withValues(alpha: 0.2)),
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
                color: warna.withValues(alpha: 0.15), shape: BoxShape.circle),
            child: Icon(icon, color: warna, size: 20),
          ),
          const SizedBox(height: 6),
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(nilai,
                style: theme.textTheme.headlineMedium
                    ?.copyWith(fontWeight: FontWeight.w800, color: warna)),
          ),
          Text(label,
              textAlign: TextAlign.center,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: theme.textTheme.bodyMedium
                  ?.copyWith(fontWeight: FontWeight.w700)),
          if (catatan != null)
            Text(catatan!,
                textAlign: TextAlign.center,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: theme.textTheme.bodySmall
                    ?.copyWith(color: theme.colorScheme.onSurfaceVariant)),
        ],
      ),
    );
  }
}

class SegmentData {
  final String label;
  final int nilai;
  final Color warna;
  const SegmentData(this.label, this.nilai, this.warna);
}

class SegmentBar extends StatelessWidget {
  final List<SegmentData> data;
  const SegmentBar({super.key, required this.data});

  @override
  Widget build(BuildContext context) {
    final total = data.fold<int>(0, (a, b) => a + b.nilai);
    if (total == 0) {
      return const Text('Belum ada pesanan.');
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        ClipRRect(
          borderRadius: BorderRadius.circular(10),
          child: SizedBox(
            height: 16,
            child: Row(
              children: [
                for (final d in data.where((e) => e.nilai > 0))
                  Expanded(
                    flex: d.nilai,
                    child: Container(color: d.warna),
                  ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 12),
        Wrap(
          spacing: 16,
          runSpacing: 6,
          children: [
            for (final d in data)
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                      width: 10,
                      height: 10,
                      decoration:
                          BoxDecoration(color: d.warna, shape: BoxShape.circle)),
                  const SizedBox(width: 6),
                  Text('${d.label} ${d.nilai}',
                      style: const TextStyle(fontWeight: FontWeight.w600)),
                ],
              ),
          ],
        ),
      ],
    );
  }
}

class MiniBarChart extends StatelessWidget {
  final List<HarianStat> data;
  const MiniBarChart({super.key, required this.data});

  @override
  Widget build(BuildContext context) {
    if (data.isEmpty) return const Text('Belum ada data.');
    final maks = math.max(1, data.map((e) => e.total).fold<int>(0, math.max));
    const tinggiArea = 96.0;
    final hariFmt = DateFormat('E', 'id_ID');
    return SizedBox(
      height: tinggiArea + 44,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          for (final d in data)
            Expanded(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  Text(d.total == 0 ? '' : '${d.total}',
                      style: const TextStyle(
                          fontSize: 11, fontWeight: FontWeight.w700)),
                  const SizedBox(height: 4),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(6),
                    child: SizedBox(
                      width: 22,
                      height: math.max(4.0, tinggiArea * d.total / maks),
                      child: Column(
                        children: [
                          if (d.dibatalkan > 0)
                            Expanded(
                              flex: d.dibatalkan,
                              child: Container(color: AppTheme.merahBatal),
                            ),
                          if (d.diambil > 0)
                            Expanded(
                              flex: d.diambil,
                              child: Container(color: AppTheme.hijauTabung),
                            ),
                          if (d.total == 0)
                            Expanded(
                                child: Container(
                                    color: AppTheme.abuNetral
                                        .withValues(alpha: 0.2))),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(hariFmt.format(d.tanggal),
                      style: const TextStyle(fontSize: 11)),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

class RankRow extends StatelessWidget {
  final int urutan;
  final String nama;
  final int nilai;
  final int maks;
  const RankRow({
    super.key,
    required this.urutan,
    required this.nama,
    required this.nilai,
    required this.maks,
  });

  @override
  Widget build(BuildContext context) {
    final rasio = maks <= 0 ? 0.0 : (nilai / maks).clamp(0.0, 1.0).toDouble();
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        children: [
          CircleAvatar(
            radius: 13,
            backgroundColor: AppTheme.hijauTabung.withValues(alpha: 0.12),
            child: Text('$urutan',
                style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w800,
                    color: AppTheme.hijauTabung)),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(nama,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontWeight: FontWeight.w600)),
                const SizedBox(height: 4),
                ClipRRect(
                  borderRadius: BorderRadius.circular(6),
                  child: LinearProgressIndicator(
                    value: rasio,
                    minHeight: 7,
                    color: AppTheme.hijauMuda,
                    backgroundColor:
                        AppTheme.hijauTabung.withValues(alpha: 0.1),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 10),
          Text('$nilai',
              style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16)),
        ],
      ),
    );
  }
}
