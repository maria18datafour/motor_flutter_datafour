# Cambios

## 0.4.0
- `PantallaAcceso` con diseño nuevo: portada arriba (`MarcaApp.cabecera`, o un degradado del color de la app con logo y nombre),
  tarjeta redondeada con campos tipo píldora y botón «Entrar» oscuro; las otras formas de entrar encendidas (código, celular, huella,
  Google, Microsoft) van como círculos bajo «o». La API no cambia.

## 0.3.0
- `ClienteApi.firmado`: un `http.Client` que pone cabeceras y firma; los clientes de negocio de cada app lo usan sin reescribirse.
- `Sesion.adoptar(token)`: sesión de antes del motor (sin secreto), para no sacar a nadie al actualizar.
- `Biometria.dispositivo()`.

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
