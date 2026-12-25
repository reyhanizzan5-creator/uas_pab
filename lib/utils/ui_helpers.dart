import 'dart:async';
import 'dart:io';

import 'package:material_ui/material_ui.dart';
import 'package:http/http.dart' as http;
import 'package:intl/intl.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

void showSnack(BuildContext context, String message, {bool isError = false}) {
  if (!context.mounted) return;
  final messenger = ScaffoldMessenger.of(context);
  messenger
    ..hideCurrentSnackBar()
    ..showSnackBar(
      SnackBar(
        content: Text(message),
        behavior: SnackBarBehavior.floating,
        backgroundColor: isError ? Theme.of(context).colorScheme.error : null,
        duration: Duration(seconds: isError ? 5 : 3),
      ),
    );
}

Future<bool> confirmDialog(
  BuildContext context, {
  required String title,
  required String message,
  String confirmLabel = 'Ya',
  String cancelLabel = 'Batal',
  bool destructive = false,
}) async {
  final result = await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: Text(title),
      content: Text(message),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(ctx).pop(false),
          child: Text(cancelLabel),
        ),
        FilledButton(
          style: FilledButton.styleFrom(
            minimumSize: const Size(96, 44),
            backgroundColor:
                destructive ? Theme.of(ctx).colorScheme.error : null,
          ),
          onPressed: () => Navigator.of(ctx).pop(true),
          child: Text(confirmLabel),
        ),
      ],
    ),
  );
  return result ?? false;
}

String friendlyError(Object error) {
  if (error is AuthRetryableFetchException) {
    return 'Tidak dapat terhubung ke server. Periksa koneksi internet Anda.';
  }
  if (error is AuthException) {
    final m = error.message.toLowerCase();
    if (m.contains('invalid login credentials')) {
      return 'Email atau kata sandi salah.';
    }
    if (m.contains('email not confirmed')) {
      return 'Email belum dikonfirmasi. Cek kotak masuk email Anda.';
    }
    if (m.contains('already registered') || m.contains('already been registered')) {
      return 'Email sudah terdaftar. Silakan masuk.';
    }
    if (m.contains('password')) {
      return 'Kata sandi tidak memenuhi syarat (minimal 6 karakter).';
    }
    if (m.contains('rate limit') || m.contains('too many')) {
      return 'Terlalu banyak percobaan. Tunggu beberapa saat lalu coba lagi.';
    }
    return error.message;
  }
  if (error is PostgrestException) {
    if (error.code == '42501') {
      return 'Anda tidak memiliki hak akses untuk aksi ini.';
    }
    if (error.code == '23505') {
      return 'Data sudah ada (duplikat).';
    }
    if (error.code == '23514') {
      return 'Data tidak valid (melanggar batasan basis data).';
    }
    return error.message.isEmpty
        ? 'Terjadi kesalahan pada server.'
        : error.message;
  }
  if (error is SocketException || error is http.ClientException) {
    return 'Koneksi internet terputus. Periksa jaringan lalu coba lagi.';
  }
  if (error is TimeoutException) {
    return 'Server terlalu lama merespons. Coba lagi.';
  }
  if (error is FormatException) {
    return 'Format data dari server tidak sesuai.';
  }
  final text = error.toString();
  return text.startsWith('Exception: ') ? text.substring(11) : 'Terjadi kesalahan: $text';
}

class Fmt {
  Fmt._();

  static String tanggalJam(DateTime d) =>
      DateFormat('EEE, d MMM yyyy • HH:mm', 'id_ID').format(d);

  static String jam(DateTime d) => DateFormat('HH:mm', 'id_ID').format(d);

  static String tanggalSingkat(DateTime d) =>
      DateFormat('d MMM yyyy, HH:mm', 'id_ID').format(d);
}
