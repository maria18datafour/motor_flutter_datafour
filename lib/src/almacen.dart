import 'package:flutter_secure_storage/flutter_secure_storage.dart';

/// Dónde se guardan el token y el secreto de firma. En Android es el Keystore (cifrado por el sistema); en las pruebas, una memoria.
abstract class AlmacenSecreto {
  Future<String?> leer(String clave);
  Future<void> escribir(String clave, String valor);
  Future<void> borrar(String clave);
}

class AlmacenSeguro implements AlmacenSecreto {
  const AlmacenSeguro();
  static const _s = FlutterSecureStorage();

  @override
  Future<String?> leer(String clave) => _s.read(key: clave);
  @override
  Future<void> escribir(String clave, String valor) => _s.write(key: clave, value: valor);
  @override
  Future<void> borrar(String clave) => _s.delete(key: clave);
}

class AlmacenMemoria implements AlmacenSecreto {
  final Map<String, String> datos = {};

  @override
  Future<String?> leer(String clave) async => datos[clave];
  @override
  Future<void> escribir(String clave, String valor) async => datos[clave] = valor;
  @override
  Future<void> borrar(String clave) async => datos.remove(clave);
}
