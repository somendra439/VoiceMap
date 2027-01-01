'use strict';

const {createHash,randomUUID}=require('node:crypto');
const {FieldValue}=require('firebase-admin/firestore');
const {local,fail}=require('./ollama');
const hash=text=>createHash('sha256').update(text).digest('hex');
const reject=status=>{throw Object.assign(new Error('Rejected'),{status});};

function eligible(link) {
  const speech=link.get('speech');
  return speech?.transcriptionStatus==='completed' && !!speech.transcript &&
    !!link.get('audioContentHash') && speech.audioContentHash===link.get('audioContentHash');
}
function owned(link,uid) {
  if(link.get('uid')!==uid || link.get('state')!=='ready') reject(403);
  if(!eligible(link)) reject(409);
}

function state(link,engine=local) {
  if(!eligible(link)) return {};
  const review=link.get('review');
  if(!review || review.originalHash!==hash(link.get('speech.transcript')))
    return {insightsStatus:'review_required'};
  const current={reviewedTranscript:review.reviewedTranscript,revision:review.revision};
  const data=link.get('insights');
  if(!data || data.sourceTranscriptHash!==hash(review.reviewedTranscript) ||
     data.modelIdentifier!==engine.modelIdentifier || data.promptVersion!==engine.promptVersion)
    return {...current,insightsStatus:'not_requested'};
  if(data.insightsStatus==='processing' && data.until<=Date.now()) return {...current,...fail('timeout')};
  const {insightsStatus,summary,tags,suggestedCategory,contextualResponse,sanitizedErrorCode}=data;
  return {...current,insightsStatus,summary,tags,suggestedCategory,contextualResponse,sanitizedErrorCode};
}

async function review({db,owner,uid,body}) {
  const text=body.reviewedTranscript;
  if(body.confirmed!==true || typeof text!=='string' || text.length>1600 ||
     /[\u0000-\u0008\u000b-\u001f\u007f\u202a-\u202e\u2066-\u2069]/u.test(text)) reject(400);
  const clean=text.trim();
  if((clean.match(/[\p{L}\p{N}]/gu)||[]).length<8) reject(422);
  return db.runTransaction(async tx=>{
    const link=await tx.get(owner);
    owned(link,uid);
    const current=state(link);
    if(body.original!==link.get('speech.transcript') ||
       (body.revision??null)!==(current.revision??null)) reject(409);
    if(clean===current.reviewedTranscript) return current;
    const revision=randomUUID();
    tx.update(owner,{review:{reviewedTranscript:clean,revision,
      originalHash:hash(body.original),transcriptReviewedAt:FieldValue.serverTimestamp()},
      insights:FieldValue.delete()});
    return {reviewedTranscript:clean,revision,insightsStatus:'not_requested'};
  });
}

async function generate({db,owner,uid,body,engine=local}) {
  const lock=db.doc('runtime/speech'), job=randomUUID();
  const work=await db.runTransaction(async tx=>{
    const [link,lease]=await tx.getAll(owner,lock);
    owned(link,uid);
    const current=state(link,engine);
    if(!current.revision || current.revision!==body.revision) reject(409);
    if(['processing','completed'].includes(current.insightsStatus)) return {result:current};
    if(lease.get('until')>Date.now()) return {result:{...current,...fail('busy')}};
    const pending={job,until:Date.now()+130000};
    const source=current.reviewedTranscript;
    const identity={sourceTranscriptHash:hash(source),modelIdentifier:engine.modelIdentifier,
      promptVersion:engine.promptVersion};
    tx.set(lock,pending);
    tx.update(owner,{insights:{...identity,...pending,insightsStatus:'processing'}});
    return {source,identity};
  });
  if(work.result) return work.result;
  let result;
  try { result=await engine.generate(work.source); }
  catch { result=fail('unavailable'); }
  const saved=await db.runTransaction(async tx=>{
    const [link,lease]=await tx.getAll(owner,lock);
    if(lease.get('job')!==job) return false;
    tx.delete(lock);
    if(link.get('uid')!==uid || link.get('state')!=='ready' || !eligible(link) ||
       link.get('insights.job')!==job || state(link,engine).revision!==body.revision) return false;
    const insights={...work.identity,...result};
    if(result.insightsStatus==='completed') insights.generatedAt=FieldValue.serverTimestamp();
    tx.update(owner,{insights});
    return true;
  });
  if(!saved) reject(409);
  return {...result,reviewedTranscript:work.source,revision:body.revision};
}
module.exports={state,review,generate};
