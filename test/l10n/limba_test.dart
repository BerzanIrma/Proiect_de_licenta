import 'dart:convert';
import 'dart:io';

import 'package:asistenta_casnica/core/limba/limba.dart';
import 'package:asistenta_casnica/core/utils/format_data.dart';
import 'package:asistenta_casnica/features/administrare/admin_navigation.dart';
import 'package:asistenta_casnica/features/auth/auth_service.dart';
import 'package:asistenta_casnica/main.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../helpers/auth_fals.dart';

Map<String, dynamic> _arb(String limba) =>
    jsonDecode(File('lib/l10n/app_$limba.arb').readAsStringSync())
        as Map<String, dynamic>;

/// Cheile cu texte (fără metadatele „@…”).
Map<String, String> _texte(Map<String, dynamic> arb) => {
  for (final e in arb.entries)
    if (!e.key.startsWith('@')) e.key: e.value as String,
};

/// Parametrii unui text: `{nume}` simple și variabilele de plural/select.
Set<String> _parametri(String text) => {
  // Deschiderile de ramuri („one{”, „m1{”, „=0{”) nu sunt parametri.
  for (final m in RegExp(
    r'\{(\w+)(?=[},])',
  ).allMatches(text.replaceAll(RegExp(r'(=\d+|\b\w+)\{'), '<')))
    if (!RegExp(r'^\d').hasMatch(m.group(1)!)) m.group(1)!,
}..removeWhere((p) => const {'one', 'few', 'many', 'other'}.contains(p));

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));
  tearDown(() {
    limbaCurenta = Limba.ro;
    AuthFals.limbaIndisponibila = false;
  });

  group('fișierele de texte', () {
    final ro = _texte(_arb('ro'));
    final ru = _texte(_arb('ru'));

    test('fiecare text din română are corespondent în rusă (și invers)', () {
      expect(
        ro.keys.toSet().difference(ru.keys.toSet()),
        isEmpty,
        reason: 'Lipsesc în rusă',
      );
      expect(
        ru.keys.toSet().difference(ro.keys.toSet()),
        isEmpty,
        reason: 'Există doar în rusă',
      );
      expect(ro.length, greaterThan(300));
    });

    test('niciun text gol; aceiași parametri în ambele limbi', () {
      for (final k in ro.keys) {
        expect(ro[k]!.trim(), isNotEmpty, reason: 'ro: $k');
        expect(ru[k]!.trim(), isNotEmpty, reason: 'ru: $k');
        expect(_parametri(ru[k]!), _parametri(ro[k]!), reason: k);
      }
    });

    test('textele în rusă sunt scrise cu chirilice', () {
      // Excepții: denumiri identice în ambele limbi (ex. „Email”) sau
      // simboluri.
      const aceleasi = {'campEmail', 'exempluEmail', 'xDinY'};
      for (final k in ru.keys) {
        if (aceleasi.contains(k)) continue;
        expect(
          RegExp('[а-яА-ЯёЁ]').hasMatch(ru[k]!) ||
              !RegExp('[a-zA-Z]{3,}')
                  .hasMatch(ru[k]!.replaceAll(RegExp(r'\{[^}]*\}'), '')),
          isTrue,
          reason: 'ru: $k = ${ru[k]}',
        );
      }
    });

    test('pluralul rusesc și românesc', () {
      final r = lookupTexte(const Locale('ru'));
      expect(r.numarSolutii(1), '1 решение');
      expect(r.numarSolutii(3), '3 решения');
      expect(r.numarSolutii(5), '5 решений');
      expect(r.numarSolutii(21), '21 решение');
      final o = lookupTexte(const Locale('ro'));
      expect(o.numarSolutii(0), 'Nicio soluție');
      expect(o.numarSolutii(1), '1 soluție');
      expect(o.numarSolutii(5), '5 soluții');
      expect(o.numarSolutii(25), '25 de soluții');
    });

    test('datele urmează limba curentă', () {
      final d = DateTime(2026, 12, 9);
      expect(dataInRomana(d), '9 decembrie 2026');
      limbaCurenta = Limba.ru;
      expect(dataInRomana(d), '9 декабря 2026');
      expect(lunaSiAnul(d), 'декабрь 2026');
    });
  });

  group('alegerea limbii', () {
    test(
      'vizitator: implicit română, apoi limba aleasă pe dispozitiv',
      () async {
        final auth = AuthService(backend: AuthFals());
        await auth.init();
        expect(auth.limba, Limba.ro);
        await auth.schimbaLimba(Limba.ru);
        expect(limbaCurenta, Limba.ru);

        final dinNou = AuthService(backend: AuthFals());
        await dinNou.init();
        expect(dinNou.limba, Limba.ru);
      },
    );

    test('contul nou primește limba afișată; schimbarea ajunge în profil și '
        'rămâne după ieșire și reintrare', () async {
      final auth = AuthService(backend: AuthFals());
      await auth.init();
      await auth.schimbaLimba(Limba.ru);
      await auth.register(
        nume: 'Elena Rusu',
        email: 'elena@exemplu.md',
        parola: 'secret1',
      );
      expect(await AuthFals.limbaDin('elena@exemplu.md'), Limba.ru);

      expect(await auth.schimbaLimba(Limba.ro), isTrue);
      expect(await AuthFals.limbaDin('elena@exemplu.md'), Limba.ro);

      // Pe dispozitiv rămâne rusa aleasă altfel: la login câștigă profilul.
      await auth.logout();
      await (await SharedPreferences.getInstance()).setString(
        'limba_dispozitiv',
        'ru',
      );
      final alt = AuthService(backend: AuthFals());
      await alt.init();
      expect(alt.limba, Limba.ru);
      await alt.login(email: 'elena@exemplu.md', parola: 'secret1');
      expect(alt.limba, Limba.ro);
      expect(limbaCurenta, Limba.ro);
    });

    test(
      'fără internet: limba se aplică imediat și se trimite mai târziu',
      () async {
        final auth = AuthService(backend: AuthFals());
        await auth.init();
        await auth.register(
          nume: 'Elena Rusu',
          email: 'elena@exemplu.md',
          parola: 'secret1',
        );
        AuthFals.limbaIndisponibila = true;
        expect(await auth.schimbaLimba(Limba.ru), isFalse);
        expect(auth.limba, Limba.ru);
        expect(await AuthFals.limbaDin('elena@exemplu.md'), Limba.ro);

        AuthFals.limbaIndisponibila = false;
        final dinNou = AuthService(backend: AuthFals());
        await dinNou.init();
        expect(dinNou.limba, Limba.ru);
        expect(await AuthFals.limbaDin('elena@exemplu.md'), Limba.ru);
      },
    );
  });

  Future<void> asteapta(WidgetTester tester) async {
    await tester.runAsync(
      () => Future.delayed(const Duration(milliseconds: 60)),
    );
    await tester.pumpAndSettle();
  }

  Future<AuthService> porneste(
    WidgetTester tester, {
    bool administrator = false,
  }) async {
    tester.view.physicalSize = const Size(1170, 2532);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    final auth = AuthService(backend: AuthFals());
    await tester.runAsync(() async {
      await auth.init();
      await auth.register(
        nume: 'Elena Rusu',
        email: 'elena@exemplu.md',
        parola: 'secret1',
      );
      if (administrator) {
        await AuthFals.seteazaRol(
          'elena@exemplu.md',
          RolUtilizator.administrator,
        );
        await auth.logout();
        await auth.login(email: 'elena@exemplu.md', parola: 'secret1');
      }
    });
    await tester.pumpWidget(App(auth: auth));
    await asteapta(tester);
    return auth;
  }

  Future<void> alege(WidgetTester tester, Limba l) async {
    final f = find.byKey(ValueKey('limba_${l.name}'));
    // În Profilul utilizatorului selectorul e la sfârșit: derulăm până la el.
    if (f.evaluate().isEmpty) {
      await tester.dragUntilVisible(
        f,
        find.byType(ListView).first,
        const Offset(0, -300),
      );
    }
    await tester.ensureVisible(f);
    await tester.pumpAndSettle();
    await tester.tap(f);
    await asteapta(tester);
  }

  testWidgets('Profil: „Limba / Язык” schimbă imediat toată interfața', (
    tester,
  ) async {
    await porneste(tester);
    await tester.tap(find.text('Profil').last);
    await asteapta(tester);

    await alege(tester, Limba.ru);
    expect(find.text('Limba / Язык'), findsOneWidget);
    // Bara de jos și pagina curentă, fără să pierdem fila deschisă.
    expect(find.text('Профиль'), findsWidgets);
    expect(find.text('Главная'), findsOneWidget);
    expect(find.byTooltip('Уведомления'), findsOneWidget);
    expect(find.text('Мои проблемы', skipOffstage: false), findsOneWidget);
    expect(await AuthFals.limbaDin('elena@exemplu.md'), Limba.ru);

    await tester.tap(find.text('Главная'));
    await asteapta(tester);
    expect(find.text('Что сломалось сегодня?'), findsOneWidget);

    await tester.tap(find.text('Профиль').last);
    await asteapta(tester);
    await alege(tester, Limba.ro);
    expect(find.byTooltip('Notificări'), findsOneWidget);
    expect(find.text('Problemele mele', skipOffstage: false), findsOneWidget);
    expect(await AuthFals.limbaDin('elena@exemplu.md'), Limba.ro);
  });

  testWidgets('limba rămâne după ieșirea și reintrarea în cont', (
    tester,
  ) async {
    final auth = await porneste(tester);
    await tester.tap(find.text('Profil').last);
    await asteapta(tester);
    await alege(tester, Limba.ru);

    await tester.runAsync(auth.logout);
    await asteapta(tester);
    // Ecranul de autentificare, tot în rusă.
    expect(find.text('Войти'), findsOneWidget);

    await tester.runAsync(
      () => auth.login(email: 'elena@exemplu.md', parola: 'secret1'),
    );
    await asteapta(tester);
    expect(find.text('Главная'), findsOneWidget);
  });

  testWidgets('administratorul: interfața lui în rusă', (tester) async {
    await porneste(tester, administrator: true);
    expect(find.byType(AdminNavigation), findsOneWidget);
    await tester.tap(find.text('Profil').last);
    await asteapta(tester);
    await alege(tester, Limba.ru);
    for (final t in ['Жалобы', 'Контент', 'Управление', 'Профиль']) {
      expect(find.text(t), findsWidgets, reason: t);
    }
    await tester.tap(find.text('Жалобы').last);
    await asteapta(tester);
    expect(find.text('Нет жалоб для рассмотрения.'), findsOneWidget);
  });

  testWidgets('vizitatorul alege limba pe ecranul de autentificare', (
    tester,
  ) async {
    final auth = AuthService(backend: AuthFals());
    await tester.runAsync(auth.init);
    await tester.pumpWidget(App(auth: auth));
    await asteapta(tester);
    expect(find.text('Autentificare'), findsOneWidget);
    await alege(tester, Limba.ru);
    expect(find.text('Войти'), findsOneWidget);
    final prefs = (await tester.runAsync(SharedPreferences.getInstance))!;
    expect(prefs.getString('limba_dispozitiv'), 'ru');
  });
}
