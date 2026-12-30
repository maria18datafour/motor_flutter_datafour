# IQ Data Services

Repo `maria18datafour/iq_data_services_app`, rama `feature/motor-flutter`. Motor fijado en `v0.3.0` (`pubspec.yaml`).

## Cómo usa el motor

IQ usa **el cliente** del motor (`ClienteApi`) y el diálogo del segundo factor, no el `Motor` completo: su entrada y su sesión siguen siendo propias,
porque sus pruebas de pantalla (`test/ui_test.dart`) reemplazan los métodos de entrar de `Api`.

| Tema | En IQ |
|---|---|
| Configuración | `Api` (`lib/core/api.dart`) arma `MotorConfig(appId: 'iq', version:, url:, dominio:, tokenApp:, redirectMicrosoft:)` |
| Versión (`X-App-Version`) | `Config.version` en `lib/core/config.dart` sin el prefijo `flutter-` (hoy `flutter-1.0.1` → `1.0.1`) |
| Peticiones | Todo el HTTP sale por `motor.firmado`: va firmado |
| Token y secreto | Los guarda su `Sesion` (`lib/core/sesion.dart`), incluido `secreto_firma` |
| Google y Microsoft | `Social`/`SocialReal` del motor (`lib/core/social.dart` los reexporta). Redirect `co.datafour.mesainteligente.auth://oauth` |
| Formas de entrar | `login_page.dart` lee `GET /auth/metodos` con `MetodosAcceso.desdeJson` y muestra solo lo encendido: código al correo (abre con él), contraseña (respaldo), celular y código, Google y Microsoft. Sin respuesta del servidor: solo contraseña |
| Segundo factor | Su `Sesion` lanza `SegundoFactorRequerido`; la pantalla abre `pedirSegundoFactor` del motor con `_SegundoFactorIq`, que envía y verifica por la `Api` de IQ |
| `appAuthRedirectScheme` | `co.datafour.mesainteligente.auth` |
| Dominio en local | `API_HOST` (no `API_DOMINIO`) |

## Compilar

Con su script (desde la carpeta de la app, PowerShell):

```
.\tool\compilar.ps1 -Api https://empresa.datafour.co [-Token ti_...] [-Tiles https://mapas...]
.\tool\compilar.ps1 -Api https://empresa.datafour.co -Windows            # el .exe del PC
```

Equivale a `flutter build apk --release --dart-define=API_URL=… --dart-define=INSTANCIA_TOKEN=…` (`-Tiles` → `TILES_URL`, servidor de mapas
propio; por omisión OpenStreetMap). El script limpia las entradas vacías del `PATH` antes de llamar a Flutter.

| Salida | Dónde |
|---|---|
| APK | `build\app\outputs\flutter-apk\iq-data-services-<host>.apk` |
| Windows | `build\windows\iq-data-services-<host>-windows.zip` (el `.exe` no va solo: necesita sus DLL y la carpeta `data`) |

- La dirección **debe ser https**: ubicación, Firebase y Google/Microsoft no funcionan con http (salvo en el emulador).
- **Firma propia:** `android/key.properties` (no se versiona) con `storePassword`, `keyPassword`, `keyAlias` y `storeFile`. Sin él queda la
  llave de depuración: no sirve para Play Store ni para actualizar una instalación anterior. Detalle en el `README.md` de la app.
- **Windows** necesita Visual Studio Build Tools («Desarrollo de escritorio con C++»). El SDK de Firebase para C++ (960 MB) se baja al compilar
  y la descarga se corta a menudo: si ya está descomprimido en `C:\src\firebase_cpp_sdk_windows` (`-FirebaseSdk`), se usa ese.

Emulador contra el PC:

```
flutter run -d emulator-5554 --dart-define=API_URL=http://10.0.2.2 --dart-define=API_HOST=datafour.local
```

## Pendiente

- **Huella o rostro:** IQ no la ofrece aunque esté encendida. Necesita `FlutterFragmentActivity`, el permiso `USE_BIOMETRIC` y guardar la llave
  con la `Biometria` del motor (hoy su `Sesion` borra todo el almacén al salir).
- El `.exe` de Windows no se ha compilado después del cambio al motor.
- La **PWA de Mesa Inteligente** (en DataFour) firma por su cuenta con WebCrypto (ver [../core/FIRMA.md](../core/FIRMA.md#otros-clientes-que-firman-igual)).
