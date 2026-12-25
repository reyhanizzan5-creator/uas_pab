import 'package:material_ui/material_ui.dart';

import '../config/app_theme.dart';

class EmailVerifiedScreen extends StatelessWidget {
  final VoidCallback onLanjut;
  const EmailVerifiedScreen({super.key, required this.onLanjut});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(28),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 400),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: 88,
                    height: 88,
                    decoration: const BoxDecoration(
                      color: AppTheme.hijauLembut,
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(
                      Icons.verified_rounded,
                      size: 48,
                      color: AppTheme.hijauTabung,
                    ),
                  ),
                  const SizedBox(height: 24),
                  Text(
                    'Email Berhasil Diverifikasi!',
                    textAlign: TextAlign.center,
                    style: theme.textTheme.headlineSmall?.copyWith(
                      fontWeight: FontWeight.w900,
                      color: AppTheme.teksUtama,
                    ),
                  ),
                  const SizedBox(height: 12),
                  Text(
                    'Akun SiGas Anda sudah aktif. Sekarang Anda bisa memantau '
                    'ketersediaan gas elpiji 3 kg di wilayah Sungailiat secara real-time.',
                    textAlign: TextAlign.center,
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: AppTheme.teksSekunder,
                      height: 1.5,
                    ),
                  ),
                  const SizedBox(height: 28),
                  FilledButton.icon(
                    onPressed: onLanjut,
                    icon: const Icon(Icons.arrow_forward_rounded),
                    label: const Text('Lanjut ke Aplikasi'),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
