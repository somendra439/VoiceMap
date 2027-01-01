'use strict';
const {spawn,spawnSync} = require('node:child_process');
const {existsSync} = require('node:fs');
const {join, resolve} = require('node:path');
const {createHash, randomUUID} = require('node:crypto');
const {FieldValue} = require('firebase-admin/firestore');

const root = resolve(__dirname, '..');
const python = join(root, '.local', 'whisper', 'Scripts', 'python.exe');
const model = 'base-ebe41f70-int8-v1';
const failure = sanitizedErrorCode => ({
  transcriptionStatus: sanitizedErrorCode === 'unavailable' ? 'unavailable' : 'failed',
  sanitizedErrorCode
});
const unavailable = {name:'disabled', model, run:async()=>failure('unavailable')};

function runLocal(pcm, timeout=75000) {
  return new Promise(resolve => {
    const env = Object.fromEntries(Object.entries(process.env).filter(([key]) =>
      /^(SYSTEMROOT|WINDIR|TEMP|TMP|PATH|NUMBER_OF_PROCESSORS)$/i.test(key)));
    Object.assign(env, {HF_HUB_OFFLINE:'1', HF_HUB_DISABLE_TELEMETRY:'1', OMP_NUM_THREADS:'4'});
    const child = spawn(python, ['-I','-B',join(root,'speech','infer.py')], {
      cwd:root, env, windowsHide:true, stdio:['pipe','pipe','ignore']
    });
    let output = '', stopped;
    const stop = code => {
      if(stopped || child.exitCode!==null || !child.pid) return;
      stopped=code;
      // Windows venv launchers can start a second interpreter. Limit cleanup
      // to this worker tree, using only the OS-assigned child PID.
      if(process.platform==='win32' && process.env.SystemRoot) {
        const killed=spawnSync(join(process.env.SystemRoot,'System32','taskkill.exe'),
          ['/PID',String(child.pid),'/T','/F'],{windowsHide:true,stdio:'ignore',timeout:3000});
        if(killed.status===0) return;
      }
      child.kill();
    };
    const timer = setTimeout(()=>stop('timeout'),timeout);
    child.stdin.on('error',()=>{}); // early exit is handled by close
    child.stdout.setEncoding('utf8').on('data', chunk=>{
      if (output.length+chunk.length > 65536) stop('unavailable');
      else output+=chunk;
    });
    child.on('error',()=>{clearTimeout(timer); resolve(failure('unavailable'));});
    child.on('close',code=>{
      clearTimeout(timer);
      if(stopped || code!==0) return resolve(failure(stopped || 'unavailable'));
      try {
        const {transcript,detectedLanguage,error} = JSON.parse(output);
        if(error==='no_speech') return resolve(failure(error));
        if(typeof transcript==='string' && transcript.trim() && transcript.length<=8000 &&
          typeof detectedLanguage==='string' && /^[a-z]{2,3}$/.test(detectedLanguage)) {
          return resolve({transcriptionStatus:'completed', transcript, detectedLanguage});
        }
      } catch { /* never forward worker diagnostics */ }
      resolve(failure('unavailable'));
    });
    child.stdin.end(pcm);
  });
}

function provider() {
  const ready = existsSync(python) && ['model.bin','config.json','tokenizer.json','vocabulary.txt']
    .every(file=>existsSync(join(root,'.local','base',file)));
  return ready ? {name:'faster-whisper',model,run:runLocal} : unavailable;
}

const reject = status=>{throw Object.assign(new Error('Rejected'),{status});};
function visible(result) {
  if(!result) return {transcriptionStatus:'not_requested'};
  if(result.transcriptionStatus==='processing' && result.until<=Date.now()) return failure('timeout');
  const {transcriptionStatus,transcript,detectedLanguage,sanitizedErrorCode}=result;
  return {transcriptionStatus,transcript,detectedLanguage,sanitizedErrorCode};
}

async function readAudio(file) {
  const chunks=[];
  let size=0;
  const stream=file.createReadStream({decompress:false});
  const timer=setTimeout(()=>stream.destroy(new Error('Read timeout')),10000);
  try {
    for await(const chunk of stream) {
      size+=chunk.length;
      if(size>1048576) reject(413);
      chunks.push(chunk);
    }
    return Buffer.concat(chunks,size);
  } finally { clearTimeout(timer); }
}

// One shared lease across Functions emulator processes. No audio or identity in the lock.
async function transcribe({db,bucket,owner,post,uid,inspect,engine=provider()}) {
  const lock=db.doc('runtime/speech'), job=randomUUID();
  const work=await db.runTransaction(async tx=>{
    const [link,voice,lease]=await tx.getAll(owner,post,lock);
    if(link.get('uid')!==uid) reject(403);
    if(link.get('state')!=='ready' || !voice.exists) reject(409);
    const digest=link.get('audioContentHash');
    if(!digest) return {result:failure('invalid_audio')};
    const previous=link.get('speech');
    if(previous?.transcriptionStatus==='processing' && previous.until>Date.now())
      return {result:visible(previous)};
    if(lease.get('until')>Date.now()) return {result:failure('busy')};
    const pending={job,until:Date.now()+130000};
    tx.set(lock,pending);
    tx.update(owner,{speech:{...pending,transcriptionStatus:'processing'}});
    return {digest,previous,duration:voice.get('durationMs')};
  });
  if(work.result) return work.result;

  let result;
  try {
    const bytes=await readAudio(bucket.file('audio/'+post.id+'.m4a'));
    if(createHash('sha256').update(bytes).digest('hex')!==work.digest) reject(422);
    const {ms,pcm}=inspect(bytes);
    if(ms!==work.duration) reject(422);
    const old=work.previous;
    if(old?.transcriptionStatus==='completed' && old.transcriptionModel===engine.model &&
       old.transcriptionProvider==='faster-whisper' && old.audioContentHash===work.digest &&
       (engine.name==='disabled' || engine.name===old.transcriptionProvider)) {
      result=old;
    } else {
      result=await engine.run(pcm);
      if(result.transcriptionStatus==='completed') Object.assign(result,{
        audioContentHash:work.digest,transcriptionProvider:engine.name,
        transcriptionModel:engine.model,transcribedAt:FieldValue.serverTimestamp()
      });
    }
  } catch (err) {
    result=failure(err.status===503?'unavailable':'invalid_audio');
  }
  return db.runTransaction(async tx=>{
    const [link,lease]=await tx.getAll(owner,lock);
    if(lease.get('job')!==job) return failure('timeout');
    tx.delete(lock);
    if(link.get('state')!=='ready'||link.get('uid')!==uid||link.get('speech.job')!==job ||
       link.get('audioContentHash')!==work.digest) return failure('invalid_audio');
    tx.update(owner,{speech:result});
    return visible(result);
  });
}
module.exports={transcribe,visible,provider,unavailable,runLocal};
