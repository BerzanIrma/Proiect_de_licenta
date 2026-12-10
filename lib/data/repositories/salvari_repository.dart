import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

/// Problemele salvate (marcaje), local, în SharedPreferences. O salvare per
/// utilizator și problemă.
class SalvariRepository {
  static const _kSalvari = 'salvari';

  Future<SharedPreferences> get _prefs => SharedPreferences.getInstance();

  Future<List<Map<String, dynamic>>> _toate() async {
    final raw = (await _prefs).getString(_kSalvari);
    if (raw == null) return [];
    return (jsonDecode(raw) as List)
        .map((e) => Map<String, dynamic>.from(e as Map))
        .toList();
  }

  Future<void> _scrie(List<Map<String, dynamic>> l) async =>
      (await _prefs).setString(_kSalvari, jsonEncode(l));

  static bool _a(Map<String, dynamic> s, String u, String p) =>
      s['idUtilizator'] == u && s['idProblema'] == p;

  Future<bool> esteSalvata(String idUtilizator, String idProblema) async =>
      (await _toate()).any((s) => _a(s, idUtilizator, idProblema));

  /// Id-urile problemelor salvate de utilizator, de la cea salvată cel mai recent.
  Future<List<String>> salvate(String idUtilizator) async {
    final ale =
        (await _toate())
            .where((s) => s['idUtilizator'] == idUtilizator)
            .toList()
          ..sort(
            (a, b) => (b['data'] as String).compareTo(a['data'] as String),
          );
    return ale.map((s) => s['idProblema'] as String).toList();
  }

  /// Salvează problema; nu face nimic dacă e deja salvată.
  Future<void> salveaza(String idUtilizator, String idProblema) async {
    final toate = await _toate();
    if (toate.any((s) => _a(s, idUtilizator, idProblema))) return;
    toate.add({
      'idUtilizator': idUtilizator,
      'idProblema': idProblema,
      'data': DateTime.now().toIso8601String(),
    });
    await _scrie(toate);
  }

  Future<void> elimina(String idUtilizator, String idProblema) async {
    final toate = await _toate();
    toate.removeWhere((s) => _a(s, idUtilizator, idProblema));
    await _scrie(toate);
  }

  /// Salvează sau elimină. Întoarce true dacă acum e salvată.
  Future<bool> comuta(String idUtilizator, String idProblema) async {
    if (await esteSalvata(idUtilizator, idProblema)) {
      await elimina(idUtilizator, idProblema);
      return false;
    }
    await salveaza(idUtilizator, idProblema);
    return true;
  }
}
