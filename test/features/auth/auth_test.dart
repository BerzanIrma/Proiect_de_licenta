import '../../helpers/auth_fals.dart';

import 'dart:io';

import 'package:asistenta_casnica/features/auth/auth_service.dart';
import 'package:asistenta_casnica/features/auth/supabase_auth_backend.dart';
import 'package:supabase_flutter/supabase_flutter.dart' as sb;
import 'package:asistenta_casnica/main.dart';
import 'package:asistenta_casnica/core/limba/limba.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  testWidgets('cont nou, deconectare, parolă greșită, autentificare', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1170, 2532);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);

    final auth = AuthService(backend: AuthFals());
    await auth.init();
    await tester.pumpWidget(App(auth: auth));
    await tester.pumpAndSettle();
    expect(find.text('Autentificare'), findsOneWidget);

    // Cont nou
    await tester.tap(find.text('Creează unul'));
    await tester.pumpAndSettle();
    final campuri = find.byType(TextFormField);
    await tester.enterText(campuri.at(0), 'Elena Rusu');
    await tester.enterText(campuri.at(1), 'elena@exemplu.md');
    await tester.enterText(campuri.at(2), 'secret1');
    await tester.enterText(campuri.at(3), 'secret1');
    await tester.ensureVisible(find.text('Creează contul'));
    await tester.tap(find.text('Creează contul'));
    await tester.pumpAndSettle();
    expect(
      find.text('Trebuie să accepți regulile comunității.'),
      findsOneWidget,
    );

    await tester.tap(find.textContaining('Accept regulile'));
    await tester.tap(find.text('Creează contul'));
    await tester.pumpAndSettle(const Duration(seconds: 1));
    expect(find.text('Ce s-a stricat azi?'), findsOneWidget);
    expect(auth.utilizator?.initiale, 'ER');

    // Deconectare (din Profil)
    await tester.tap(find.text('Profil'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Deconectare'));
    await tester.pumpAndSettle();
    expect(find.text('Autentificare'), findsOneWidget);

    // Parolă greșită
    await tester.enterText(
      find.byType(TextFormField).at(0),
      'Elena@Exemplu.md',
    );
    await tester.enterText(find.byType(TextFormField).at(1), 'gresit');
    await tester.tap(find.text('Autentificare'));
    await tester.pumpAndSettle(const Duration(seconds: 1));
    expect(find.text('Email sau parolă incorectă.'), findsOneWidget);

    // Parolă corectă
    await tester.enterText(find.byType(TextFormField).at(1), 'secret1');
    await tester.tap(find.text('Autentificare'));
    await tester.pumpAndSettle(const Duration(seconds: 1));
    expect(find.text('Ce s-a stricat azi?'), findsOneWidget);

    // Sesiunea rămâne salvată după repornire
    final auth2 = AuthService(backend: AuthFals());
    await auth2.init();
    expect(auth2.utilizator?.email, 'elena@exemplu.md');
  });

  group('mesajele de eroare de la Supabase, în română', () {
    String mesaj(Object e) => mesajPentruEroare(e).mesaj;

    test('email deja folosit', () {
      expect(
        mesaj(const sb.AuthApiException('x', code: 'user_already_exists')),
        MesajeAuth.emailFolosit,
      );
      expect(
        mesaj(const sb.AuthApiException('User already registered')),
        MesajeAuth.emailFolosit,
      );
    });

    test('parolă greșită', () {
      expect(
        mesaj(const sb.AuthApiException('x', code: 'invalid_credentials')),
        MesajeAuth.credentialeGresite,
      );
      expect(
        mesaj(const sb.AuthApiException('Invalid login credentials')),
        MesajeAuth.credentialeGresite,
      );
    });

    test('parolă prea scurtă', () {
      expect(
        mesaj(
          sb.AuthWeakPasswordException(
            message: 'x',
            statusCode: '422',
            reasons: ['length'],
          ),
        ),
        MesajeAuth.parolaSlaba,
      );
      expect(
        mesaj(const sb.AuthApiException('x', code: 'weak_password')),
        MesajeAuth.parolaSlaba,
      );
    });

    test('fără internet', () {
      expect(
        mesaj(const SocketException('Failed host lookup')),
        MesajeAuth.faraInternet,
      );
      expect(
        mesaj(sb.AuthRetryableFetchException(message: 'x')),
        MesajeAuth.faraInternet,
      );
    });

    test('altele', () {
      expect(
        mesaj(const sb.AuthApiException('x', code: 'email_not_confirmed')),
        MesajeAuth.emailNeconfirmat,
      );
      expect(mesaj(StateError('?')), MesajeAuth.necunoscuta);
    });
  });

  Future<AuthService> porneste(WidgetTester tester, AuthFals backend) async {
    tester.view.physicalSize = const Size(1170, 2532);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    final auth = AuthService(backend: backend);
    await tester.runAsync(auth.init);
    await tester.pumpWidget(App(auth: auth));
    await tester.pumpAndSettle();
    return auth;
  }

  Future<void> completeazaInregistrarea(
    WidgetTester tester,
    String email,
  ) async {
    await tester.tap(find.text('Creează unul'));
    await tester.pumpAndSettle();
    final campuri = find.byType(TextFormField);
    await tester.enterText(campuri.at(0), 'Elena Rusu');
    await tester.enterText(campuri.at(1), email);
    await tester.enterText(campuri.at(2), 'secret1');
    await tester.enterText(campuri.at(3), 'secret1');
    await tester.ensureVisible(find.textContaining('Accept regulile'));
    await tester.tap(find.textContaining('Accept regulile'));
    await tester.ensureVisible(find.text('Creează contul'));
    await tester.tap(find.text('Creează contul'));
    await tester.runAsync(
      () => Future.delayed(const Duration(milliseconds: 50)),
    );
    await tester.pumpAndSettle();
  }

  testWidgets('email deja folosit: mesaj în aplicație', (tester) async {
    final backend = AuthFals();
    await tester.runAsync(() async {
      await backend.inregistreaza(
        nume: 'Elena',
        email: 'elena@exemplu.md',
        parola: 'secret1',
        limba: Limba.ro,
      );
      await backend.deconecteaza();
    });
    final auth = await porneste(tester, backend);
    await completeazaInregistrarea(tester, 'elena@exemplu.md');
    expect(find.text(MesajeAuth.emailFolosit), findsOneWidget);
    expect(auth.autentificat, isFalse);
  });

  testWidgets('cu confirmarea emailului: înapoi la login, cu explicație', (
    tester,
  ) async {
    final auth = await porneste(tester, AuthFals(cuConfirmareEmail: true));
    await completeazaInregistrarea(tester, 'elena@exemplu.md');
    expect(auth.autentificat, isFalse);
    expect(find.text('Autentificare'), findsOneWidget);
    expect(find.textContaining('confirmă adresa'), findsOneWidget);
  });

  testWidgets('„Ai uitat parola?” cere emailul de resetare', (tester) async {
    final backend = AuthFals();
    await porneste(tester, backend);
    await tester.tap(find.text('Ai uitat parola?'));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byType(TextFormField).first,
      ' Elena@Exemplu.md',
    );
    await tester.tap(find.text('Trimite linkul'));
    await tester.runAsync(
      () => Future.delayed(const Duration(milliseconds: 50)),
    );
    await tester.pumpAndSettle();
    expect(backend.resetareCeruta, 'elena@exemplu.md');
    expect(find.text('Verifică-ți emailul'), findsOneWidget);
  });

  test('numele autorilor conectați pe dispozitiv rămân cunoscute', () async {
    final auth = AuthService(backend: AuthFals());
    await auth.init();
    await auth.register(
      nume: 'Elena Rusu',
      email: 'elena@exemplu.md',
      parola: 'secret1',
    );
    await auth.logout();
    final dinNou = AuthService(backend: AuthFals());
    await dinNou.init();
    expect(dinNou.autentificat, isFalse);
    expect(dinNou.numeDupaId('ELENA@exemplu.md'), 'Elena Rusu');
  });
}
