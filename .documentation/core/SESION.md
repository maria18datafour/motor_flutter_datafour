# Sesión

`Sesion` (`lib/src/sesion.dart`) guarda token y secreto de firma, sabe quién entró y corre los pasos de la app después de entrar. Es un
`ChangeNotifier`: la app la escucha (`ListenableBuilder(listenable: motor.sesion, …)`) y cambia de pantalla sola al entrar o salir.

## Qué se guarda en el celular

Todo en el almacén seguro (`AlmacenSeguro`: Keystore de Android). Nada en `SharedPreferences`.

| Clave | Qué | Se borra al cerrar sesión |
|---|---|---|
| `motor_token` | Token de Sanctum | Sí |
| `motor_secreto` | Secreto de firma (ver [FIRMA.md](FIRMA.md)) | Sí |
| `motor_usuario` | El `usuario` de la respuesta de entrar (JSON) | Sí |
| `motor_bio_dispositivo`, `motor_bio_llave`, `motor_bio_usuario` | Huella activada en este equipo y de quién es | No (se borran al quitar la huella o si entra otra persona) |
| `motor_instalacion` | Id de esta instalación («Aprobar en la app») | No |
| `motor_huella_no_preguntar` | La persona dijo «No, gracias» a activar la huella | No |

En pruebas se usa `AlmacenMemoria` (`Motor(config, almacen: AlmacenMemoria())`).

## Ciclo

| Método | Cuándo | Qué hace |
|---|---|---|
| `restaurar()` | Al abrir la app, antes de `runApp` | Lee token, secreto y usuario. Con sesión, corre los pasos (sus errores se ignoran: sin señal la app decide en su inicio). Pone `iniciando = false` |
| `abrir(respuesta)` | Lo llama cada forma de entrar | Si falta el segundo factor lanza `SegundoFactorRequerido`. Pone token y secreto, corre los pasos y **solo si todos pasan** guarda en el almacén |
| `adoptar(token, usuario:)` | Al actualizar una app de antes del motor | Toma la sesión que la app tenía guardada a su modo, **sin secreto**, para no sacar a nadie. Cuando el servidor exija la firma, esa sesión recibe 401 y la persona vuelve a entrar una vez |
| `salir()` | Botón «Salir» | `POST /auth/logout` (revoca el token en el servidor) y cierra en el equipo. Sin señal, cierra en el equipo igual |
| `cerrarLocal()` | Token vencido o revocado desde otro lado | Borra token, secreto y usuario del equipo |

**Cierre automático:** un 401 con sesión (menos `firma_vencida`) llama `cerrarLocal()`. Por eso la app **no** debe reemplazar
`motor.cliente.alSesionVencida`; para avisar «tu sesión venció», que escuche `motor.sesion` y mire `autenticada`.

## Pasos tras entrar

```dart
Motor(config, pasos: [
  (sesion) async { /* aceptar términos, elegir cuenta, ver si es recurso o administrador… */ },
]);
```

- Corren después de **cualquier** forma de entrar y al restaurar.
- **Al entrar**, si un paso lanza, la sesión no se abre (no queda a medias) y el error llega a la pantalla.
- **Al restaurar**, sus errores se ignoran.
- Antes de los pasos de la app corre uno del motor: `cuidarHuella` (borra la huella activada por otra persona).

## Datos disponibles

| Propiedad | Qué |
|---|---|
| `autenticada` | Hay token |
| `iniciando` | `restaurar()` todavía no termina (mostrar una espera) |
| `usuario` | `Usuario`: `id`, `nombre`, `correo`, `documento`, `esAdmin`, `tipo` (`sistema` o `cliente`) y `datos` (el JSON completo) |
| `respuesta` | La respuesta completa de entrar (roles, menú, cuentas…). Solo en memoria: no sobrevive a cerrar la app |
