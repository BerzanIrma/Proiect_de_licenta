import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter_image_compress/flutter_image_compress.dart';

/// Fotografia nu a putut fi pregătită pentru încărcare; [mesaj] e în română.
class FotografieException implements Exception {
  final String mesaj;
  const FotografieException(this.mesaj);
  @override
  String toString() => mesaj;
}

/// Limitele fotografiilor încărcate pe server (la fel ca în poze_storage.sql).
abstract final class LimiteFotografii {
  static const laturaMaxima = 1600;
  static const calitateJpeg = 80;
  static const octetiMaxim = 5 * 1024 * 1024;

  /// Cel mult atâtea fotografii pe problemă (trigger-ul limita_imagini).
  static const numarMaxim = 5;

  static const preaMare =
      'Fotografia e prea mare (cel mult 5 MB). Alege altă fotografie.';
  static const invalida =
      'Fotografia nu a putut fi citită. Alege o imagine JPEG, PNG sau WebP.';
}

/// Latura scurtă pe care o cerem compresorului, ca latura lungă să fie cel
/// mult [maxim]. Compresorul micșorează cu `max(1, min(w / min, h / min))`;
/// cu ambele minime egale cu latura scurtă dorită, latura lungă iese exact
/// [maxim], indiferent dacă poza e verticală sau orizontală.
int laturaScurtaTinta(int latime, int inaltime, {int maxim = 1600}) {
  final lunga = latime > inaltime ? latime : inaltime;
  final scurta = latime > inaltime ? inaltime : latime;
  if (lunga <= maxim) return scurta;
  return (scurta * maxim / lunga).round().clamp(1, maxim);
}

/// Redimensionează și comprimă o fotografie înainte de încărcare: latura
/// maximă [LimiteFotografii.laturaMaxima], JPEG calitate
/// [LimiteFotografii.calitateJpeg], fără date EXIF (ex. locația).
/// În teste se înlocuiește cu o variantă care nu folosește telefonul.
class CompresorFotografii {
  const CompresorFotografii();

  /// Octeții JPEG gata de încărcat. Aruncă [FotografieException].
  Future<Uint8List> comprima(String cale) async {
    final Uint8List? rezultat;
    try {
      final latura = await _laturaScurta(cale);
      rezultat = await FlutterImageCompress.compressWithFile(
        cale,
        minWidth: latura,
        minHeight: latura,
        quality: LimiteFotografii.calitateJpeg,
        format: CompressFormat.jpeg,
      );
    } catch (e) {
      debugPrint('Compresia fotografiei a eșuat: $e');
      throw const FotografieException(LimiteFotografii.invalida);
    }
    if (rezultat == null || rezultat.isEmpty) {
      throw const FotografieException(LimiteFotografii.invalida);
    }
    if (rezultat.length > LimiteFotografii.octetiMaxim) {
      throw const FotografieException(LimiteFotografii.preaMare);
    }
    return rezultat;
  }

  /// Latura scurtă țintă, din dimensiunile citite fără a decoda toată poza.
  /// Dacă formatul nu poate fi citit aici (ex. HEIC pe unele telefoane),
  /// presupunem raportul 4:3; telefonul a micșorat deja poza la alegere.
  static Future<int> _laturaScurta(String cale) async {
    const implicit = LimiteFotografii.laturaMaxima * 3 ~/ 4;
    try {
      final buffer = await ui.ImmutableBuffer.fromUint8List(
        await File(cale).readAsBytes(),
      );
      final d = await ui.ImageDescriptor.encoded(buffer);
      final latura = laturaScurtaTinta(
        d.width,
        d.height,
        maxim: LimiteFotografii.laturaMaxima,
      );
      d.dispose();
      buffer.dispose();
      return latura;
    } catch (_) {
      return implicit;
    }
  }
}
