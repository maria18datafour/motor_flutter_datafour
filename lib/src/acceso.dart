import 'cliente.dart';
import 'sesion.dart';

/// Un proveedor externo (Google o Microsoft) tal como lo anuncia el servidor.
class ProveedorExterno {
  const ProveedorExterno({this.activo = false, this.clientId, this.tenant});
  final bool activo;
  final String? clientId;
  final String? tenant;

  /// Encendido y con lo necesario para abrirlo desde la app.
  bool get usable => activo && (clientId ?? '').isNotEmpty;

  factory ProveedorExterno.desdeJson(dynamic j) => j is Map
      ? ProveedorExterno(activo: j['activo'] == true, clientId: j['client_id'] as String?, tenant: j['tenant'] as String?)
      : const ProveedorExterno();
}

/// Formas de entrar encendidas para el canal de la app (Configuración › Métodos de acceso, en la web). Las decide el servidor.
class MetodosAcceso {
  const MetodosAcceso({
    this.clave = true,
    this.claveCorreo = true,
    this.claveDocumento = true,
    this.codigoCorreo = false,
    this.celular = false,
    this.qr = false,
    this.qrAprobar = false,
    this.biometria = false,
    this.google = const ProveedorExterno(),
    this.microsoft = const ProveedorExterno(),
  });

  /// Sin respuesta del servidor (sin red): solo usuario y contraseña.
  static const porDefecto = MetodosAcceso();

  final bool clave, claveCorreo, claveDocumento, codigoCorreo, celular, qr, qrAprobar, biometria;
  final ProveedorExterno google, microsoft;

  /// Qué pedir en el campo de usuario según lo encendido.
  String get etiquetaUsuario => claveCorreo && !claveDocumento
      ? 'Correo'
      : claveDocumento && !claveCorreo
          ? 'Documento o usuario'
          : 'Correo o documento';

  factory MetodosAcceso.desdeJson(Map<String, dynamic> j) => MetodosAcceso(
        clave: j['password'] != false,
        claveCorreo: j['password_correo'] != false,
        claveDocumento: j['password_documento'] != false,
        codigoCorreo: j['codigo'] == true,
        celular: j['celular'] == true,
        qr: j['qr'] == true,
        qrAprobar: j['qr_aprobar'] == true,
        biometria: j['biometria'] == true,
        google: ProveedorExterno.desdeJson(j['google']),
        microsoft: ProveedorExterno.desdeJson(j['microsoft']),
      );
}

/// La lógica de entrar, sin pantalla. La pantalla por defecto del motor la usa, y una app con su propio diseño (IQ) también.
/// Todo método que da token termina en [Sesion.abrir]: si el servidor pide segundo factor, lanza [SegundoFactorRequerido].
class ControladorAcceso {
  ControladorAcceso(this.sesion);

  final Sesion sesion;

  ClienteApi get _api => sesion.cliente;
  String get dispositivo => 'App ${_api.config.appId} (${_api.config.canal.name})';

  Future<Map<String, dynamic>> _post(String ruta, Map<String, dynamic> cuerpo) async => ((await _api.post(ruta, cuerpo: cuerpo)) as Map).cast<String, dynamic>();

  /// Qué métodos mostrar. Sin red, solo contraseña.
  Future<MetodosAcceso> metodos() async {
    try {
      return MetodosAcceso.desdeJson(((await _api.get('/auth/metodos')) as Map).cast<String, dynamic>());
    } catch (_) {
      return MetodosAcceso.porDefecto;
    }
  }

  // ── Contraseña ──
  Future<void> entrar(String login, String password) async =>
      sesion.abrir(await _post('/auth/login', {'login': login.trim(), 'password': password, 'dispositivo': dispositivo}));

  // ── Código al correo ──
  /// Pide el código de 6 dígitos (el servidor responde igual exista o no el usuario). Devuelve los minutos que dura.
  Future<int> pedirCodigoCorreo(String login) async => ((await _post('/auth/codigo', {'login': login.trim()}))['minutos'] as num?)?.toInt() ?? 10;

  Future<void> entrarConCodigo(String login, String codigo) async =>
      sesion.abrir(await _post('/auth/codigo/verificar', {'login': login.trim(), 'codigo': codigo.trim(), 'dispositivo': dispositivo}));

  // ── Segundo factor ──
  /// Envía el código del segundo factor (`tipo`: `sms` | `correo`). Devuelve a dónde se envió (enmascarado).
  Future<String> enviarSegundoFactor(String desafio, String tipo) async => '${(await _post('/auth/segundo-factor/enviar', {'desafio': desafio, 'tipo': tipo}))['destino'] ?? ''}';

  /// `tipo`: `app` | `sms` | `correo` | `respaldo`.
  Future<void> verificarSegundoFactor(String desafio, String tipo, String codigo) async =>
      sesion.abrir(await _post('/auth/segundo-factor/verificar', {'desafio': desafio, 'tipo': tipo, 'codigo': codigo.trim()}));
}
