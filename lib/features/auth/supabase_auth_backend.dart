import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart' as sb;

import 'package:asistenta_casnica/data/servicii/supabase_conexiune.dart';
import 'package:asistenta_casnica/features/auth/auth_service.dart';

/// Mesajele de eroare afișate în aplicație.
abstract final class MesajeAuth {
  static const emailFolosit = 'Există deja un cont cu acest email.';
  static const credentialeGresite = 'Email sau parolă incorectă.';
  static const parolaSlaba =
      'Parola este prea scurtă sau prea simplă. Alege una mai lungă.';
  static const faraInternet =
      'Nu există conexiune la internet. Verifică rețeaua și încearcă din nou.';
  static const emailNeconfirmat =
      'Confirmă adresa de email din mesajul primit, apoi autentifică-te.';
  static const preaMulteIncercari =
      'Prea multe încercări. Așteaptă câteva minute și încearcă din nou.';
  static const emailInvalid = 'Adresa de email nu este validă.';
  static const inregistrariOprite = 'Înregistrarea conturilor noi este oprită.';
  static const neconfigurat =
      'Aplicația nu este conectată la server. Încearcă mai târziu.';
  static const necunoscuta = 'A apărut o eroare. Încearcă din nou.';
}

/// Traduce o eroare de la Supabase (sau de rețea) într-un mesaj în română.
AuthException traduceEroarea(Object e) {
  if (e is AuthException) return e;
  if (e is SocketException ||
      e is TimeoutException ||
      e is sb.AuthRetryableFetchException ||
      e.toString().contains('ClientException') ||
      e.toString().contains('Failed host lookup')) {
    return const AuthException(MesajeAuth.faraInternet);
  }
  if (e is sb.AuthWeakPasswordException) {
    return const AuthException(MesajeAuth.parolaSlaba);
  }
  if (e is sb.AuthException) {
    final mesaj = switch (e.code) {
      'user_already_exists' || 'email_exists' => MesajeAuth.emailFolosit,
      'invalid_credentials' => MesajeAuth.credentialeGresite,
      'weak_password' => MesajeAuth.parolaSlaba,
      'email_not_confirmed' => MesajeAuth.emailNeconfirmat,
      'over_email_send_rate_limit' ||
      'over_request_rate_limit' => MesajeAuth.preaMulteIncercari,
      'email_address_invalid' || 'validation_failed' => MesajeAuth.emailInvalid,
      'signup_disabled' => MesajeAuth.inregistrariOprite,
      _ => null,
    };
    if (mesaj != null) return AuthException(mesaj);
    // Serverele mai vechi trimit doar textul, fără cod.
    final text = e.message.toLowerCase();
    if (text.contains('invalid login credentials')) {
      return const AuthException(MesajeAuth.credentialeGresite);
    }
    if (text.contains('already registered')) {
      return const AuthException(MesajeAuth.emailFolosit);
    }
    if (text.contains('password')) {
      return const AuthException(MesajeAuth.parolaSlaba);
    }
  }
  debugPrint('Eroare de autentificare netradusă: $e');
  return const AuthException(MesajeAuth.necunoscuta);
}

/// Autentificarea prin Supabase Auth. Sesiunea e salvată de Supabase pe
/// dispozitiv. Numele și rolul vin din tabelul „profiluri”; rândul lui se
/// creează pe server, la înregistrare (trigger), mereu cu rolul „utilizator”.
/// Aplicația doar citește rolul, nu îl scrie niciodată.
class SupabaseAuthBackend implements AuthBackend {
  final sb.SupabaseClient? _clientDat;
  SupabaseAuthBackend({sb.SupabaseClient? client}) : _clientDat = client;

  sb.SupabaseClient get _client {
    final c = _clientDat;
    if (c != null) return c;
    if (!supabaseInitializat) {
      throw const AuthException(MesajeAuth.neconfigurat);
    }
    return sb.Supabase.instance.client;
  }

  Future<T> _ruleaza<T>(Future<T> Function() operatie) async {
    try {
      return await operatie();
    } catch (e) {
      throw traduceEroarea(e);
    }
  }

  /// Utilizatorul aplicației: numele și rolul din „profiluri”. Dacă profilul
  /// nu poate fi citit (ex. fără internet), rolul e neconfirmat
  /// ([Utilizator.rolConfirmat] = false): aplicația nu alege nicio interfață
  /// până nu îl confirmă baza de date.
  Future<Utilizator> _utilizator(sb.User u) async {
    var nume = (u.userMetadata?['nume'] as String?)?.trim() ?? '';
    var rol = RolUtilizator.utilizator;
    var confirmat = true;
    try {
      final profil = await _client
          .from('profiluri')
          .select('nume, rol')
          .eq('id', u.id)
          .maybeSingle();
      if (profil == null) {
        debugPrint('Nu există rând în „profiluri” pentru ${u.email}.');
      } else {
        final dinProfil = (profil['nume'] as String?)?.trim() ?? '';
        if (dinProfil.isNotEmpty) nume = dinProfil;
        rol = rolDin(profil['rol']);
      }
    } catch (e) {
      debugPrint('Profilul nu a putut fi citit: $e');
      confirmat = false;
    }
    final email = u.email ?? '';
    return Utilizator(
      id: u.id,
      nume: nume.isNotEmpty ? nume : email.split('@').first,
      email: email,
      membruDin: DateTime.tryParse(u.createdAt)?.toLocal() ?? DateTime.now(),
      rol: rol,
      rolConfirmat: confirmat,
    );
  }

  @override
  Future<Utilizator?> sesiuneCurenta() async {
    if (_clientDat == null && !supabaseInitializat) return null;
    final u = _client.auth.currentUser;
    return u == null ? null : _utilizator(u);
  }

  @override
  Future<Utilizator?> inregistreaza({
    required String nume,
    required String email,
    required String parola,
  }) => _ruleaza(() async {
    // Numele ajunge în „profiluri” prin trigger-ul de pe server. Rolul nu
    // se trimite: îl pune serverul, mereu „utilizator”.
    final r = await _client.auth.signUp(
      email: email,
      password: parola,
      data: {'nume': nume},
    );
    final u = r.user;
    // Cu confirmarea emailului pornită, Supabase nu dă eroare pentru un email
    // deja folosit, ci un utilizator fără identități.
    if (u == null || (u.identities?.isEmpty ?? false)) {
      throw const AuthException(MesajeAuth.emailFolosit);
    }
    if (r.session == null) return null; // trebuie confirmat emailul
    return _utilizator(u);
  });

  @override
  Future<Utilizator> autentifica({
    required String email,
    required String parola,
  }) => _ruleaza(() async {
    final r = await _client.auth.signInWithPassword(
      email: email,
      password: parola,
    );
    return _utilizator(r.user!);
  });

  @override
  Future<void> trimiteResetareParola(String email) =>
      _ruleaza(() => _client.auth.resetPasswordForEmail(email));

  @override
  Future<void> deconecteaza() async {
    if (_clientDat == null && !supabaseInitializat) return;
    try {
      await _client.auth.signOut();
    } catch (e) {
      // Fără internet, sesiunea locală se șterge oricum.
      debugPrint('Deconectarea de pe server nu a reușit: $e');
    }
  }
}
