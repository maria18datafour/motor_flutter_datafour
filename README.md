# datafour_motor

Motor común de las apps Flutter de DataFour (IQ Data Services, HatoGan y las que vengan). Trae **solo** lo común: configuración de la
instancia, cliente HTTP con **firma de cada petición**, sesión, formas de entrar (las que el servidor tenga encendidas) y seguridad del perfil.
**No** trae nada de negocio: eso vive en cada app.

**Documentación:** [.documentation/INDEX.md](.documentation/INDEX.md) («quiero X → leo Y»).

## En 30 segundos

```yaml
# pubspec.yaml de la app (el repo es privado: el PC que compila necesita acceso de lectura en GitHub)
dependencies:
  datafour_motor:
    git:
      url: https://github.com/maria18datafour/motor_flutter_datafour.git
      ref: v0.3.0
```

```dart
final motor = Motor(MotorConfig.entorno(appId: 'miapp', version: '1.0.0'));
await motor.sesion.restaurar();
// pantalla: PantallaAcceso(motor: motor, marca: MarcaApp(nombre: 'Mi app'))
// peticiones: await motor.cliente.get('/mimodulo/cosas');
```

```
flutter build apk --release --dart-define=API_URL=https://empresa.datafour.co --dart-define=INSTANCIA_TOKEN=ti_...
```

Android necesita además `appAuthRedirectScheme`, `FlutterFragmentActivity` y tres permisos: ver
[INSTRUCCIONES.md](.documentation/INSTRUCCIONES.md#3-ajustes-de-android-obligatorios). Ejemplo completo en `example/`.
