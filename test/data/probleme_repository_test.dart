import 'package:asistenta_casnica/data/categorii.dart';
import 'package:asistenta_casnica/data/repositories/probleme_repository.dart';
import 'package:asistenta_casnica/data/models/problema.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  Problema ciorna() => Problema(
    id: '',
    titlu: 'Titlu',
    descriere: 'Descriere',
    idCategorie: categorii.first.id,
    urgenta: NivelUrgenta.mediu,
    stare: StareProblema.inCompletare,
    idAutor: 'autor',
  );

  test('categoriile fixe', () {
    expect(categorii.length, 6);
    expect(categorii.map((c) => c.id).toSet().length, 6);
  });

  test('pornește fără nicio problemă', () async {
    expect(await ProblemeRepository().toate(), isEmpty);
  });

  test('adăugare, listare, modificare, ștergere', () async {
    final repo = ProblemeRepository();
    final p = await repo.adauga(ciorna());
    expect(p.id, isNotEmpty);

    // O instanță nouă citește aceleași date salvate.
    var toate = await ProblemeRepository().toate();
    expect(toate.single.titlu, 'Titlu');
    expect(toate.single.dataPublicarii, isNull);

    final data = DateTime(2026, 12, 1, 10);
    await repo.modifica(
      p.copyWith(stare: StareProblema.publicata, dataPublicarii: data),
    );
    toate = await repo.toate();
    expect(toate.single.stare, StareProblema.publicata);
    expect(toate.single.dataPublicarii, data);

    await repo.sterge(p.id);
    expect(await repo.toate(), isEmpty);
  });

  test('modificare/ștergere pentru id inexistent', () async {
    final repo = ProblemeRepository();
    expect(
      () => repo.modifica(ciorna().copyWith(id: 'x')),
      throwsA(isA<ProblemaNegasitaException>()),
    );
    expect(() => repo.sterge('x'), throwsA(isA<ProblemaNegasitaException>()));
  });
}
