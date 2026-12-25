import 'package:material_ui/material_ui.dart';
import '../models/app_user.dart';
import '../screens/akun_screens.dart';
import '../services/supabase_service.dart';
import 'avatar_pengguna.dart';

class LogoutButton extends StatelessWidget {
  const LogoutButton({super.key});

  @override
  Widget build(BuildContext context) => ValueListenableBuilder<AppUser?>(
        valueListenable: SupabaseService.instance.profilSaya,
        builder: (context, user, _) => IconButton(
          tooltip: 'Akun',
          icon: user?.fotoUrl == null
              ? const Icon(Icons.account_circle_outlined)
              : AvatarPengguna(
                  url: user!.fotoUrl, nama: user.nama, radius: 15),
          onPressed: () => Navigator.of(context)
              .push(MaterialPageRoute(builder: (_) => const AkunScreen())),
        ),
      );
}
