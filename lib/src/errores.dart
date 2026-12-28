/// Error de la API, igual para todas las apps.
///
/// - [red]: no hubo respuesta (sin señal, tiempo agotado). Es lo único que se puede reintentar luego con la misma `Idempotency-Key`.
/// - [esInformacion]: el servidor respondió y no aceptó por una regla (4xx con mensaje). Se muestra como información, no como «Error».
/// - [codigo]: el de la API (`credenciales_incorrectas`, `metodo_desactivado`, `firma_invalida`, `app_desactualizada`…).
/// - [errores]: los 422 por campo (`{'fecha': ['La fecha no puede ser futura']}`).
class ApiError implements Exception {
  ApiError(this.mensaje, {this.codigo, this.estado = 0, this.errores = const {}, this.red = false, this.datos = const {}});

  final String mensaje;
  final String? codigo;
  final int estado;
  final Map<String, List<String>> errores;
  final bool red;

  /// El cuerpo completo de la respuesta (p. ej. `version_minima` en un 426).
  final Map<String, dynamic> datos;

  bool get esInformacion => estado >= 400 && estado < 500 && estado != 401 && estado != 426;
  bool get sesionVencida => estado == 401;
  bool get appDesactualizada => estado == 426;
  bool get fallaServidor => !red && (estado >= 500 || estado == 0);

  /// Primer error de un campo, o null.
  String? de(String campo) {
    final l = errores[campo];
    return l == null || l.isEmpty ? null : l.first;
  }

  @override
  String toString() => mensaje;

  /// Arma el error desde una respuesta que no fue 2xx. Acepta `errors` (Laravel) y `errores` (algunos módulos).
  factory ApiError.desdeRespuesta(int estado, dynamic cuerpo) {
    final mapa = cuerpo is Map ? cuerpo.cast<String, dynamic>() : <String, dynamic>{};
    final crudos = mapa['errors'] ?? mapa['errores'];
    final errores = <String, List<String>>{};
    if (crudos is Map) {
      crudos.forEach((k, v) => errores['$k'] = v is List ? v.map((e) => '$e').toList() : ['$v']);
    }
    final primero = errores.values.where((l) => l.isNotEmpty).map((l) => l.first).firstOrNull;
    final mensajeServidor = mapa['message'] is String && (mapa['message'] as String).isNotEmpty ? mapa['message'] as String : null;
    final codigo = mapa['codigo'] as String?;
    final String mensaje;
    if (estado == 429 && codigo == null) {
      mensaje = 'Demasiados intentos. Espera un momento.'; // el 429 de Laravel viene en inglés
    } else if (estado >= 500 || mapa.isEmpty) {
      mensaje = 'El servidor tuvo un problema ($estado). Intenta de nuevo en unos minutos.';
    } else {
      mensaje = primero ?? mensajeServidor ?? 'No se pudo completar ($estado).';
    }
    return ApiError(mensaje, codigo: codigo, estado: estado, errores: errores, datos: mapa);
  }
}
