# HabitGrid v2.0 — Rastreador Visual de Hábitos (100% Offline)

Aplicación móvil para Android desarrollada en **Flutter (Dart)** con código nativo **Kotlin** (sin servidores, sin cuentas, sin anuncios).

## Novedades de la Fase 2 (v2.0)
- **Recordatorios locales offline:** programa hora y días por hábito usando `AlarmManager` y `NotificationManager` nativos. Se muestran automáticamente en tu smartwatch conectado e incluyen el botón **«Marcar hecho»** desde la notificación (excepto en hábitos de dejar algo, para evitar recaídas accidentales).
- **Ícono adaptativo propio:** diseñado con la cuadrícula verde de HabitGrid (`mipmap-mdpi` a `xxxhdpi`, versión redonda, capa adaptable `mipmap-anydpi-v26`, versión monocromática para Android 13+ e ícono blanco de notificación).
- **2 Widgets nativos de Android (4×2 redimensionables):**
  - **HabitGrid · Hoy:** lista hasta 5 hábitos activos (con flecha `›` si tienes más de 5), racha y palomita para marcar directo desde la pantalla de inicio sin abrir la app.
  - **HabitGrid · Cuadrícula:** muestra el mapa de calor de 16 semanas del hábito destacado en su color real, botón para completar hoy y flechas `‹` `›` para alternar entre hábitos desde el mismo widget.
- **Sincronización bidireccional local:** los cambios hechos en widgets o notificaciones se reflejan al instante al abrir o volver a la app.
- **Compilación automática en GitHub Actions:** el flujo `.github/workflows/build-apk.yml` aplica automáticamente `android_overlay/` y parchea `AndroidManifest.xml` sobre la plantilla nativa generada por Flutter (compatible tanto con `build.gradle.kts` como con `build.gradle`).
