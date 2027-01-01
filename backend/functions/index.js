'use strict';
const { onRequest } = require('firebase-functions/v2/https');
const { initializeApp } = require('firebase-admin/app');
const { getAuth } = require('firebase-admin/auth');
const { getFirestore, FieldValue } = require('firebase-admin/firestore');
const { getStorage } = require('firebase-admin/storage');
const { createHash } = require('node:crypto');
const { spawnSync } = require('node:child_process');
const speech = require('./speech');
const insights = require('./insights');

const project = 'demo-voicemap';
const maxBytes = 1024 * 1024;
const stamp = () => FieldValue.serverTimestamp();
const hash = value => createHash('sha256').update(value).digest('hex');
function requireThat(ok, code = 400) {
  if (!ok) throw Object.assign(new Error('Rejected'), {status:code});
}

// Do not even construct an admin client unless all services are local.
let services;
function local() {
  const env = process.env;
  requireThat(env.FUNCTIONS_EMULATOR === 'true' && env.GCLOUD_PROJECT === project, 503);
  for (const key of ['FIREBASE_AUTH_EMULATOR_HOST','FIRESTORE_EMULATOR_HOST','FIREBASE_STORAGE_EMULATOR_HOST']) {
    requireThat(/^127\.0\.0\.1:\d+$/.test(env[key]),503);
  }
  if (!services) {
    const app = initializeApp({projectId:project, storageBucket:project+'.appspot.com'});
    services = {db:getFirestore(app), bucket:getStorage(app).bucket(), auth:getAuth(app)};
  }
  return services;
}

function snap(lat, lon) {
  requireThat(Number.isFinite(lat) && Math.abs(lat)<=90 && Number.isFinite(lon) && Math.abs(lon)<=180);
  const r = 6371.0088, rows = Math.round(Math.PI*r);
  const row = Math.min(rows-1,Math.floor((lat+90)*rows/180));
  const center = (row+0.5)*180/rows-90;
  const cols = Math.round(2*Math.PI*r*Math.cos(center*Math.PI/180));
  const col = lon===180 ? 0 : Math.min(cols-1, Math.floor((lon+180)*cols/360));
  return {lat:center,lon:row===0 || row===rows-1 ? 0 : (col+0.5)*360/cols-180};
}

function inspect(bytes) {
  requireThat(bytes?.length>=32 && bytes.length<=maxBytes && bytes.toString('ascii',4,8)==='ftyp');
  // Bound parsing and decoding separately. The cache protocol permits seeking to a trailing MP4 index.
  const run = (exe,args,limit) => {
    const child = spawnSync(exe,['-v','fatal','-protocol_whitelist','cache,pipe','-read_ahead_limit','-1','-f','mov',...args],
      {input:bytes, timeout:8000, maxBuffer:limit, windowsHide:true});
    requireThat(child.error?.code!=='ENOENT',503);
    requireThat(!child.error && child.status===0 && !child.stderr.length,422);
    return child.stdout;
  };
  const meta = JSON.parse(run('ffprobe',['-show_streams','-show_format','-of','json','cache:pipe:0'],32768));
  const s = meta.streams[0];
  requireThat(meta.streams.length===1 && s.codec_name==='aac' && s.profile==='LC' &&
    s.channels===1 && s.sample_rate==='44100',422);
  // Native MediaRecorder does not attach geotags. Reject known tags if supplied.
  for (const tags of [meta.format.tags,s.tags]) {
    requireThat(!Object.keys(tags || {}).some(k=>/location|gps|latitude|longitude/i.test(k)),422);
  }
  const ms = Math.round(1000*Number(meta.format.duration));
  requireThat(ms>0 && ms<=60000,422);
  const pcm = run('ffmpeg',['-xerror','-i','cache:pipe:0','-t','61','-ar','16000','-f','s16le','pipe:1'],2000000);
  const decoded = pcm.length/32;
  requireThat(decoded>0 && decoded<=60000 && Math.abs(decoded-ms)<100,422);
  return {ms,pcm};
}

function draftId(req, uid) {
  const key = req.get('X-Draft');
  requireThat(/^d[0-9]{12,20}$/.test(key));
  return hash(uid+':'+key);
}

async function submit(req, uid, db, bucket) {
  const id = draftId(req,uid);
  const category = req.get('X-Category');
  requireThat(['Story','Place','Thought'].includes(category));
  requireThat(req.get('X-Lat') && req.get('X-Lon'));
  const area = snap(Number(req.get('X-Lat')),Number(req.get('X-Lon')));
  requireThat(req.is('audio/mp4'),415);
  requireThat(req.rawBody.length<=maxBytes,413);
  const post = db.doc('voices/'+id), owner = db.doc('owners/'+id);
  const audioRef = 'audio/'+id+'.m4a';
  const before = await owner.get();
  if (before.exists && before.get('state')==='ready') return {id};
  const {ms:durationMs} = inspect(req.rawBody);
  // Only one writer can own this storage path. A crashed emulator can
  // retry the same operation after the function timeout.
  const write = await db.runTransaction(async tx=>{
    const current = await tx.get(owner);
    if (current.exists) {
      requireThat(current.get('uid')===uid,403);
      if (current.get('state')==='ready') return false;
      requireThat(current.get('state')==='writing' && Date.now()-current.get('updated').toMillis()>130000,409);
    }
    tx.set(owner,{uid,state:'writing',updated:stamp()});
    return true;
  });
  if (!write) return {id};
  const file = bucket.file(audioRef);
  try {
    await file.save(req.rawBody,{resumable:false,contentType:'audio/mp4',
      metadata:{cacheControl:'private,no-store'}});
    const batch = db.batch();
    batch.set(post,{title:'Test '+category.toLowerCase(),category,area,durationMs,audioRef,
      created:stamp(),status:'pending'});
    batch.update(owner,{state:'ready',updated:stamp(),audioContentHash:hash(req.rawBody)});
    await batch.commit();
  } catch (error) {
    // A lost commit response must never cause removal of a committed file.
    if ((await owner.get()).get('state')==='writing') {
      await file.delete({ignoreNotFound:true});
      await owner.delete();
    }
    throw error;
  }
  return {id};
}

function view(doc) {
  const {title,category,durationMs,status,area,created} = doc.data();
  return {id:doc.id,title,category,durationMs,status,area,created:created.toMillis()};
}

async function route(req,res) {
  const {db,bucket,auth} = local();
  requireThat(req.method==='POST',405);
  const token = /^Bearer (\S+)$/.exec(req.get('Authorization')||'')?.[1];
  requireThat(token,401);
  const claims = await auth.verifyIdToken(token).catch(()=>null);
  requireThat(claims?.firebase?.sign_in_provider==='anonymous' && /^[A-Za-z0-9_-]{1,128}$/.test(claims.uid),401);
  const uid = claims.uid;
  const path = req.path;
  if (path==='/session') {
    const user = await auth.getUser(uid).catch(()=>null);
    requireThat(user && !user.disabled,401);
    await db.doc('accounts/'+uid).create({created:stamp()}).catch(e=>{if(e.code!==6)throw e;});
    return {ok:true};
  }
  requireThat((await db.doc('accounts/'+uid).get()).exists,401);
  if (path==='/submit') return submit(req,uid,db,bucket);
  if (path==='/check') {
    const id = draftId(req,uid);
    const link = await db.doc('owners/'+id).get();
    return {id,done:link.exists && link.get('state')==='ready'};
  }
  if (path==='/mine') {
    const links = await db.collection('owners').where('uid','==',uid).limit(30).get();
    const refs = links.docs.filter(d=>d.get('state')==='ready').map(d=>db.doc('voices/'+d.id));
    const docs = refs.length ? await db.getAll(...refs) : [];
    return {items:docs.filter(d=>d.exists).map(view).sort((a,b)=>b.created-a.created)};
  }
  if (path==='/nearby') {
    const {lat} = snap(req.body.lat,req.body.lon);
    const docs = await db.collection('voices').where('status','==','approved')
      .where('area.lat','>=',lat-0.046).where('area.lat','<=',lat+0.046)
      .orderBy('area.lat').limit(120).get();
    return {items:docs.docs.map(view)};
  }
  const id = req.body?.id;
  requireThat(typeof id==='string' && /^[a-f0-9]{64}$/.test(id));
  const owner=db.doc('owners/'+id), post=db.doc('voices/'+id);
  if(path==='/review') return insights.review({db,owner,uid,body:req.body});
  if(path==='/insights') return insights.generate({db,owner,uid,body:req.body});
  if(path==='/transcribe' || path==='/transcript') {
    const link=await owner.get();
    requireThat(link.get('uid')===uid && link.get('state')==='ready',403);
    if(path==='/transcript') return {...speech.visible(link.get('speech')),...insights.state(link)};
    requireThat(req.body.consent===true);
    return speech.transcribe({db,bucket,owner,post,uid,inspect});
  }
  if (path==='/delete') {
    const remove = await db.runTransaction(async tx=>{
      const link=await tx.get(owner);
      if (!link.exists) return false;
      requireThat(link.get('uid')===uid,403);
      requireThat(link.get('state')!=='writing',409);
      tx.update(owner,{state:'deleting'});
      tx.delete(post);
      return true;
    });
    if (remove) {
      await bucket.file('audio/'+id+'.m4a').delete({ignoreNotFound:true});
      await owner.delete();
    }
    return {ok:true};
  }
  const doc = await post.get();
  requireThat(doc.exists,404);
  const approved = doc.get('status')==='approved';
  if (path==='/audio') {
    requireThat(approved || (await owner.get()).get('uid')===uid,403);
    res.type('audio/mp4');
    const stream = bucket.file(doc.get('audioRef')).createReadStream();
    stream.on('error',()=>res.headersSent ? res.destroy() : res.sendStatus(502));
    stream.pipe(res);
    return;
  }
  requireThat(path==='/report',404);
  requireThat(approved,403);
  requireThat(['unsafe','spam','other'].includes(req.body.reason));
  await db.doc('reports/'+hash(uid+':'+id)).create({
    reporter:uid,voice:id,reason:req.body.reason,created:stamp()
  }).catch(e=>{if(e.code!==6)throw e;});
  return {ok:true};
}

exports.api = onRequest({timeoutSeconds:120},async (req,res)=>{
  res.set('Cache-Control','no-store');
  try {
    const result = await route(req,res);
    if(result) res.json(result);
  } catch (error) {
    const status = [400,401,403,404,405,409,413,415,422,503].includes(error.status) ? error.status : 500;
    res.status(status).json({error:'Request failed'});
  }
});
