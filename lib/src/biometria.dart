import 'package:local_auth/local_auth.dart';

import 'almacen.dart';

/// Huella o rostro en este equipo. La biometría NUNCA sale del equipo: el sistema la comprueba y, solo si pasa, se lee la llave que el
/// servidor dio al activarla (almacén seguro) y se envía para entrar. El servidor cambia la llave en cada uso y puede revocarla.
///
/// La app Android debe usar `FlutterFragmentActivity` en su `MainActivity` y declarar el permiso `USE_BIOMETRIC`.
class Biometria {
  Biometria([this.almacen = const AlmacenSeguro()]);

  static const _dispositivo = 'motor_bio_dispositivo', _llave = 'motor_bio_llave', _usuario = 'motor_bio_usuario';
  final AlmacenSecreto almacen;
  final LocalAuthentication _auth = LocalAuthentication();

  /// ¿El equipo tiene huella o rostro registrados y la app puede usarlos?
  Future<bool> disponible() async {
    try {
      return await _auth.isDeviceSupported() && await _auth.canCheckBiometrics && (await _auth.getAvailableBiometrics()).isNotEmpty;
    } catch (_) {
      return false;
    }
  }

  /// Pide la huella o el rostro. Falso si se cancela o falla.
  Future<bool> comprobar(String motivo) async {
    try {
      return await _auth.authenticate(localizedReason: motivo, biometricOnly: true);
    } catch (_) {
      return false;
    }
  }

  Future<bool> activa() async => (await leer()) != null;

  Future<({String dispositivo, String llave})?> leer() async {
    final d = await almacen.leer(_dispositivo), l = await almacen.leer(_llave);
    return d == null || l == null ? null : (dispositivo: d, llave: l);
  }

  /// El id de este equipo en el servidor (para marcar «este equipo» en la lista de huellas del perfil).
  Future<String?> dispositivo() => almacen.leer(_dispositivo);

  /// De quién es la huella activada (id del usuario), para no dejar entrar a otra persona con ella.
  Future<String?> usuario() => almacen.leer(_usuario);

  Future<void> guardar(String dispositivo, String llave, int usuarioId) async {
    await almacen.escribir(_dispositivo, dispositivo);
    await almacen.escribir(_llave, llave);
    await almacen.escribir(_usuario, '$usuarioId');
  }

  Future<void> cambiarLlave(String llave) => almacen.escribir(_llave, llave);

  Future<void> borrar() async {
    for (final c in [_dispositivo, _llave, _usuario]) {
      await almacen.borrar(c);
    }
  }
}
