import 'biometria.dart';
import 'cliente.dart';
import 'errores.dart';
import 'firma.dart' show nuevoIdInstalacion;
import 'sesion.dart';
import 'social.dart';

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

/// Lo que la app muestra antes de aprobar un QR de otro equipo: desde dónde piden entrar.
class SolicitudQr {
  const SolicitudQr(this.canal, this.agente, this.ip, this.segundos);
  final String canal, agente, ip;
  final int segundos;
}

/// «Aprobar en la app» (segundo factor de la web): la persona elige entre [opciones] el número que ve en la otra pantalla.
class SolicitudAprobacion {
  const SolicitudAprobacion(this.id, this.proposito, this.opciones, this.agente, this.ip, this.segundos);
  final int id, segundos;

  /// `entrar` (ingreso a la web) o `activar` (activar «Aprobar en la app» en el perfil).
  final String proposito, agente, ip;
  final List<int> opciones;

  factory SolicitudAprobacion.desdeJson(Map j) => SolicitudAprobacion((j['id'] as num).toInt(), '${j['proposito'] ?? ''}',
      ((j['opciones'] as List?) ?? const []).map((e) => (e as num).toInt()).toList(), '${j['agente'] ?? ''}', '${j['ip'] ?? ''}',
      (j['segundos_restantes'] as num?)?.toInt() ?? 0);
}

/// La lógica de entrar, sin pantalla. La pantalla por defecto del motor la usa, y una app con su propio diseño (IQ) también.
/// Todo método que da token termina en [Sesion.abrir]: si el servidor pide segundo factor, lanza [SegundoFactorRequerido].
class ControladorAcceso {
  ControladorAcceso(this.sesion, {Biometria? biometria, Social? social})
      : biometria = biometria ?? Biometria(sesion.almacen),
        social = social ?? SocialReal();

  final Sesion sesion;
  final Biometria biometria;
  final Social social;

  /// Lo último que respondió [metodos] (para Google/Microsoft hace falta el client_id).
  MetodosAcceso ultimos = MetodosAcceso.porDefecto;

  ClienteApi get _api => sesion.cliente;
  String get dispositivo => 'App ${_api.config.appId} (${_api.config.canal.name})';

  Future<Map<String, dynamic>> _post(String ruta, Map<String, dynamic> cuerpo) async => ((await _api.post(ruta, cuerpo: cuerpo)) as Map).cast<String, dynamic>();

  /// Qué métodos mostrar. Sin red, solo contraseña.
  Future<MetodosAcceso> metodos() async {
    try {
      return ultimos = MetodosAcceso.desdeJson(((await _api.get('/auth/metodos')) as Map).cast<String, dynamic>());
    } catch (_) {
      return ultimos = MetodosAcceso.porDefecto;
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

  // ── Celular y código ──
  /// Pide el código por SMS (o WhatsApp). Responde igual aunque el celular no esté confirmado. Devuelve los minutos que dura.
  Future<int> pedirCodigoCelular(String celular) async => ((await _post('/auth/celular', {'celular': celular.trim()}))['minutos'] as num?)?.toInt() ?? 10;

  Future<void> entrarConCelular(String celular, String codigo) async =>
      sesion.abrir(await _post('/auth/celular/verificar', {'celular': celular.trim(), 'codigo': codigo.trim(), 'dispositivo': dispositivo}));

  // ── Google y Microsoft ──
  /// Abre Google o Microsoft (`proveedor`: `google` | `microsoft`) y entra con el `id_token`. Falso si la persona canceló.
  Future<bool> entrarConProveedor(String proveedor) async {
    final idToken = await idTokenDe(proveedor);
    if (idToken == null) return false;
    await sesion.abrir(await _post('/auth/social', {'proveedor': proveedor, 'id_token': idToken, 'dispositivo': dispositivo}));
    return true;
  }

  /// Solo el `id_token` del proveedor (también sirve para vincularlo desde el perfil). Null si canceló.
  Future<String?> idTokenDe(String proveedor) async {
    if (proveedor == 'google') {
      final p = ultimos.google;
      if (!p.usable) throw ApiError('El ingreso con Google no está configurado.', codigo: 'metodo_desactivado', estado: 403);
      return social.idTokenDeGoogle(clientId: p.clientId!);
    }
    final p = ultimos.microsoft;
    final redirect = _api.config.redirectMicrosoft;
    if (!p.usable || (p.tenant ?? '').isEmpty || redirect.isEmpty) {
      throw ApiError('El ingreso con Microsoft no está configurado.', codigo: 'metodo_desactivado', estado: 403);
    }
    return social.idTokenDeMicrosoft(clientId: p.clientId!, tenant: p.tenant!, redirect: redirect);
  }

  // ── Huella o rostro ──
  /// ¿Mostrar «Entrar con huella»? Método encendido y este equipo la tiene activada.
  Future<bool> huellaLista() async => ultimos.biometria && await biometria.activa();

  /// Entra con la huella: el sistema la comprueba, se envía la llave guardada y se guarda la nueva. Falso si no se confirmó.
  Future<bool> entrarConHuella({String motivo = 'Confirma que eres tú para entrar'}) async {
    final guardada = await biometria.leer();
    if (guardada == null) throw ApiError('Este equipo no tiene la huella activada.', codigo: 'biometria_invalida', estado: 401);
    if (!await biometria.comprobar(motivo)) return false;
    final Map<String, dynamic> r;
    try {
      r = await _post('/auth/biometria', {'dispositivo': guardada.dispositivo, 'llave': guardada.llave, 'nombre': dispositivo});
    } on ApiError catch (e) {
      if (e.codigo == 'biometria_invalida') await biometria.borrar(); // revocada o vencida en el servidor
      rethrow;
    }
    if (r['llave'] is String) await biometria.cambiarLlave(r['llave'] as String);
    await sesion.abrir(r);
    return true;
  }

  /// Con la sesión abierta: activa la huella en este equipo. Falso si no se confirmó.
  Future<bool> activarHuella({required String nombreEquipo, String plataforma = 'android', String motivo = 'Confirma tu huella o rostro para activarla'}) async {
    if (!await biometria.comprobar(motivo)) return false;
    final r = await _post('/auth/biometria/activar', {'nombre': nombreEquipo, 'plataforma': plataforma});
    await biometria.guardar('${r['dispositivo']}', '${r['llave']}', sesion.usuario?.id ?? 0);
    return true;
  }

  Future<void> quitarHuella() async {
    final d = (await biometria.leer())?.dispositivo;
    try {
      if (d != null) await _api.delete('/auth/biometria', cuerpo: {'dispositivo': d});
    } finally {
      await biometria.borrar(); // sin señal: se olvida igual en el equipo
    }
  }

  /// La huella activada es de otra persona: se olvida. La [Motor] lo corre después de cada ingreso.
  Future<void> cuidarHuella() async {
    final de = await biometria.usuario();
    if (de != null && sesion.usuario != null && de != '${sesion.usuario!.id}') await biometria.borrar();
  }

  // ── Segundo factor ──
  /// Envía el código del segundo factor (`tipo`: `sms` | `correo`). Devuelve a dónde se envió (enmascarado).
  Future<String> enviarSegundoFactor(String desafio, String tipo) async => '${(await _post('/auth/segundo-factor/enviar', {'desafio': desafio, 'tipo': tipo}))['destino'] ?? ''}';

  /// `tipo`: `app` | `sms` | `correo` | `respaldo`.
  Future<void> verificarSegundoFactor(String desafio, String tipo, String codigo) async =>
      sesion.abrir(await _post('/auth/segundo-factor/verificar', {'desafio': desafio, 'tipo': tipo, 'codigo': codigo.trim()}));

  // ── Autorizar otro equipo con su QR (con la sesión abierta) ──
  /// ¿El texto escaneado es un QR de ingreso de ESTA instancia (`datafour-qr:1:<dominio>:<token>`)? Evita aprobar el de otro servidor.
  bool qrEsDeEstaInstancia(String texto) {
    const prefijo = 'datafour-qr:1:';
    if (!texto.startsWith(prefijo)) return false;
    final resto = texto.substring(prefijo.length);
    final i = resto.lastIndexOf(':');
    if (i <= 0) return false;
    final c = _api.config;
    final esperado = (c.dominio.trim().isNotEmpty ? c.dominio.trim() : (Uri.tryParse(c.url)?.host ?? '')).toLowerCase();
    return resto.substring(0, i).toLowerCase() == esperado;
  }

  Future<SolicitudQr> consultarQr(String texto) async {
    final j = await _post('/auth/qr/consultar', {'texto': texto});
    return SolicitudQr('${j['canal']}', '${j['agente'] ?? ''}', '${j['ip'] ?? ''}', (j['segundos_restantes'] as num?)?.toInt() ?? 0);
  }

  Future<void> responderQr(String texto, bool aprobar) => _post('/auth/qr/responder', {'texto': texto, 'aprobar': aprobar, 'dispositivo': dispositivo});

  // ── «Aprobar en la app» ──
  Future<List<SolicitudAprobacion>> aprobacionesPendientes() async {
    final j = (await _api.get('/auth/aprobaciones')) as Map;
    return ((j['data'] as List?) ?? const []).whereType<Map>().map(SolicitudAprobacion.desdeJson).toList();
  }

  Future<void> responderAprobacion(int id, bool aprobar, {int? numero}) async => _post('/auth/aprobaciones/$id',
      {'aprobar': aprobar, 'numero': numero, 'dispositivo': dispositivo, 'instalacion': await idInstalacion()});

  /// Id de esta instalación: se crea una vez y se conserva aunque se cierre sesión. «Aprobar en la app» queda atado a él.
  Future<String> idInstalacion() async {
    var id = await sesion.almacen.leer('motor_instalacion');
    if (id == null || id.length < 32) {
      id = nuevoIdInstalacion();
      await sesion.almacen.escribir('motor_instalacion', id);
    }
    return id;
  }
}
