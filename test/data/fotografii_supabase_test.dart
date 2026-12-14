import 'dart:typed_data';

import 'package:asistenta_casnica/data/repositories/fotografii_supabase.dart';
import 'package:asistenta_casnica/data/repositories/probleme_repository.dart';
import 'package:asistenta_casnica/data/repositories/probleme_repository_supabase.dart';
import 'package:asistenta_casnica/data/servicii/compresie_fotografii.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:supabase_flutter/supabase_flutter.dart'
    show PostgrestException, StorageException, SupabaseClient;

/// Compresorul nu poate citi poza (ex. fișier stricat).
class CompresorStricat extends CompresorFotografii {
  const CompresorStricat();
  @override
  Future<Uint8List> comprima(String cale) async =>
      throw const FotografieException(LimiteFotografii.invalida);
}

void main() {
  group('redimensionare: latura lungă cel mult 1600 px', () {
    test('poze mari, orizontale și verticale', () {
      expect(laturaScurtaTinta(4000, 3000), 1200);
      expect(laturaScurtaTinta(3000, 4000), 1200);
      expect(laturaScurtaTinta(4032, 2268), 900);
    });

    test('pozele mici nu se măresc', () {
      expect(laturaScurtaTinta(1000, 800), 800);
      expect(laturaScurtaTinta(1600, 900), 900);
    });

    test('formula compresorului dă latura lungă exact 1600', () {
      // max(1, min(w / s, h / s)), ca în flutter_image_compress
      for (final (w, h) in [(4000, 3000), (3000, 4000), (5000, 2000)]) {
        final s = laturaScurtaTinta(w, h);
        final scara = [w / s, h / s].reduce((a, b) => a < b ? a : b);
        final lunga = (w > h ? w : h) / scara;
        expect(lunga.round(), 1600);
      }
    });
  });

  group('căi în bucket', () {
    test('o poză nouă stă în folderul utilizatorului', () {
      final c = caleNouaFotografie('uuid-elena');
      expect(c, startsWith('uuid-elena/'));
      expect(c, endsWith('.jpg'));
      expect(c.split('/'), hasLength(2));
    });

    test('cale din Storage sau fișier de pe telefon', () {
      expect(esteCaleDinStorage('uuid-elena/a.jpg'), isTrue);
      expect(esteCaleDinStorage('/data/user/0/cache/poza.jpg'), isFalse);
      expect(esteCaleDinStorage('file:///tmp/poza.jpg'), isFalse);
    });

    test('adresa publică și sursa de afișare', () async {
      final client = SupabaseClient('https://proiect.supabase.co', 'cheie');
      final foto = FotografiiSupabase(client: client);
      expect(
        foto.adresa('uuid-elena/a.jpg'),
        'https://proiect.supabase.co/storage/v1/object/public/'
        'poze-probleme/uuid-elena/a.jpg',
      );
      final repo = ProblemeRepositorySupabase(
        local: ProblemeRepositoryLocal(),
        client: client,
      );
      expect(
        await repo.sursaFotografie('uuid-elena/a.jpg'),
        foto.adresa('uuid-elena/a.jpg'),
      );
      expect(
        await repo.sursaFotografie('/tmp/poza-noua.jpg'),
        '/tmp/poza-noua.jpg',
      );
    });

    test('o poză care nu poate fi comprimată nu ajunge la server', () async {
      final foto = FotografiiSupabase(
        client: SupabaseClient('https://proiect.supabase.co', 'cheie'),
        compresor: const CompresorStricat(),
      );
      await expectLater(
        foto.incarca(['/tmp/stricata.jpg'], 'uuid-elena'),
        throwsA(isA<FotografieException>()),
      );
    });
  });

  test('rând fără fotografii', () {
    expect(fotografiiDinRand({'imagini': null}), isEmpty);
    expect(fotografiiDinRand({}), isEmpty);
  });

  group('erori în română', () {
    String mesaj(Object e) => traduceEroareaProbleme(e).mesaj;

    test('fișier prea mare', () {
      expect(
        mesaj(
          const StorageException(
            'The object exceeded the maximum allowed size',
            statusCode: '413',
          ),
        ),
        LimiteFotografii.preaMare,
      );
      expect(
        mesaj(const FotografieException(LimiteFotografii.preaMare)),
        LimiteFotografii.preaMare,
      );
    });

    test('a șasea fotografie (trigger-ul limita_imagini)', () {
      expect(
        mesaj(
          PostgrestException(
            message: 'O problemă poate avea cel mult 5 imagini.',
            code: 'P0001',
          ),
        ),
        MesajeProbleme.preaMulteFotografii,
      );
    });

    test('tip nepermis, bucket lipsă, fără drept', () {
      expect(
        mesaj(
          const StorageException(
            'mime type image/heic is not supported',
            statusCode: '415',
          ),
        ),
        'Sunt permise doar imagini JPEG, PNG sau WebP.',
      );
      expect(
        mesaj(const StorageException('Bucket not found', statusCode: '404')),
        contains('nu este pregătit'),
      );
      expect(
        mesaj(
          const StorageException(
            'new row violates row-level security policy',
            statusCode: '403',
          ),
        ),
        'Nu ai dreptul să încarci această fotografie.',
      );
      expect(
        mesaj(const StorageException('altceva', statusCode: '500')),
        MesajeProbleme.server,
      );
    });
  });
}
