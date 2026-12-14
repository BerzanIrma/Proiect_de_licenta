import 'dart:convert';
import 'dart:io';

import 'package:asistenta_casnica/data/repositories/probleme_repository.dart';
import 'package:asistenta_casnica/data/servicii/selector_fotografii.dart';
import 'package:asistenta_casnica/data/models/problema.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// PNG de 1×1 px.
final pngMic = base64Decode(
  'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mP8z8BQDwAEhQGAhKmMIQAAAABJRU5ErkJggg==',
);

void main() {
  late Directory tmp, aplicatie;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    tmp = await Directory.systemTemp.createTemp('foto_test');
    aplicatie = await Directory('${tmp.path}/aplicatie').create();
  });
  tearDown(() => tmp.delete(recursive: true));

  ProblemeRepositoryLocal repo() =>
      ProblemeRepositoryLocal(folderAplicatie: () async => aplicatie);

  Problema ciorna() => const Problema(
    id: '',
    titlu: 'Titlu',
    descriere: 'Descriere',
    idCategorie: 'instalatii',
    urgenta: NivelUrgenta.mediu,
    stare: StareProblema.publicata,
    idAutor: 'autor',
  );

  Future<String> pozaTemporara(String nume) async {
    final f = File('${tmp.path}/$nume');
    await f.writeAsBytes(pngMic);
    return f.path;
  }

  group('model', () {
    test('fotografiile se păstrează în JSON', () {
      final p = ciorna().copyWith(fotografii: ['fotografii/x/1.jpg']);
      expect(Problema.fromJson(jsonDecode(jsonEncode(p.toJson()))).fotografii, [
        'fotografii/x/1.jpg',
      ]);
    });

    test(
      'o problemă salvată înainte de fotografii se citește cu listă goală',
      () {
        final j = ciorna().toJson()..remove('fotografii');
        expect(Problema.fromJson(j).fotografii, isEmpty);
      },
    );
  });

  group('repository', () {
    test(
      'copiază pozele în folderul aplicației și păstrează căi relative',
      () async {
        final a = await pozaTemporara('a.png');
        final b = await pozaTemporara('b.jpg');
        final p = await repo().adauga(ciorna(), fotografii: [a, b]);

        expect(p.fotografii, [
          'fotografii/${p.id}/1.png',
          'fotografii/${p.id}/2.jpg',
        ]);
        for (final rel in p.fotografii) {
          expect(rel.startsWith('/'), isFalse);
          expect(
            await (await repo().fisierFotografie(rel)).readAsBytes(),
            pngMic,
          );
        }

        // Fișierele temporare dispar (ca după repornire); copiile rămân.
        await File(a).delete();
        await File(b).delete();
        final citita = (await repo().toate()).single; // instanță nouă
        expect(citita.fotografii, p.fotografii);
        for (final rel in citita.fotografii) {
          expect(await (await repo().fisierFotografie(rel)).exists(), isTrue);
        }
      },
    );

    test('fără fotografii: listă goală, niciun folder creat', () async {
      final p = await repo().adauga(ciorna());
      expect(p.fotografii, isEmpty);
      expect(await Directory('${aplicatie.path}/fotografii').exists(), isFalse);
    });

    test('dacă o copiere eșuează, nu se salvează nimic', () async {
      final a = await pozaTemporara('a.png');
      await expectLater(
        repo().adauga(ciorna(), fotografii: [a, '${tmp.path}/lipseste.png']),
        throwsA(isA<FileSystemException>()),
      );
      expect(await repo().toate(), isEmpty);
      final folder = Directory('${aplicatie.path}/fotografii');
      expect(
        await folder.exists() ? await folder.list().isEmpty : true,
        isTrue,
      );
    });

    test('ștergerea problemei șterge și pozele', () async {
      final p = await repo().adauga(
        ciorna(),
        fotografii: [await pozaTemporara('a.png')],
      );
      await repo().sterge(p.id);
      expect(
        await (await repo().fisierFotografie(p.fotografii.single)).exists(),
        isFalse,
      );
      expect(
        await Directory('${aplicatie.path}/fotografii/${p.id}').exists(),
        isFalse,
      );
    });
  });

  group('modificare și ștergere logică', () {
    test('modifica: păstrează, adaugă și elimină poze', () async {
      final p = await repo().adauga(
        ciorna(),
        fotografii: [
          await pozaTemporara('a.png'),
          await pozaTemporara('b.png'),
        ],
      );
      final [pastrata, eliminata] = p.fotografii;
      final noua = await pozaTemporara('c.jpg');

      final m = await repo().modifica(
        p.copyWith(titlu: 'Titlu nou', stare: StareProblema.inCompletare),
        fotografii: [noua, pastrata],
      );

      expect(m.titlu, 'Titlu nou');
      expect(m.fotografii, hasLength(2));
      expect(m.fotografii[1], pastrata);
      expect(m.fotografii[0], startsWith('fotografii/${p.id}/'));
      expect(m.fotografii[0], endsWith('.jpg'));
      for (final rel in m.fotografii) {
        expect(await (await repo().fisierFotografie(rel)).exists(), isTrue);
      }
      expect(
        await (await repo().fisierFotografie(eliminata)).exists(),
        isFalse,
      );
      expect((await repo().toate()).single.fotografii, m.fotografii);
    });

    test('modifica fără listă de poze nu atinge pozele', () async {
      final p = await repo().adauga(
        ciorna(),
        fotografii: [await pozaTemporara('a.png')],
      );
      final m = await repo().modifica(
        p.copyWith(stare: StareProblema.rezolvata),
      );
      expect(m.fotografii, p.fotografii);
      expect(
        await (await repo().fisierFotografie(p.fotografii.single)).exists(),
        isTrue,
      );
    });

    test(
      'modifica: dacă o copiere eșuează, problema rămâne neschimbată',
      () async {
        final p = await repo().adauga(
          ciorna(),
          fotografii: [await pozaTemporara('a.png')],
        );
        await expectLater(
          repo().modifica(
            p.copyWith(titlu: 'Alt titlu'),
            fotografii: [
              await pozaTemporara('b.png'),
              '${tmp.path}/lipseste.png',
            ],
          ),
          throwsA(isA<FileSystemException>()),
        );
        final citita = (await repo().toate()).single;
        expect(citita.titlu, 'Titlu');
        expect(citita.fotografii, p.fotografii);
        final folder = Directory('${aplicatie.path}/fotografii/${p.id}');
        expect(await folder.list().length, 1); // copia parțială a fost ștearsă
      },
    );

    test(
      'elimina: problema rămâne salvată, în starea eliminată, cu poze',
      () async {
        final p = await repo().adauga(
          ciorna(),
          fotografii: [await pozaTemporara('a.png')],
        );
        await repo().elimina(p.id);
        final citita = (await repo().toate()).single;
        expect(citita.stare, StareProblema.eliminata);
        expect(citita.titlu, p.titlu);
        expect(
          await (await repo().fisierFotografie(p.fotografii.single)).exists(),
          isTrue,
        );
        expect(
          () => repo().elimina('nu-exista'),
          throwsA(isA<ProblemaNegasitaException>()),
        );
      },
    );
  });

  group('esteImagine', () {
    test('acceptă JPEG, PNG, WebP, HEIC', () {
      expect(esteImagine([0xFF, 0xD8, 0xFF, 0xE0]), isTrue);
      expect(esteImagine(pngMic), isTrue);
      expect(
        esteImagine([...'RIFF'.codeUnits, 0, 0, 0, 0, ...'WEBP'.codeUnits]),
        isTrue,
      );
      expect(esteImagine([0, 0, 0, 24, ...'ftypheic'.codeUnits]), isTrue);
    });

    test('respinge text, PDF și fișiere goale', () {
      expect(esteImagine(utf8.encode('Salut, nu sunt poză')), isFalse);
      expect(esteImagine(utf8.encode('%PDF-1.7')), isFalse);
      expect(
        esteImagine([0, 0, 0, 24, ...'ftypmp42'.codeUnits]),
        isFalse,
      ); // video
      expect(esteImagine([]), isFalse);
    });
  });
}
