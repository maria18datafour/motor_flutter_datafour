import 'dart:convert';
import 'dart:math';

import 'package:crypto/crypto.dart';

/// Firma de una petición, la misma cuenta que hace el servidor (`App\Http\Middleware\FirmaApp::firmar` en DataFour):
///
///     hex(HMAC-SHA256(secreto, MÉTODO \n RUTA?CONSULTA \n tiempo \n nonce \n hex(sha256(cuerpo))))
///
/// [rutaYConsulta] es la ruta tal cual se envía (`/api/v1/me?x=1`). En multipart el cuerpo es vacío (PHP no expone el crudo).
String firmar(String secreto, String metodo, String rutaYConsulta, String tiempo, String nonce, List<int> cuerpo) {
  final texto = [metodo.toUpperCase(), rutaYConsulta, tiempo, nonce, sha256.convert(cuerpo).toString()].join('\n');
  return Hmac(sha256, utf8.encode(secreto)).convert(utf8.encode(texto)).toString();
}

/// La ruta y la consulta como viajan en la línea de la petición HTTP.
String rutaYConsultaDe(Uri uri) => '${uri.path.isEmpty ? '/' : uri.path}${uri.hasQuery ? '?${uri.query}' : ''}';

final _azar = Random.secure();

/// 24 caracteres al azar (`A-Za-z0-9_-`): el servidor no acepta el mismo dos veces.
String nuevoNonce() => base64Url.encode(List.generate(18, (_) => _azar.nextInt(256)));

/// Las tres cabeceras de la firma para esta petición.
Map<String, String> cabecerasFirma(String secreto, String metodo, Uri uri, List<int> cuerpo, {DateTime? ahora}) {
  final tiempo = '${(ahora ?? DateTime.now()).millisecondsSinceEpoch ~/ 1000}';
  final nonce = nuevoNonce();
  return {
    'X-Firma-Tiempo': tiempo,
    'X-Firma-Nonce': nonce,
    'X-Firma': firmar(secreto, metodo, rutaYConsultaDe(uri), tiempo, nonce, cuerpo),
  };
}

/// 64 caracteres hexadecimales al azar: id de una instalación de la app.
String nuevoIdInstalacion() => List.generate(32, (_) => _azar.nextInt(256).toRadixString(16).padLeft(2, '0')).join();
