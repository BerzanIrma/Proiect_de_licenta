import 'dart:convert';
import 'dart:math';

import 'package:crypto/crypto.dart';
import 'package:flutter/widgets.dart';
import 'package:shared_preferences/shared_preferences.dart';

class Utilizator {
  final String nume;
  final String email;
  final DateTime membruDin;
  const Utilizator({
    required this.nume,
    required this.email,
    required this.membruDin,
  });

  String get initiale {
    final parti = nume
        .trim()
        .split(RegExp(r'\s+'))
        .where((p) => p.isNotEmpty)
        .toList();
    if (parti.isEmpty) return '?';
    if (parti.length == 1) return parti.first[0].toUpperCase();
    return (parti.first[0] + parti.last[0]).toUpperCase();
  }

  Map<String, dynamic> toJson() => {
    'nume': nume,
    'email': email,
    'membruDin': membruDin.toIso8601String(),
  };

  factory Utilizator.fromJson(Map<String, dynamic> j) => Utilizator(
    nume: j['nume'] as String,
    email: j['email'] as String,
    membruDin: DateTime.parse(j['membruDin'] as String),
  );
}

class AuthException implements Exception {
  final String mesaj;
  const AuthException(this.mesaj);
  @override
  String toString() => mesaj;
}

/// Autentificare locală (pe dispozitiv). Conturile sunt salvate în
/// SharedPreferences, iar parolele doar ca hash SHA-256 cu salt.
/// Când adăugăm un backend (ex. Firebase), înlocuim doar această clasă —
/// ecranele folosesc aceleași metode: login, register, logout, resetPassword.
class AuthService extends ChangeNotifier {
  static const _kConturi = 'auth_conturi';
  static const _kSesiune = 'auth_sesiune';

  SharedPreferences? _prefs;
  Utilizator? _utilizator;
  bool _initializat = false;

  Utilizator? get utilizator => _utilizator;
  bool get autentificat => _utilizator != null;
  bool get initializat => _initializat;

  Future<void> init() async {
    _prefs = await SharedPreferences.getInstance();
    final email = _prefs!.getString(_kSesiune);
    if (email != null) {
      final cont = _conturi()[email];
      if (cont != null) {
        _utilizator = Utilizator.fromJson(
          Map<String, dynamic>.from(cont['user'] as Map),
        );
      }
    }
    _initializat = true;
    notifyListeners();
  }

  Map<String, dynamic> _conturi() {
    final raw = _prefs!.getString(_kConturi);
    if (raw == null) return {};
    return Map<String, dynamic>.from(jsonDecode(raw) as Map);
  }

  Future<void> _salveazaConturi(Map<String, dynamic> c) =>
      _prefs!.setString(_kConturi, jsonEncode(c));

  static String _hash(String parola, String salt) =>
      sha256.convert(utf8.encode('$salt:$parola')).toString();

  static String _saltNou() {
    final r = Random.secure();
    return base64Url.encode(List<int>.generate(16, (_) => r.nextInt(256)));
  }

  static String _normalizeaza(String email) => email.trim().toLowerCase();

  Future<void> register({
    required String nume,
    required String email,
    required String parola,
  }) async {
    await Future.delayed(const Duration(milliseconds: 500));
    final e = _normalizeaza(email);
    final conturi = _conturi();
    if (conturi.containsKey(e)) {
      throw const AuthException('Există deja un cont cu acest email.');
    }
    final salt = _saltNou();
    final user = Utilizator(
      nume: nume.trim(),
      email: e,
      membruDin: DateTime.now(),
    );
    conturi[e] = {
      'salt': salt,
      'hash': _hash(parola, salt),
      'user': user.toJson(),
    };
    await _salveazaConturi(conturi);
    await _prefs!.setString(_kSesiune, e);
    _utilizator = user;
    notifyListeners();
  }

  Future<void> login({required String email, required String parola}) async {
    await Future.delayed(const Duration(milliseconds: 500));
    final e = _normalizeaza(email);
    final cont = _conturi()[e] as Map?;
    if (cont == null || _hash(parola, cont['salt'] as String) != cont['hash']) {
      throw const AuthException('Email sau parolă incorectă.');
    }
    await _prefs!.setString(_kSesiune, e);
    _utilizator = Utilizator.fromJson(
      Map<String, dynamic>.from(cont['user'] as Map),
    );
    notifyListeners();
  }

  /// Local nu putem trimite emailuri; verificăm doar că există contul.
  /// Cu un backend real, aici se trimite linkul de resetare.
  Future<void> resetPassword(String email) async {
    await Future.delayed(const Duration(milliseconds: 500));
    if (!_conturi().containsKey(_normalizeaza(email))) {
      throw const AuthException('Nu există niciun cont cu acest email.');
    }
  }

  /// Numele afișat pentru un cont local, sau null dacă nu există.
  String? numeDupaEmail(String email) {
    if (_prefs == null) return null;
    final cont = _conturi()[_normalizeaza(email)] as Map?;
    return (cont?['user'] as Map?)?['nume'] as String?;
  }

  Future<void> logout() async {
    await _prefs!.remove(_kSesiune);
    _utilizator = null;
    notifyListeners();
  }
}

/// Face AuthService accesibil din orice ecran: `AuthScope.of(context)`.
class AuthScope extends InheritedNotifier<AuthService> {
  const AuthScope({super.key, required AuthService auth, required super.child})
    : super(notifier: auth);

  static AuthService of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<AuthScope>()!.notifier!;
}

/// Validări comune pentru formulare.
class Validari {
  static final _emailRe = RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$');

  static String? email(String? v) {
    if (v == null || v.trim().isEmpty) return 'Introdu adresa de email';
    if (!_emailRe.hasMatch(v.trim())) return 'Adresa de email nu este validă';
    return null;
  }

  static String? parola(String? v) {
    if (v == null || v.isEmpty) return 'Introdu parola';
    if (v.length < 6) return 'Parola trebuie să aibă cel puțin 6 caractere';
    return null;
  }

  static String? nume(String? v) {
    if (v == null || v.trim().length < 2) return 'Introdu numele tău';
    return null;
  }
}
