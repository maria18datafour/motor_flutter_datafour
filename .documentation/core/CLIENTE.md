# Cliente HTTP y configuración

`ClienteApi` (`lib/src/cliente.dart`) es el **único** cliente HTTP de la app. Se llega a él con `motor.cliente`. Se arma con un
`MotorConfig` (`lib/src/config.dart`).

## MotorConfig

| Campo | Qué | Por omisión |
|---|---|---|
| `appId` | Nombre corto de la app (`hatogan`, `iq`). Viaja en `X-App` | obligatorio |
| `url` | Dirección de la API, sin `/api` (`https://empresa.datafour.co`) | obligatorio |
| `version` | Versión de la app (`1.2.0`). Viaja en `X-App-Version` | `0.0.0` |
| `dominio` | Dominio de la empresa cuando difiere del host de `url` (emulador). Se manda como `Host` | vacío |
| `tokenApp` | Token de instancia (`X-Instancia-Token`) | vacío |
| `canal` | `Canal.movil` o `Canal.escritorio`. Viaja en `X-Canal`; el servidor aplica los métodos de ese canal | `movil` |
| `redirectMicrosoft` | `co.datafour.<app>.auth://oauth`. Vacío = la app no ofrece Microsoft | vacío |
| `espera` / `esperaArchivos` | Tiempo máximo de una petición / de una subida de archivos | 20 s / 90 s |

`MotorConfig.entorno(appId:, version:)` lee `url`, `dominio` y `tokenApp` de la compilación (`API_URL`, `API_DOMINIO`, `INSTANCIA_TOKEN`).
`configurado` es falso sin `url`: la pantalla de acceso lo dice en vez de intentar entrar.
`uri('/me')` → `https://empresa/api/v1/me`: las rutas se escriben **sin** `/api/v1`.

## Cabeceras que pone en cada petición

| Cabecera | Cuándo |
|---|---|
| `Accept: application/json` | Siempre |
| `Host` | Si `dominio` difiere del host de `url` |
| `X-App`, `X-App-Version`, `X-Canal` | Siempre |
| `X-Instancia-Token` | Si hay `tokenApp` |
| las de `cabecerasExtra` | Las propias de la app (HatoGan: `X-Cuenta`) |
| `Authorization: Bearer …` | Con sesión |
| `Idempotency-Key` | Si se pasa `llave:` |
| `X-Firma-Tiempo`, `X-Firma-Nonce`, `X-Firma` | Con token y secreto (ver [FIRMA.md](FIRMA.md)) |

## Métodos

| Método | Devuelve |
|---|---|
| `get(ruta, consulta:)` · `post/put/patch/delete(ruta, cuerpo:, llave:)` | El JSON (o `{}`). El cuerpo va como JSON |
| `multipart(metodo, ruta, campos:, archivos: [Archivo(campo, ruta)], llave:)` | El JSON. Usa `esperaArchivos` |
| `descargar(ruta, consulta:)` | `StreamedResponse` (no carga el archivo en memoria; espera hasta 4 min) |
| `enviar(request, llave:)` | `http.Response` de una petición armada a mano, con cabeceras y firma |
| `firmado` | Un `http.Client` (ver abajo) |

**`llave:` (`Idempotency-Key`):** para lo que no debe hacerse dos veces (guardar, pagar). Si falla por red, se reintenta con la **misma**
llave y el servidor no lo repite.

## El cliente `firmado`

Un `http.Client` que pone las mismas cabeceras y la firma a todo lo que envía. Sirve para los clientes de negocio que cada app ya tenía
(sincronización, módulos): se les pasa `motor.cliente.firmado` en lugar de `http.Client()` y quedan firmados **sin reescribirlos**.

- **No** interpreta respuestas: cada cliente sigue leyendo sus códigos (no lanza `ApiError` por un 4xx ni cierra la sesión).
- Sin respuesta lanza `ApiError(red: true)`. Espera hasta 5 minutos.

## Errores: `ApiError`

Toda respuesta que no es 2xx lanza `ApiError` (`lib/src/errores.dart`):

| Campo | Qué |
|---|---|
| `mensaje` | Texto para la persona (el del servidor, o uno en español para 429 y 5xx) |
| `codigo` | El de la API: `credenciales_incorrectas`, `metodo_desactivado`, `firma_invalida`, `app_desactualizada`… |
| `estado` | Código HTTP (`0` sin respuesta) |
| `errores` / `de('campo')` | Los 422 por campo. Acepta `errors` (Laravel) y `errores` (algunos módulos) |
| `datos` | El cuerpo completo (p. ej. `version_minima`) |

| Pregunta | Verdadero cuando |
|---|---|
| `red` | No hubo respuesta (sin señal, tiempo agotado). Lo único que se reintenta |
| `esInformacion` | 4xx de una regla del negocio (no 401 ni 426): se muestra como **información**, no como «Error» |
| `sesionVencida` | 401 |
| `appDesactualizada` | 426 |
| `fallaServidor` | 5xx o respuesta rara |

## 401: sesión vencida

Un 401 con sesión llama `alSesionVencida`, que la `Sesion` usa para cerrarse (ver [SESION.md](SESION.md#ciclo)). Excepción:
`firma_vencida` (reloj del celular corrido) solo se informa, sin sacar a la persona.

## Versión mínima (426)

El servidor compara `X-App-Version` con `API_APP_VERSION_MINIMA` (`hatogan:1.2.0,iq:1.0.3`). Si es más vieja responde 426
`app_desactualizada` con `version_minima`, y el motor llama `alAppDesactualizada(versionMinima)`: la app pide actualizar.
Sin `X-App` el servidor no la mira. Subir de versión = cambiar `version` en `MotorConfig` y recompilar.
