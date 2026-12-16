import 'dart:io';

import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';

/// Utilizatorul a refuzat accesul la cameră (sau la galerie).
class AccesRefuzatException implements Exception {
  final bool camera;
  const AccesRefuzatException({required this.camera});
}

/// Fișierul ales nu este o imagine.
class NuEsteImagineException implements Exception {
  const NuEsteImagineException();
}

/// Recunoaște o imagine după primii octeți, nu după extensie:
/// JPEG, PNG, WebP, GIF sau HEIC/HEIF.
bool esteImagine(List<int> b) {
  bool incepeCu(List<int> p, [int de = 0]) {
    if (b.length < de + p.length) return false;
    for (var i = 0; i < p.length; i++) {
      if (b[de + i] != p[i]) return false;
    }
    return true;
  }

  if (incepeCu([0xFF, 0xD8, 0xFF])) return true; // JPEG
  if (incepeCu([0x89, 0x50, 0x4E, 0x47])) return true; // PNG
  if (incepeCu('GIF8'.codeUnits)) return true;
  if (incepeCu('RIFF'.codeUnits) && incepeCu('WEBP'.codeUnits, 8)) return true;
  if (incepeCu('ftyp'.codeUnits, 4)) {
    // HEIC/HEIF de la iPhone și de la multe telefoane Android.
    if (b.length < 12) return false;
    final marca = String.fromCharCodes(b.sublist(8, 12));
    return const {
      'heic',
      'heix',
      'hevc',
      'heim',
      'heis',
      'mif1',
      'msf1',
      'avif',
    }.contains(marca);
  }
  return false;
}

/// Alege fotografii din cameră sau galerie. Pozele sunt deja redimensionate
/// (cel mult [laturaMaxima] px) și comprimate de telefon. Întoarce căi către
/// fișiere temporare. În teste se înlocuiește cu o variantă falsă.
class SelectorFotografii {
  static const laturaMaxima = 1600.0;
  static const calitate = 80;

  final ImagePicker _picker;
  SelectorFotografii({ImagePicker? picker}) : _picker = picker ?? ImagePicker();

  /// null dacă utilizatorul a închis camera fără să facă poza.
  Future<String?> faPoza() async {
    final XFile? f;
    try {
      f = await _picker.pickImage(
        source: ImageSource.camera,
        maxWidth: laturaMaxima,
        maxHeight: laturaMaxima,
        imageQuality: calitate,
      );
    } on PlatformException catch (e) {
      throw _mesajPentru(e, camera: true);
    }
    if (f == null) return null;
    await _verifica(f.path);
    return f.path;
  }

  /// Cel mult [maxim] poze; listă goală dacă utilizatorul renunță.
  Future<List<String>> alegeDinGalerie(int maxim) async {
    final List<XFile> f;
    try {
      f = await _picker.pickMultiImage(
        maxWidth: laturaMaxima,
        maxHeight: laturaMaxima,
        imageQuality: calitate,
        limit: maxim,
      );
    } on PlatformException catch (e) {
      throw _mesajPentru(e, camera: false);
    }
    for (final x in f) {
      await _verifica(x.path);
    }
    return f.map((x) => x.path).toList();
  }

  static Object _mesajPentru(PlatformException e, {required bool camera}) =>
      switch (e.code) {
        'camera_access_denied' => const AccesRefuzatException(camera: true),
        'photo_access_denied' => const AccesRefuzatException(camera: false),
        'invalid_image' => const NuEsteImagineException(),
        _ => e,
      };

  static Future<void> _verifica(String cale) async {
    final raf = await File(cale).open();
    try {
      if (!esteImagine(await raf.read(16))) {
        throw const NuEsteImagineException();
      }
    } finally {
      await raf.close();
    }
  }
}
