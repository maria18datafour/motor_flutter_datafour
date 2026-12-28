import 'dart:convert';

import 'package:flutter/foundation.dart';

import 'almacen.dart';
import 'cliente.dart';

/// Quién entró (lo que el servidor devuelve en `usuario` al entrar y en `GET /me`).
class Usuario {
  const Usuario(this.datos);
  final Map<String, dynamic> datos;

  int get id => (datos['id'] as num?)?.toInt() ?? 0;
  String get nombre => '${datos['nombre'] ?? ''}';
  String get correo => '${datos['correo'] ?? ''}';
  String get documento => '${datos['documento'] ?? ''}';
  bool get esAdmin => datos['es_admin'] == true;

  /// `sistema` (personal) o `cliente`.
  String get tipo => '${datos['tipo'] ?? 'sistema'}';
}

/// El servidor pide un segundo factor antes de dar el token. Se completa con [ControladorAcceso.verificarSegundoFactor].
class SegundoFactorRequerido implements Exception {
  const SegundoFactorRequerido(this.desafio, this.metodos, this.detalle, {this.minutos = 10});
  final String desafio;

  /// `app`, `sms`, `correo`, `respaldo`.
  final List<String> metodos;

  /// Texto por método para mostrar (p. ej. el celular enmascarado).
  final Map<String, String> detalle;
  final int minutos;

  static SegundoFactorRequerido? desde(Map<String, dynamic> j) {
    final s = j['segundo_factor'];
    if (s is! Map) return null;
    return SegundoFactorRequerido('${s['desafio']}', ((s['metodos'] as List?) ?? const []).map((e) => '$e').toList(),
        ((s['detalle'] as Map?) ?? const {}).map((k, v) => MapEntry('$k', '$v')),
        minutos: (s['minutos'] as num?)?.toInt() ?? 10);
  }

  @override
  String toString() => 'Falta el segundo factor.';
}

/// Lo que la app hace después de entrar y antes de abrir su inicio (HatoGan: términos y cuenta; IQ: ver si es recurso o administrador).
/// Si lanza al entrar, la sesión no se abre y el error llega a la pantalla. Al restaurar, sus errores se ignoran (la app decide).
typedef PasoTrasEntrar = Future<void> Function(Sesion sesion);

/// La sesión: token y secreto de firma en el almacén seguro, el usuario y los pasos de la app.
class Sesion extends ChangeNotifier {
  Sesion(this.cliente, {this.almacen = const AlmacenSeguro(), List<PasoTrasEntrar>? pasos}) : pasos = pasos ?? [] {
    cliente.alSesionVencida = () => cerrarLocal();
  }

  static const _claveToken = 'motor_token', _claveSecreto = 'motor_secreto', _claveUsuario = 'motor_usuario';

  final ClienteApi cliente;
  final AlmacenSecreto almacen;
  final List<PasoTrasEntrar> pasos;

  bool iniciando = true;
  Usuario? usuario;

  /// La última respuesta completa de entrar (usuario, roles, menú, cuentas…). Solo en memoria.
  Map<String, dynamic> respuesta = const {};

  bool get autenticada => cliente.token != null;

  /// Al abrir la app: usa la sesión guardada. Si venció, la primera llamada con 401 vuelve al login.
  Future<void> restaurar() async {
    try {
      cliente.token = await almacen.leer(_claveToken);
      cliente.secreto = await almacen.leer(_claveSecreto);
      final u = await almacen.leer(_claveUsuario);
      usuario = u == null ? null : Usuario((jsonDecode(u) as Map).cast<String, dynamic>());
    } catch (_) {
      cliente.token = null;
      cliente.secreto = null;
    }
    if (autenticada) {
      for (final paso in pasos) {
        try {
          await paso(this);
        } catch (_) {/* sin señal o sin permiso: la app lo resuelve en su inicio */}
      }
    }
    iniciando = false;
    notifyListeners();
  }

  /// Lo que sigue a cualquier forma de entrar: guarda token, secreto y usuario y corre los pasos. Lanza [SegundoFactorRequerido] si falta.
  Future<void> abrir(Map<String, dynamic> r) async {
    final sf = SegundoFactorRequerido.desde(r);
    if (sf != null) throw sf;

    cliente.token = r['token'] as String;
    cliente.secreto = r['secreto_firma'] as String?;
    usuario = Usuario(((r['usuario'] as Map?) ?? const {}).cast<String, dynamic>());
    respuesta = r;
    try {
      for (final paso in pasos) {
        await paso(this);
      }
    } catch (_) {
      cliente.token = null; // sin permiso o sin señal: no se queda a medias
      cliente.secreto = null;
      usuario = null;
      respuesta = const {};
      rethrow;
    }
    await almacen.escribir(_claveToken, cliente.token!);
    if (cliente.secreto != null) await almacen.escribir(_claveSecreto, cliente.secreto!);
    await almacen.escribir(_claveUsuario, jsonEncode(usuario!.datos));
    notifyListeners();
  }

  /// Una sesión de antes del motor (la app la tenía guardada a su modo): se adopta sin secreto de firma, para no sacar a nadie al
  /// actualizar la app. Cuando el servidor exija la firma, esa sesión recibe 401 y la persona vuelve a entrar.
  Future<void> adoptar(String token, {Map<String, dynamic> usuario = const {}}) async {
    cliente.token = token;
    cliente.secreto = null;
    this.usuario = Usuario(usuario);
    await almacen.escribir(_claveToken, token);
    await almacen.escribir(_claveUsuario, jsonEncode(usuario));
    notifyListeners();
  }

  /// Cierra la sesión en el servidor (revoca el token) y en el equipo. Sin señal, el equipo la cierra igual.
  Future<void> salir() async {
    try {
      await cliente.post('/auth/logout');
    } catch (_) {}
    await cerrarLocal();
  }

  /// Solo en el equipo (token vencido o revocado desde otro lado).
  Future<void> cerrarLocal() async {
    cliente.token = null;
    cliente.secreto = null;
    usuario = null;
    respuesta = const {};
    for (final c in [_claveToken, _claveSecreto, _claveUsuario]) {
      await almacen.borrar(c);
    }
    notifyListeners();
  }
}
