import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;

import 'config.dart';
import 'errores.dart';
import 'firma.dart';

/// Un archivo que viaja en una petición multipart. [ruta] es un archivo del equipo.
class Archivo {
  const Archivo(this.campo, this.ruta, {this.nombre});
  final String campo;
  final String ruta;
  final String? nombre;
}

/// El único cliente HTTP de la app. Pone en cada petición: `Accept`, `Host` (si hace falta), `X-App`, `X-App-Version`, `X-Canal`,
/// `X-Instancia-Token`, `Authorization` (con sesión), la firma (con sesión) e `Idempotency-Key` (si se da). La app suma las suyas en
/// [cabecerasExtra] (HatoGan: `X-Cuenta`).
///
/// Respuesta 2xx → el JSON (o `{}`). Si no → [ApiError]. Un 401 con sesión llama [alSesionVencida]; un 426 llama [alAppDesactualizada].
class ClienteApi {
  ClienteApi(this.config, {http.Client? cliente}) : _http = cliente ?? http.Client();

  final MotorConfig config;
  final http.Client _http;

  /// Token de Sanctum y secreto de firma. Los pone y quita la [Sesion].
  String? token;
  String? secreto;

  void Function()? alSesionVencida;
  void Function(String versionMinima)? alAppDesactualizada;

  final Map<String, String> cabecerasExtra = {};

  /// Un `http.Client` que pone las mismas cabeceras y la firma a todo lo que envía. Sirve para los clientes de negocio que ya existen
  /// en cada app (sincronización, módulos): se les pasa este en lugar de `http.Client()` y quedan firmados sin reescribirlos.
  /// No interpreta respuestas: cada uno sigue leyendo sus códigos. Sin respuesta lanza [ApiError] con `red: true`.
  late final http.Client firmado = _ClienteFirmado(this);

  Future<dynamic> get(String ruta, {Map<String, String>? consulta}) => _json('GET', ruta, consulta: consulta);
  Future<dynamic> post(String ruta, {Object? cuerpo, String? llave}) => _json('POST', ruta, cuerpo: cuerpo, llave: llave);
  Future<dynamic> put(String ruta, {Object? cuerpo, String? llave}) => _json('PUT', ruta, cuerpo: cuerpo, llave: llave);
  Future<dynamic> patch(String ruta, {Object? cuerpo, String? llave}) => _json('PATCH', ruta, cuerpo: cuerpo, llave: llave);
  Future<dynamic> delete(String ruta, {Object? cuerpo, String? llave}) => _json('DELETE', ruta, cuerpo: cuerpo, llave: llave);

  /// Petición con archivos (`multipart/form-data`).
  Future<dynamic> multipart(String metodo, String ruta, {Map<String, String> campos = const {}, List<Archivo> archivos = const [], String? llave}) async {
    final m = http.MultipartRequest(metodo, config.uri(ruta))..fields.addAll(campos);
    for (final a in archivos) {
      m.files.add(await http.MultipartFile.fromPath(a.campo, a.ruta, filename: a.nombre));
    }
    return _respuesta(await _enviar(m, llave: llave, espera: config.esperaArchivos));
  }

  /// GET para archivos grandes: devuelve la respuesta como stream (no carga el archivo en memoria). Lanza [ApiError] si no es 2xx.
  Future<http.StreamedResponse> descargar(String ruta, {Map<String, String>? consulta, Duration espera = const Duration(minutes: 4)}) async {
    final r = await _enviarStream(http.Request('GET', config.uri(ruta, consulta)), espera: espera);
    if (r.statusCode >= 200 && r.statusCode < 300) return r;
    _respuesta(await http.Response.fromStream(r)); // lanza
    throw StateError('inalcanzable');
  }

  /// Para quien necesita armar la petición a mano: le pone cabeceras y firma y la envía.
  Future<http.Response> enviar(http.BaseRequest req, {String? llave, Duration? espera}) => _enviar(req, llave: llave, espera: espera ?? config.espera);

  Future<dynamic> _json(String metodo, String ruta, {Map<String, String>? consulta, Object? cuerpo, String? llave}) async {
    final req = http.Request(metodo, config.uri(ruta, consulta));
    if (cuerpo != null || metodo != 'GET') {
      req
        ..headers['Content-Type'] = 'application/json'
        ..body = jsonEncode(cuerpo ?? const {});
    }
    return _respuesta(await _enviar(req, llave: llave, espera: config.espera));
  }

  Future<http.Response> _enviar(http.BaseRequest req, {String? llave, required Duration espera}) async =>
      http.Response.fromStream(await _enviarStream(req, llave: llave, espera: espera));

  Future<http.StreamedResponse> _enviarStream(http.BaseRequest req, {String? llave, required Duration espera}) async {
    req.headers.addAll({
      'Accept': 'application/json',
      ...config.cabeceraHost,
      'X-App': config.appId,
      'X-App-Version': config.version,
      'X-Canal': config.canal.name,
      if (config.tokenApp.isNotEmpty) 'X-Instancia-Token': config.tokenApp,
      ...cabecerasExtra,
      if (token != null) 'Authorization': 'Bearer $token',
      if (llave != null && llave.isNotEmpty) 'Idempotency-Key': llave,
    });
    if (token != null && secreto != null) {
      final cuerpo = req is http.Request ? req.bodyBytes : const <int>[]; // multipart: cuerpo vacío (ver firma.dart)
      req.headers.addAll(cabecerasFirma(secreto!, req.method, req.url, cuerpo));
    }
    try {
      return await _http.send(req).timeout(espera);
    } on TimeoutException {
      throw ApiError('El servidor tardó demasiado en responder.', red: true);
    } catch (e) {
      throw ApiError('No hay conexión con el servidor.', red: true);
    }
  }

  dynamic _respuesta(http.Response r) {
    dynamic datos;
    try {
      datos = r.bodyBytes.isEmpty ? null : jsonDecode(utf8.decode(r.bodyBytes, allowMalformed: true));
    } catch (_) {
      datos = null; // una página de error que no es JSON
    }
    if (r.statusCode >= 200 && r.statusCode < 300) return datos ?? <String, dynamic>{};

    final error = ApiError.desdeRespuesta(r.statusCode, datos);
    // `firma_vencida` es el reloj del equipo, no la sesión: se informa sin sacar a la persona.
    if (error.sesionVencida && token != null && error.codigo != 'firma_vencida') alSesionVencida?.call();
    if (error.appDesactualizada) alAppDesactualizada?.call('${error.datos['version_minima'] ?? ''}');
    throw error;
  }
}

class _ClienteFirmado extends http.BaseClient {
  _ClienteFirmado(this._api);
  final ClienteApi _api;

  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) => _api._enviarStream(request, espera: const Duration(minutes: 5));
}
