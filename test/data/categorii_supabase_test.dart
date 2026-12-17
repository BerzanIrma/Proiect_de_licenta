import 'dart:convert';
import 'dart:io';

import 'package:asistenta_casnica/data/categorii.dart';
import 'package:asistenta_casnica/data/repositories/probleme_repository_supabase.dart';
import 'package:asistenta_casnica/features/probleme/logica/sugestie_categorie.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:supabase_flutter/supabase_flutter.dart' show SupabaseClient;

import '../features/categorii_test.dart' show randuriNoi;

/// Citirea categoriilor printr-un server local care răspunde ca PostgREST.
/// Separat de testele cu interfață: acolo cererile HTTP reale sunt blocate.
void main() {
  setUp(reseteazaCategorii);
  tearDown(reseteazaCategorii);

  group('citirea din Supabase', () {
    late HttpServer server;
    final cereri = <String>[];

    /// Un server care răspunde ca PostgREST: fără coloanele noi dacă
    /// [vechi], altfel cu ele și cu cuvintele.
    Future<SupabaseClient> porneste({required bool vechi}) async {
      server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
      server.listen((req) async {
        final select = req.uri.queryParameters['select'] ?? '';
        cereri.add('${req.uri.path}?$select');
        req.response.headers.contentType = ContentType.json;
        if (req.uri.path.endsWith('/categorii') && select.contains('cod')) {
          if (vechi) {
            req.response.statusCode = 400;
            req.response.write(
              jsonEncode({
                'code': '42703',
                'message': 'column categorii.cod does not exist',
              }),
            );
          } else {
            req.response.write(jsonEncode(randuriNoi()));
          }
        } else if (req.uri.path.endsWith('/categorii')) {
          req.response.write(
            jsonEncode([
              {'id': 3, 'denumire': 'Electricitate'},
              {'id': 9, 'denumire': 'Grădină'},
            ]),
          );
        } else {
          req.response.write(
            jsonEncode([
              {'categorie_id': 9, 'limba': 'ru', 'cuvant': 'газон'},
            ]),
          );
        }
        await req.response.close();
      });
      return SupabaseClient('http://127.0.0.1:${server.port}', 'cheie');
    }

    setUp(cereri.clear);
    tearDown(() => server.close(force: true));

    test('coloanele noi și cuvintele', () async {
      await incarcaCategoriileDinServer(client: await porneste(vechi: false));
      expect(categoriaDupaId('cat_9')!.denumireRu, 'Сад');
      expect(cuvinteCategorie('cat_9').ru, ['газон']);
      expect(cuvinteDinServer, isTrue);
    });

    test(
      'fără categorii_administrare.sql: doar `id, denumire`, fără cuvinte',
      () async {
        await incarcaCategoriileDinServer(client: await porneste(vechi: true));
        expect(categorii.map((c) => c.id), ['electricitate', 'cat_9']);
        expect(cuvinteDinServer, isFalse);
        expect(cereri.where((c) => c.contains('categorie_cuvinte')), isEmpty);
        // Sugestia rămâne pe rezervă.
        expect(sugereazaCategorie('Розетка искрит', ''), 'electricitate');
      },
    );
  });
}
