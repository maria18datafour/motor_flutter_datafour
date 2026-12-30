# motor_ejemplo

App mínima del motor: entra con lo que la instancia tenga encendido, muestra quién entró y hace una petición firmada (`GET /me`).
Usa el motor de este mismo repo (`path: ../`).

```
flutter run --dart-define=API_URL=http://10.0.2.2 --dart-define=API_DOMINIO=datafour.local          # emulador contra el PC
flutter build apk --debug --dart-define=API_URL=http://10.0.2.2 --dart-define=API_DOMINIO=datafour.local
```

Guía completa: [../.documentation/INSTRUCCIONES.md](../.documentation/INSTRUCCIONES.md).
