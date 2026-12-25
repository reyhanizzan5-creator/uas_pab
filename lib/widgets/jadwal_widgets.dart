import 'package:material_ui/material_ui.dart';

import '../config/app_theme.dart';
import '../models/jadwal.dart';

class JadwalList extends StatelessWidget {
  final List<Jadwal> jadwal;
  final bool kompak;

  const JadwalList({super.key, required this.jadwal, this.kompak = false});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    if (jadwal.isEmpty) {
      return Text(
        'Jadwal rutin belum diisi agen.',
        style: theme.textTheme.bodySmall
            ?.copyWith(color: theme.colorScheme.onSurfaceVariant),
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (final j in jadwal)
          Padding(
            padding: EdgeInsets.symmetric(vertical: kompak ? 2 : 4),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SizedBox(
                  width: kompak ? 64 : 76,
                  child: Text(
                    kompak ? j.hariSingkat : j.hariLengkap,
                    style: TextStyle(
                      fontWeight: FontWeight.w700,
                      color: j.hariIni ? AppTheme.hijauTabung : null,
                    ),
                  ),
                ),
                Text(j.rentangJam,
                    style: const TextStyle(fontWeight: FontWeight.w600)),
                if (j.hariIni) ...[
                  const SizedBox(width: 8),
                  Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
                    decoration: BoxDecoration(
                      color: AppTheme.hijauTabung.withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: const Text('Hari ini',
                        style: TextStyle(
                            fontSize: 11,
                            color: AppTheme.hijauTabung,
                            fontWeight: FontWeight.w700)),
                  ),
                ],
                if (j.catatan != null && !kompak) ...[
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(j.catatan!,
                        style: theme.textTheme.bodySmall,
                        overflow: TextOverflow.ellipsis),
                  ),
                ],
              ],
            ),
          ),
      ],
    );
  }
}
