import 'dart:async';

import 'package:asistenta_casnica/core/widgets/animatii/miscare.dart';

/// Rulează înaintea tuturor testelor: oprește animațiile continue ale
/// fundalului, care altfel ar împiedica pumpAndSettle să se termine.
Future<void> testExecutable(FutureOr<void> Function() testMain) async {
  MiscareAmbientala.activa = false;
  await testMain();
}
