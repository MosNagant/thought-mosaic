export const DEFAULT_TAGS = ['Street observation', 'Figure poses', 'Drawing reference', 'Everyday ideas'];
export const CATEGORIES = [
  { id: 'daily', title: 'Daily notes', asset: 'HomeCategoryDailyNotes' },
  { id: 'ideas', title: 'Ideas', asset: 'HomeCategoryIdeas' },
  { id: 'travel', title: 'Travel', asset: 'HomeCategoryTravel' },
  { id: 'reading', title: 'Reading', asset: 'HomeCategoryReading' },
  { id: 'feelings', title: 'Feelings', asset: 'HomeCategoryFeelings' },
  { id: 'plans', title: 'Plans', asset: 'HomeCategoryPlans' },
];
export function categoryOf(note) { return CATEGORIES.some(c => c.id === note.category) ? note.category : 'daily'; }
export function normalizeTags(tags) {
  const seen = new Set();
  return tags.map(t => Array.from(String(t).trim()).slice(0, 24).join('')).filter(t => {
    const key = t.toLocaleLowerCase();
    if (!t || seen.has(key)) return false;
    seen.add(key); return true;
  });
}
export const HOME_TAG_LIMIT = 6;
export function archiveTags(archive) {
  return normalizeTags([...(archive.customTags || []), ...archive.notes.filter(n=>!n.deletedAt).flatMap(n=>n.tags), ...(archive.homeTags || [])]);
}
export function recordsWithTag(notes, tag) {
  return notes.filter(n=>!n.deletedAt && n.tags.some(t=>t.toLocaleLowerCase()===tag.toLocaleLowerCase()));
}
export function selectedHomeTags(archive, selection = archive.homeTags) {
  const tags = archiveTags(archive);
  return normalizeTags(selection ?? tags).map(t=>tags.find(v=>v.toLocaleLowerCase()===t.toLocaleLowerCase())).filter(Boolean).slice(0, HOME_TAG_LIMIT);
}
function rememberTags(tx, tags) {
  const store=tx.objectStore('workspace'), request=store.get('main');
  request.onsuccess=()=>{const workspace=request.result||{boards:[],profile:{name:'My space'},customTags:[]}; workspace.customTags=normalizeTags([...(workspace.customTags||[]),...tags]);store.put(workspace,'main');};
}
export async function saveHomeTags(tags) {
  const archive=await readArchive();
  return updateWorkspace(w=>{w.homeTags=selectedHomeTags(archive,tags);});
}
export function newNote() {
  const now = new Date().toISOString();
  return { id: crypto.randomUUID(), text: '', tags: [], attachments: [], createdAt: now, updatedAt: now, category: 'daily' };
}
export function hasContent(note) { return Boolean(note.text.trim() || note.titleText?.trim() || note.attachments.length || note.checklist?.some(i=>i.text.trim()) || note.table?.flat().some(c=>c.trim())); }
export function title(note) { return note.titleText?.trim() || note.text.trim().split('\n')[0] || note.checklist?.find(i=>i.text.trim())?.text || note.table?.flat().find(c=>c.trim()) || (note.attachments.some(a => a.kind === 'audio') ? 'Audio inspiration' : 'Image inspiration'); }
export function signature(note) { return JSON.stringify([note.titleText, note.textStyle, note.checklist, note.table, note.text, normalizeTags(note.tags), note.attachments.map(a => a.id), categoryOf(note)]); }
export function matches(note, query, tag = '') {
  const q = query.trim().toLocaleLowerCase();
  return (!tag || note.tags.some(t=>t.toLocaleLowerCase()===tag.toLocaleLowerCase())) && (!q || `${note.titleText||''} ${note.text} ${note.tags.join(' ')} ${(note.checklist||[]).map(i=>i.text).join(' ')} ${(note.table||[]).flat().join(' ')}`.toLocaleLowerCase().includes(q));
}
export function filterNotes(notes, {query='',tag='',category='',favoritesOnly=false,since=null,recentlyViewed=false,now=Date.now()}={}) {
  const viewedStart=new Date(now);viewedStart.setHours(0,0,0,0);viewedStart.setDate(viewedStart.getDate()-6);
  return notes.filter(n => matches(n,query,tag) && (!category || categoryOf(n)===category)
    && (!favoritesOnly || n.isFavorite===true) && (!since || Date.parse(n.createdAt)>=Date.parse(since))
    && (!recentlyViewed || (Number.isFinite(Date.parse(n.lastViewedAt)) && Date.parse(n.lastViewedAt)>=viewedStart.getTime() && Date.parse(n.lastViewedAt)<=now)))
    .sort((a,b)=>recentlyViewed?Date.parse(b.lastViewedAt)-Date.parse(a.lastViewedAt):0);
}
export async function markNoteViewed(id) {
  return transaction(['notes'],'readwrite',tx=>{let viewed;const store=tx.objectStore('notes'),request=store.get(id);request.onsuccess=()=>{if(request.result&&!request.result.deletedAt){viewed={...request.result,lastViewedAt:new Date().toISOString()};store.put(viewed);}};return()=>viewed;});
}
export async function updateNoteMetadata(id, changes) {
  return transaction(['notes','drafts','workspace'],'readwrite',tx=>{
    let updated;
    const store=tx.objectStore('notes');
    const request=store.get(id);
    request.onsuccess=()=>{
      if (!request.result) return;
      const patch={};
      if (typeof changes.isFavorite==='boolean') patch.isFavorite=changes.isFavorite;
      if (Array.isArray(changes.tags)) patch.tags=normalizeTags(changes.tags);
      updated={...request.result,...patch,updatedAt:new Date().toISOString()};
      store.put(updated);
      rememberTags(tx, [...request.result.tags,...updated.tags]);
      const draft=tx.objectStore('drafts').get(id);
      draft.onsuccess=()=>{if(draft.result) tx.objectStore('drafts').put({...draft.result,...patch,baseUpdatedAt:updated.updatedAt});};
    };
    return ()=>updated;
  });
}
export function prepareSave(note, now = new Date().toISOString()) {
  if (!hasContent(note)) throw new Error('Write a thought or add an image or audio before saving.');
  return { ...note, tags: normalizeTags(note.tags), updatedAt: now };
}

let dbPromise;
export function database() {
  if (!dbPromise) dbPromise = new Promise((resolve, reject) => {
    const request = indexedDB.open('thought-mosaic-web', 2);
    request.onupgradeneeded = () => {
      const db = request.result;
      if(!db.objectStoreNames.contains('notes')) db.createObjectStore('notes', { keyPath: 'id' });
      if(!db.objectStoreNames.contains('drafts')) db.createObjectStore('drafts', { keyPath: 'id' });
      if(!db.objectStoreNames.contains('workspace')) db.createObjectStore('workspace');
    };
    request.onsuccess = () => resolve(request.result);
    request.onerror = () => { dbPromise = null; reject(request.error); };
    request.onblocked = () => { dbPromise = null; reject(new Error('Close other Thought Mosaic tabs and reopen this page.')); };
  });
  return dbPromise;
}
async function transaction(stores, mode, action) {
  const db = await database();
  return new Promise((resolve, reject) => {
    const tx = db.transaction(stores, mode);
    let result;
    tx.oncomplete = () => resolve(typeof result === 'function' ? result() : result);
    tx.onerror = tx.onabort = () => reject(tx.error || new Error('Browser storage did not complete. Please try again.'));
    result = action(tx);
  });
}
export async function readArchive() {
  await expireTrash();
  return transaction(['notes', 'drafts','workspace'], 'readonly', tx => {
    const n = tx.objectStore('notes').getAll(), d = tx.objectStore('drafts').getAll(), w=tx.objectStore('workspace').get('main');
    return () => ({ ...(w.result||{boards:[],profile:{name:'Liu Luyao',handle:'liuluyao',bio:''},customTags:[]}), trash:n.result.filter(n=>n.deletedAt), notes: n.result.filter(n=>!n.deletedAt).sort((a,b) => b.updatedAt.localeCompare(a.updatedAt)), drafts: d.result.sort((a,b) => b.updatedAt.localeCompare(a.updatedAt)) });
  });
}
export async function putDraft(note, baseUpdatedAt) {
  return transaction(['drafts'], 'readwrite', tx => tx.objectStore('drafts').put({ ...note, updatedAt: new Date().toISOString(), baseUpdatedAt }));
}
export async function removeDraft(id) { return transaction(['drafts'], 'readwrite', tx => tx.objectStore('drafts').delete(id)); }
export async function saveNote(note, expectedUpdatedAt = null) {
  const saved = prepareSave(note);
  const db = await database();
  return new Promise((resolve, reject) => {
    const tx = db.transaction(['notes', 'drafts', 'workspace'], 'readwrite');
    let conflict = false;
    const request = tx.objectStore('notes').get(note.id);
    request.onsuccess = () => {
      if ((request.result?.updatedAt ?? null) !== expectedUpdatedAt) { conflict = true; tx.abort(); return; }
      tx.objectStore('notes').put(saved);
      rememberTags(tx, [...(request.result?.tags||[]),...saved.tags]);
      tx.objectStore('drafts').delete(note.id);
    };
    tx.oncomplete = () => resolve(saved);
    tx.onerror = tx.onabort = () => reject(conflict ? new Error('This record changed in another tab. Your edits were kept as a draft. Reopen to review them.') : tx.error);
  });
}
export async function deleteNote(id) { return transaction(['notes', 'drafts', 'workspace'], 'readwrite', tx => { const store=tx.objectStore('notes'),r=store.get(id);r.onsuccess=()=>{if(r.result){rememberTags(tx,r.result.tags);store.put({...r.result,deletedAt:new Date().toISOString(),updatedAt:new Date().toISOString()});}};tx.objectStore('drafts').delete(id); }); }
export async function importNotes(notes) {
  return transaction(['notes'], 'readwrite', tx => {
    // A restored copy gets a fresh ID, so import never overwrites existing work.
    for (const note of notes) tx.objectStore('notes').put({ ...note, id: crypto.randomUUID() });
  });
}

export function newBoard(title,detail=''){const now=new Date().toISOString();return{id:crypto.randomUUID(),title:title.trim(),detail,createdAt:now,updatedAt:now,cards:[],connections:[]};}
export const BOARD_CARD_WIDTH=128, BOARD_CARD_HEIGHT=94, BOARD_CARD_GAP=12;
export const BOARD_ACTION_REGION={x:0,y:170,width:362,height:200};
export function nextBoardCardPosition(cards) {
  // Scan a two-column grid; never move existing freeform positions to make room.
  for(let row=0;;row++) {
    const y=12+row*(BOARD_CARD_HEIGHT+2*BOARD_CARD_GAP);
    for(const x of [12,222]) {
      const action=BOARD_ACTION_REGION;
      const coversActions=x<action.x+action.width && x+BOARD_CARD_WIDTH>action.x && y<action.y+action.height && y+BOARD_CARD_HEIGHT>action.y;
      const collides=cards.some(c=>x<c.x+BOARD_CARD_WIDTH+BOARD_CARD_GAP && x+BOARD_CARD_WIDTH+BOARD_CARD_GAP>c.x && y<c.y+BOARD_CARD_HEIGHT+BOARD_CARD_GAP && y+BOARD_CARD_HEIGHT+BOARD_CARD_GAP>c.y);
      if(!coversActions&&!collides)return{x,y};
    }
  }
}
export function boardCanvasSize(cards) {
  return {width:Math.max(362,...cards.map(c=>c.x+BOARD_CARD_WIDTH+12)),height:Math.max(430,...cards.map(c=>c.y+BOARD_CARD_HEIGHT+24))};
}
export function addBoardCard(board,noteID){if(!board.cards.some(c=>c.noteID===noteID))board.cards.push({id:crypto.randomUUID(),noteID,...nextBoardCardPosition(board.cards)});return board;}
export function demoSuggestions(board,notes){const members=board.cards.map(c=>notes.find(n=>n.id===c.noteID)).filter(Boolean),links=[];members.forEach((a,i)=>members.slice(i+1).forEach(b=>{if(board.connections.some(l=>l.from===a.id&&l.to===b.id||l.from===b.id&&l.to===a.id))return;const tags=a.tags.filter(t=>b.tags.some(v=>v.toLocaleLowerCase()===t.toLocaleLowerCase()));if(tags.length)links.push({id:crypto.randomUUID(),from:a.id,to:b.id,reason:'Shared tags: '+tags.join('、'),isDemo:true});}));return links;}
export async function updateWorkspace(change){return transaction(['workspace'],'readwrite',tx=>{const store=tx.objectStore('workspace'),r=store.get('main');r.onsuccess=()=>{const w=r.result||{boards:[],profile:{name:'Liu Luyao',handle:'liuluyao',bio:''},customTags:[]};change(w);store.put(w,'main');};});}
export async function changeBoard(id,change){return updateWorkspace(w=>{const b=w.boards.find(b=>b.id===id);if(!b)throw new Error('The board was removed. Refresh this page.');change(b);b.updatedAt=new Date().toISOString();});}
export async function saveBoardDraft(board,pendingNotes=[]){
  if(!board.title.trim())throw new Error('Give your board a name.');
  const notes=pendingNotes.map(n=>prepareSave(n));
  return transaction(['notes','workspace'],'readwrite',tx=>{
    const store=tx.objectStore('workspace'),request=store.get('main');
    request.onsuccess=()=>{
      const workspace=request.result||{boards:[],profile:{name:'My space'},customTags:[]};
      if(workspace.boards.some(b=>b.id===board.id))throw new Error('This board has already been saved.');
      notes.forEach(n=>tx.objectStore('notes').put(n));
      workspace.boards.push({...board,title:board.title.trim(),updatedAt:new Date().toISOString()});
      workspace.customTags=normalizeTags([...(workspace.customTags||[]),...notes.flatMap(n=>n.tags)]);
      store.put(workspace,'main');
    };
  });
}
export async function restoreNote(id){return transaction(['notes'],'readwrite',tx=>{const store=tx.objectStore('notes'),r=store.get(id);r.onsuccess=()=>{if(r.result){const n=r.result;delete n.deletedAt;store.put(n);}};});}
export async function purgeNote(id){return transaction(['notes','workspace'],'readwrite',tx=>{tx.objectStore('notes').delete(id);const w=tx.objectStore('workspace'),r=w.get('main');r.onsuccess=()=>{if(r.result){for(const b of r.result.boards){b.cards=b.cards.filter(c=>c.noteID!==id);b.connections=b.connections.filter(l=>l.from!==id&&l.to!==id);}w.put(r.result,'main');}};});}
export async function renameTag(oldName,newName){return transaction(['notes','drafts','workspace'],'readwrite',tx=>{const replace=values=>normalizeTags(values.flatMap(t=>t.toLocaleLowerCase()===oldName.toLocaleLowerCase()?(newName?[newName]:[]):[t]));for(const name of ['notes','drafts']){const s=tx.objectStore(name),r=s.getAll();r.onsuccess=()=>r.result.forEach(n=>s.put({...n,tags:replace(n.tags)}));}const w=tx.objectStore('workspace'),r=w.get('main');r.onsuccess=()=>{const value=r.result||{boards:[],profile:{name:'My space'},customTags:[]};value.customTags=replace(value.customTags||[]);if(Array.isArray(value.homeTags))value.homeTags=replace(value.homeTags);w.put(value,'main');};});}
export function applyTagRenameMap(tags,changes){
  const names=new Map(changes.map(([oldName,newName])=>[oldName.toLocaleLowerCase(),normalizeTags([newName])[0]]).filter(([,name])=>name));
  return normalizeTags(tags.map(tag=>names.get(tag.toLocaleLowerCase())??tag));
}
export async function renameTags(changes){
  if(!changes.length)return;
  return transaction(['notes','drafts','workspace'],'readwrite',tx=>{
    for(const name of ['notes','drafts']){const store=tx.objectStore(name),r=store.getAll();r.onsuccess=()=>r.result.forEach(n=>store.put({...n,tags:applyTagRenameMap(n.tags,changes)}));}
    const store=tx.objectStore('workspace'),r=store.get('main');r.onsuccess=()=>{if(!r.result)return;const w=r.result;w.customTags=applyTagRenameMap(w.customTags||[],changes);if(Array.isArray(w.homeTags))w.homeTags=applyTagRenameMap(w.homeTags,changes);store.put(w,'main');};
  });
}

export async function importWorkspace(backup){return transaction(['notes','drafts','workspace'],'readwrite',tx=>{for(const n of backup.notes)tx.objectStore('notes').put(n);for(const n of backup.drafts||[])tx.objectStore('drafts').put(n);const store=tx.objectStore('workspace'),r=store.get('main');r.onsuccess=()=>{const w=r.result||{boards:[],profile:{name:'My space'},customTags:[]};w.boards.push(...backup.boards);w.customTags=normalizeTags([...w.customTags,...backup.customTags]);if(backup.profile&&(!w.profile||w.profile.name==='My space'&&!w.profile.handle&&!w.profile.bio&&!w.profile.avatar))w.profile=backup.profile;store.put(w,'main');};});}
async function expireTrash(){return transaction(['notes','workspace'],'readwrite',tx=>{const store=tx.objectStore('notes'),r=store.getAll();r.onsuccess=()=>{const ids=new Set(r.result.filter(n=>n.deletedAt&&Date.now()-Date.parse(n.deletedAt)>=30*86400000).map(n=>n.id));if(!ids.size)return;for(const id of ids)store.delete(id);const w=tx.objectStore('workspace'),q=w.get('main');q.onsuccess=()=>{if(q.result){for(const b of q.result.boards){b.cards=b.cards.filter(c=>!ids.has(c.noteID));b.connections=b.connections.filter(l=>!ids.has(l.from)&&!ids.has(l.to));}w.put(q.result,'main');}};};});}

// Seed only a brand-new workspace; deleting examples never makes them reappear.
export async function seedWireframeExamples(){return transaction(['notes','drafts','workspace'],'readwrite',tx=>{
 const store=tx.objectStore('workspace'),w=store.get('main'),n=tx.objectStore('notes').count(),d=tx.objectStore('drafts').count();
 let completed=0;const ready=()=>{if(++completed!==3||w.result||n.result||d.result)return;
 const titles=['Graduation show poster','Large type & whitespace','Curved composition','Color blocks','Stage lighting study'],tags=[['Poster','Colors'],['Poster'],['Poster'],['Poster','Colors'],['Shows']],now=Date.now();
 const notes=titles.map((titleText,i)=>({...newNote(),titleText,tags:tags[i],attachments:[{id:crypto.randomUUID(),kind:'sample',...(i<2?{sampleKey:i===0?'graduation':'whitespace'}:{})}],category:i===4?'ideas':'daily',createdAt:new Date(now-i*86400000).toISOString(),updatedAt:new Date(now-i*1000).toISOString()}));
 notes.forEach(n=>tx.objectStore('notes').put(n));const positions=[[10,0],[234,0],[125,116],[6,260],[234,260]];
 const boards=['Figure pose reference','Visual style exploration','Future project ideas','Everyday inspiration','Audiovisual Performance'].map((title,i)=>{const b=newBoard(title,i===1?'Poster design, layout and color ideas.':'');if(i===1){b.cards=notes.map((n,i)=>({id:crypto.randomUUID(),noteID:n.id,x:positions[i][0],y:positions[i][1]}));b.connections=[[0,2],[1,2],[2,3],[2,4]].map(([a,z])=>({id:crypto.randomUUID(),from:notes[a].id,to:notes[z].id,reason:'Visual exploration',isDemo:false}));}return b;});
 store.put({boards,profile:{name:'Liu Luyao',handle:'liuluyao',bio:''},customTags:['Poster','Colors','Shows','Typography','Photography','Sketches'],wireframeExamples:true},'main');};w.onsuccess=n.onsuccess=d.onsuccess=ready;
});}
