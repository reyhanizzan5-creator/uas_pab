import 'package:material_ui/material_ui.dart';

import '../config/app_theme.dart';

class AvatarPengguna extends StatelessWidget {
  final String? url;
  final String nama;
  final double radius;
  final Color warna;

  const AvatarPengguna({
    super.key,
    required this.url,
    required this.nama,
    this.radius = 20,
    this.warna = AppTheme.hijauTabung,
  });

  @override
  Widget build(BuildContext context) {
    final n = nama.trim();
    return CircleAvatar(
      radius: radius,
      backgroundColor: Color.alphaBlend(
          warna.withValues(alpha: 0.12), Colors.white),
      foregroundImage: url == null ? null : NetworkImage(url!),
      onForegroundImageError: url == null ? null : (_, __) {},
      child: Text(
        n.isEmpty ? '?' : n[0].toUpperCase(),
        style: TextStyle(
            color: warna,
            fontWeight: FontWeight.w800,
            fontSize: radius * 0.85),
      ),
    );
  }
}
