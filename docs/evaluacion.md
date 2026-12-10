# Evaluación de las estimaciones por foto

Para una comprobación individual, abre **Mi cocina → Prueba con báscula** en Android. Después de analizar la imagen, introduce los pesos medidos y pulsa **Guardar y comparar**. El historial conserva el rango original en gramos, junto con los alimentos omitidos o detectados de más.

El informe de **Exportar pruebas** usa el formato `nutrilens.weighed-trials/1`. Cada alimento lleva el peso de báscula, el intervalo de la IA y su punto medio. `ai_minus_measured_g` positivo indica sobreestimación. Para medir el sesgo de porciones, agrupa los casos `matched` por alimento. Cuenta aparte los alimentos omitidos (`missed`, sin estimación) y los detectados de más (`extra`, peso real cero). Un valor `null` indica que la medida no corresponde. El informe sirve para analizar los errores observados. La comparación reproducible entre dos modelos requiere también las fotos originales y sus respuestas.

Reúne fotos cedidas para la evaluación, pesa por separado la parte comestible de cada componente servido y registra la receta, incluido el aceite utilizado. Calcula las kcal de referencia de la ración a partir de la receta pesada y sus fichas nutricionales. Reserva hogares y preparaciones completos para la evaluación final. Usa las mismas fotos y referencias para ambas versiones. Documenta modelo, fecha y versión del Worker. El diario no recopila imágenes para este fin.

El evaluador trabaja localmente. El archivo de referencias contiene una lista de objetos con `id` de foto, `kcal` totales y `parts` con `id` de ingrediente, `grams` y `aliases` opcionales. Cada archivo de resultados contiene un objeto que asocia esos mismos identificadores de foto con las respuestas originales del servidor. Reúne apariciones del mismo ingrediente en una sola referencia. Define el criterio de equivalencia de nombres antes de comparar. Registra también las fotos que el servicio no pudo procesar y su tasa de fallos. Para una foto sin comida, usa cero kcal y una lista vacía de componentes.

```sh
node backend/evaluate.mjs referencias.json respuestas-anteriores.json respuestas-nuevas.json
```

La salida compara precisión y sensibilidad en el reconocimiento, error absoluto medio de gramos por ingrediente de referencia (cero gramos predichos si se omitió), error medio absoluto de kcal por plato, cobertura y anchura de los intervalos de kcal. Usa los puntos medios para los errores absolutos. Revisa también los resultados por preparación. Un intervalo ancho puede cubrir más casos aun cuando proporcione poca información.

Una imagen ilustrativa sirve para comprobar el funcionamiento de la aplicación. Medir el error de peso y energía requiere platos reales pesados y referencias independientes.
