import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart' as sb;

import 'package:asistenta_casnica/core/utils/id_nou.dart';
import 'package:asistenta_casnica/data/servicii/compresie_fotografii.dart';

/// Bucket-ul Storage cu fotografiile problemelor (vezi poze_storage.sql).
const bucketFotografii = 'poze-probleme';

/// Cât așteptăm încărcarea unei fotografii înainte să spunem că nu e
/// conexiune.
const limitaIncarcare = Duration(seconds: 60);

/// Calea unei fotografii noi în bucket: primul folder e uuid-ul
/// utilizatorului, cum cer politicile Storage.
String caleNouaFotografie(String idUtilizator) =>
    '$idUtilizator/${idNou()}.jpg';

/// true pentru o cale din bucket; false pentru un fișier de pe telefon
/// (o poză abia aleasă, care încă nu a fost încărcată).
bool esteCaleDinStorage(String cale) =>
    !cale.startsWith('/') && !cale.contains(':\\') && !cale.startsWith('file:');

/// Mesajul în română pentru o eroare Storage, sau null dacă nu o cunoaștem.
String? mesajEroareStorage(sb.StorageException e) {
  final text = '${e.message} ${e.error ?? ''}'.toLowerCase();
  if (e.statusCode == '413' ||
      text.contains('maximum allowed size') ||
      text.contains('too large')) {
    return LimiteFotografii.preaMare;
  }
  if (e.statusCode == '415' || text.contains('mime type')) {
    return 'Sunt permise doar imagini JPEG, PNG sau WebP.';
  }
  if (text.contains('bucket not found')) {
    return 'Spațiul pentru fotografii nu este pregătit pe server. '
        'Încearcă mai târziu.';
  }
  if (e.statusCode == '401' || text.contains('jwt')) {
    return 'Sesiunea a expirat. Deconectează-te și autentifică-te din nou.';
  }
  if (e.statusCode == '403' || text.contains('row-level security')) {
    return 'Nu ai dreptul să încarci această fotografie.';
  }
  return null;
}

/// Încarcă, șterge și dă adresa fotografiilor din Supabase Storage.
/// Pozele se comprimă înainte de încărcare cu [CompresorFotografii].
class FotografiiSupabase {
  final sb.SupabaseClient? _clientDat;
  final CompresorFotografii _compresor;

  FotografiiSupabase({
    sb.SupabaseClient? client,
    CompresorFotografii compresor = const CompresorFotografii(),
  }) : _clientDat = client,
       // ignore: prefer_initializing_formals
       _compresor = compresor;

  sb.StorageFileApi get _bucket => (_clientDat ?? sb.Supabase.instance.client)
      .storage
      .from(bucketFotografii);

  /// Adresa publică a fotografiei (fără cerere la server).
  String adresa(String cale) => _bucket.getPublicUrl(cale);

  /// Comprimă și încarcă fotografiile de pe telefon din [locale], în
  /// folderul lui [idUtilizator]. Întoarce căile din bucket, în aceeași
  /// ordine. Dacă o fotografie eșuează, cele deja încărcate se șterg și
  /// eroarea merge mai departe.
  Future<List<String>> incarca(List<String> locale, String idUtilizator) async {
    final incarcate = <String>[];
    try {
      for (final cale in locale) {
        final octeti = await _compresor.comprima(cale);
        final noua = caleNouaFotografie(idUtilizator);
        await _bucket
            .uploadBinary(
              noua,
              octeti,
              fileOptions: const sb.FileOptions(
                contentType: 'image/jpeg',
                cacheControl: '31536000',
              ),
            )
            .timeout(limitaIncarcare);
        incarcate.add(noua);
      }
      return incarcate;
    } catch (_) {
      await sterge(incarcate);
      rethrow;
    }
  }

  /// Șterge fișierele din bucket. Nu aruncă: un fișier rămas nu trebuie să
  /// împiedice salvarea problemei.
  Future<void> sterge(List<String> cai) async {
    final dinStorage = cai.where(esteCaleDinStorage).toList();
    if (dinStorage.isEmpty) return;
    try {
      await _bucket.remove(dinStorage).timeout(limitaIncarcare);
    } catch (e) {
      debugPrint('Fotografiile nu au putut fi șterse din Storage: $e');
    }
  }
}
