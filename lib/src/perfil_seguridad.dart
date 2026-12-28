import 'acceso.dart';
import 'cliente.dart';

/// La parte de seguridad de «Mi perfil» (`/api/v1/perfil/*`, del núcleo). Devuelve el JSON del servidor tal cual: cada app lo pinta a su modo.
class PerfilSeguridad {
  PerfilSeguridad(this._api, this._acceso);

  final ClienteApi _api;
  final ControladorAcceso _acceso;

  Future<Map<String, dynamic>> _mapa(Future<dynamic> f) async => ((await f) as Map).cast<String, dynamic>();

  /// Datos de la persona, contacto verificado, métodos vinculados, huellas y equipos.
  Future<Map<String, dynamic>> ver() => _mapa(_api.get('/perfil'));

  /// Sesiones abiertas (app y web). Cada una trae `id` (`t:…` app, `w:…` web).
  Future<Map<String, dynamic>> sesiones() => _mapa(_api.get('/perfil/sesiones'));

  /// Cierra una sesión. Devuelve si era la de este equipo (entonces hay que volver al login).
  Future<bool> cerrarSesion(String id) async => (await _mapa(_api.delete('/perfil/sesiones/${Uri.encodeComponent(id)}')))['era_la_actual'] == true;

  /// Cierra todas menos esta. Devuelve cuántas cerró.
  Future<int> cerrarOtras() async => ((await _mapa(_api.post('/perfil/sesiones/cerrar-otras')))['cerradas'] as num?)?.toInt() ?? 0;

  Future<void> revocarHuella(String uuid) => _api.delete('/perfil/huellas/${Uri.encodeComponent(uuid)}');

  Future<void> olvidarEquipo(String id) => _api.delete('/perfil/equipos/${Uri.encodeComponent(id)}');

  /// Cambia la contraseña. Devuelve el mensaje del servidor. La sesión de esta app sigue.
  Future<String> cambiarContrasena(String actual, String nueva, String repetida) async =>
      '${(await _mapa(_api.post('/perfil/contrasena', cuerpo: {'actual': actual, 'password': nueva, 'password_confirmation': repetida})))['mensaje'] ?? 'Contraseña cambiada.'}';

  /// Vincula Google o Microsoft: abre el proveedor y manda su `id_token`. Falso si la persona canceló.
  Future<bool> vincular(String proveedor) async {
    final idToken = await _acceso.idTokenDe(proveedor);
    if (idToken == null) return false;
    await _api.post('/perfil/metodos/$proveedor', cuerpo: {'id_token': idToken});
    return true;
  }

  /// Desvincula Google o Microsoft (422 `ultimo_metodo` si es con lo único que puede entrar).
  Future<void> desvincular(String proveedor) => _api.delete('/perfil/metodos/$proveedor');

  /// Verificar el correo o el celular de la ficha (`contacto`: `correo` | `celular`). Devuelve a dónde se envió (enmascarado).
  Future<String> pedirCodigoContacto(String contacto) async => '${(await _mapa(_api.post('/perfil/$contacto/codigo')))['destino'] ?? ''}';

  /// Confirma el código. Devuelve el perfil actualizado.
  Future<Map<String, dynamic>> confirmarContacto(String contacto, String codigo) => _mapa(_api.post('/perfil/$contacto/confirmar', cuerpo: {'codigo': codigo.trim()}));
}
