# Versiones

Cada versión del motor es una **etiqueta de git** `vMAYOR.MENOR.PARCHE`. Cada app fija una en su `pubspec.yaml` (`ref: v0.3.0`):
cambiar de versión es un cambio consciente, nunca automático. Qué trae cada una: [../CHANGELOG.md](../CHANGELOG.md).

## Qué versión usa cada app

| App | Versión |
|---|---|
| HatoGan | `v0.3.0` |
| IQ Data Services | `v0.3.0` |
| `example/` | la del repo (`path: ../`) |

## Qué número subir

| Cambio | Sube | Ejemplo |
|---|---|---|
| Una app que actualice puede dejar de compilar o de funcionar | MAYOR | quitar o renombrar un método, cambiar la firma |
| Algo nuevo que no rompe nada | MENOR | un método de acceso nuevo |
| Arreglo sin cambiar cómo se usa | PARCHE | un error corregido |

**La firma** (`lib/src/firma.dart`) se cambia solo junto con el servidor (`FirmaApp` en DataFour), la PWA de Mesa y los vectores de
`test/firma_test.dart` y `tests/Unit/FirmaAppTest.php`. Si no, apps y servidor dejan de entenderse.

## Sacar una versión

1. Hacer el cambio y actualizar la ficha de `.documentation/` que lo describe.
2. `flutter analyze` sin problemas y `flutter test`.
3. Subir `version:` en `pubspec.yaml` y anotar la versión en `CHANGELOG.md`.
4. Commit en `main`, etiqueta y subir:

```
git tag v0.4.0
git push origin main --tags
```

**Nunca mover ni borrar una etiqueta publicada:** las apps que la fijaron compilarían otra cosa sin saberlo. Si salió mal, se saca otra.

## Actualizar el motor en una app

1. Cambiar `ref:` en su `pubspec.yaml` (`v0.3.0` → `v0.4.0`).
2. `flutter pub get` y `flutter analyze`: si es MAYOR, arreglar lo que marque.
3. Compilar y probar la entrada.
4. Actualizar la tabla de arriba y la ficha de la app en `apps/`.
