import 'package:datafour_motor/datafour_motor.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

Motor _motor(MotorConfig c, {AlmacenMemoria? almacen}) =>
    Motor(c, almacen: almacen ?? AlmacenMemoria(), cliente: MockClient((_) async => http.Response('{}', 200)));

void main() {
  test('solo se aprueba el QR de esta instancia', () {
    final a = _motor(const MotorConfig(appId: 'x', url: 'http://10.0.2.2', dominio: 'datafour.local')).acceso;
    expect(a.qrEsDeEstaInstancia('datafour-qr:1:datafour.local:abc'), isTrue);
    expect(a.qrEsDeEstaInstancia('datafour-qr:1:otra.co:abc'), isFalse);
    expect(a.qrEsDeEstaInstancia('https://datafour.local'), isFalse);
  });

  test('la huella activada por otra persona se olvida al entrar', () async {
    final almacen = AlmacenMemoria();
    final motor = _motor(const MotorConfig(appId: 'x', url: 'https://e.co'), almacen: almacen);
    await motor.acceso.biometria.guardar('dev', 'llave', 5);
    await motor.sesion.abrir({'token': 't', 'secreto_firma': 's', 'usuario': {'id': 9}});
    expect(await motor.acceso.biometria.activa(), isFalse);
  });

  test('el id de instalación se conserva al cerrar sesión', () async {
    final motor = _motor(const MotorConfig(appId: 'x', url: 'https://e.co'));
    final id = await motor.acceso.idInstalacion();
    await motor.sesion.cerrarLocal();
    expect(await motor.acceso.idInstalacion(), id);
    expect(id.length, 64);
  });
}
