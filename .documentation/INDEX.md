# Documentación del motor DataFour

Motor común de las apps Flutter de DataFour (HatoGan, IQ Data Services y las que vengan). Trae solo lo que todas comparten: configuración
de la instancia, cliente HTTP con **firma de cada petición**, sesión, formas de entrar y seguridad del perfil. **No** trae nada de negocio.

**Regla de oro:** lo que dice esta carpeta se comprobó contra el código de `lib/` (v0.3.0) y contra el servidor DataFour. Si cambias el
código, actualiza la ficha que lo describe en el mismo commit.

## Quiero… → leo

| Quiero… | Leo |
|---|---|
| Usar el motor en una app nueva, paso a paso | [INSTRUCCIONES.md](INSTRUCCIONES.md) |
| Compilar un APK (comandos y valores) | [INSTRUCCIONES.md § Compilar](INSTRUCCIONES.md#5-compilar) |
| Entender la firma o un error `firma_*` | [core/FIRMA.md](core/FIRMA.md) |
| Saber qué formas de entrar hay y cómo se encienden | [core/ACCESO.md](core/ACCESO.md) |
| Saber qué se guarda en el celular y cuándo se cierra la sesión | [core/SESION.md](core/SESION.md) |
| Hacer peticiones de negocio, cabeceras, errores, 401 y 426 | [core/CLIENTE.md](core/CLIENTE.md) |
| Ver cómo lo usa HatoGan (y cómo se compila) | [apps/HATOGAN.md](apps/HATOGAN.md) |
| Ver cómo lo usa IQ Data Services (y cómo se compila) | [apps/IQ.md](apps/IQ.md) |
| Sacar una versión nueva o actualizar el motor en una app | [VERSIONES.md](VERSIONES.md) |
| Ver qué cambió en cada versión | [../CHANGELOG.md](../CHANGELOG.md) |

## Estructura

```
.documentation/
├── INDEX.md          este mapa
├── INSTRUCCIONES.md  app nueva: pubspec, Android, código, compilar, problemas comunes
├── core/
│   ├── FIRMA.md      cuenta de la firma, cabeceras, modos y errores del servidor, vectores
│   ├── ACCESO.md     métodos por canal, segundo factor, huella, QR, «Aprobar en la app», pantalla, diálogos y perfil
│   ├── SESION.md     token y secreto, qué se guarda, restaurar, adoptar, salir
│   └── CLIENTE.md    MotorConfig, cabeceras, ClienteApi, cliente firmado, ApiError, 401 y 426
├── apps/
│   ├── HATOGAN.md
│   └── IQ.md
└── VERSIONES.md      etiquetas, sacar una versión, actualizar una app
```

## Piezas del motor en una línea

| Pieza | Archivo | Para qué |
|---|---|---|
| `Motor` | `lib/src/motor.dart` | Arma todo en una línea: `Motor(MotorConfig.entorno(appId: 'x', version: '1.0.0'))` |
| `MotorConfig` | `lib/src/config.dart` | Dirección, dominio, token de instancia, id y versión de la app, canal |
| `ClienteApi` | `lib/src/cliente.dart` | El único cliente HTTP: cabeceras, firma, errores |
| `firmar` | `lib/src/firma.dart` | La cuenta HMAC (la misma del servidor) |
| `ApiError` | `lib/src/errores.dart` | Error único de la API |
| `Sesion` | `lib/src/sesion.dart` | Token y secreto en el almacén seguro |
| `ControladorAcceso` | `lib/src/acceso.dart` | Todas las formas de entrar, sin pantalla |
| `Biometria` | `lib/src/biometria.dart` | Huella o rostro del equipo |
| `Social` | `lib/src/social.dart` | `id_token` de Google o Microsoft |
| `PerfilSeguridad` | `lib/src/perfil_seguridad.dart` | Sesiones, contraseña, proveedores, huellas, equipos |
| `PantallaAcceso`, diálogos | `lib/src/ui/` | Pantalla de acceso por defecto y diálogos comunes |

## Fuera del motor

- Plan y decisiones de diseño: `.specs/motor-flutter-datafour.md` en el repo DataFour.
- Servidor: `App\Http\Middleware\FirmaApp` y `VersionMinimaApp`, configuración `config/acceso_movil.php`, comando `php artisan api:auditar`
  (ver `.documentation/core/ACCESO_AUTENTICACION.md` en DataFour).
