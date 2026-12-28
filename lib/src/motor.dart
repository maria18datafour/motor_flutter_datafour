import 'package:http/http.dart' as http;

import 'acceso.dart';
import 'almacen.dart';
import 'biometria.dart';
import 'cliente.dart';
import 'config.dart';
import 'perfil_seguridad.dart';
import 'sesion.dart';
import 'social.dart';

/// Arma las piezas en una línea: `final motor = Motor(MotorConfig.entorno(appId: 'hatogan', version: '1.2.0'));`
/// Luego `await motor.sesion.restaurar()` al abrir la app, y `motor.cliente` para las peticiones del negocio.
/// [pasos] son los de la app después de entrar; antes corre uno del motor: olvidar la huella si entró otra persona.
class Motor {
  Motor(MotorConfig config,
      {List<PasoTrasEntrar> pasos = const [], AlmacenSecreto almacen = const AlmacenSeguro(), http.Client? cliente, Biometria? biometria, Social? social})
      : cliente = ClienteApi(config, cliente: cliente) {
    sesion = Sesion(this.cliente, almacen: almacen, pasos: [(_) => acceso.cuidarHuella(), ...pasos]);
    acceso = ControladorAcceso(sesion, biometria: biometria, social: social);
    perfil = PerfilSeguridad(this.cliente, acceso);
  }

  final ClienteApi cliente;
  late final Sesion sesion;
  late final ControladorAcceso acceso;
  late final PerfilSeguridad perfil;

  MotorConfig get config => cliente.config;
}
