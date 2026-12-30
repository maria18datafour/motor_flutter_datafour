# Firma de las peticiones

Cada petición con sesión lleva una firma HMAC hecha con un secreto que solo conocen el celular y el servidor. Así:

- un **token robado** no sirve sin el secreto,
- una **petición copiada** no se puede repetir (cada una lleva un nonce distinto),
- un **cuerpo cambiado** en el camino no pasa.

Código: `lib/src/firma.dart` (cuenta) y `lib/src/cliente.dart` (cuándo se firma). Servidor: `App\Http\Middleware\FirmaApp` en DataFour.

## De dónde sale el secreto

1. Toda forma de entrar (contraseña, código, celular, Google/Microsoft, huella, QR, segundo factor) responde
   `{ token, secreto_firma, usuario, … }`. El secreto son 64 caracteres al azar y llega **una sola vez**.
2. `Sesion.abrir` guarda token y secreto en el almacén seguro (Keystore de Android). Ver [SESION.md](SESION.md).
3. El servidor lo guarda **cifrado** (`APP_KEY`) en `personal_access_tokens.secreto_firma`, uno por token. Cerrar sesión revoca el token y su
   secreto.

Si la base de la empresa no tiene la migración `secreto_firma`, el login responde `secreto_firma: null` y la app entra **sin firmar**.

## Cuándo firma el motor

Solo si hay **token y secreto**. Sin sesión (login, pedir código) no se firma: esas rutas van en el grupo público del servidor.
Lo firma todo lo que sale por `ClienteApi`: `get/post/put/patch/delete`, `multipart`, `descargar`, `enviar` y el cliente `firmado`.

## La cuenta

```
X-Firma = hex( HMAC-SHA256( secreto,
            MÉTODO            ← en mayúsculas: GET, POST…
            \n RUTA?CONSULTA  ← tal cual viaja: /api/v1/me?x=1 (sin dominio)
            \n tiempo         ← segundos Unix, el mismo de X-Firma-Tiempo
            \n nonce          ← el mismo de X-Firma-Nonce
            \n hex(sha256(cuerpo)) ) )
```

| Cabecera | Valor |
|---|---|
| `X-Firma-Tiempo` | Segundos Unix del celular |
| `X-Firma-Nonce` | 24 caracteres al azar `A-Za-z0-9_-` (el servidor acepta de 16 a 64) |
| `X-Firma` | La firma en hexadecimal (minúsculas) |

- **Multipart (archivos):** se firma el cuerpo **vacío** (PHP no expone el cuerpo crudo). Siguen valiendo token, secreto y nonce.
- **Ruta:** la que llega al servidor (`getRequestUri`). Si un proxy cambia la ruta (p. ej. una subcarpeta), la firma no coincide.

## Lo que revisa el servidor

`FirmaApp` va después de `auth:sanctum`, en el grupo `app`. Se gobierna con variables del `.env` de cada servidor:

| Variable | Valores | Por omisión |
|---|---|---|
| `API_FIRMA_MODO` | `apagado` (no mira) · `registrar` (deja pasar y anota en el log) · `exigir` (rechaza) | `apagado` |
| `API_FIRMA_EXIGIR_TLS` | En `exigir`, solo HTTPS | `true` |
| `API_APP_VERSION_MINIMA` | `hatogan:1.2.0,iq:1.0.3` (ver [CLIENTE.md](CLIENTE.md#versión-mínima-426)) | vacío |

Errores (en `exigir`; en `registrar` solo quedan en el log como `Firma de app: <código>`):

| Código | Estado | Qué pasó | Qué hace el motor |
|---|---|---|---|
| `tls_requerido` | 403 | La petición llegó por http | Error normal |
| `firma_requerida` | 401 | El token no tiene secreto (sesión de antes de la firma, o cambió `APP_KEY`) | Cierra la sesión: la persona vuelve a entrar |
| `firma_invalida` | 401 | Faltan cabeceras o la firma no coincide | Cierra la sesión |
| `firma_vencida` | 401 | El reloj del celular difiere más de **300 s** del servidor | **No** cierra la sesión: solo informa (revisar fecha y hora) |
| `firma_repetida` | 401 | El mismo nonce ya llegó (se recuerda **600 s**) | Cierra la sesión |

Encender en un servidor: `registrar` → revisar el log unos días → instalar los APK nuevos → `exigir`. En `exigir`, los APK de antes del
motor dejan de funcionar.

Grupos de rutas del servidor (DataFour, `bootstrap/app.php`):

| Grupo | Lleva | Para |
|---|---|---|
| `app.publica` | token de instancia + versión mínima | entrar, pedir códigos, métodos |
| `app` | lo anterior + `auth:sanctum` + `FirmaApp` | todo lo que va con sesión (núcleo y módulos) |

`php artisan api:auditar` lista las rutas `api/v1/*` que quedaron fuera de esos grupos. Las únicas libres a propósito están en
`acceso_movil.rutas_libres` (`api/v1/ping` y las de Trámite Legal, que traen su propia protección).

## Vectores de prueba

Los mismos en `test/firma_test.dart` (motor) y `tests/Unit/FirmaAppTest.php` (DataFour). **Si cambian en un lado, hay que cambiarlos en el
otro**, o servidor y apps dejan de entenderse.

| Entrada | Firma |
|---|---|
| `firmar('secreto-de-prueba', 'post', '/api/v1/ganaderia/recursos/leche?finca=7', '1767000000', 'abcdefghijklmnop', '{"litros":12.5}')` | `b5e2f02830bed354a1ff73ba5cc4183798f6227f5928e6bbfa5e073deaa692e3` |
| `firmar('secreto-de-prueba', 'GET', '/api/v1/me', '1767000000', 'abcdefghijklmnop', '')` | `2a3d973325f9988411628449a0dcac2a07f860db95bd5384333b96061b959270` |

## Otros clientes que firman igual

- **PWA de Mesa Inteligente** (DataFour, `Modules/MesaInteligente/resources/movil/src/api.js`): misma cuenta con WebCrypto. WebCrypto solo
  existe en HTTPS o `localhost`; sin él la petición sale sin firma.
- **Escritorio de HatoGan** (Python): **todavía no firma**. Con `exigir` queda fuera hasta que firme.
