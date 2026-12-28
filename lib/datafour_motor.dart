/// Motor común de las apps de DataFour: acceso configurable desde el servidor, sesión y peticiones firmadas.
/// No trae nada de negocio: cada app arma lo suyo encima. Plan: `.specs/motor-flutter-datafour.md` en DataFour.
library;

export 'src/acceso.dart';
export 'src/almacen.dart';
export 'src/biometria.dart';
export 'src/cliente.dart';
export 'src/config.dart';
export 'src/errores.dart';
export 'src/firma.dart' show firmar, rutaYConsultaDe;
export 'src/motor.dart';
export 'src/perfil_seguridad.dart';
export 'src/sesion.dart';
export 'src/social.dart';
export 'src/ui/dialogos.dart';
export 'src/ui/pantalla_acceso.dart';
