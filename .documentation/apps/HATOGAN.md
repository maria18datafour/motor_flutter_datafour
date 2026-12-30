# HatoGan

Repo `maria18datafour/hatogan_app`, rama `feature/motor-flutter`. Motor fijado en `v0.3.0` (`pubspec.yaml`).

## Cómo usa el motor

| Tema | En HatoGan |
|---|---|
| Configuración | `MotorConfig(appId: 'hatogan', version: versionApp, url:, dominio:, tokenApp:, redirectMicrosoft:)` armado a mano en `lib/main.dart` |
| Versión (`X-App-Version`) | `versionApp` en `lib/main.dart` (hoy `1.0.0`). Subirla al publicar si el servidor exige una mínima (`hatogan:x.y.z`) |
| Pantalla de acceso | La suya (`pantalla_login.dart`), que llama a `motor.acceso`. Muestra solo lo encendido en el servidor: contraseña, código al correo, celular y código, huella o rostro, Google y Microsoft. Si la contraseña está apagada, abre con la primera forma encendida |
| Segundo factor, QR, «Aprobar en la app» | Diálogos del motor: `pedirSegundoFactor`, `autorizarEquipo`, `revisarAprobaciones` |
| Google y Microsoft | `motor.acceso.entrarConProveedor`. Redirect `com.datafour.hatogan.auth://oauth` (registrarlo en Azure); Google necesita la app Android (paquete + SHA-1) en el mismo proyecto de Google Cloud que el `client_id` |
| Clientes de negocio | `AccesoApi`, `ApiGanaderia` y la sincronización reciben `motor.cliente.firmado`: todo va firmado |
| Cabecera propia | `X-Cuenta` (la cuenta activa) |
| Sesión vencida | Escucha `motor.sesion` y, si se cierra con sesión abierta, vuelve al login |
| Al actualizar desde la versión de antes del motor | `_adoptarDeAntes` toma el token viejo (`Sesion.adoptar`), la huella (`bio_dispositivo`/`bio_llave`) y el id de instalación: nadie tiene que volver a entrar hasta que el servidor exija la firma |
| `appAuthRedirectScheme` | `com.datafour.hatogan.auth` |

## Compilar

Valores: `API_URL` y `API_DOMINIO` (también sirven los nombres de antes, `HATOGAN_URL` y `HATOGAN_DOMINIO`) e `INSTANCIA_TOKEN`.

Con su script (desde la carpeta de la app, PowerShell):

```
.\construir_apk.ps1 -Instancia dev                                        # url y dominio de ..\instancias.json
.\construir_apk.ps1 -Url https://ganaderia.empresa.co [-Dominio ganaderia.empresa.co] [-Firma] [-Depuracion]
.\preparar_piloto.ps1 -Url https://ganaderia.empresa.co [-Firma] [-SinEscritorio]   # APK + ZIP del escritorio
```

- Salida: `build\app\outputs\flutter-apk\app-release.apk`, copiado a `..\instaladores\HatoGan-release-<fecha>.apk` con su SHA-256.
- `-Firma`: firma con la llave propia, que llega por variables de entorno `HATOGAN_KEYSTORE` (ruta al `.jks`), `HATOGAN_KEYSTORE_PASSWORD`,
  `HATOGAN_KEY_ALIAS` y `HATOGAN_KEY_PASSWORD`. Cómo crearla y guardarla: `INSTALACION.md` de la app. Sin `-Firma` queda la llave de
  depuración (solo pruebas).
- **Ojo:** el script **no pasa `INSTANCIA_TOKEN`**. Si la empresa exige token de instancia, compilar directo:

```
flutter build apk --release --dart-define=API_URL=https://ganaderia.empresa.co --dart-define=INSTANCIA_TOKEN=ti_...
```

Si el proyecto está en un disco distinto al de la caché de Flutter, `android/gradle.properties` lleva `kotlin.incremental=false` (ya incluido).

## Pendiente

- El **escritorio** de HatoGan (Python) todavía no firma: con `API_FIRMA_MODO=exigir` queda fuera.
- Pasar `INSTANCIA_TOKEN` en `construir_apk.ps1`.
