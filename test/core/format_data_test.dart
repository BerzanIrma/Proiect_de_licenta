import 'package:asistenta_casnica/core/utils/format_data.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final acum = DateTime(2026, 12, 9, 15, 30);

  test('timpRelativ', () {
    expect(
      timpRelativ(acum.subtract(const Duration(seconds: 20)), acum: acum),
      'acum',
    );
    expect(
      timpRelativ(acum.subtract(const Duration(minutes: 5)), acum: acum),
      'acum 5 min',
    );
    expect(timpRelativ(DateTime(2026, 12, 9, 8, 10), acum: acum), 'acum 7 h');
    expect(timpRelativ(DateTime(2026, 12, 8, 23, 50), acum: acum), 'ieri');
    expect(
      timpRelativ(DateTime(2026, 12, 1, 9), acum: acum),
      '1 decembrie 2026',
    );
  });

  test('dataSiOra', () {
    expect(dataSiOra(DateTime(2026, 3, 4, 9, 5)), '4 martie 2026, 09:05');
  });
}
