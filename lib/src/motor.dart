import 'package:http/http.dart' as http;

import 'acceso.dart';
import 'almacen.dart';
import 'cliente.dart';
import 'config.dart';
import 'sesion.dart';

/// Arma las piezas en una línea: `final motor = Motor(MotorConfig.entorno(appId: 'hatogan', version: '1.2.0'));`
/// Luego `await motor.sesion.restaurar()` al abrir la app, y `motor.cliente` para las peticiones del negocio.
class Motor {
  Motor(MotorConfig config, {List<PasoTrasEntrar>? pasos, AlmacenSecreto almacen = const AlmacenSeguro(), http.Client? cliente})
      : cliente = ClienteApi(config, cliente: cliente) {
    sesion = Sesion(this.cliente, almacen: almacen, pasos: pasos);
    acceso = ControladorAcceso(sesion);
  }

  final ClienteApi cliente;
  late final Sesion sesion;
  late final ControladorAcceso acceso;

  MotorConfig get config => cliente.config;
}
