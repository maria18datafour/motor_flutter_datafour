# Cambios

## 0.2.0
- Acceso: celular y código, Google y Microsoft (`entrarConProveedor`), huella o rostro (entrar, activar, quitar; se olvida si entra otra
  persona), autorizar otro equipo con su QR y «Aprobar en la app».
- `PerfilSeguridad`: sesiones, contraseña, vincular/desvincular proveedores, huellas, equipos y verificar contacto.
- Pantalla por defecto `PantallaAcceso` (solo muestra lo encendido en el servidor) y diálogos: `pedirSegundoFactor`, `ofrecerHuella`,
  `autorizarEquipo`, `revisarAprobaciones`, `PantallaEscanearQr`.
- `MotorConfig.redirectMicrosoft`. App de ejemplo en `example/`.

## 0.1.0
- Config de la instancia (`MotorConfig`), cliente HTTP con firma HMAC (`ClienteApi`), errores (`ApiError`), sesión en almacén seguro (`Sesion`).
- Acceso: métodos por canal, contraseña, código al correo y segundo factor (`ControladorAcceso`).
