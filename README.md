# NutriLens AI

Diario alimentario para Android con comidas cotidianas de La Guajira, búsqueda local y estimaciones de porciones.

**[Descargar la APK de Android](https://github.com/ElderDavid/NutriLens/releases/latest/download/NutriLens.apk)** · [Versiones](https://github.com/ElderDavid/NutriLens/releases) · [Compilaciones de GitHub Actions](https://github.com/ElderDavid/NutriLens/actions/workflows/android-apk.yml)

## Registrar una comida

Desde **Mi diario**, toca **Por catálogo** o **Por foto**. Confirma desayuno, almuerzo, cena o merienda antes de guardar. Añade un plato, ingredientes sueltos o un alimento propio. Toca una porción para cambiar sus gramos o multiplicar la cantidad. Marca **Guardar en Mis platos** para repetir tu combinación. El diario permite consultar fechas anteriores, editar o borrar comidas y ver la suma de los rangos de kcal consumidas.

El catálogo local incluye arroz de fideos con queso y tajadas, carne guisada, guineo cocido, bollos, pescado con patacón, maduro con queso, salchipapas y otras comidas de casa y de barrio. **Económicos** filtra combinaciones sencillas. Los productos empacados se consultan por nombre o código de barras en Open Food Facts y se conservan en caché. [Criterios y fuentes del catálogo](docs/catalogo.md)

## Comparar una foto con la báscula

En **Mi cocina → Prueba con báscula**, toma una foto o elige una de la galería. Pesa cada porción comestible por separado. Introduce los gramos, marca los alimentos que la IA añadió por error y agrega los que faltan. **Guardar y comparar** muestra el peso medido, el rango original estimado, la diferencia respecto al punto medio y si el peso cayó en el rango. Puedes volver a abrir o borrar la prueba desde el historial. El diario conserva su propio total de consumo.

Al pie de **Mis comparaciones**, toca **Exportar pruebas**. Elige **Compartir archivo** para abrir el menú de Android o **Guardar archivo** para adjuntar el JSON a un chat. Se incluyen las pruebas de versiones anteriores. El informe contiene fecha, plato, alimentos, gramos medidos, rangos originales de la IA y diferencias. Las fotos, el perfil y el diario quedan fuera del archivo.

Groq recibe la foto a través del mismo servidor que usa el diario. Los pesos se guardan en SQLite y se incluyen en las copias cifradas que tú exportes. El historial conserva las comparaciones sin archivar las imágenes ni enviar correcciones para entrenamiento.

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

## Nutrición y privacidad

Las metas del perfil son orientativas para adultos y el diario funciona también sin configurar una meta. La variación en recetas y porciones limita la precisión de las estimaciones. El perfil, el peso, los favoritos y el diario se guardan localmente.

## Voz, recetas, compras y hábitos

- **Diario → Por voz** abre el dictado de Android en español de Colombia. También puedes escribir. Corrige la transcripción, elige los ingredientes sugeridos y ajusta las cantidades antes de guardar. El reconocedor instalado decide si puede funcionar sin conexión.
- **Mi cocina → Mis recetas** guarda los ingredientes y gramos de toda la preparación, los pasos opcionales y el número de porciones. Puedes registrar una fracción de la receta y revisar el rango de kcal en el diario del día seleccionado.
- **Mi cocina → Compras** reúne las cantidades pendientes de un mismo ingrediente al añadir recetas. Cambia cantidades o unidades, añade otros productos y marca lo que compraste. Los pesos de alimentos cocidos corresponden a la preparación registrada.
- **Mi cocina → Hábitos** permite registrar varios antojos o actividades y un total de sueño por fecha. El resumen semanal usa los días con sueño registrado para calcular el promedio.

## Copias y sincronización

Desde **Mi cocina → Mis datos**, exporta o importa un archivo cifrado con una contraseña de al menos diez caracteres. Guarda esa contraseña por separado para poder recuperar los datos. La copia incluye perfil, pesos, comidas, platos guardados, recetas, compras, hábitos y pruebas con báscula. La caché de productos y las fotos quedan fuera.

La sincronización es manual y optativa. Vincula una carpeta compartida desde el selector de Android, publica una versión y restaura esa versión en el otro teléfono. Usa un proveedor que permita seleccionar carpetas compartidas, o transfiere el archivo con Exportar e Importar. Una carpeta local solo sirve a ese dispositivo. Cada publicación crea una copia independiente. Restaurar sustituye todos los registros locales tras pedir confirmación, sin fusionar cambios de dos teléfonos. La disponibilidad de archivos entre dispositivos depende del proveedor.

Las copias usan AES-256-GCM con contraseña derivada mediante PBKDF2, sal e IV aleatorios y un límite de 8 MiB de datos por archivo antes del cifrado. NutriLens no guarda la contraseña. Puedes borrar una versión de la carpeta, desvincularla o borrar los datos del teléfono por separado. Los archivos exportados por separado se eliminan desde el gestor de archivos. El procesamiento por foto y las pruebas de precisión se documentan en [Evaluación de las estimaciones](docs/evaluacion.md).
