import {readFile} from 'node:fs/promises';
import {pathToFileURL} from 'node:url';

// Files contain independently weighed references and archived endpoint responses.
// Each component appears once per reference meal, with optional names used by older clients.
export function evaluate(cases, responses) {
  if (!cases.length) throw Error('Se necesita al menos un plato de referencia.');
  let matched=0, expected=0, predicted=0, gramsError=0, kcalError=0, covered=0, width=0;
  const seen=new Set();
  for (const plate of cases) {
    const result=responses[plate.id];
    if (!plate.id || seen.has(plate.id) || !Number.isFinite(plate.kcal) || plate.kcal<0 ||
        !Array.isArray(plate.parts) || result?.estimate_kind!=='estimate' || !Array.isArray(result.items)) {
      throw Error('Caso o respuesta inválidos: '+plate.id);
    }
    seen.add(plate.id);
    const byName=new Map();
    const grams=new Map();
    for (const part of plate.parts) {
      if (!part.id || !Number.isFinite(part.grams) || part.grams<=0) throw Error('Referencia inválida');
      for (const alias of [part.id,...(part.aliases||[])]) {
        const key=alias.trim().toLowerCase();
        if (byName.has(key)) throw Error('Alias repetido en '+plate.id);
        byName.set(key,part.id);
      }
    }
    expected+=plate.parts.length;
    let low=0,high=0;
    const labels=new Set();
    for (const item of result.items) {
      if (typeof item.name!=='string' || ![item.grams_low,item.grams_high,item.kcal_low,item.kcal_high].every(Number.isFinite) ||
          item.grams_low<0 || item.grams_high<item.grams_low || item.kcal_low<0 || item.kcal_high<item.kcal_low) throw Error('Estimación inválida');
      const name=(item.catalog_id??item.name).trim().toLowerCase();
      const id=byName.get(name);
      labels.add(id??name);
      if (id) grams.set(id,(grams.get(id)||0)+(item.grams_low+item.grams_high)/2);
      low+=item.kcal_low;
      high+=item.kcal_high;
    }
    predicted+=labels.size;
    matched+=grams.size;
    for (const part of plate.parts) gramsError+=Math.abs((grams.get(part.id)||0)-part.grams);
    kcalError+=Math.abs((low+high)/2-plate.kcal);
    covered+=Number(low<=plate.kcal && plate.kcal<=high);
    width+=high-low;
  }
  return {plates:cases.length,precision:predicted?matched/predicted:null,recall:expected?matched/expected:null,
    meanAbsoluteGramsPerReference:expected?gramsError/expected:null,meanAbsoluteKcalPerPlate:kcalError/cases.length,
    kcalIntervalCoverage:covered/cases.length,meanIntervalWidthKcal:width/cases.length};
}
if (process.argv[1] && import.meta.url===pathToFileURL(process.argv[1]).href) {
  const [reference,before,after]=process.argv.slice(2);
  if (!after) throw Error('Uso: node backend/evaluate.mjs referencias.json anterior.json nueva.json');
  const load=async path=>JSON.parse(await readFile(path,'utf8'));
  const cases=await load(reference);
  console.table({anterior:evaluate(cases,await load(before)),nueva:evaluate(cases,await load(after))});
}
