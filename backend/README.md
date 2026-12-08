# Fotografías con Groq

El APK oficial usa `https://nutrilens-vision.elder0299.workers.dev`. El Worker se llama `nutrilens-vision`.

## Activación en la versión publicada

1. Genera una clave en [Groq Console](https://console.groq.com/keys).
2. En [Workers & Pages](https://dash.cloudflare.com/), abre **nutrilens-vision → Settings → Variables and Secrets → Add**.
3. Selecciona **Secret**, usa el nombre exacto `GROQ_API_KEY`, pega el valor y pulsa **Deploy**.
4. Abre **Mi diario → Por foto**. Toma una foto o elige una de la galería. Revisa los ingredientes, quita los incorrectos y ajusta los gramos antes de guardar.

El [estado del servidor](https://nutrilens-vision.elder0299.workers.dev/health) muestra si hay una clave cargada. Para comprobar su validez y la disponibilidad de tu cuota, analiza una foto. La clave vive únicamente en el Worker. Puedes revocarla en Groq.

## Contrato

`POST /v1/food-estimates` recibe un formulario multipart con un campo `image`, de tipo PNG o JPEG, hasta 3 MiB. Una respuesta correcta lleva `provider: "groq"`, `estimate_kind: "estimate"` y una lista `items`. Cada elemento incluye `name`, `grams_low`, `grams_high`, `kcal_low` y `kcal_high`. Una lista vacía indica que el proveedor no reconoció comida. El cliente muestra los errores de configuración y cuota; un fallo nunca añade comida al diario.

`worker.mjs` utiliza el modelo de visión `qwen/qwen3.8-27b` mediante Chat Completions. Para cambiarlo, configura la variable opcional `GROQ_VISION_MODEL` con un modelo de Groq compatible con imagen y modo JSON. El manejador acepta un adaptador de estimación separado. Los dobles de prueba se inyectan únicamente desde las pruebas. [Documentación de visión de Groq](https://console.groq.com/docs/vision)

## Datos y coste

La app redimensiona la imagen y envía solo los píxeles después de que el usuario elige cámara o galería. El Worker usa memoria temporal, no guarda imágenes, no registra su contenido y valida los rangos de la respuesta. Los datos del diario y del perfil permanecen en el teléfono. Groq procesa las imágenes según las condiciones y la configuración de datos de la cuenta. [Controles de datos de Groq](https://console.groq.com/docs/your-data)

El servicio público tiene límites aproximados de cuatro fotos por minuto por dirección de red y veinte en total por minuto por ubicación de Cloudflare. La cuenta de Groq determina la cuota y el gasto. Para uso gratuito, mantén el proyecto en el plan gratuito. [Límites de Groq](https://console.groq.com/docs/rate-limits) · [Límites de Cloudflare](https://developers.cloudflare.com/workers/runtime-apis/bindings/rate-limit/)

## Mantenimiento

Ejecuta `node --test backend/tests/worker.test.mjs` desde la raíz con Node 22 o superior. Para publicar una actualización del Worker, usa la API de Cloudflare de carga de módulos con `backend/metadata.json` como parte `metadata` y el módulo ES compilado como `worker.mjs`, conservando los secretos existentes. La APK también admite otro servidor HTTPS mediante `--dart-define=NUTRILENS_API_BASE_URL=https://tu-dominio`.


La app y el servidor comparten las fichas de `backend/ingredients.json`. Para reunir el código y los datos antes de subir el Worker, ejecuta `npm exec --yes --package=esbuild@0.25.12 -- esbuild backend/worker.mjs --bundle --format=esm --target=es2022 --outfile=dist/worker.mjs`. Publica ese archivo con la configuración de `metadata.json`. La respuesta incluye un `catalog_id` opcional. Las coincidencias usan densidad energética de catálogo y los alimentos desconocidos conservan la estimación visual identificada como tal. [Validación con platos pesados](../docs/evaluacion.md)
