import 'dart:convert';
import 'dart:io';

import 'package:asistenta_casnica/data/repositories/administrare_repository.dart';
import 'package:asistenta_casnica/data/repositories/administrare_repository_supabase.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:supabase_flutter/supabase_flutter.dart' show SupabaseClient;

import '../features/panou_test.dart' show jsonComplet;

/// Panoul prin RPC: un server local care răspunde ca PostgREST. Separat de
/// testele cu interfață, unde cererile HTTP reale sunt blocate.
void main() {
  late HttpServer server;
  final cereri = <String>[];

  Future<AdministrareRepositorySupabase> porneste({
    required int status,
    required Object corp,
  }) async {
    server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    server.listen((req) async {
      cereri.add('${req.method} ${req.uri.path}');
      req.response
        ..statusCode = status
        ..headers.contentType = ContentType.json
        ..write(jsonEncode(corp));
      await req.response.close();
    });
    return AdministrareRepositorySupabase(
      client: SupabaseClient('http://127.0.0.1:${server.port}', 'cheie'),
    );
  }

  setUp(cereri.clear);
  tearDown(() => server.close(force: true));

  test('statistici_admin() → modelul', () async {
    final repo = await porneste(status: 200, corp: jsonComplet());
    final s = await repo.statistici();
    expect(cereri, ['POST /rest/v1/rpc/statistici_admin']);
    expect(s.problemeTotal, 1234);
    expect(s.peZile.length, 14);
    expect(s.traduceri!.plafon, 800000);
  });

  test('funcția lipsă (SQL nerulat): „serverul nu este pregătit”', () async {
    final repo = await porneste(
      status: 404,
      corp: {
        'code': 'PGRST202',
        'message': 'Could not find the function public.statistici_admin',
      },
    );
    await expectLater(
      repo.statistici(),
      throwsA(
        isA<AdministrareException>().having(
          (e) => e.mesaj,
          'mesaj',
          MesajeAdministrare.serverNepregatit,
        ),
      ),
    );
  });

  test('utilizator obișnuit: mesajul funcției, în română', () async {
    final repo = await porneste(
      status: 400,
      corp: {
        'code': 'P0001',
        'message': 'Doar administratorul poate vedea statisticile.',
      },
    );
    await expectLater(
      repo.statistici(),
      throwsA(
        isA<AdministrareException>().having(
          (e) => e.mesaj,
          'mesaj',
          'Doar administratorul poate vedea statisticile.',
        ),
      ),
    );
  });
}
