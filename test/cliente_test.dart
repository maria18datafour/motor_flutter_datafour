import 'dart:convert';

import 'package:datafour_motor/datafour_motor.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

const _config = MotorConfig(appId: 'prueba', version: '1.0.0', url: 'http://10.0.2.2', dominio: 'datafour.local', tokenApp: 'ti_x');

void main() {
  test('entrar guarda token y secreto, y las peticiones siguientes van firmadas', () async {
    final vistas = <http.BaseRequest>[];
    final mock = MockClient((r) async {
      vistas.add(r);
      if (r.url.path == '/api/v1/auth/login') {
        return http.Response(jsonEncode({'token': '1|abc', 'secreto_firma': 's3cr3t', 'usuario': {'id': 7, 'nombre': 'Ana'}}), 200);
      }
      return http.Response('{"ok":true}', 200);
    });
    final almacen = AlmacenMemoria();
    final motor = Motor(_config, almacen: almacen, cliente: mock);

    await motor.acceso.entrar('ana@x.co', 'clave');
    expect(motor.sesion.usuario!.nombre, 'Ana');
    expect(almacen.datos['motor_secreto'], 's3cr3t');

    // El login no lleva firma ni token; sí las cabeceras de la app.
    final login = vistas.first;
    expect(login.headers['Authorization'], isNull);
    expect(login.headers['X-Firma'], isNull);
    expect(login.headers['Host'], 'datafour.local');
    expect(login.headers['X-App'], 'prueba');
    expect(login.headers['X-Instancia-Token'], 'ti_x');

    await motor.cliente.post('/ganaderia/recursos/leche', cuerpo: {'litros': 12.5}, llave: 'k1');
    final r = vistas.last as http.Request;
    expect(r.headers['Authorization'], 'Bearer 1|abc');
    expect(r.headers['Idempotency-Key'], 'k1');
    final esperada = firmar('s3cr3t', 'POST', '/api/v1/ganaderia/recursos/leche', r.headers['X-Firma-Tiempo']!, r.headers['X-Firma-Nonce']!, r.bodyBytes);
    expect(r.headers['X-Firma'], esperada);
  });

  test('segundo factor: no abre la sesión y lanza SegundoFactorRequerido', () async {
    final mock = MockClient((r) async => http.Response(jsonEncode({'segundo_factor': {'desafio': 'd1', 'metodos': ['sms'], 'detalle': {'sms': '***12'}}}), 200));
    final motor = Motor(_config, almacen: AlmacenMemoria(), cliente: mock);
    await expectLater(motor.acceso.entrar('a', 'b'), throwsA(isA<SegundoFactorRequerido>().having((e) => e.desafio, 'desafio', 'd1')));
    expect(motor.sesion.autenticada, isFalse);
  });

  test('errores: 422 es información con su campo, 401 con sesión la cierra, 426 avisa la versión', () async {
    var estado = 422;
    final mock = MockClient((r) async => switch (estado) {
          422 => http.Response(jsonEncode({'message': 'x', 'errors': {'fecha': ['La fecha no puede ser futura']}}), 422),
          426 => http.Response(jsonEncode({'codigo': 'app_desactualizada', 'version_minima': '2.0.0'}), 426),
          _ => http.Response(jsonEncode({'codigo': 'firma_invalida', 'message': 'no'}), 401),
        });
    final motor = Motor(_config, almacen: AlmacenMemoria(), cliente: mock);
    motor.cliente.token = 't';

    late ApiError e;
    try {
      await motor.cliente.get('/x');
    } on ApiError catch (x) {
      e = x;
    }
    expect(e.esInformacion, isTrue);
    expect(e.de('fecha'), 'La fecha no puede ser futura');
    expect(e.mensaje, 'La fecha no puede ser futura');

    String? minima;
    motor.cliente.alAppDesactualizada = (v) => minima = v;
    estado = 426;
    await expectLater(motor.cliente.get('/x'), throwsA(isA<ApiError>()));
    expect(minima, '2.0.0');

    estado = 401;
    await expectLater(motor.cliente.get('/x'), throwsA(isA<ApiError>()));
    await Future<void>.delayed(Duration.zero);
    expect(motor.sesion.autenticada, isFalse);
  });

  test('el http.Client firmado firma lo que mandan los clientes de negocio de la app', () async {
    late http.BaseRequest vista;
    final motor = Motor(_config, almacen: AlmacenMemoria(), cliente: MockClient((r) async {
      vista = r;
      return http.Response('{}', 200);
    }));
    motor.cliente
      ..token = 't'
      ..secreto = 's';
    await motor.cliente.firmado.post(Uri.parse('http://10.0.2.2/api/v1/ganaderia/sync/push?x=1'), body: '{"a":1}');
    final r = vista as http.Request;
    expect(r.headers['X-Firma'], firmar('s', 'POST', '/api/v1/ganaderia/sync/push?x=1', r.headers['X-Firma-Tiempo']!, r.headers['X-Firma-Nonce']!, r.bodyBytes));
    expect(r.headers['Authorization'], 'Bearer t');
  });

  test('sin red: ApiError con red=true', () async {
    final motor = Motor(_config, almacen: AlmacenMemoria(), cliente: MockClient((_) async => throw Exception('sin señal')));
    await expectLater(motor.cliente.get('/x'), throwsA(isA<ApiError>().having((e) => e.red, 'red', isTrue)));
  });
}
