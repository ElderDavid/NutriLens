# Backend multimodal

Contrato Flutter: `POST /v1/food-estimates` multipart `image`; respuesta esperada:

```json
{"estimate_kind":"estimate","provider":"configured-provider","items":[{"name":"...","grams_low":80,"grams_high":120,"kcal_low":100,"kcal_high":220}]}
```

La API de este MVP devuelve `503` hasta que se configure un proveedor real. El secreto vive solo en el gestor de credenciales del servidor. Mantén el endpoint detrás de autenticación y límites de uso al desplegar. Validar tamaño/formato, TLS, borrar temporales, usar registros mínimos y devolver rangos de incertidumbre. El MVP procesa la imagen en memoria sin retenerla. Si el proveedor falla, devolver error; nunca reemplazarlo por datos fijos.

Para desarrollo local: `python -m venv .venv`, instala `requirements.txt` y ejecuta `uvicorn app.main:app --app-dir backend`. El despliegue público no está habilitado por esta base inicial.

Separar `FoodVisionProvider.estimate(image_bytes)` del endpoint. Un `MockFoodVisionProvider` exclusivo para tests debe marcar `provider=mock` y `estimate_kind=mock`; el cliente debe rechazar ese resultado.
