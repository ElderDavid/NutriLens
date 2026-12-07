# NutriLens AI

Aplicación Flutter Android, modular y offline-first para registro alimentario, nutrición económica y estimaciones transparentes.

[![Compilación Android](https://github.com/ElderDavid/NutriLens/actions/workflows/android-apk.yml/badge.svg?branch=main)](https://github.com/ElderDavid/NutriLens/actions/workflows/android-apk.yml)

## Descargar la app

- Los APK de cada compilación aparecen como artefactos en [GitHub Actions](https://github.com/ElderDavid/NutriLens/actions/workflows/android-apk.yml). Abre una ejecución completada y descarga `NutriLens-Android-main`.
- Al publicar una etiqueta `v*`, Actions adjunta el APK de lanzamiento a [GitHub Releases](https://github.com/ElderDavid/NutriLens/releases), donde queda disponible como descarga permanente.

## Estado

Base inicial del MVP: perfil/metas orientativas, SQLite local, diario, catálogo Open Food Facts con caché offline, porciones editables, escáner de barras, registro de peso e interfaz para ideas económicas. El análisis de fotos requiere un backend seguro configurado. El cliente no lleva claves ni inventa resultados.

## Ejecutar

Requiere Flutter SDK y Android SDK. Desde la raíz del proyecto:

```sh
flutter pub get
flutter run
flutter test
```

Android Studio y el SDK de Android están instalados en este equipo. El SDK Flutter usado para validar está en `C:\Users\Elder\Documents\Codex\f\bin\flutter.bat`.

Configura el backend real con `--dart-define=NUTRILENS_API_BASE_URL=https://...`. No pongas credenciales de proveedor en la app, en `--dart-define` ni en Git. Sin backend, el análisis fotográfico se reporta como no configurado.

## Arquitectura

- `core`: tema y utilidades.
- `domain`: entidades y cálculo de objetivos.
- `data/local`: almacenamiento SQLite y consultas.
- `data/remote`: catálogo externo y adaptador intercambiable de fotos.
- `features`: diario, perfil, búsqueda/escáner y peso.
- `backend`: contrato e instrucciones para proveedor multimodal.

## Nutrición y privacidad

Las metas calóricas son rangos orientativos, requieren datos completos y no sustituyen evaluación profesional. El catálogo externo puede ser incompleto; el usuario revisa producto y porción. Una imagen solo sale del dispositivo tras solicitar la función y aceptar su envío al backend. El servidor debe usar TLS, validar tamaño y formato, limitar uso, no guardar imágenes por defecto, minimizar registros y custodiar secretos fuera del código. La sincronización futura será opcional, con consentimiento, exportación y borrado.

El MVP se limita a adultos y evita objetivos inferiores a un umbral conservador. No sirve para necesidades clínicas, embarazo ni trastornos alimentarios; en esas situaciones, orientar a atención profesional.

## Roadmap

MVP: perfil, diario, búsqueda, fotos por backend, porciones corregibles, barras, ideas económicas colombianas y peso. Luego: voz, recetas, lista de compras, antojos, sueño y actividad. Validar licencias y fuentes nutricionales colombianas, accesibilidad, seguridad y usabilidad antes de publicar. Sincronización opcional en una fase posterior.
