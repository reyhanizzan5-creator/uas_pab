import 'dart:typed_data';

import 'package:image_picker/image_picker.dart';

import 'supabase_service.dart';

class FotoTerpilih {
  final Uint8List bytes;
  final String ext;
  final String contentType;
  const FotoTerpilih(this.bytes, this.ext, this.contentType);
}

class FotoService {
  FotoService._();
  static final ImagePicker _picker = ImagePicker();
  static const int _maksBytes = 5 * 1024 * 1024;

  static Future<FotoTerpilih?> pilihDariGaleri() => pilih(ImageSource.gallery);

  static Future<FotoTerpilih?> pilih(ImageSource sumber,
      {double maksSisi = 1280}) async {
    final x = await _picker.pickImage(
      source: sumber,
      maxWidth: maksSisi,
      maxHeight: maksSisi,
      imageQuality: 82,
    );
    if (x == null) return null;
    final bytes = await x.readAsBytes();
    if (bytes.length > _maksBytes) {
      throw Exception('Ukuran foto terlalu besar (maksimal 5 MB).');
    }
    final nama = x.name.toLowerCase();
    if (nama.endsWith('.png')) return FotoTerpilih(bytes, 'png', 'image/png');
    if (nama.endsWith('.webp')) return FotoTerpilih(bytes, 'webp', 'image/webp');
    return FotoTerpilih(bytes, 'jpg', 'image/jpeg');
  }

  static Future<void> ganti({
    required String pangkalanId,
    required FotoTerpilih foto,
    String? fotoLama,
  }) async {
    final svc = SupabaseService.instance;
    final path =
        await svc.uploadFoto(pangkalanId, foto.bytes, foto.ext, foto.contentType);
    try {
      await svc.setFotoPangkalan(pangkalanId, path);
    } catch (e) {
      await svc.hapusFile(path);
      rethrow;
    }
    if (fotoLama != null && fotoLama.isNotEmpty) {
      await svc.hapusFile(fotoLama);
    }
  }

  static Future<void> hapus({
    required String pangkalanId,
    String? fotoLama,
  }) async {
    final svc = SupabaseService.instance;
    await svc.setFotoPangkalan(pangkalanId, null);
    if (fotoLama != null && fotoLama.isNotEmpty) {
      await svc.hapusFile(fotoLama);
    }
  }
}
