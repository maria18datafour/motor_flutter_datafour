import 'dart:convert';

import 'package:datafour_motor/datafour_motor.dart';
import 'package:flutter_test/flutter_test.dart';

/// Los mismos vectores de DataFour (`tests/Unit/FirmaAppTest.php`): si cambian aquí o allá, servidor y apps dejan de entenderse.
void main() {
  test('vector POST con cuerpo y consulta', () {
    expect(
      firmar('secreto-de-prueba', 'post', '/api/v1/ganaderia/recursos/leche?finca=7', '1767000000', 'abcdefghijklmnop', utf8.encode('{"litros":12.5}')),
      'b5e2f02830bed354a1ff73ba5cc4183798f6227f5928e6bbfa5e073deaa692e3',
    );
  });

  test('vector GET sin cuerpo', () {
    expect(firmar('secreto-de-prueba', 'GET', '/api/v1/me', '1767000000', 'abcdefghijklmnop', const []),
        '2a3d973325f9988411628449a0dcac2a07f860db95bd5384333b96061b959270');
  });

  test('la ruta incluye la consulta tal cual viaja', () {
    expect(rutaYConsultaDe(Uri.parse('https://x.co/api/v1/me')), '/api/v1/me');
    expect(rutaYConsultaDe(Uri.parse('https://x.co/api/v1/a?b=1&c=d%20e')), '/api/v1/a?b=1&c=d%20e');
  });
}
