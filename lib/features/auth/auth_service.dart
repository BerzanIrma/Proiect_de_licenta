import 'dart:convert';

import 'package:flutter/widgets.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:asistenta_casnica/features/auth/supabase_auth_backend.dart';

/// Rolul unui cont. Administratorul are propria interfață (AdminNavigation),
/// utilizatorul obișnuit pe cea cu probleme, soluții și salvări.
enum RolUtilizator { utilizator, administrator }

/// Rolul dintr-o valoare citită (ex. coloana „profiluri.rol”). Orice altă
/// valoare decât „administrator” înseamnă utilizator obișnuit.
RolUtilizator rolDin(Object? valoare) =>
    valoare == RolUtilizator.administrator.name
    ? RolUtilizator.administrator
    : RolUtilizator.utilizator;

class Utilizator {
  /// Identifică autorul problemelor, soluțiilor și salvărilor: uuid-ul din
  /// Supabase. Fără [id] (variantele locale), e emailul.
  final String id;
  final String nume;
  final String email;
  final DateTime membruDin;
  final RolUtilizator rol;

  /// false dacă rolul nu a putut fi citit din „profiluri” (ex. fără
  /// internet). Atunci aplicația nu arată nicio interfață până nu îl
  /// confirmă baza de date.
  final bool rolConfirmat;
  const Utilizator({
    String? id,
    required this.nume,
    required this.email,
    required this.membruDin,
    this.rol = RolUtilizator.utilizator,
    this.rolConfirmat = true,
  }) : id = id ?? email;

  bool get esteAdministrator => rol == RolUtilizator.administrator;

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
    'id': id,
    'nume': nume,
    'email': email,
    'membruDin': membruDin.toIso8601String(),
    'rol': rol.name,
  };

  factory Utilizator.fromJson(Map<String, dynamic> j) => Utilizator(
    id: j['id'] as String?,
    nume: j['nume'] as String,
    email: j['email'] as String,
    membruDin: DateTime.parse(j['membruDin'] as String),
    rol: rolDin(j['rol']),
  );
}

class AuthException implements Exception {
  final String mesaj;
  const AuthException(this.mesaj);
  @override
  String toString() => mesaj;
}

/// Unde se fac efectiv înregistrarea, autentificarea și celelalte. În
/// aplicație: [SupabaseAuthBackend]. În teste: o implementare locală.
/// Toate metodele aruncă [AuthException] cu mesaje în română.
abstract class AuthBackend {
  /// Utilizatorul sesiunii salvate pe dispozitiv, sau null.
  Future<Utilizator?> sesiuneCurenta();

  /// Creează contul (mereu cu rolul „utilizator”). Întoarce utilizatorul
  /// conectat, sau null dacă trebuie întâi confirmat emailul.
  Future<Utilizator?> inregistreaza({
    required String nume,
    required String email,
    required String parola,
  });

  Future<Utilizator> autentifica({
    required String email,
    required String parola,
  });

  Future<void> trimiteResetareParola(String email);

  Future<void> deconecteaza();
}

/// Starea autentificării pentru ecrane. Lucrul efectiv îl face [AuthBackend]
/// (Supabase Auth); aici rămân utilizatorul curent și numele cunoscute.
/// Ecranele folosesc: login, register, logout, resetPassword.
class AuthService extends ChangeNotifier {
  /// Numele conturilor care s-au conectat pe acest dispozitiv (id → nume),
  /// ca soluțiile și comentariile salvate local să arate numele autorului.
  static const _kNume = 'auth_nume_cunoscute';

  final AuthBackend _backend;

  AuthService({AuthBackend? backend})
    : _backend = backend ?? SupabaseAuthBackend();

  SharedPreferences? _prefs;
  Utilizator? _utilizator;
  bool _initializat = false;
  Map<String, String> _nume = {};

  Utilizator? get utilizator => _utilizator;
  bool get autentificat => _utilizator != null;
  bool get initializat => _initializat;

  /// Reia sesiunea salvată, dacă există; rolul se citește din nou din baza
  /// de date, la fiecare pornire.
  Future<void> init() async {
    _prefs = await SharedPreferences.getInstance();
    final raw = _prefs!.getString(_kNume);
    if (raw != null) {
      _nume = Map<String, String>.from(jsonDecode(raw) as Map);
    }
    try {
      _utilizator = await _backend.sesiuneCurenta();
      if (_utilizator != null) await _tineMinte(_utilizator!);
    } catch (e) {
      debugPrint('Sesiunea nu a putut fi reluată: $e');
    }
    _initializat = true;
    notifyListeners();
  }

  static String _normalizeaza(String email) => email.trim().toLowerCase();

  Future<void> _tineMinte(Utilizator u) async {
    if (_nume[u.id] == u.nume) return;
    _nume[u.id] = u.nume;
    await _prefs?.setString(_kNume, jsonEncode(_nume));
  }

  /// Întoarce true dacă utilizatorul e conectat imediat și false dacă
  /// trebuie întâi să-și confirme emailul.
  Future<bool> register({
    required String nume,
    required String email,
    required String parola,
  }) async {
    final u = await _backend.inregistreaza(
      nume: nume.trim(),
      email: _normalizeaza(email),
      parola: parola,
    );
    if (u == null) return false;
    await _tineMinte(u);
    _utilizator = u;
    notifyListeners();
    return true;
  }

  Future<void> login({required String email, required String parola}) async {
    final u = await _backend.autentifica(
      email: _normalizeaza(email),
      parola: parola,
    );
    await _tineMinte(u);
    _utilizator = u;
    notifyListeners();
  }

  /// Trimite emailul de resetare. Din motive de siguranță, serverul nu spune
  /// dacă există un cont cu acest email.
  Future<void> resetPassword(String email) =>
      _backend.trimiteResetareParola(_normalizeaza(email));

  /// Numele afișat pentru id-ul unui utilizator, dacă acel cont s-a conectat
  /// pe acest dispozitiv; altfel null.
  String? numeDupaId(String id) => _nume[id] ?? _nume[_normalizeaza(id)];

  /// Citește din nou rolul din baza de date (după „Reîncearcă”). Întoarce
  /// true dacă acum e confirmat.
  Future<bool> reverificaRolul() async {
    try {
      final u = await _backend.sesiuneCurenta();
      _utilizator = u;
      if (u != null) await _tineMinte(u);
    } catch (e) {
      debugPrint('Rolul nu a putut fi verificat: $e');
    }
    notifyListeners();
    return _utilizator?.rolConfirmat ?? false;
  }

  Future<void> logout() async {
    await _backend.deconecteaza();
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
