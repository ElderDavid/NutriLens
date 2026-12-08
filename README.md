# NutriLens AI

Diario alimentario para Android con comidas cotidianas de La Guajira, búsqueda local y estimaciones de porciones.

**[Descargar la APK de Android](https://github.com/ElderDavid/NutriLens/releases/latest/download/NutriLens.apk)** · [Versiones](https://github.com/ElderDavid/NutriLens/releases) · [Compilaciones de GitHub Actions](https://github.com/ElderDavid/NutriLens/actions/workflows/android-apk.yml)

## Registrar una comida

Desde **Mi diario**, toca **Por catálogo** o **Por foto**. Confirma desayuno, almuerzo, cena o merienda antes de guardar. Añade un plato, ingredientes sueltos o un alimento propio. Toca una porción para cambiar sus gramos o multiplicar la cantidad. Marca **Guardar en Mis platos** para repetir tu combinación. El diario permite consultar fechas anteriores, editar o borrar comidas y ver la suma de los rangos de kcal consumidas.

El catálogo local incluye arroz de fideos con queso y tajadas, carne guisada, guineo cocido, bollos, pescado con patacón, maduro con queso, salchipapas y otras comidas de casa y de barrio. **Económicos** filtra combinaciones sencillas. Los productos empacados se consultan por nombre o código de barras en Open Food Facts y se conservan en caché. [Criterios y fuentes del catálogo](docs/catalogo.md)

## Activar las fotos

El servidor de la APK ya está publicado. Añade **GROQ_API_KEY** como **Secret** en el Worker **nutrilens-vision** y despliega el cambio. La cámara y la galería están en **Mi diario → Por foto**. Cada resultado requiere revisión y confirmación antes de guardarse. [Activación paso a paso y privacidad](backend/README.md)

## Proyecto y pruebas

Abre un clon de este repositorio como proyecto en Codex o Android Studio. Requiere Flutter y Android SDK. El flujo de CI fija las versiones de Flutter y Java para reproducir las compilaciones.

```sh
flutter pub get
flutter analyze
flutter test
node --test backend/tests/worker.test.mjs
flutter run
```

El código está organizado en dominio, almacenamiento SQLite, adaptadores remotos y pantallas de diario, perfil y peso. La migración desde la base inicial conserva los registros. El workflow compila un APK de cada cambio en main y publica el adjunto permanente al crear una etiqueta v*. Las versiones distribuidas desde 0.2 usan una firma persistente guardada en secretos de GitHub Actions. Android podría rechazar la actualización directa desde una APK 0.1 con firma temporal. Desinstalar borra los datos locales.

## Nutrición y próximos pasos

Las metas del perfil son orientativas para adultos y el diario funciona también sin configurar una meta. La variación en recetas y porciones limita la precisión de las estimaciones. El perfil, el peso, los favoritos y el diario se guardan localmente.

- **Voz y recetas**. Revisar una transcripción antes de añadir ingredientes y calcular porciones por receta.
- **Compras**. Convertir recetas elegidas en una lista editable por cantidades.
- **Antojos, sueño y actividad**. Incorporar registros opcionales y tendencias descriptivas.
- **Sincronización opcional**. Diseñar exportación, borrado y consentimiento antes de añadir copias remotas.
