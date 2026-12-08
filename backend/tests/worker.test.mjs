import test from 'node:test';
import assert from 'node:assert/strict';
import {estimateWithGroq, handle, validateItems} from '../worker.mjs';

const allow = {limit: async () => ({success:true})};
const env = {GROQ_API_KEY:'explicit-test-fixture',PER_CLIENT:allow,ALL_PHOTOS:allow};
const url = 'https://example.test/v1/food-estimates';
// Synthetic signature for transport tests. No real meal or recognition is claimed.
const photo = new Blob([Uint8Array.of(137,80,78,71,13,10,26,10)],{type:'image/png'});
const row = {name:'Prueba', grams_low:80, grams_high:120, kcal_low:70, kcal_high:130};
async function request(image = photo) {
  const form = new FormData(); form.append('image',image,'test.png');
  const encoded = new Response(form);
  const body = await encoded.arrayBuffer();
  return new Request(url,{method:'POST',body,headers:{
    'content-type':encoded.headers.get('content-type'),'content-length':String(body.byteLength)}});
}
test('missing key never produces results',async()=>{
  assert.equal((await handle(await request(),{})).status,503);
});
test('valid upload uses injected provider only in test',async()=>{
  const res=await handle(await request(),env,async()=>({provider:'mock',estimate_kind:'mock',items:[]}));
  assert.equal((await res.json()).estimate_kind,'mock');
});
test('rejects disguised and oversized files',async()=>{
  assert.equal((await handle(await request(new Blob(['text'],{type:'image/png'})),env)).status,415);
  const req=await request(); req.headers.set('content-length','9000000');
  assert.equal((await handle(req,env)).status,413);
});
test('rate limit prevents upstream call',async()=>{
  assert.equal((await handle(await request(),{...env,PER_CLIENT:{limit:async()=>({success:false})}})).status,429);
});
test('Groq contract, no-food result and bounds',async()=>{
  const send=async(url,options)=>{
    assert.equal(url,'https://api.groq.com/openai/v1/chat/completions');
    assert.equal(options.headers.Authorization,'Bearer explicit-test-fixture');
    const req=JSON.parse(options.body);
    assert.match(req.messages[0].content[1].image_url.url,/^data:image\/png;base64,/);
    return Response.json({choices:[{message:{content:JSON.stringify({items:[]})}}]});
  };
  assert.deepEqual(await estimateWithGroq(photo,env,send),{provider:'groq',estimate_kind:'estimate',items:[]});
  assert.deepEqual(validateItems({items:[row]}),[row]);
  assert.throws(()=>validateItems({items:[{...row,kcal_high:0}]}));
  assert.throws(()=>validateItems({items:[{...row,grams_low:'80'}]}));
});
test('upstream rate limits, authentication and malformed output never create estimates',async()=>{
  for (const [reply, expected] of [[new Response(null,{status:429}),429],
    [new Response(null,{status:401}),503],[Response.json({choices:[]}),502]]) {
    const res=await handle(await request(),env,(image,e)=>estimateWithGroq(image,e,async()=>reply));
    assert.equal(res.status,expected);
    assert.equal((await res.json()).items,undefined);
  }
});

test('known foods use the Colombian catalog and preserve the legacy range contract',()=>{
  const [plate] = validateItems({items:[{...row,catalog_id:'queso',kcal_low:0,kcal_high:1}]});
  assert.equal(plate.name,'Queso costeño');
  assert.equal(plate.kcal_low,Math.floor(303*row.grams_low/100));
  assert.equal(plate.kcal_high,Math.ceil(303*row.grams_high/100));
  assert.deepEqual(validateItems({items:[{...row,catalog_id:'extra'}]}),[row]);
});

test('the evaluation penalizes missed foods and counts interval width',async()=>{
  const {evaluate}=await import('../evaluate.mjs');
  const refs=[{id:'test',kcal:110,parts:[{id:'one',grams:100,aliases:['Prueba']},{id:'two',grams:50}]}];
  const metrics=evaluate(refs,{test:{estimate_kind:'estimate',items:[row]}});
  assert.equal(metrics.recall,0.5);
  assert.equal(metrics.meanAbsoluteGramsPerReference,25);
  assert.equal(metrics.kcalIntervalCoverage,1);
  assert.equal(metrics.meanIntervalWidthKcal,60);
});
