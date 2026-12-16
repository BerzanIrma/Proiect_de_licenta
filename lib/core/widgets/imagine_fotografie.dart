import 'dart:io';

import 'package:flutter/material.dart';

import 'package:asistenta_casnica/core/tema/tema.dart';
import 'package:asistenta_casnica/core/limba/limba.dart';

/// O fotografie dintr-o adresă web (Supabase Storage) sau dintr-un fișier de
/// pe telefon. Cât se încarcă arată un indicator; dacă nu se poate afișa
/// (ex. fără internet), arată o iconiță cu explicație, fără să blocheze.
class ImagineFotografie extends StatelessWidget {
  final String sursa;
  final double? latime;
  final double? inaltime;
  final BoxFit fit;
  final int? cacheWidth;
  final String? semanticLabel;

  const ImagineFotografie(
    this.sursa, {
    super.key,
    this.latime,
    this.inaltime,
    this.fit = BoxFit.contain,
    this.cacheWidth,
    this.semanticLabel,
  });

  static bool esteAdresaWeb(String sursa) =>
      sursa.startsWith('http://') || sursa.startsWith('https://');

  Widget _eroare(BuildContext context, Object _, StackTrace? _) => Tooltip(
    message: context.t.fotografieIndisponibila,
    child: Container(
      width: latime ?? 120,
      height: inaltime ?? 120,
      color: cSuprafata,
      child: const Icon(Icons.broken_image_outlined, color: cTextFin),
    ),
  );

  @override
  Widget build(BuildContext context) {
    if (!esteAdresaWeb(sursa)) {
      return Image.file(
        File(sursa),
        width: latime,
        height: inaltime,
        fit: fit,
        cacheWidth: cacheWidth,
        semanticLabel: semanticLabel,
        errorBuilder: _eroare,
      );
    }
    return Image.network(
      sursa,
      width: latime,
      height: inaltime,
      fit: fit,
      cacheWidth: cacheWidth,
      semanticLabel: semanticLabel,
      errorBuilder: _eroare,
      loadingBuilder: (context, copil, progres) => progres == null
          ? copil
          : SizedBox(
              width: latime ?? 120,
              height: inaltime ?? 120,
              child: const Center(
                child: SizedBox(
                  width: 22,
                  height: 22,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: cTextFin,
                  ),
                ),
              ),
            ),
    );
  }
}
