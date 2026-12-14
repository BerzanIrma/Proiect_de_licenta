import 'dart:convert';

import 'package:asistenta_casnica/features/auth/auth_service.dart';
import 'package:asistenta_casnica/features/auth/supabase_auth_backend.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Înlocuiește Supabase Auth în teste: conturile, rolurile și sesiunea stau
/// în SharedPreferences (simulat), deci rămân între instanțe de
/// [AuthService], ca o sesiune salvată. Rolul se schimbă doar cu
/// [seteazaRol], ca și cum l-ar fi schimbat cineva în baza de date.
class AuthFals implements AuthBackend {
  static const _kConturi = 'test_auth_conturi';
  static const _kSesiune = 'test_auth_sesiune';

  /// Ca în Supabase, cu confirmarea emailului pornită.
  final bool cuConfirmareEmail;
  AuthFals({this.cuConfirmareEmail = false});

  /// Simulează „profiluri” imposibil de citit (ex. fără internet): rolul
  /// utilizatorului întors e neconfirmat.
  static bool profilIndisponibil = false;

  /// Ultimul email pentru care s-a cerut resetarea parolei.
  String? resetareCeruta;

  static Future<Map<String, dynamic>> _conturi() async {
    final raw = (await SharedPreferences.getInstance()).getString(_kConturi);
    return raw == null ? {} : Map<String, dynamic>.from(jsonDecode(raw) as Map);
  }

  static Future<void> _salveaza(Map<String, dynamic> c) async =>
      (await SharedPreferences.getInstance()).setString(
        _kConturi,
        jsonEncode(c),
      );

  /// Schimbă rolul din „baza de date”.
  static Future<void> seteazaRol(String email, RolUtilizator rol) async {
    final c = await _conturi();
    (c[email] as Map)['rol'] = rol.name;
    await _salveaza(c);
  }

  static Utilizator _utilizator(String email, Map cont) => Utilizator(
    nume: cont['nume'] as String,
    email: email,
    membruDin: DateTime.parse(cont['membruDin'] as String),
    rol: profilIndisponibil ? RolUtilizator.utilizator : rolDin(cont['rol']),
    rolConfirmat: !profilIndisponibil,
  );

  @override
  Future<Utilizator?> sesiuneCurenta() async {
    final email = (await SharedPreferences.getInstance()).getString(_kSesiune);
    final cont = email == null ? null : (await _conturi())[email] as Map?;
    return cont == null ? null : _utilizator(email!, cont);
  }

  @override
  Future<Utilizator?> inregistreaza({
    required String nume,
    required String email,
    required String parola,
  }) async {
    final c = await _conturi();
    if (c.containsKey(email)) {
      throw const AuthException(MesajeAuth.emailFolosit);
    }
    if (parola.length < 6) throw const AuthException(MesajeAuth.parolaSlaba);
    c[email] = {
      'nume': nume,
      'parola': parola,
      'rol': RolUtilizator.utilizator.name,
      'membruDin': DateTime.now().toIso8601String(),
    };
    await _salveaza(c);
    if (cuConfirmareEmail) return null;
    await (await SharedPreferences.getInstance()).setString(_kSesiune, email);
    return _utilizator(email, c[email] as Map);
  }

  @override
  Future<Utilizator> autentifica({
    required String email,
    required String parola,
  }) async {
    final cont = (await _conturi())[email] as Map?;
    if (cont == null || cont['parola'] != parola) {
      throw const AuthException(MesajeAuth.credentialeGresite);
    }
    await (await SharedPreferences.getInstance()).setString(_kSesiune, email);
    return _utilizator(email, cont);
  }

  @override
  Future<void> trimiteResetareParola(String email) async =>
      resetareCeruta = email;

  @override
  Future<void> deconecteaza() async =>
      (await SharedPreferences.getInstance()).remove(_kSesiune);
}
