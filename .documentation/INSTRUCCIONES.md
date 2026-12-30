# Usar el motor en una app nueva

Cinco pasos y una tabla de problemas. La app de ejemplo (`example/`) los tiene hechos: si dudas, cópiala.

## 1. Requisitos del PC que compila

- Flutter (3.30 o más nueva) y el SDK de Android (`flutter doctor` sin errores).
- **Acceso de lectura a este repo en GitHub** (es privado): credencial de git o llave SSH. Sin eso `flutter pub get` no baja el motor.

## 2. Agregar el motor

En el `pubspec.yaml` de la app:

```yaml
dependencies:
  datafour_motor:
    git:
      url: https://github.com/maria18datafour/motor_flutter_datafour.git
      ref: v0.3.0
```

Luego `flutter pub get`. La app **no** declara `http`, `local_auth`, `mobile_scanner`, `google_sign_in` ni `flutter_appauth` por su cuenta
si solo los usaba para entrar: ya vienen con el motor.

## 3. Ajustes de Android (obligatorios)

El motor trae los complementos de huella, cámara y Microsoft aunque la app no los use, así que toda app necesita:

| Dónde | Qué | Si falta |
|---|---|---|
| `android/app/build.gradle.kts`, en `defaultConfig` | `manifestPlaceholders["appAuthRedirectScheme"] = "co.datafour.<app>.auth"` | No compila |
| `android/app/src/main/kotlin/.../MainActivity.kt` | `class MainActivity : FlutterFragmentActivity()` (import `io.flutter.embedding.android.FlutterFragmentActivity`) | La huella falla |
| `android/app/src/main/AndroidManifest.xml` | permisos `INTERNET`, `USE_BIOMETRIC` y `CAMERA` | Sin red, sin huella o sin lector de QR |

```xml
<uses-permission android:name="android.permission.INTERNET"/>
<uses-permission android:name="android.permission.USE_BIOMETRIC"/>
<uses-permission android:name="android.permission.CAMERA"/>
```

Si la app ofrece Microsoft: `MotorConfig(redirectMicrosoft: 'co.datafour.<app>.auth://oauth')` y esa misma URI registrada en Azure.

## 4. El código

```dart
import 'package:datafour_motor/datafour_motor.dart';

final motor = Motor(MotorConfig.entorno(appId: 'miapp', version: '1.0.0'), pasos: [
  (s) async { /* lo propio de la app después de entrar: términos, cuenta, roles… Si lanza, no entra. */ },
]);

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await motor.sesion.restaurar();              // usa la sesión guardada, si hay
  runApp(MaterialApp(
    home: ListenableBuilder(
      listenable: motor.sesion,                 // al entrar o salir, cambia de pantalla sola
      builder: (context, _) => motor.sesion.autenticada
          ? const Inicio()
          : PantallaAcceso(motor: motor, marca: const MarcaApp(nombre: 'Mi app')),
    ),
  ));
}

// Peticiones del negocio: ya van con cabeceras y firma.
final datos = await motor.cliente.get('/mimodulo/cosas');
```

- `appId` es el nombre corto de la app (`hatogan`, `iq`): viaja en `X-App` y el servidor lo usa para exigir una versión mínima.
- **Con pantalla propia** (sin `PantallaAcceso`): llamar directo a `motor.acceso` (ver [core/ACCESO.md](core/ACCESO.md#modo-sin-pantalla)).
- **Clientes que la app ya tenía** (sincronización, módulos): pasarles `motor.cliente.firmado` en lugar de `http.Client()`.
- **App desactualizada:** `motor.cliente.alAppDesactualizada = (minima) { /* pedir actualizar */ };`
- **No** reemplazar `motor.cliente.alSesionVencida`: la sesión lo usa para cerrarse. Para reaccionar, escuchar `motor.sesion`.

## 5. Compilar

Todas las apps usan los mismos nombres de valores:

| `--dart-define` | Para qué | Obligatorio |
|---|---|---|
| `API_URL` | Dirección del servidor de la empresa, sin `/api` (`https://empresa.datafour.co`) | Sí: sin ella la pantalla dice que el instalador no está configurado |
| `API_DOMINIO` | Dominio de la empresa cuando `API_URL` no lo trae (emulador o IP). Se manda como `Host` | Solo en local |
| `INSTANCIA_TOKEN` | Token de instancia (`php artisan api:token-instancia` en el servidor) | Si la empresa lo exige |

Desde la carpeta de la app:

```
flutter pub get

# APK para teléfonos
flutter build apk --release --dart-define=API_URL=https://empresa.datafour.co --dart-define=INSTANCIA_TOKEN=ti_...
#   → build/app/outputs/flutter-apk/app-release.apk

# Emulador de Android contra el PC (10.0.2.2 es el PC visto desde el emulador)
flutter run --dart-define=API_URL=http://10.0.2.2 --dart-define=API_DOMINIO=datafour.local
```

- **Una empresa = un APK.** Para otra empresa se compila otro con su `API_URL`.
- En producción la dirección debe ser **https**: con la firma en modo `exigir` el servidor rechaza http (`tls_requerido`).
- Sin llave de firma propia, el APK de release queda firmado con la de depuración: sirve para probar, **no** para Play Store ni para
  actualizar una instalación anterior. Cada app explica su llave (ver [apps/](apps/)).
- HatoGan e IQ traen su propio script de compilación: ver [apps/HATOGAN.md](apps/HATOGAN.md) y [apps/IQ.md](apps/IQ.md).

## 6. Problemas comunes

| Síntoma | Causa | Arreglo |
|---|---|---|
| `flutter pub get` no baja `datafour_motor` | El PC no tiene acceso al repo privado | Credencial de git o llave SSH con lectura en GitHub |
| No compila: falta `appAuthRedirectScheme` | Falta el ajuste de `build.gradle.kts` | Paso 3 |
| `flutter.bat` no encuentra `where` ni git (Windows) | Una entrada vacía en el `PATH` | En PowerShell: `$env:Path = (($env:Path -split ';') \| Where-Object { $_ -ne '' }) -join ';'` |
| Kotlin falla al compilar con el proyecto en otro disco | La caché de Flutter/Pub está en un disco distinto | `kotlin.incremental=false` en `android/gradle.properties` |
| El emulador no encuentra la empresa | Falta el dominio | `--dart-define=API_DOMINIO=<dominio local>` |
| «La hora del celular no coincide…» (`firma_vencida`) | Reloj del equipo corrido más de 5 minutos | Poner fecha y hora automáticas. No cierra la sesión |
| «Hay una versión nueva de la app» (426) | El servidor exige una versión mínima | Subir `version` en `MotorConfig` y recompilar |
