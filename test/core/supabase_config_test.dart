import 'package:asistenta_casnica/data/servicii/supabase_conexiune.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('fără configurare: mesaj clar, nu eroare', () {
    expect(problemaConfigurare('', ''), contains('nu este configurat'));
    expect(problemaConfigurare('https://x.supabase.co', ' '), isNotNull);
  });

  test('url greșit', () {
    expect(
      problemaConfigurare('x.supabase.co', 'sb_publishable_abc'),
      contains('https://'),
    );
  });

  test('cheia secretă e refuzată', () {
    expect(
      problemaConfigurare('https://x.supabase.co', 'sb_secret_abc'),
      contains('SECRETĂ'),
    );
  });

  test('configurare bună', () {
    expect(
      problemaConfigurare('https://x.supabase.co', 'sb_publishable_abc'),
      isNull,
    );
  });
}
