'use strict';
const {test} = require('node:test');
const assert = require('node:assert/strict');
const {execFileSync} = require('node:child_process');
const fs = require('node:fs');
const path = require('node:path');
const {initializeApp} = require('firebase-admin/app');
const {getFirestore} = require('firebase-admin/firestore');
const {getStorage} = require('firebase-admin/storage');
const {getAuth} = require('firebase-admin/auth');
const project = 'demo-voicemap';
const bucket = project+'.appspot.com';
function url(key) {
  const value = process.env[key];
  assert.match(value||'',/^127\.0\.0\.1:\d+$/);
  return 'http://'+value;
}
const auth = url('FIREBASE_AUTH_EMULATOR_HOST');
const firestore = url('FIRESTORE_EMULATOR_HOST');
const storage = url('FIREBASE_STORAGE_EMULATOR_HOST');
const port = require('../firebase.json').emulators.functions.port;
const api = 'http://127.0.0.1:'+port+'/'+project+'/us-central1/api';
const app=initializeApp({projectId:project,storageBucket:bucket});
const db=getFirestore(app);
const headers = token=>token?{Authorization:'Bearer '+token}:{};
async function signIn(){
  const r = await fetch(auth+'/identitytoolkit.googleapis.com/v1/accounts:signUp?key=demo-only',
    {method:'POST',headers:{'Content-Type':'application/json'},body:'{"returnSecureToken":true}'});
  assert.equal(r.status,200);
  const {idToken,localId,refreshToken} = await r.json();
  assert.ok(idToken && localId);
  return {token:idToken,uid:localId,refreshToken};
}
const call = (token,route,data={}) => fetch(api+'/'+route,{method:'POST',
  headers:{...headers(token),'Content-Type':'application/json'},body:JSON.stringify(data)});
const key = 'd'+Date.now();
function upload(token,body,overrides={}) {
  return fetch(api+'/submit',{method:'POST',body,headers:{...headers(token),
    'Connection':'close','Content-Type':'audio/mp4','X-Draft':key,'X-Lat':'40.741','X-Lon':'-73.989',
    'X-Category':'Story',...overrides}});
}
function audio(seconds,fast=true) {
  const file=path.join(__dirname,'../.local/synthetic.m4a');
  execFileSync('ffmpeg',['-v','error','-y','-f','lavfi','-i','sine=frequency=600:sample_rate=44100',
    '-t',String(seconds),'-c:a','aac','-b:a','64k',...(fast?['-movflags','+faststart']:[]),file],{windowsHide:true});
  try{return fs.readFileSync(file);}finally{fs.unlinkSync(file);}
}
const doc = (token,name,method='GET',fields={})=>fetch(firestore+'/v1/projects/'+project+
  '/databases/(default)/documents/'+name,{method,headers:{...headers(token),'Content-Type':'application/json'},
  body:method==='PATCH'?JSON.stringify({fields}):undefined});
async function status(response,expected=200){
  const r=await response;
  assert.equal(r.status,expected);
  return r;
}

test('local-only Firebase contracts', {timeout:320000}, async t=>{
  t.after(async()=>db.terminate());
  const a=await signIn(), b=await signIn();
  const clip=audio(1.5);
  await t.test('anonymous sessions and failed auth',async()=>{
    await status(call(null,'mine'),401);
    await status(call('invalid','session'),401);
    await status(call(a.token,'session'));
    await status(call(a.token,'session'));
    await status(call(b.token,'session'));
    await status(doc(a.token,'accounts/'+a.uid));
    await status(doc(b.token,'accounts/'+a.uid),403);
    await status(doc(a.token,'accounts/'+a.uid,'PATCH',{admin:{booleanValue:true}}),403);
  });
  await t.test('session refresh retains owner identity',async()=>{
    const result=await status(fetch(auth+'/securetoken.googleapis.com/v1/token?key=demo-only',{
      method:'POST',headers:{'Content-Type':'application/json'},
      body:JSON.stringify({grant_type:'refresh_token',refresh_token:a.refreshToken})}));
    const refreshed=await result.json();
    assert.ok(refreshed.id_token && refreshed.refresh_token && refreshed.user_id===a.uid);
    await status(call(refreshed.id_token,'session'));
  });
  await t.test('disabling an account blocks previously issued sessions',async()=>{
    const disabled=await signIn();
    await status(call(disabled.token,'session'));
    await getAuth(app).updateUser(disabled.uid,{disabled:true});
    await status(call(disabled.token,'mine'),401);
  });
  await t.test('malformed, oversized, non-AAC, too long, invalid metadata',async()=>{
    await status(upload(null,clip),401);
    await status(upload(a.token,clip,{'Content-Type':'audio/mpeg'}),415);
    await status(upload(a.token,Buffer.alloc(1048577)),413);
    await status(upload(a.token,Buffer.alloc(120)),400);
    await status(upload(a.token,clip,{'X-Lat':'91'}),400);
    await status(upload(a.token,clip,{'X-Category':'admin'}),400);
    await status(upload(a.token,audio(61)),422);
  });
  await t.test('long seekable M4A with trailing index',async()=>{
    const response=await status(upload(a.token,audio(58,false),{'X-Draft':key+'1'}));
    const {id}=await response.json();
    assert.equal((await db.doc('voices/'+id).get()).get('durationMs'),58000);
    await status(call(a.token,'delete',{id}));
  });
  await t.test('incomplete writes are hidden, retry after lease expiry and resume interrupted deletion',async()=>{
    const retryKey=key+'2';
    const check=await status(fetch(api+'/check',{method:'POST',headers:{...headers(a.token),'X-Draft':retryKey}}));
    const {id}=await check.json();
    const link=db.doc('owners/'+id);
    const file=getStorage(app).bucket().file('audio/'+id+'.m4a');
    await link.set({uid:a.uid,state:'writing',updated:new Date()});
    await file.save(Buffer.from('incomplete'),{resumable:false});
    await status(call(a.token,'audio',{id}),404);
    await status(upload(a.token,clip,{'X-Draft':retryKey}),409);
    await link.update({updated:new Date(Date.now()-150000)});
    await status(upload(a.token,clip,{'X-Draft':retryKey}));
    assert.ok(Buffer.from(await (await status(call(a.token,'audio',{id}))).arrayBuffer()).equals(clip));
    await link.update({state:'deleting'});
    await db.doc('voices/'+id).delete();
    await status(call(b.token,'delete',{id}),403);
    await status(call(a.token,'delete',{id}));
    assert.ok(!(await file.exists())[0] && !(await link.get()).exists);
  });
  const result=await status(upload(a.token,clip));
  const {id}=await result.json();
  const voice=db.doc('voices/'+id);
  await t.test('retry after failure, one submission, coarse metadata, pending visibility',async()=>{
    assert.equal((await (await status(upload(a.token,clip))).json()).id,id);
    const post=(await voice.get()).data();
    const [meta]=await getStorage(app).bucket().file(post.audioRef).getMetadata();
    assert.ok(!meta.metadata?.firebaseStorageDownloadTokens);
    assert.ok(post.created && post.durationMs>=1450 && post.durationMs<1600);
    assert.equal(post.status,'pending');
    assert.ok(!('uid' in post || 'owner' in post));
    assert.notEqual(post.area.lat,40.741);
    assert.notEqual(post.area.lon,-73.989);
    const again=await status(fetch(api+'/check',{method:'POST',headers:{...headers(a.token),'X-Draft':key}}));
    assert.ok((await again.json()).done);
    assert.equal((await (await call(a.token,'mine')).json()).items.length,1);
    assert.equal((await (await call(b.token,'mine')).json()).items.length,0);
    assert.equal((await (await call(b.token,'nearby',post.area)).json()).items.length,0);
    await status(call(b.token,'delete',{id}),403);
    await status(call(b.token,'audio',{id}),403);
    await status(call(b.token,'report',{id,reason:'spam'}),403);
    assert.ok(Buffer.from(await (await status(call(a.token,'audio',{id}))).arrayBuffer()).equals(clip));
  });
  const object=storage+'/v0/b/'+bucket+'/o';
  const name=encodeURIComponent('audio/'+id+'.m4a');
  await t.test('actual Firestore and Storage rules deny bypasses',async()=>{
    for(const token of [null,a.token,b.token]){
      for(const collection of ['owners','voices','reports']){
        await status(doc(token,collection+'/'+id),403);
        await status(doc(token,collection+'/'+id,'PATCH',{status:{stringValue:'approved'}}),403);
      }
      await status(doc(token,'voices/'+id,'DELETE'),403);
      const get=await fetch(object+'/'+name+'?alt=media',{headers:headers(token)});
      assert.ok([401,403].includes(get.status),'Storage read '+get.status);
      for(const type of ['audio/mp4','text/plain']){
        const put=await fetch(object+'?uploadType=media&name='+name,{method:'POST',
          headers:{...headers(token),'Content-Type':type},body:clip});
        assert.ok([401,403].includes(put.status),'Storage write '+put.status);
      }
      const del=await fetch(object+'/'+name,{method:'DELETE',headers:headers(token)});
      assert.ok([401,403].includes(del.status),'Storage delete '+del.status);
    }
  });
  await t.test('trusted approval, bounded discovery, playback, write-once reports',async()=>{
    await voice.update({status:'approved'});
    await status(doc(b.token,'voices/'+id));
    await status(doc(null,'voices/'+id),403);
    const hits=await (await status(call(b.token,'nearby',{lat:40.741,lon:-73.989}))).json();
    assert.equal(hits.items[0].id,id);
    assert.equal((await (await call(b.token,'nearby',{lat:0,lon:0})).json()).items.length,0);
    await status(call(b.token,'audio',{id}));
    await status(call(b.token,'report',{id,reason:'admin'}),400);
    for(let i=0;i<2;i++) await status(call(b.token,'report',{id,reason:'spam'}));
    const reports=await db.collection('reports').limit(2).get();
    assert.equal(reports.size,1);
    await status(doc(a.token,reports.docs[0].ref.path),403);
    await status(doc(b.token,reports.docs[0].ref.path,'PATCH'),403);
  });
  await t.test('speech requires owner and consent even after approval',async()=>{
    await status(call(null,'transcribe',{id,consent:true}),401);
    await status(call(b.token,'transcribe',{id,consent:true}),403);
    await status(call(b.token,'transcript',{id}),403);
    await status(call(a.token,'transcribe',{id}),400);
    assert.equal((await (await status(call(a.token,'transcript',{id}))).json()).transcriptionStatus,'not_requested');
    await status(doc(a.token,'owners/'+id,'PATCH',{speech:{stringValue:'fake'}}),403);
  });
  const speech=require('./speech');
  const owner=db.doc('owners/'+id), bucketClient=getStorage(app).bucket();
  const clipDuration=(await voice.get()).get('durationMs');
  const params={db,owner,post:voice,uid:a.uid,bucket:bucketClient,
    inspect:()=>({ms:clipDuration,pcm:Buffer.alloc(16000)})};
  await t.test('provider boundary: unavailable, timeout and simultaneous retry',async()=>{
    const run=engine=>speech.transcribe({...params,engine});
    assert.equal((await run(speech.unavailable)).transcriptionStatus,'unavailable');
    if(speech.provider().name!=='disabled')
      assert.equal((await speech.runLocal(Buffer.alloc(16000),200)).sanitizedErrorCode,'timeout');
    let release,started;
    const ready=new Promise(resolve=>{started=resolve;});
    const wait=new Promise(resolve=>{release=resolve;});
    const engine={name:'test',model:'test',run:async()=>{
      started();await wait;return {transcriptionStatus:'failed',sanitizedErrorCode:'timeout'};
    }};
    const first=run(engine);
    await ready;
    assert.equal((await run(speech.unavailable)).transcriptionStatus,'processing');
    release();
    assert.equal((await first).sanitizedErrorCode,'timeout');
    assert.equal((await run(speech.unavailable)).transcriptionStatus,'unavailable');
  });
  await t.test('deletion during inference cannot resurrect private results', async()=>{
    const {id}=await (await status(upload(a.token,clip,{'X-Draft':key+'5'}))).json();
    const owner=db.doc('owners/'+id);
    const engine={name:'test',model:'test',run:async()=>{
      await status(call(a.token,'delete',{id}));
      return {transcriptionStatus:'completed',transcript:'fixture',detectedLanguage:'en'};
    }};
    const result=await speech.transcribe({...params,owner,post:db.doc('voices/'+id),engine});
    assert.equal(result.transcriptionStatus,'failed');
    assert.equal((await owner.get()).exists,false);
    assert.equal((await db.doc('runtime/speech').get()).exists,false);
  });
  await t.test('owner review, private cache, retry, invalidation and stale generation',async()=>{
    const context=require('./insights');
    const {id}=await (await status(upload(a.token,clip,{'X-Draft':key+'6'}))).json();
    const owner=db.doc('owners/'+id), post=db.doc('voices/'+id);
    const original='The train arrives at either clock.';
    const corrected='The train arrives at nine.';
    const edit={id,original,confirmed:true,reviewedTranscript:corrected};
    await status(call(a.token,'review',edit),409);
    // A synthetic speech result isolates state transitions from model installation.
    await owner.update({speech:{transcriptionStatus:'completed',transcript:original,
      audioContentHash:(await owner.get()).get('audioContentHash')}});
    await status(call(null,'review',edit),401);
    await status(call(b.token,'review',edit),403);
    await status(call(a.token,'review',{...edit,confirmed:false}),400);
    await status(call(a.token,'review',{...edit,reviewedTranscript:'ok'}),422);
    await status(call(a.token,'review',{...edit,reviewedTranscript:'x'.repeat(1601)}),400);
    await status(call(a.token,'insights',{id}),409);
    const save=async data=>(await status(call(a.token,'review',{...edit,...data}))).json();
    const {revision}=await save({});
    await status(call(b.token,'insights',{id,revision}),403);
    await status(call(a.token,'review',edit),409);
    await status(doc(a.token,'owners/'+id,'PATCH',{insights:{stringValue:'forged'}}),403);
    const link=(await owner.get()).data();
    assert.equal(link.speech.transcript,original);
    assert.equal(link.review.reviewedTranscript,corrected);
    assert.ok(!link.insights);
    let calls=0;
    const success={insightsStatus:'completed',summary:'Train at nine',tags:['train'],
      suggestedCategory:'Story',contextualResponse:'What about the train?'};
    const run=(rev,fn,version='test')=>context.generate({db,owner,uid:a.uid,body:{revision:rev},
      engine:{modelIdentifier:'mock',promptVersion:version,generate:async text=>{
        calls++;return fn(text);
      }}});
    assert.equal((await run(revision,()=>{throw Error('offline');})).insightsStatus,'unavailable');
    assert.equal((await run(revision,()=>({insightsStatus:'failed',sanitizedErrorCode:'timeout'}))).insightsStatus,'failed');
    await run(revision,async text=>{
      assert.equal(text,corrected);
      assert.equal((await run(revision,()=>success)).insightsStatus,'processing');
      assert.equal((await speech.transcribe({...params,engine:speech.unavailable})).sanitizedErrorCode,'busy');
      return success;
    });
    assert.equal((await run(revision,()=>success)).summary,success.summary);
    assert.equal(calls,3);
    await run(revision,()=>success,'v2');
    assert.equal(calls,4);
    await post.update({status:'approved'});
    const publicView=await (await status(call(b.token,'nearby',(await post.get()).get('area')))).json();
    assert.ok(publicView.items.some(item=>item.id===id));
    assert.ok(publicView.items.every(item=>!item.review && !item.insights && !item.summary));
    await status(call(b.token,'transcript',{id}),403);
    const changed=await save({revision,reviewedTranscript:'The train arrived early.'});
    assert.ok(!(await owner.get()).get('insights'));
    await status(call(a.token,'insights',{id,revision}),409);
    await assert.rejects(run(changed.revision,async()=>{
      await save({revision:changed.revision,reviewedTranscript:'The train arrived at nine.'});
      return success;
    }),{status:409});
    assert.ok(!(await owner.get()).get('insights'));
    const current=(await owner.get()).get('review.revision');
    await run(current,()=>success);
    await status(call(a.token,'delete',{id}));
    assert.ok(!(await owner.get()).exists);
    assert.ok(!(await db.doc('runtime/speech').get()).exists);
  });
  await t.test('missing or replaced audio cannot be transcribed',async()=>{
    const file=bucketClient.file('audio/'+id+'.m4a');
    await file.delete();
    for(const replace of [false,true]) {
      if(replace) await file.save(Buffer.from('corrupt'),{resumable:false});
      const r=await status(call(a.token,'transcribe',{id,consent:true}));
      assert.equal((await r.json()).sanitizedErrorCode,'invalid_audio');
    }
  });
  const fixture=name=>path.join(__dirname,'../.local/fixture-'+name+'.m4a');
  await t.test('real offline speech: silence, English, persistence, reuse and deletion',
    {skip:speech.provider().name==='disabled'||!fs.existsSync(fixture('en'))},async()=>{
    for(const name of ['silent','en']){
      const input=fs.readFileSync(fixture(name));
      const {id}=await (await status(upload(a.token,input,{'X-Draft':key+(name==='en'?'4':'3')}))).json();
      const request=async()=> (await status(call(a.token,'transcribe',{id,consent:true}))).json();
      const r=await request();
      const link=db.doc('owners/'+id);
      if(name==='silent') assert.equal(r.sanitizedErrorCode,'no_speech');
      else {
        assert.equal(r.transcriptionStatus,'completed',r.sanitizedErrorCode);
        assert.equal(r.detectedLanguage,'en');
        assert.ok(r.transcript.toLowerCase().includes('train'));
        const time=(await link.get()).get('speech.transcribedAt');
        assert.deepEqual(await (await status(call(a.token,'transcript',{id}))).json(),
          {...r,insightsStatus:'review_required'});
        assert.deepEqual(await request(),r);
        assert.ok((await link.get()).get('speech.transcribedAt').isEqual(time));
        const data=(await db.doc('voices/'+id).get()).data();
        assert.equal(data.status,'pending');
        assert.ok(!data.speech && !data.transcript);
        await status(call(b.token,'transcript',{id}),403);
        await status(call(a.token,'insights',{id}),409);
        const edit={id,confirmed:true,original:r.transcript,
          reviewedTranscript:"Good morning. The train arrives at the station at nine o'clock."};
        const saved=await (await status(call(a.token,'review',edit))).json();
        if(process.env.VOICEMAP_TEST_OLLAMA==='1') {
          const generate=async()=> (await status(call(a.token,'insights',{id,revision:saved.revision}))).json();
          const output=await generate();
          assert.equal(output.insightsStatus,'completed',output.sanitizedErrorCode);
          assert.ok(output.summary && output.contextualResponse && output.tags.length);
          const at=(await link.get()).get('insights.generatedAt');
          assert.deepEqual(await generate(),output);
          assert.ok((await link.get()).get('insights.generatedAt').isEqual(at));
          const fresh=(await db.doc('voices/'+id).get()).data();
          assert.equal(fresh.status,'pending');
          assert.equal(fresh.category,'Story');
          assert.ok(!fresh.insights && !fresh.review);
        }
      }
      if(name==='silent') await status(call(a.token,'review',{id,confirmed:true,
        reviewedTranscript:'A made up statement.'}),409);
      await status(call(a.token,'delete',{id}));
      assert.ok(!(await link.get()).exists);
      await status(call(a.token,'transcript',{id}),403);
    }
  });
  await t.test('owner deletion removes audio and metadata; replay safe',async()=>{
    await status(call(a.token,'delete',{id}));
    await status(call(a.token,'delete',{id}));
    await status(call(a.token,'audio',{id}),404);
    assert.equal((await voice.get()).exists,false);
    assert.equal((await db.doc('owners/'+id).get()).exists,false);
    assert.equal((await getStorage(app).bucket().file('audio/'+id+'.m4a').exists())[0],false);
  });
});
