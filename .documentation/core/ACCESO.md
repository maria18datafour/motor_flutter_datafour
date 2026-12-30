# Acceso: formas de entrar

`ControladorAcceso` (`lib/src/acceso.dart`) tiene toda la lógica de entrar, **sin pantalla**. La usan la pantalla por defecto del motor y
cualquier app con su propio diseño. Se llega a él con `motor.acceso`.

Todo método que da token termina en `Sesion.abrir` (ver [SESION.md](SESION.md)): guarda token y secreto y corre los pasos de la app. Si el
servidor pide segundo factor, lanza `SegundoFactorRequerido`.

## Qué formas se muestran: las decide el servidor

En la web: **Configuración › Seguridad › Métodos de acceso**, por canal (Web, Móvil, Escritorio). La app manda su canal en `X-Canal`
(`MotorConfig.canal`: `movil` por omisión, o `escritorio`) y pide `GET /auth/metodos`:

| Campo del servidor | En `MetodosAcceso` | Si no viene |
|---|---|---|
| `password` | `clave` | encendido |
| `password_correo` / `password_documento` | `claveCorreo` / `claveDocumento` (y `etiquetaUsuario`: «Correo», «Documento o usuario» o «Correo o documento») | encendidos |
| `codigo` | `codigoCorreo` | apagado |
| `celular` | `celular` | apagado |
| `qr` / `qr_aprobar` | `qr` / `qrAprobar` | apagados |
| `biometria` | `biometria` | apagado |
| `google`, `microsoft` | `ProveedorExterno` (`activo`, `client_id`, `tenant`) | apagados |

**Sin red** `metodos()` devuelve `MetodosAcceso.porDefecto`: solo usuario y contraseña. Lo último recibido queda en `acceso.ultimos`.

## Métodos

| Para | Método | Servidor (`/api/v1`) |
|---|---|---|
| Ver qué mostrar | `metodos()` | `GET /auth/metodos` |
| Contraseña | `entrar(login, password)` | `POST /auth/login` |
| Código al correo | `pedirCodigoCorreo(login)` → minutos · `entrarConCodigo(login, codigo)` | `POST /auth/codigo` · `/auth/codigo/verificar` |
| Celular (SMS o WhatsApp) | `pedirCodigoCelular(celular)` → minutos · `entrarConCelular(celular, codigo)` | `POST /auth/celular` · `/auth/celular/verificar` |
| Google o Microsoft | `entrarConProveedor('google' \| 'microsoft')` → falso si canceló | `POST /auth/social` |
| Solo el `id_token` (p. ej. vincular) | `idTokenDe(proveedor)` | — |
| Huella o rostro | `huellaLista()` · `entrarConHuella()` · `activarHuella(nombreEquipo:)` · `quitarHuella()` | `POST /auth/biometria` · `/auth/biometria/activar` · `DELETE /auth/biometria` |
| Segundo factor | `enviarSegundoFactor(desafio, 'sms' \| 'correo')` → destino · `verificarSegundoFactor(desafio, tipo, codigo)` | `POST /auth/segundo-factor/enviar` · `/verificar` |
| Autorizar otro equipo con su QR | `qrEsDeEstaInstancia(texto)` · `consultarQr(texto)` · `responderQr(texto, aprobar)` | `POST /auth/qr/consultar` · `/auth/qr/responder` |
| «Aprobar en la app» | `aprobacionesPendientes()` · `responderAprobacion(id, aprobar, numero:)` | `GET /auth/aprobaciones` · `POST /auth/aprobaciones/{id}` |

Pedir un código responde igual exista o no el usuario (no revela quién está registrado). Cada ingreso manda `dispositivo`:
`App <appId> (<canal>)`, que es el nombre que la persona ve en «Mis sesiones».

## Segundo factor

1. Un método de entrar lanza `SegundoFactorRequerido(desafio, metodos, detalle, minutos)`. `metodos`: `app` (autenticadora), `sms`,
   `correo`, `respaldo`. `detalle` trae el texto a mostrar por método (p. ej. el celular enmascarado).
2. Para `sms` o `correo`, `enviarSegundoFactor` manda el código.
3. `verificarSegundoFactor` abre la sesión.

El diálogo `pedirSegundoFactor(context, motor.acceso, sf)` hace los tres pasos y devuelve si quedó adentro.

## Huella o rostro

La biometría **nunca sale del equipo**. Al activarla, el servidor da una llave que queda en el almacén seguro. Para entrar, el sistema
comprueba la huella y solo entonces se lee la llave y se envía. **El servidor cambia la llave en cada uso** y puede revocarla desde la web.

- `huellaLista()`: el método está encendido y este equipo la tiene activada → mostrar «Entrar con huella».
- Si el servidor responde `biometria_invalida` (revocada o vencida), el motor la borra del equipo.
- **Otra persona entra en el mismo celular:** el primer paso de cada ingreso (`cuidarHuella`) borra la huella de la anterior.
- Android: `MainActivity` con `FlutterFragmentActivity` y permiso `USE_BIOMETRIC`.

## Autorizar otro equipo con QR

La web o el escritorio muestran un QR `datafour-qr:1:<dominio>:<token>`. Con la sesión abierta en el celular:

1. `qrEsDeEstaInstancia(texto)`: el dominio del QR es el de esta app (evita aprobar el QR de otro servidor).
2. `consultarQr`: desde dónde piden entrar (canal, navegador, IP, segundos que quedan).
3. `responderQr(texto, aprobar)`.

El diálogo `autorizarEquipo(context, motor)` abre la cámara (`PantallaEscanearQr`, permiso `CAMERA`) y hace los tres pasos.

## «Aprobar en la app»

Segundo factor de la **web**: la web muestra un número y el celular elige el mismo entre varias opciones (uno equivocado rechaza). Va
atado al **id de esta instalación** (`idInstalacion()`: 64 caracteres, se crea una vez y no se borra al cerrar sesión).
`revisarAprobaciones(context, motor)` pregunta y responde; la app lo llama cada pocos segundos con sesión y al volver a primer plano. Sin red
no hace nada.

## Google y Microsoft

El servidor **valida** el `id_token` (firma, emisor, audiencia); la app solo lo entrega. Los `client_id` los registra la empresa y llegan en
`GET /auth/metodos`.

| | Necesita |
|---|---|
| Google | `client_id` del servidor |
| Microsoft | `client_id` y `tenant` del servidor (no `common`) + `MotorConfig.redirectMicrosoft` + el mismo esquema en `appAuthRedirectScheme` y en Azure |

Sin eso, `idTokenDe` lanza `ApiError(codigo: 'metodo_desactivado')`.

## Pantalla por defecto y diálogos (`lib/src/ui/`)

| Pieza | Qué hace |
|---|---|
| `PantallaAcceso(motor:, marca:, aviso:, alOlvido:, alEntrar:)` | Portada arriba y tarjeta redondeada con el formulario. Muestra **solo** lo encendido en el servidor (las otras formas de entrar, como círculos bajo «o») y resuelve el segundo factor. No navega: la app escucha `motor.sesion` |
| `MarcaApp(nombre:, subtitulo:, logo:, cabecera:)` | Lo que cambia entre apps (ver abajo). Los colores salen del `Theme` de la app |
| `pedirSegundoFactor(context, acceso, sf)` | Diálogo de verificación en dos pasos |
| `ofrecerHuella(context, motor, nombreEquipo:)` | Tras entrar, ofrece activar la huella una vez; si dice que no, no vuelve a preguntar en ese equipo |
| `autorizarEquipo(context, motor)` | Cámara + aprobar el QR de otro equipo |
| `revisarAprobaciones(context, motor)` | «Aprobar en la app» |
| `PantallaEscanearQr` | Solo la cámara: devuelve el texto leído |
| `textoDeError(e)` | Texto apto para la persona a partir de cualquier error |

`aviso` muestra un mensaje arriba del formulario (sesión vencida, app desactualizada). `alOlvido` muestra «¿Olvidaste tu contraseña?».
`alEntrar` corre tras entrar con un método que no es la huella (p. ej. para `ofrecerHuella`).

Diseño de `PantallaAcceso` (desde v0.4.0):

| Parte | De dónde sale |
|---|---|
| Portada (~40 % de la pantalla, detrás de la barra de estado con iconos blancos) | `cabecera` de la app: `Image.asset('assets/portada.png', fit: BoxFit.cover)`. Sin ella: degradado del color primario con `logo` (en un círculo blanco) y `nombre` |
| «Iniciar sesión» y el texto de abajo | `subtitulo`; vacío: «Hola. Ingresa a tu cuenta de `nombre`.» |
| Campos | Píldoras rellenas (`surfaceContainerHigh`), borde del color primario al escribir |
| Botón «Entrar» | Píldora oscura (`inverseSurface`: negro en tema claro) |
| Círculos bajo «o» | Contraseña, Código, Celular, Huella, Google, Microsoft: solo los encendidos y distintos del modo actual. Los logos de Google y Microsoft van dibujados (sin imágenes) |

No hay botón de registrarse: ni el motor ni la API tienen registro (las cuentas las crea la empresa).

## Modo sin pantalla

Para una app con su propio diseño:

```dart
try {
  await motor.acceso.entrar(usuario, clave);
} on SegundoFactorRequerido catch (sf) {
  if (!await pedirSegundoFactor(context, motor.acceso, sf)) return; // o un diálogo propio
} on ApiError catch (e) {
  mostrar(e.esInformacion ? e.mensaje : 'Error: ${e.mensaje}');    // las reglas del negocio se informan, no son «Error»
}
```

## Perfil de seguridad

`motor.perfil` (`lib/src/perfil_seguridad.dart`) devuelve el JSON del servidor tal cual (`/api/v1/perfil/*`); cada app lo pinta a su modo.

| Método | Qué hace |
|---|---|
| `ver()` | Datos, contacto verificado, métodos vinculados, huellas y equipos |
| `sesiones()` · `cerrarSesion(id)` → ¿era esta? · `cerrarOtras()` → cuántas | Sesiones abiertas (app `t:…`, web `w:…`) |
| `cambiarContrasena(actual, nueva, repetida)` | La sesión de la app sigue abierta |
| `vincular(proveedor)` · `desvincular(proveedor)` | Google o Microsoft (`ultimo_metodo` si es con lo único que puede entrar) |
| `revocarHuella(uuid)` · `olvidarEquipo(id)` | Quitar huellas o equipos de confianza |
| `pedirCodigoContacto('correo' \| 'celular')` · `confirmarContacto(contacto, codigo)` | Verificar el correo o el celular |
