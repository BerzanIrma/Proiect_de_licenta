import 'package:asistenta_casnica/main.dart';
import 'package:asistenta_casnica/core/config/puncte.dart';
import 'package:asistenta_casnica/core/limba/limba.dart';
import 'package:asistenta_casnica/core/tema/tema.dart';
import 'package:asistenta_casnica/data/models/mesaj.dart';
import 'package:asistenta_casnica/data/models/problema.dart';
import 'package:asistenta_casnica/data/models/raportare.dart';
import 'package:asistenta_casnica/data/repositories/administrare_repository.dart';
import 'package:asistenta_casnica/data/repositories/mesaje_repository.dart';
import 'package:asistenta_casnica/data/repositories/probleme_repository.dart';
import 'package:asistenta_casnica/data/repositories/solutii_repository.dart';
import 'package:asistenta_casnica/features/auth/auth_service.dart';
import 'package:asistenta_casnica/features/notificari/clopotel_notificari.dart';
import 'package:asistenta_casnica/features/notificari/mesaje_necitite.dart';
import 'package:asistenta_casnica/features/notificari/notificari_screen.dart';
import 'package:asistenta_casnica/features/notificari/text_mesaj.dart';
import 'package:asistenta_casnica/features/probleme/problem_detail_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../helpers/auth_fals.dart';
import '../helpers/probleme_fals.dart';

Mesaj mesaj(
  TipMesaj tip, {
  String id = 'm1',
  TipContinut continut = TipContinut.problema,
  String titlu = 'Robinetul picură',
  String? motiv,
  DateTime? citit,
  String? idProblema,
  String? nume,
  int? stele,
  int? puncte,
  int? total,
}) => Mesaj(
  id: id,
  tip: tip,
  tipContinut: continut,
  titluProblema: titlu,
  idProblema: idProblema,
  numeAutor: nume,
  stele: stele,
  puncte: puncte,
  totalPuncte: total,
  motiv: motiv,
  creatLa: DateTime(2026, 12, 9, 14, 5),
  cititLa: citit,
);

Mesaj nivelNou(Nivel nivel, {String id = 'n1', DateTime? citit}) => Mesaj(
  id: id,
  tip: TipMesaj.nivelNou,
  tipContinut: null,
  titluProblema: '',
  nivel: nivel,
  creatLa: DateTime(2026, 12, 9, 14, 5),
  cititLa: citit,
);

/// Mesaje false, fără bază de date: [esec] face citirea să eșueze.
class MesajeFalse implements MesajeRepository {
  List<Mesaj> lista;
  bool esec;
  bool esecMarcare = false;
  int marcari = 0;
  final citite = <String>{};
  MesajeFalse(this.lista, {this.esec = false});

  @override
  Future<List<Mesaj>> mesaje(String idUtilizator) async {
    if (esec) throw Exception('fără internet');
    return lista;
  }

  @override
  Future<int> necitite(String idUtilizator) async {
    if (esec) throw Exception('fără internet');
    return lista.where((m) => m.necitit).length;
  }

  @override
  Future<void> marcheazaCitite(
    String idUtilizator,
    Iterable<String> ids,
  ) async {
    if (esecMarcare) throw Exception('fără internet');
    marcari++;
    citite.addAll(ids);
    lista = [
      for (final m in lista) ids.contains(m.id) ? m.citit(DateTime.now()) : m,
    ];
  }
}

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));
  tearDown(() => limbaCurenta = Limba.ro);

  group('textul fiecărui tip de mesaj', () {
    const t = 'Robinetul picură';
    // (tip, conținut) → (titlu RO, text RO, titlu RU, text RU)
    final asteptat = <(TipMesaj, TipContinut), (String, String, String, String)>{
      (TipMesaj.continutAscuns, TipContinut.problema): (
        'Conținut ascuns',
        'Problema ta „$t” a fost ascunsă de administrator.',
        'Контент скрыт',
        'Ваша проблема «$t» скрыта администратором.',
      ),
      (TipMesaj.continutAscuns, TipContinut.solutie): (
        'Conținut ascuns',
        'Soluția ta la problema „$t” a fost ascunsă de administrator.',
        'Контент скрыт',
        'Ваше решение к проблеме «$t» скрыто администратором.',
      ),
      (TipMesaj.continutAscuns, TipContinut.comentariu): (
        'Conținut ascuns',
        'Comentariul tău la problema „$t” a fost ascuns de administrator.',
        'Контент скрыт',
        'Ваш комментарий к проблеме «$t» скрыт администратором.',
      ),
      (TipMesaj.continutEliminat, TipContinut.problema): (
        'Conținut eliminat',
        'Problema ta „$t” a fost eliminată de administrator.',
        'Контент удалён',
        'Ваша проблема «$t» удалена администратором.',
      ),
      (TipMesaj.continutEliminat, TipContinut.solutie): (
        'Conținut eliminat',
        'Soluția ta la problema „$t” a fost eliminată de administrator.',
        'Контент удалён',
        'Ваше решение к проблеме «$t» удалено администратором.',
      ),
      (TipMesaj.continutEliminat, TipContinut.comentariu): (
        'Conținut eliminat',
        'Comentariul tău la problema „$t” a fost eliminat de administrator.',
        'Контент удалён',
        'Ваш комментарий к проблеме «$t» удалён администратором.',
      ),
      (TipMesaj.continutRestaurat, TipContinut.problema): (
        'Problemă restaurată',
        'Problema ta „$t” a fost restaurată de administrator și este din '
            'nou vizibilă.',
        'Проблема восстановлена',
        'Ваша проблема «$t» восстановлена администратором и снова видна.',
      ),
      (TipMesaj.raportareRezolvataActiune, TipContinut.problema): (
        'Raportare rezolvată',
        'Problema „$t” pe care ai raportat-o a fost verificată de '
            'administrator și nu mai este vizibilă. Mulțumim pentru raportare!',
        'Жалоба рассмотрена',
        'Проблема «$t», на которую вы пожаловались, проверена '
            'администратором и больше не видна. Спасибо за жалобу!',
      ),
      (TipMesaj.raportareRezolvataActiune, TipContinut.solutie): (
        'Raportare rezolvată',
        'Soluția pe care ai raportat-o la problema „$t” a fost verificată de '
            'administrator și nu mai este vizibilă. Mulțumim pentru raportare!',
        'Жалоба рассмотрена',
        'Решение к проблеме «$t», на которое вы пожаловались, проверено '
            'администратором и больше не видно. Спасибо за жалобу!',
      ),
      (TipMesaj.raportareRezolvataActiune, TipContinut.comentariu): (
        'Raportare rezolvată',
        'Comentariul pe care l-ai raportat la problema „$t” a fost verificat '
            'de administrator și nu mai este vizibil. Mulțumim pentru '
            'raportare!',
        'Жалоба рассмотрена',
        'Комментарий к проблеме «$t», на который вы пожаловались, проверен '
            'администратором и больше не виден. Спасибо за жалобу!',
      ),
      (TipMesaj.raportareRezolvataPastrata, TipContinut.problema): (
        'Raportare rezolvată',
        'Administratorul a verificat problema „$t” pe care ai raportat-o și '
            'a decis s-o păstreze. Mulțumim pentru raportare!',
        'Жалоба рассмотрена',
        'Администратор проверил проблему «$t», на которую вы пожаловались, '
            'и решил её оставить. Спасибо за жалобу!',
      ),
      (TipMesaj.raportareRezolvataPastrata, TipContinut.solutie): (
        'Raportare rezolvată',
        'Administratorul a verificat soluția pe care ai raportat-o la '
            'problema „$t” și a decis s-o păstreze. Mulțumim pentru raportare!',
        'Жалоба рассмотрена',
        'Администратор проверил решение к проблеме «$t», на которое вы '
            'пожаловались, и решил его оставить. Спасибо за жалобу!',
      ),
      (TipMesaj.raportareRezolvataPastrata, TipContinut.comentariu): (
        'Raportare rezolvată',
        'Administratorul a verificat comentariul pe care l-ai raportat la '
            'problema „$t” și a decis să-l păstreze. Mulțumim pentru '
            'raportare!',
        'Жалоба рассмотрена',
        'Администратор проверил комментарий к проблеме «$t», на который вы '
            'пожаловались, и решил его оставить. Спасибо за жалобу!',
      ),
    };

    // Tipurile din pasul 13c: notificarea → (titlu RO, text RO, titlu RU,
    // text RU).
    final noi = <String, (Mesaj, String, String, String, String)>{
      'raportare nouă / problemă': (
        mesaj(TipMesaj.raportareNoua),
        'Raportare nouă',
        'A fost raportată problema „$t”. Verifică-o în Raportări.',
        'Новая жалоба',
        'Поступила жалоба на проблему «$t». Проверьте её в разделе «Жалобы».',
      ),
      'raportare nouă / soluție': (
        mesaj(TipMesaj.raportareNoua, continut: TipContinut.solutie),
        'Raportare nouă',
        'A fost raportată o soluție la problema „$t”. Verifică-o în Raportări.',
        'Новая жалоба',
        'Поступила жалоба на решение к проблеме «$t». Проверьте его в разделе «Жалобы».',
      ),
      'raportare nouă / comentariu': (
        mesaj(TipMesaj.raportareNoua, continut: TipContinut.comentariu),
        'Raportare nouă',
        'A fost raportat un comentariu la problema „$t”. Verifică-l în Raportări.',
        'Новая жалоба',
        'Поступила жалоба на комментарий к проблеме «$t». Проверьте его в разделе «Жалобы».',
      ),
      'soluție nouă, fără nume': (
        mesaj(TipMesaj.solutieNoua, continut: TipContinut.solutie),
        'Soluție nouă',
        'Ai o soluție nouă la problema ta „$t”.',
        'Новое решение',
        'К вашей проблеме «$t» добавлено новое решение.',
      ),
      'soluție nouă, cu numele autorului': (
        mesaj(
          TipMesaj.solutieNoua,
          continut: TipContinut.solutie,
          nume: 'Ana Popa',
        ),
        'Soluție nouă',
        'Ana Popa a adăugat o soluție la problema ta „$t”.',
        'Новое решение',
        'Новое решение от Ana Popa к вашей проблеме «$t».',
      ),
      'comentariu nou la soluția ta, fără nume': (
        mesaj(TipMesaj.comentariuNou, continut: TipContinut.solutie),
        'Comentariu nou',
        'Ai un comentariu nou la soluția ta pentru problema „$t”.',
        'Новый комментарий',
        'К вашему решению проблемы «$t» добавлен новый комментарий.',
      ),
      'comentariu nou la soluția ta, cu nume': (
        mesaj(
          TipMesaj.comentariuNou,
          continut: TipContinut.solutie,
          nume: 'Ion Rusu',
        ),
        'Comentariu nou',
        'Ion Rusu a comentat soluția ta la problema „$t”.',
        'Новый комментарий',
        'Новый комментарий от Ion Rusu к вашему решению проблемы «$t».',
      ),
      'comentariu la o soluție de la problema ta, fără nume': (
        mesaj(TipMesaj.comentariuLaProblema, continut: TipContinut.solutie),
        'Comentariu nou',
        'Ai un comentariu nou la o soluție de la problema ta „$t”.',
        'Новый комментарий',
        'К решению вашей проблемы «$t» добавлен новый комментарий.',
      ),
      'comentariu la o soluție de la problema ta, cu nume': (
        mesaj(
          TipMesaj.comentariuLaProblema,
          continut: TipContinut.solutie,
          nume: 'Ion Rusu',
        ),
        'Comentariu nou',
        'Ion Rusu a comentat o soluție de la problema ta „$t”.',
        'Новый комментарий',
        'Новый комментарий от Ion Rusu к решению вашей проблемы «$t».',
      ),
      'evaluare: 5 stele, +10, total 15': (
        mesaj(
          TipMesaj.evaluareNoua,
          continut: TipContinut.solutie,
          stele: 5,
          puncte: 10,
          total: 15,
        ),
        'Evaluare nouă',
        'Soluția ta la problema „$t” a primit 5 stele: +10 puncte. '
            'Ai acum 15 puncte.',
        'Новая оценка',
        'Ваше решение проблемы «$t» получило 5 звёзд: +10 баллов. '
            'Теперь у вас 15 баллов.',
      ),
      'evaluare: 4 stele, +1, total 21 (plural)': (
        mesaj(
          TipMesaj.evaluareNoua,
          continut: TipContinut.solutie,
          stele: 4,
          puncte: 1,
          total: 21,
        ),
        'Evaluare nouă',
        'Soluția ta la problema „$t” a primit 4 stele: +1 punct. '
            'Ai acum 21 de puncte.',
        'Новая оценка',
        'Ваше решение проблемы «$t» получило 4 звезды: +1 балл. '
            'Теперь у вас 21 балл.',
      ),
      'evaluare: 5 stele, +25, total 1502 (plural)': (
        mesaj(
          TipMesaj.evaluareNoua,
          continut: TipContinut.solutie,
          stele: 5,
          puncte: 25,
          total: 1502,
        ),
        'Evaluare nouă',
        'Soluția ta la problema „$t” a primit 5 stele: +25 de puncte. '
            'Ai acum 1502 puncte.',
        'Новая оценка',
        'Ваше решение проблемы «$t» получило 5 звёзд: +25 баллов. '
            'Теперь у вас 1502 балла.',
      ),
      'evaluare: 3 stele, fără puncte': (
        mesaj(TipMesaj.evaluareNoua, continut: TipContinut.solutie, stele: 3),
        'Evaluare nouă',
        'Soluția ta la problema „$t” a primit 3 stele.',
        'Новая оценка',
        'Ваше решение проблемы «$t» получило 3 звезды.',
      ),
      'evaluare: 1 stea, fără puncte': (
        mesaj(TipMesaj.evaluareNoua, continut: TipContinut.solutie, stele: 1),
        'Evaluare nouă',
        'Soluția ta la problema „$t” a primit 1 stea.',
        'Новая оценка',
        'Ваше решение проблемы «$t» получило 1 звезду.',
      ),
      'nivel nou: Silver': (
        nivelNou(Nivel.silver),
        'Nivel nou',
        'Felicitări! Ai ajuns la nivelul Silver.',
        'Новый уровень',
        'Поздравляем! Вы достигли уровня «Серебро».',
      ),
      'nivel nou: Gold': (
        nivelNou(Nivel.gold),
        'Nivel nou',
        'Felicitări! Ai ajuns la nivelul Gold.',
        'Новый уровень',
        'Поздравляем! Вы достигли уровня «Золото».',
      ),
    };

    test('fiecare tip are text (toate tipurile sunt acoperite)', () {
      expect({
        ...asteptat.keys.map((k) => k.$1),
        ...noi.values.map((v) => v.$1.tip),
      }, TipMesaj.values.toSet());
    });

    for (final MapEntry(key: nume, value: (m, tRo, xRo, tRu, xRu))
        in noi.entries) {
      test('$nume: română și rusă', () {
        final ro = textMesaj(lookupTexte(const Locale('ro')), m);
        final ru = textMesaj(lookupTexte(const Locale('ru')), m);
        expect(ro.titlu, tRo);
        expect(ro.text, xRo);
        expect(ru.titlu, tRu);
        expect(ru.text, xRu);
      });
    }

    test('numele apare doar la soluție nouă și comentariu nou; la evaluare '
        'și raportare niciodată, chiar dacă ar veni în rând', () {
      for (final tip in TipMesaj.values) {
        final rand = {
          ...mesaj(
            tip,
            continut: TipContinut.solutie,
            stele: 5,
            puncte: 10,
            total: 15,
          ).inRand('ana'),
          if (tip == TipMesaj.nivelNou) ...{
            'tip_continut': null,
            'titlu_problema': null,
            'nivel': 'Gold',
          },
          'nume_autor': 'Ion Rusu',
        };
        final m = Mesaj.dinRand(rand)!;
        for (final t in [
          lookupTexte(const Locale('ro')),
          lookupTexte(const Locale('ru')),
        ]) {
          expect(
            textMesaj(t, m).text.contains('Ion Rusu'),
            tip.cuNume,
            reason: '$tip',
          );
        }
      }
    });

    for (final MapEntry(key: (tip, continut), value: (tRo, xRo, tRu, xRu))
        in asteptat.entries) {
      test('${tip.name} / ${continut.name}: română și rusă', () {
        final m = mesaj(tip, continut: continut);
        final ro = textMesaj(lookupTexte(const Locale('ro')), m);
        final ru = textMesaj(lookupTexte(const Locale('ru')), m);
        expect(ro.titlu, tRo);
        expect(ro.text, xRo);
        expect(ru.titlu, tRu);
        expect(ru.text, xRu);
      });
    }

    test('motivul: doar la mesajele pentru autor, netradus', () {
      final rand = mesaj(
        TipMesaj.continutAscuns,
        motiv: 'Conține un număr de telefon',
      ).inRand('ana');
      expect(Mesaj.dinRand(rand)!.motiv, 'Conține un număr de telefon');
      // Chiar dacă ar veni din bază, raportorul nu vede motivul.
      final laRaportor = {
        ...rand,
        'tip': TipMesaj.raportareRezolvataActiune.cod,
      };
      expect(Mesaj.dinRand(laRaportor)!.motiv, isNull);
      // Tip necunoscut (o bază de date mai nouă): ignorat, fără crash.
      expect(Mesaj.dinRand({...rand, 'tip': 'altceva'}), isNull);
    });
  });

  /// Lista „Notificări” singură, cu Elena conectată și interfața în [limba].
  Future<void> deschide(
    WidgetTester tester,
    MesajeRepository repo, {
    Limba limba = Limba.ro,
    VoidCallback? laSchimbare,
    ProblemeRepository? probleme,
  }) async {
    final auth = AuthService(backend: AuthFals());
    await tester.runAsync(() async {
      await auth.init();
      await auth.schimbaLimba(limba);
      await auth.register(
        nume: 'Elena Rusu',
        email: 'elena@exemplu.md',
        parola: 'secret1',
      );
    });
    await tester.pumpWidget(
      AuthScope(
        auth: auth,
        child: MaterialApp(
          theme: buildTheme(),
          locale: limba.locale,
          supportedLocales: Texte.supportedLocales,
          localizationsDelegates: Texte.localizationsDelegates,
          home: NotificariScreen(
            repository: repo,
            laSchimbare: laSchimbare,
            probleme: probleme,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  final punct = find.byKey(const Key('punct_necitit'));
  final toate = find.byKey(const Key('marcheaza_toate'));

  group('lista „Notificări”', () {
    testWidgets('fără notificări: starea goală în română', (tester) async {
      await deschide(tester, MesajeFalse([]));
      expect(find.text('Notificări'), findsOneWidget);
      expect(find.byKey(const Key('notificari_gol')), findsOneWidget);
      expect(find.text('Nu ai notificări.'), findsOneWidget);
      expect(toate, findsNothing);
    });

    testWidgets('fără notificări: starea goală în rusă', (tester) async {
      await deschide(tester, MesajeFalse([]), limba: Limba.ru);
      expect(find.text('Уведомления'), findsOneWidget);
      expect(find.text('У вас нет уведомлений.'), findsOneWidget);
    });

    testWidgets('eroare în română, apoi „Reîncearcă” aduce notificările', (
      tester,
    ) async {
      final repo = MesajeFalse([
        mesaj(TipMesaj.continutRestaurat, motiv: 'Greșeală de moderare'),
      ], esec: true);
      await deschide(tester, repo);
      expect(find.byKey(const Key('notificari_eroare')), findsOneWidget);
      expect(
        find.text('Notificările nu au putut fi încărcate.'),
        findsOneWidget,
      );
      expect(
        find.text('Verifică conexiunea la internet și încearcă din nou.'),
        findsOneWidget,
      );
      expect(find.text('Reîncearcă'), findsOneWidget);
      expect(tester.takeException(), isNull);

      repo.esec = false;
      await tester.tap(find.byKey(const Key('notificari_reincearca')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('notificari_eroare')), findsNothing);
      expect(find.text('Problemă restaurată'), findsOneWidget);
    });

    testWidgets('eroare în rusă', (tester) async {
      await deschide(tester, MesajeFalse([], esec: true), limba: Limba.ru);
      expect(find.text('Не удалось загрузить уведомления.'), findsOneWidget);
      expect(
        find.text('Проверьте подключение к интернету и попробуйте снова.'),
        findsOneWidget,
      );
      expect(find.text('Повторить'), findsOneWidget);
    });

    testWidgets('text localizat, motivul doar la autor (netradus); '
        'deschiderea nu marchează nimic ca citit', (tester) async {
      final repo = MesajeFalse([
        mesaj(
          TipMesaj.continutAscuns,
          id: 'a',
          continut: TipContinut.solutie,
          motiv: 'Conține un număr de telefon',
        ),
        mesaj(
          TipMesaj.raportareRezolvataPastrata,
          id: 'b',
          citit: DateTime(2026, 12, 10),
        ),
      ]);
      await deschide(tester, repo, limba: Limba.ru);

      expect(
        find.text(
          'Ваше решение к проблеме «Robinetul picură» скрыто администратором.',
        ),
        findsOneWidget,
      );
      expect(
        find.text(
          'Причина, указанная администратором: Conține un număr de telefon',
        ),
        findsOneWidget,
      );
      expect(find.byKey(const Key('mesaj_motiv')), findsOneWidget);
      // Doar necitita e evidențiată; nimic nu s-a marcat la deschidere.
      expect(punct, findsOneWidget);
      expect(repo.citite, isEmpty);
      expect(find.text('Отметить все как прочитанные'), findsOneWidget);
    });

    testWidgets('apăsarea unei notificări o marchează citită doar pe ea', (
      tester,
    ) async {
      var schimbari = 0;
      final repo = MesajeFalse([
        mesaj(TipMesaj.continutAscuns, id: 'a', motiv: 'Motiv'),
        mesaj(TipMesaj.raportareRezolvataActiune, id: 'b'),
      ]);
      await deschide(tester, repo, laSchimbare: () => schimbari++);
      expect(punct, findsNWidgets(2));
      final inainte = schimbari;

      await tester.tap(find.byKey(const ValueKey('notificare-b')));
      await tester.pumpAndSettle();
      expect(repo.citite, {'b'});
      expect(punct, findsOneWidget);
      expect(schimbari, inainte + 1);
      // A doua apăsare pe una citită nu mai trimite nimic.
      await tester.tap(find.byKey(const ValueKey('notificare-b')));
      await tester.pumpAndSettle();
      expect(repo.marcari, 1);
    });

    testWidgets('„Marchează toate ca citite” le marchează pe toate și '
        'dispare', (tester) async {
      final repo = MesajeFalse([
        mesaj(TipMesaj.continutAscuns, id: 'a', motiv: 'Motiv'),
        mesaj(TipMesaj.raportareRezolvataActiune, id: 'b'),
        mesaj(
          TipMesaj.raportareRezolvataPastrata,
          id: 'c',
          citit: DateTime(2026, 12, 10),
        ),
      ]);
      await deschide(tester, repo);
      expect(find.text('Marchează toate ca citite'), findsOneWidget);

      await tester.tap(toate);
      await tester.pumpAndSettle();
      // Doar cele necitite se trimit (UPDATE pe citit_la).
      expect(repo.citite, {'a', 'b'});
      expect(punct, findsNothing);
      expect(toate, findsNothing);
    });

    testWidgets('marcarea eșuată: revine la necitit, cu mesaj', (tester) async {
      final repo = MesajeFalse([
        mesaj(TipMesaj.raportareRezolvataActiune, id: 'b'),
      ])..esecMarcare = true;
      await deschide(tester, repo);
      await tester.tap(toate);
      await tester.pumpAndSettle();
      expect(punct, findsOneWidget);
      expect(
        find.text(
          'Notificările nu au putut fi marcate ca citite. Verifică internetul.',
        ),
        findsOneWidget,
      );
    });
  });

  group('insigna clopoțelului', () {
    test('textInsigna: numărul exact până la 99, apoi „99+”', () {
      expect(textInsigna(1), '1');
      expect(textInsigna(5), '5');
      expect(textInsigna(99), '99');
      expect(textInsigna(100), '99+');
      expect(textInsigna(120), '99+');
    });

    for (final (n, asteptat) in [(0, null), (5, '5'), (120, '99+')]) {
      testWidgets('$n necitite → ${asteptat ?? 'fără insignă'}', (
        tester,
      ) async {
        final repo = MesajeFalse([
          for (var i = 0; i < n; i++)
            mesaj(TipMesaj.raportareRezolvataActiune, id: '$i'),
        ]);
        final necitite = MesajeNecitite(repository: repo);
        final auth = AuthService(backend: AuthFals());
        await tester.runAsync(() async {
          await auth.init();
          await auth.register(
            nume: 'Elena Rusu',
            email: 'elena@exemplu.md',
            parola: 'secret1',
          );
          await necitite.actualizeaza(auth.utilizator!.id);
        });
        await tester.pumpWidget(
          AuthScope(
            auth: auth,
            child: MesajeScope(
              mesaje: necitite,
              child: MaterialApp(
                supportedLocales: Texte.supportedLocales,
                localizationsDelegates: Texte.localizationsDelegates,
                home: Scaffold(
                  appBar: AppBar(actions: const [ClopotelNotificari()]),
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        final badge = tester.widget<Badge>(
          find.descendant(
            of: find.byKey(const Key('clopotel_notificari')),
            matching: find.byType(Badge),
          ),
        );
        expect(badge.isLabelVisible, asteptat != null);
        if (asteptat != null) {
          expect(
            tester
                .widget<Text>(find.byKey(const Key('insigna_notificari')))
                .data,
            asteptat,
          );
        }
      });
    }

    testWidgets('vizitatorul și administratorul nu văd clopoțelul', (
      tester,
    ) async {
      final auth = AuthService(backend: AuthFals());
      await tester.runAsync(auth.init);
      Widget app() => AuthScope(
        auth: auth,
        child: MaterialApp(
          supportedLocales: Texte.supportedLocales,
          localizationsDelegates: Texte.localizationsDelegates,
          home: Scaffold(appBar: AppBar(actions: const [ClopotelNotificari()])),
        ),
      );
      await tester.pumpWidget(app());
      expect(find.byKey(const Key('clopotel_notificari')), findsNothing);

      await tester.runAsync(() async {
        await auth.register(
          nume: 'Elena Rusu',
          email: 'elena@exemplu.md',
          parola: 'secret1',
        );
        await AuthFals.seteazaRol(
          'elena@exemplu.md',
          RolUtilizator.administrator,
        );
        await auth.logout();
        await auth.login(email: 'elena@exemplu.md', parola: 'secret1');
      });
      await tester.pumpWidget(app());
      expect(find.byKey(const Key('clopotel_notificari')), findsNothing);
    });
  });
  group('deciziile administratorului creează mesajele (varianta locală)', () {
    late ProblemeRepositoryLocal probleme;
    late SolutiiRepositoryLocal solutii;
    late AdministrareRepositoryLocal admin;
    final mesaje = MesajeRepositoryLocal();

    setUp(() {
      probleme = ProblemeRepositoryLocal();
      solutii = SolutiiRepositoryLocal(probleme: probleme);
      admin = AdministrareRepositoryLocal(probleme: probleme, solutii: solutii);
    });

    Future<Problema> problemaAnei() => probleme.adauga(
      Problema(
        id: 'p1',
        titlu: 'Robinetul picură',
        descriere: 'Picură toată noaptea, chiar și strâns tare.',
        idCategorie: 'instalatii_sanitare',
        urgenta: NivelUrgenta.ridicat,
        stare: StareProblema.publicata,
        idAutor: 'ana',
        dataPublicarii: DateTime(2026, 12, 1),
      ),
    );

    test('soluție ascunsă: autorul află ce și de ce, raportorii doar '
        'rezultatul; nimeni nu află cine e celălalt', () async {
      final p = await problemaAnei();
      final s = await solutii.adaugaSolutie(
        idProblema: p.id,
        idAutor: 'ana',
        text: 'Sună-mă la 069123456',
      );
      final r = await probleme.raporteaza(
        tip: TipContinut.solutie,
        idContinut: s.id,
        idUtilizator: 'biani',
        motiv: MotivRaportare.spam,
      );
      await probleme.raporteaza(
        tip: TipContinut.solutie,
        idContinut: s.id,
        idUtilizator: 'ion',
        motiv: MotivRaportare.spam,
      );

      await admin.modereaza(
        r.id,
        DecizieModerare.ascunsa,
        'Conține un număr de telefon',
      );

      final ana = await mesaje.mesaje('ana');
      expect(ana.single.tip, TipMesaj.continutAscuns);
      expect(ana.single.tipContinut, TipContinut.solutie);
      expect(ana.single.titluProblema, 'Robinetul picură');
      expect(ana.single.motiv, 'Conține un număr de telefon');
      for (final raportor in ['biani', 'ion']) {
        final m = (await mesaje.mesaje(raportor)).single;
        expect(m.tip, TipMesaj.raportareRezolvataActiune);
        expect(m.motiv, isNull);
      }
      // Mesajele nu poartă id-ul altui utilizator.
      final prefs = await SharedPreferences.getInstance();
      final brut = prefs.getString('mesaje_sistem')!;
      for (final m in [...ana, ...await mesaje.mesaje('biani')]) {
        expect(m.inRand('x').keys, isNot(contains('id_autor')));
      }
      expect(brut.contains('"id_destinatar":"ana"'), isTrue);
    });

    test('„păstrat”: doar raportorul primește mesaj', () async {
      final p = await problemaAnei();
      final r = await probleme.raporteaza(
        tip: TipContinut.problema,
        idContinut: p.id,
        idUtilizator: 'biani',
        motiv: MotivRaportare.altul,
      );
      await admin.modereaza(
        r.id,
        DecizieModerare.pastrata,
        'Nu încalcă regulile',
      );
      expect(await mesaje.mesaje('ana'), isEmpty);
      final b = (await mesaje.mesaje('biani')).single;
      expect(b.tip, TipMesaj.raportareRezolvataPastrata);
      expect(b.motiv, isNull);
    });

    test('restaurarea: autorul primește „restaurat” cu motivul', () async {
      final p = await problemaAnei();
      final r = await probleme.raporteaza(
        tip: TipContinut.problema,
        idContinut: p.id,
        idUtilizator: 'biani',
        motiv: MotivRaportare.altul,
      );
      await admin.modereaza(r.id, DecizieModerare.eliminata, 'Spam evident');
      await admin.restaureaza(p.id, 'Greșeală de moderare');

      final ana = await mesaje.mesaje('ana');
      expect(ana.map((m) => m.tip), [
        TipMesaj.continutRestaurat,
        TipMesaj.continutEliminat,
      ]);
      expect(ana.first.motiv, 'Greșeală de moderare');
      // Raportorul nu primește nimic la restaurare.
      expect(await mesaje.mesaje('biani'), hasLength(1));
      expect(await mesaje.necitite('ana'), 2);
    });
  });

  group('notificările noi: citirea rândurilor', () {
    Map<String, dynamic> rand(
      String tip, [
      Map<String, dynamic> extra = const {},
    ]) => {
      'id': 7,
      'tip': tip,
      'tip_continut': 'solutie',
      'titlu_problema': 'Robinetul picură',
      'motiv': null,
      'creat_la': '2026-12-09T12:00:00Z',
      'citit_la': null,
      'id_problema': 42,
      'puncte': null,
      'nivel': null,
      ...extra,
    };

    test('soluție nouă și comentariu nou: problema legată', () {
      final s = Mesaj.dinRand(rand('solutie_noua'))!;
      expect(s.tip, TipMesaj.solutieNoua);
      expect(s.idProblema, '42');
      expect(s.puncte, isNull);
      final c = Mesaj.dinRand(rand('comentariu_nou'))!;
      expect(c.tip, TipMesaj.comentariuNou);
      expect(c.idProblema, '42');
    });

    test('raportare nouă: tipul conținutului și problema, fără motiv', () {
      final m = Mesaj.dinRand(
        rand('raportare_noua', {'tip_continut': 'comentariu', 'motiv': 'x'}),
      )!;
      expect(m.tip, TipMesaj.raportareNoua);
      expect(m.tipContinut, TipContinut.comentariu);
      expect(m.motiv, isNull);
    });

    test('evaluare: stelele, punctele și totalul salvate în rând', () {
      final m = Mesaj.dinRand(
        rand('evaluare_noua', {'stele': 5, 'puncte': 10, 'total_puncte': 15}),
      )!;
      expect(m.tip, TipMesaj.evaluareNoua);
      expect((m.stele, m.puncte, m.totalPuncte), (5, 10, 15));
      // 1–3 stele: fără puncte și fără total.
      final trei = Mesaj.dinRand(rand('evaluare_noua', {'stele': 3}))!;
      expect((trei.stele, trei.puncte, trei.totalPuncte), (3, null, null));
      // Puncte la 1–3 stele sau fără total: nu se afișează.
      final gresit = Mesaj.dinRand(
        rand('evaluare_noua', {'stele': 2, 'puncte': 10, 'total_puncte': 15}),
      )!;
      expect((gresit.puncte, gresit.totalPuncte), (null, null));
      final faraTotal = Mesaj.dinRand(
        rand('evaluare_noua', {'stele': 5, 'puncte': 10}),
      )!;
      expect((faraTotal.puncte, faraTotal.totalPuncte), (null, null));
      // Fără stele sau stele în afara 1–5: ignorată.
      expect(Mesaj.dinRand(rand('evaluare_noua')), isNull);
      expect(Mesaj.dinRand(rand('evaluare_noua', {'stele': 6})), isNull);
      // Stelele și punctele apar doar la evaluare.
      final s = Mesaj.dinRand(
        rand('solutie_noua', {'stele': 5, 'puncte': 10, 'total_puncte': 15}),
      )!;
      expect((s.stele, s.puncte, s.totalPuncte), (null, null, null));
    });

    test('numele autorului: doar la soluție nouă și comentarii', () {
      expect(
        Mesaj.dinRand(rand('comentariu_la_problema', {'nume_autor': ' Ion '}))!
            .numeAutor,
        'Ion',
      );
      expect(
        Mesaj.dinRand(rand('solutie_noua', {'nume_autor': ''}))!.numeAutor,
        isNull,
      );
      expect(
        Mesaj.dinRand(
          rand('evaluare_noua', {'stele': 5, 'nume_autor': 'Biani'}),
        )!.numeAutor,
        isNull,
      );
      expect(
        Mesaj.dinRand(rand('raportare_noua', {'nume_autor': 'Ion'}))!.numeAutor,
        isNull,
      );
    });

    test('nivel nou: fără problemă, doar nivelul (Silver / Gold)', () {
      Map<String, dynamic> nivel(Object? n) => rand('nivel_nou', {
        'tip_continut': null,
        'titlu_problema': null,
        'id_problema': null,
        'nivel': n,
      });
      final gold = Mesaj.dinRand(nivel('Gold'))!;
      expect(gold.tip, TipMesaj.nivelNou);
      expect(gold.nivel, Nivel.gold);
      expect(gold.tipContinut, isNull);
      expect(gold.titluProblema, '');
      expect(gold.idProblema, isNull);
      expect(Mesaj.dinRand(nivel('Silver'))!.nivel, Nivel.silver);
      expect(Mesaj.dinRand(nivel('Bronze')), isNull);
      expect(Mesaj.dinRand(nivel(null)), isNull);
    });

    test(
      'problema ștearsă definitiv (id_problema null): notificarea rămâne',
      () {
        final m = Mesaj.dinRand(rand('solutie_noua', {'id_problema': null}))!;
        expect(m.idProblema, isNull);
        expect(m.titluProblema, 'Robinetul picură');
      },
    );

    test(
      'un tip fără tipul conținutului (în afară de nivel nou) e ignorat',
      () {
        expect(
          Mesaj.dinRand(rand('comentariu_nou', {'tip_continut': null})),
          isNull,
        );
      },
    );

    test('copia locală păstrează datele noi', () {
      final evaluare = mesaj(
        TipMesaj.evaluareNoua,
        continut: TipContinut.solutie,
        stele: 5,
        puncte: 10,
        total: 15,
        idProblema: 'p1',
      );
      final p = Mesaj.dinRand(evaluare.inRand('ana'))!;
      expect(
        (p.tip, p.stele, p.puncte, p.totalPuncte, p.idProblema),
        (TipMesaj.evaluareNoua, 5, 10, 15, 'p1'),
      );
      final c = Mesaj.dinRand(
        mesaj(
          TipMesaj.comentariuLaProblema,
          continut: TipContinut.solutie,
          nume: 'Ion',
        ).inRand('ana'),
      )!;
      expect((c.tip, c.numeAutor), (TipMesaj.comentariuLaProblema, 'Ion'));
      final n = Mesaj.dinRand(nivelNou(Nivel.silver).inRand('ana'))!;
      expect((n.tip, n.nivel), (TipMesaj.nivelNou, Nivel.silver));
      expect(nivelNou(Nivel.gold).inRand('ana')['nivel'], 'Gold');
    });
  });

  group('apăsarea unei notificări', () {
    Problema problema(StareProblema stare, {String autor = 'ana'}) => Problema(
      id: 'p1',
      titlu: 'Robinetul picură',
      descriere: 'Picură toată noaptea, chiar și strâns tare.',
      idCategorie: 'instalatii_sanitare',
      urgenta: NivelUrgenta.ridicat,
      stare: stare,
      idAutor: autor,
      dataPublicarii: DateTime(2026, 12, 1),
    );
    final notificare = find.byKey(const ValueKey('notificare-a'));
    MesajeFalse cuProblema() => MesajeFalse([
      mesaj(
        TipMesaj.solutieNoua,
        id: 'a',
        continut: TipContinut.solutie,
        idProblema: 'p1',
      ),
    ]);

    testWidgets('deschide problema legată și o marchează citită', (
      tester,
    ) async {
      final repo = cuProblema();
      await deschide(
        tester,
        repo,
        probleme: ProblemeFals([problema(StareProblema.publicata)]),
      );
      await tester.tap(notificare);
      await tester.runAsync(
        () => Future.delayed(const Duration(milliseconds: 50)),
      );
      await tester.pumpAndSettle();
      expect(repo.citite, {'a'});
      expect(find.byType(ProblemDetailScreen), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('notificarea citită deschide problema și a doua oară', (
      tester,
    ) async {
      final repo = cuProblema();
      await repo.marcheazaCitite('', ['a']);
      await deschide(
        tester,
        repo,
        probleme: ProblemeFals([problema(StareProblema.rezolvata)]),
      );
      await tester.tap(notificare);
      await tester.runAsync(
        () => Future.delayed(const Duration(milliseconds: 50)),
      );
      await tester.pumpAndSettle();
      expect(find.byType(ProblemDetailScreen), findsOneWidget);
      expect(repo.marcari, 1); // nu s-a mai trimis nimic
    });

    for (final (caz, probleme) in [
      ('problema nu mai există', ProblemeFals([])),
      (
        'problema altcuiva a fost ascunsă',
        ProblemeFals([problema(StareProblema.ascunsa, autor: 'altcineva')]),
      ),
    ]) {
      testWidgets('$caz → „Problema nu mai este disponibilă.”, fără crash', (
        tester,
      ) async {
        final repo = cuProblema();
        await deschide(tester, repo, probleme: probleme);
        await tester.tap(notificare);
        await tester.pumpAndSettle();
        expect(repo.citite, {'a'});
        expect(find.byType(ProblemDetailScreen), findsNothing);
        expect(find.text('Problema nu mai este disponibilă.'), findsOneWidget);
        expect(tester.takeException(), isNull);
      });
    }

    testWidgets('în rusă: „Проблема больше недоступна.”', (tester) async {
      await deschide(
        tester,
        cuProblema(),
        limba: Limba.ru,
        probleme: ProblemeFals([]),
      );
      await tester.tap(notificare);
      await tester.pumpAndSettle();
      expect(find.text('Проблема больше недоступна.'), findsOneWidget);
    });

    testWidgets('fără internet → mesajul despre conexiune', (tester) async {
      await deschide(
        tester,
        cuProblema(),
        probleme: ProblemeFals([
          problema(StareProblema.publicata),
        ], eroare: Exception('fără internet')),
      );
      await tester.tap(notificare);
      await tester.pumpAndSettle();
      expect(find.byType(ProblemDetailScreen), findsNothing);
      expect(
        find.text('Verifică conexiunea la internet și încearcă din nou.'),
        findsOneWidget,
      );
    });

    testWidgets('nivel nou: fără problemă, apăsarea doar o marchează citită', (
      tester,
    ) async {
      final repo = MesajeFalse([nivelNou(Nivel.gold, id: 'a')]);
      await deschide(tester, repo, probleme: ProblemeFals([]));
      expect(
        find.text('Felicitări! Ai ajuns la nivelul Gold.'),
        findsOneWidget,
      );
      await tester.tap(notificare);
      await tester.pumpAndSettle();
      expect(repo.citite, {'a'});
      expect(find.byType(SnackBar), findsNothing);
    });

    testWidgets('administrator: raportarea nouă închide lista și deschide '
        'Raportări', (tester) async {
      var raportari = 0;
      final repo = MesajeFalse([
        mesaj(TipMesaj.raportareNoua, id: 'a', idProblema: 'p1'),
      ]);
      final auth = AuthService(backend: AuthFals());
      await tester.runAsync(() async {
        await auth.init();
        await auth.register(
          nume: 'Elena Rusu',
          email: 'elena@exemplu.md',
          parola: 'secret1',
        );
      });
      await tester.pumpWidget(
        AuthScope(
          auth: auth,
          child: MaterialApp(
            supportedLocales: Texte.supportedLocales,
            localizationsDelegates: Texte.localizationsDelegates,
            home: Builder(
              builder: (context) => TextButton(
                onPressed: () => Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => NotificariScreen(
                      repository: repo,
                      probleme: ProblemeFals([]),
                      laRaportareNoua: () => raportari++,
                    ),
                  ),
                ),
                child: const Text('deschide'),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('deschide'));
      await tester.pumpAndSettle();
      await tester.tap(notificare);
      await tester.pumpAndSettle();
      expect(raportari, 1);
      expect(repo.citite, {'a'});
      expect(find.byType(NotificariScreen), findsNothing);
      // Nu a încercat să deschidă problema.
      expect(find.byType(SnackBar), findsNothing);
    });
  });

  group('clopoțelul administratorului', () {
    testWidgets('varianta de administrare: doar pentru administrator; cea '
        'obișnuită: doar pentru utilizator', (tester) async {
      final auth = AuthService(backend: AuthFals());
      await tester.runAsync(() async {
        await auth.init();
        await auth.register(
          nume: 'Elena Rusu',
          email: 'elena@exemplu.md',
          parola: 'secret1',
        );
      });
      Widget app() => AuthScope(
        auth: auth,
        child: MaterialApp(
          supportedLocales: Texte.supportedLocales,
          localizationsDelegates: Texte.localizationsDelegates,
          home: Scaffold(
            appBar: AppBar(
              actions: const [
                ClopotelNotificari(key: Key('obisnuit')),
                ClopotelNotificari(
                  key: Key('admin'),
                  pentruAdministrator: true,
                ),
              ],
            ),
          ),
        ),
      );
      Finder clopotelIn(String k) => find.descendant(
        of: find.byKey(Key(k)),
        matching: find.byKey(const Key('clopotel_notificari')),
      );
      await tester.pumpWidget(app());
      expect(clopotelIn('obisnuit'), findsOneWidget);
      expect(clopotelIn('admin'), findsNothing);

      await tester.runAsync(() async {
        await AuthFals.seteazaRol(
          'elena@exemplu.md',
          RolUtilizator.administrator,
        );
        await auth.logout();
        await auth.login(email: 'elena@exemplu.md', parola: 'secret1');
      });
      await tester.pumpWidget(app());
      expect(clopotelIn('obisnuit'), findsNothing);
      expect(clopotelIn('admin'), findsOneWidget);
    });

    testWidgets('în aplicație: clopoțelul din antetul de administrare; '
        'raportarea nouă deschide fila Raportări', (tester) async {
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
        await AuthFals.seteazaRol(
          'elena@exemplu.md',
          RolUtilizator.administrator,
        );
        await auth.logout();
        await auth.login(email: 'elena@exemplu.md', parola: 'secret1');
        await MesajeRepositoryLocal.adauga(
          idDestinatar: auth.utilizator!.id,
          tip: TipMesaj.raportareNoua,
          tipContinut: TipContinut.solutie,
          titluProblema: 'Robinetul picură',
          idProblema: 'p1',
        );
      });
      Future<void> asteapta() async {
        await tester.runAsync(
          () => Future.delayed(const Duration(milliseconds: 50)),
        );
        await tester.pumpAndSettle();
      }

      await tester.pumpWidget(App(auth: auth));
      await asteapta();
      final clopotel = find.byKey(const Key('clopotel_notificari'));
      expect(clopotel.hitTestable(), findsOneWidget);
      Badge badge() => tester.widget<Badge>(
        find.descendant(
          of: clopotel.hitTestable(),
          matching: find.byType(Badge),
        ),
      );
      expect(badge().isLabelVisible, isTrue);

      // Din altă filă: clopoțelul e și acolo.
      await tester.tap(find.text('Conținut').last);
      await asteapta();
      expect(clopotel.hitTestable(), findsOneWidget);
      await tester.tap(clopotel.hitTestable());
      await asteapta();
      expect(
        find.text(
          'A fost raportată o soluție la problema „Robinetul picură”. '
          'Verifică-o în Raportări.',
        ),
        findsOneWidget,
      );
      await tester.tap(find.text('Raportare nouă'));
      await asteapta();
      expect(find.byType(NotificariScreen), findsNothing);
      expect(
        find.text('Conținut semnalat de comunitate').hitTestable(),
        findsOneWidget,
      );
      expect(badge().isLabelVisible, isFalse);
    });
  });

  group('în aplicație: clopoțelul din ecranele principale', () {
    late AuthService auth;

    Future<void> asteapta(WidgetTester tester) async {
      await tester.runAsync(
        () => Future.delayed(const Duration(milliseconds: 50)),
      );
      await tester.pumpAndSettle();
    }

    Future<void> porneste(WidgetTester tester) async {
      tester.view.physicalSize = const Size(1170, 2532);
      tester.view.devicePixelRatio = 3;
      addTearDown(tester.view.reset);
      auth = AuthService(backend: AuthFals());
      await tester.runAsync(() async {
        await auth.init();
        await auth.register(
          nume: 'Ana Popa',
          email: 'ana@exemplu.md',
          parola: 'secret1',
        );
        await MesajeRepositoryLocal.adauga(
          idDestinatar: auth.utilizator!.id,
          tip: TipMesaj.continutAscuns,
          tipContinut: TipContinut.comentariu,
          titluProblema: 'Robinetul picură',
          motiv: 'Limbaj nepoliticos',
        );
      });
      await tester.pumpWidget(App(auth: auth));
      await asteapta(tester);
    }

    final clopotel = find.byKey(const Key('clopotel_notificari'));
    String? insigna(WidgetTester tester) {
      final f = find.descendant(
        of: clopotel.hitTestable(),
        matching: find.byKey(const Key('insigna_notificari')),
      );
      final badge = tester.widget<Badge>(
        find.descendant(
          of: clopotel.hitTestable(),
          matching: find.byType(Badge),
        ),
      );
      return badge.isLabelVisible ? tester.widget<Text>(f).data : null;
    }

    testWidgets('clopoțelul e pe Acasă, Căutare, Salvate și Profil; Profil '
        'nu mai are „Mesaje” și nici insignă', (tester) async {
      await porneste(tester);
      expect(clopotel.hitTestable(), findsOneWidget);
      expect(insigna(tester), '1');
      for (final tab in ['Căutare', 'Salvate', 'Profil']) {
        await tester.tap(find.text(tab).last);
        await asteapta(tester);
        expect(clopotel.hitTestable(), findsOneWidget, reason: tab);
        expect(insigna(tester), '1', reason: tab);
      }
      expect(find.text('Mesaje'), findsNothing);
      final badgeProfil = tester.widget<Badge>(
        find.descendant(
          of: find.ancestor(
            of: find.text('Profil').last,
            matching: find.byType(InkWell),
          ),
          matching: find.byType(Badge),
        ),
      );
      expect(badgeProfil.isLabelVisible, isFalse);
    });

    testWidgets('clopoțelul deschide lista; după „Marchează toate ca citite” '
        'insigna dispare', (tester) async {
      await porneste(tester);
      await tester.tap(clopotel.hitTestable());
      await asteapta(tester);
      expect(find.text('Notificări'), findsOneWidget);
      expect(
        find.text(
          'Comentariul tău la problema „Robinetul picură” a fost ascuns de '
          'administrator.',
        ),
        findsOneWidget,
      );
      expect(
        find.text('Motivul administratorului: Limbaj nepoliticos'),
        findsOneWidget,
      );

      await tester.tap(find.byKey(const Key('marcheaza_toate')));
      await asteapta(tester);
      await tester.tap(find.byType(BackButton));
      await asteapta(tester);
      expect(insigna(tester), isNull);
    });

    testWidgets('revenirea aplicației în prim-plan aduce notificările noi', (
      tester,
    ) async {
      await porneste(tester);
      expect(insigna(tester), '1');

      // Între timp, administratorul mai decide ceva.
      await tester.runAsync(
        () => MesajeRepositoryLocal.adauga(
          idDestinatar: auth.utilizator!.id,
          tip: TipMesaj.continutRestaurat,
          tipContinut: TipContinut.problema,
          titluProblema: 'Robinetul picură',
          motiv: 'Greșeală',
        ),
      );
      for (final s in [
        AppLifecycleState.inactive,
        AppLifecycleState.hidden,
        AppLifecycleState.paused,
        AppLifecycleState.hidden,
        AppLifecycleState.inactive,
        AppLifecycleState.resumed,
      ]) {
        tester.binding.handleAppLifecycleStateChanged(s);
      }
      await asteapta(tester);
      expect(insigna(tester), '2');
    });
  });
}
