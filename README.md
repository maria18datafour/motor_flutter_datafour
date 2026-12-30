# datafour_motor

Motor común de las apps Flutter de DataFour (IQ Data Services, HatoGan y las que vengan). Trae **solo** lo común:

- Configuración de la instancia (`MotorConfig`): dirección, dominio, id y versión de la app, canal, token de instancia.
- Cliente HTTP único (`ClienteApi`): cabeceras, **firma de cada petición**, `Idempotency-Key`, errores (`ApiError`), 401 y 426.
- Sesión (`Sesion`): token y secreto de firma en el almacén seguro, restaurar, salir.
- Acceso (`ControladorAcceso`, sin pantalla): métodos por canal según el servidor, contraseña, código al correo, celular, Google,
  Microsoft, huella o rostro, segundo factor, autorizar otro equipo por QR y «Aprobar en la app».
- Seguridad del perfil (`PerfilSeguridad`): sesiones, contraseña, vincular proveedores, huellas, equipos, verificar contacto.
- Pantalla de acceso por defecto (`PantallaAcceso` + `MarcaApp`) y diálogos comunes. Una app con su propio diseño usa solo `motor.acceso`.

**No** trae nada de negocio (casos, fincas, sincronización, membresías…): eso vive en cada app.
Plan y decisiones: `.specs/motor-flutter-datafour.md` en el repo DataFour.

## Usarlo en una app

El repo es privado: el equipo que compila necesita acceso de lectura a GitHub (credencial de git o llave SSH).

```yaml
dependencies:
  datafour_motor:
    git:
      url: https://github.com/maria18datafour/motor_flutter_datafour.git
      ref: v0.3.0
```

```dart
final motor = Motor(MotorConfig.entorno(appId: 'hatogan', version: '1.2.0'), pasos: [
  (s) async { /* lo de la app después de entrar: términos, cuenta, roles… */ },
]);
await motor.sesion.restaurar();
motor.cliente.cabecerasExtra['X-Cuenta'] = '12'; // cabeceras propias de la app
final animales = await motor.cliente.get('/ganaderia/recursos/animales');
// Un cliente que la app ya tenía: se le pasa el http.Client firmado y queda firmado sin reescribirlo.
final sync = MiServicioSync(motor.cliente.firmado);
```

## Compilar las apps

Todas las apps que usan el motor se compilan igual. El PC que compila necesita Flutter, el SDK de Android y acceso de lectura a este
repo en GitHub (credencial de git o llave SSH); sin eso `flutter pub get` no baja el motor.

| Valor (`--dart-define`) | Para qué | Obligatorio |
|---|---|---|
| `API_URL` | Dirección del servidor de la empresa (`https://empresa.datafour.co`) | Sí |
| `API_DOMINIO` | Dominio de la empresa cuando `API_URL` no lo trae (emulador o IP) | Solo en local |
| `INSTANCIA_TOKEN` | Token de instancia (`php artisan api:token-instancia` en el servidor) | Si la empresa lo exige |

Desde la carpeta de la app:

```
flutter pub get

# APK para teléfonos (producción)
flutter build apk --release --dart-define=API_URL=https://empresa.datafour.co --dart-define=INSTANCIA_TOKEN=ti_...
#   → build/app/outputs/flutter-apk/app-release.apk

# Emulador de Android contra el PC (10.0.2.2 es el PC visto desde el emulador)
flutter run --dart-define=API_URL=http://10.0.2.2 --dart-define=API_DOMINIO=datafour.local
```

Por app:

| App | Repo y rama | Diferencia |
|---|---|---|
| HatoGan | `hatogan_app`, `feature/motor-flutter` | también acepta `HATOGAN_URL` / `HATOGAN_DOMINIO` (nombres de antes) |
| IQ Data Services | `iq_data_services_app`, `feature/motor-flutter` | usa `API_HOST` en lugar de `API_DOMINIO` |
| Ejemplo del motor | `example/` de este repo | `flutter build apk --debug --dart-define=API_URL=http://10.0.2.2 --dart-define=API_DOMINIO=datafour.local` |

Para actualizar el motor en una app: cambiar `ref:` en su `pubspec.yaml` (p. ej. `v0.3.0` → `v0.4.0`), `flutter pub get` y volver a compilar.

## Lo que cada app Android necesita

El motor trae los complementos de huella, cámara y Microsoft aunque la app no los use, así que toda app debe tener:

- `android/app/build.gradle.kts`, en `defaultConfig`: `manifestPlaceholders["appAuthRedirectScheme"] = "co.datafour.<app>.auth"` (sin esto
  no compila). Si ofrece Microsoft, `MotorConfig(redirectMicrosoft: 'co.datafour.<app>.auth://oauth')` y la misma URI en Azure.
- `MainActivity` heredando de `FlutterFragmentActivity` (huella).
- Permisos `INTERNET`, `USE_BIOMETRIC` y `CAMERA` en el `AndroidManifest.xml`.

Ver `example/` (compila con `flutter build apk --debug --dart-define=API_URL=http://10.0.2.2 --dart-define=API_DOMINIO=datafour.local`).

## Firma

El login devuelve `secreto_firma` (una vez). Cada petición con sesión lleva `X-Firma-Tiempo`, `X-Firma-Nonce` y
`X-Firma = hex(HMAC-SHA256(secreto, MÉTODO\nRUTA?CONSULTA\ntiempo\nnonce\nhex(sha256(cuerpo))))`. En multipart se firma el cuerpo vacío.
El servidor (`FirmaApp` en DataFour) la exige según `API_FIRMA_MODO`. Los vectores de `test/firma_test.dart` son los mismos de
`tests/Unit/FirmaAppTest.php` en DataFour: si cambian en un lado, hay que cambiarlos en el otro.

## Versiones

Etiquetas `vMAYOR.MENOR.PARCHE`. Cada app fija una en su `pubspec.yaml`; cambiar de versión es un cambio consciente. Ver `CHANGELOG.md`.
