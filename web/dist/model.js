export const DEFAULT_TAGS = ['街头观察', '人物动作', '绘画参考', '日常生活'];
export const CATEGORIES = [
  { id: 'daily', title: '日常笔记', asset: 'HomeCategoryDailyNotes' },
  { id: 'ideas', title: '灵感想法', asset: 'HomeCategoryIdeas' },
  { id: 'travel', title: '旅行见闻', asset: 'HomeCategoryTravel' },
  { id: 'reading', title: '阅读摘记', asset: 'HomeCategoryReading' },
  { id: 'feelings', title: '心情随记', asset: 'HomeCategoryFeelings' },
  { id: 'plans', title: '计划清单', asset: 'HomeCategoryPlans' },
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
export function newNote() {
  const now = new Date().toISOString();
  return { id: crypto.randomUUID(), text: '', tags: [], attachments: [], createdAt: now, updatedAt: now, category: 'daily' };
}
export function hasContent(note) { return Boolean(note.text.trim() || note.titleText?.trim() || note.attachments.length || note.checklist?.some(i=>i.text.trim()) || note.table?.flat().some(c=>c.trim())); }
export function title(note) { return note.titleText?.trim() || note.text.trim().split('\n')[0] || note.checklist?.find(i=>i.text.trim())?.text || note.table?.flat().find(c=>c.trim()) || (note.attachments.some(a => a.kind === 'audio') ? '一段声音，一点灵感' : '图片里的灵感'); }
export function signature(note) { return JSON.stringify([note.titleText, note.textStyle, note.checklist, note.table, note.text, normalizeTags(note.tags), note.attachments.map(a => a.id), categoryOf(note)]); }
export function matches(note, query, tag = '') {
  const q = query.trim().toLocaleLowerCase();
  return (!tag || note.tags.includes(tag)) && (!q || `${note.titleText||''} ${note.text} ${note.tags.join(' ')} ${(note.checklist||[]).map(i=>i.text).join(' ')} ${(note.table||[]).flat().join(' ')}`.toLocaleLowerCase().includes(q));
}
export function filterNotes(notes, {query='',tag='',category='',favoritesOnly=false,since=null}={}) {
  return notes.filter(n => matches(n,query,tag) && (!category || categoryOf(n)===category)
    && (!favoritesOnly || n.isFavorite===true) && (!since || Date.parse(n.createdAt)>=Date.parse(since)));
}
export async function updateNoteMetadata(id, changes) {
  return transaction(['notes','drafts'],'readwrite',tx=>{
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
      const draft=tx.objectStore('drafts').get(id);
      draft.onsuccess=()=>{if(draft.result) tx.objectStore('drafts').put({...draft.result,...patch,baseUpdatedAt:updated.updatedAt});};
    };
    return ()=>updated;
  });
}
export function prepareSave(note, now = new Date().toISOString()) {
  if (!hasContent(note)) throw new Error('写下一点想法，或添加图片、语音后再保存。');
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
    request.onblocked = () => { dbPromise = null; reject(new Error('请先关闭其他 Thought Mosaic 标签页，再重新打开。')); };
  });
  return dbPromise;
}
async function transaction(stores, mode, action) {
  const db = await database();
  return new Promise((resolve, reject) => {
    const tx = db.transaction(stores, mode);
    let result;
    tx.oncomplete = () => resolve(typeof result === 'function' ? result() : result);
    tx.onerror = tx.onabort = () => reject(tx.error || new Error('浏览器存储未完成，请重试。'));
    result = action(tx);
  });
}
export async function readArchive() {
  await expireTrash();
  return transaction(['notes', 'drafts','workspace'], 'readonly', tx => {
    const n = tx.objectStore('notes').getAll(), d = tx.objectStore('drafts').getAll(), w=tx.objectStore('workspace').get('main');
    return () => ({ ...(w.result||{boards:[],profile:{name:'我的空间',handle:'',bio:''},customTags:[]}), trash:n.result.filter(n=>n.deletedAt), notes: n.result.filter(n=>!n.deletedAt).sort((a,b) => b.updatedAt.localeCompare(a.updatedAt)), drafts: d.result.sort((a,b) => b.updatedAt.localeCompare(a.updatedAt)) });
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
    const tx = db.transaction(['notes', 'drafts'], 'readwrite');
    let conflict = false;
    const request = tx.objectStore('notes').get(note.id);
    request.onsuccess = () => {
      if ((request.result?.updatedAt ?? null) !== expectedUpdatedAt) { conflict = true; tx.abort(); return; }
      tx.objectStore('notes').put(saved);
      tx.objectStore('drafts').delete(note.id);
    };
    tx.oncomplete = () => resolve(saved);
    tx.onerror = tx.onabort = () => reject(conflict ? new Error('这条记录已在另一个标签页更新。当前修改已保留为草稿，请重新打开后核对。') : tx.error);
  });
}
export async function deleteNote(id) { return transaction(['notes', 'drafts'], 'readwrite', tx => { const store=tx.objectStore('notes'),r=store.get(id);r.onsuccess=()=>{if(r.result)store.put({...r.result,deletedAt:new Date().toISOString(),updatedAt:new Date().toISOString()});};tx.objectStore('drafts').delete(id); }); }
export async function importNotes(notes) {
  return transaction(['notes'], 'readwrite', tx => {
    // A restored copy gets a fresh ID, so import never overwrites existing work.
    for (const note of notes) tx.objectStore('notes').put({ ...note, id: crypto.randomUUID() });
  });
}

export function newBoard(title,detail=''){const now=new Date().toISOString();return{id:crypto.randomUUID(),title:title.trim(),detail,createdAt:now,updatedAt:now,cards:[],connections:[]};}
export function addBoardCard(board,noteID){if(!board.cards.some(c=>c.noteID===noteID))board.cards.push({id:crypto.randomUUID(),noteID,x:15+(board.cards.length%3)*210,y:15+Math.floor(board.cards.length/3)*180});return board;}
export function demoSuggestions(board,notes){const members=board.cards.map(c=>notes.find(n=>n.id===c.noteID)).filter(Boolean),links=[];members.forEach((a,i)=>members.slice(i+1).forEach(b=>{if(board.connections.some(l=>l.from===a.id&&l.to===b.id||l.from===b.id&&l.to===a.id))return;const tags=a.tags.filter(t=>b.tags.some(v=>v.toLocaleLowerCase()===t.toLocaleLowerCase()));if(tags.length)links.push({id:crypto.randomUUID(),from:a.id,to:b.id,reason:'共同标签：'+tags.join('、'),isDemo:true});}));return links;}
export async function updateWorkspace(change){return transaction(['workspace'],'readwrite',tx=>{const store=tx.objectStore('workspace'),r=store.get('main');r.onsuccess=()=>{const w=r.result||{boards:[],profile:{name:'我的空间',handle:'',bio:''},customTags:[]};change(w);store.put(w,'main');};});}
export async function changeBoard(id,change){return updateWorkspace(w=>{const b=w.boards.find(b=>b.id===id);if(!b)throw new Error('灵感板已移除，请刷新。');change(b);b.updatedAt=new Date().toISOString();});}
export async function restoreNote(id){return transaction(['notes'],'readwrite',tx=>{const store=tx.objectStore('notes'),r=store.get(id);r.onsuccess=()=>{if(r.result){const n=r.result;delete n.deletedAt;store.put(n);}};});}
export async function purgeNote(id){return transaction(['notes','workspace'],'readwrite',tx=>{tx.objectStore('notes').delete(id);const w=tx.objectStore('workspace'),r=w.get('main');r.onsuccess=()=>{if(r.result){for(const b of r.result.boards){b.cards=b.cards.filter(c=>c.noteID!==id);b.connections=b.connections.filter(l=>l.from!==id&&l.to!==id);}w.put(r.result,'main');}};});}
export async function renameTag(oldName,newName){return transaction(['notes','drafts','workspace'],'readwrite',tx=>{const replace=values=>normalizeTags(values.flatMap(t=>t.toLocaleLowerCase()===oldName.toLocaleLowerCase()?(newName?[newName]:[]):[t]));for(const name of ['notes','drafts']){const s=tx.objectStore(name),r=s.getAll();r.onsuccess=()=>r.result.forEach(n=>s.put({...n,tags:replace(n.tags)}));}const w=tx.objectStore('workspace'),r=w.get('main');r.onsuccess=()=>{const value=r.result||{boards:[],profile:{name:'我的空间'},customTags:[]};value.customTags=replace(value.customTags);w.put(value,'main');};});}

export async function importWorkspace(backup){return transaction(['notes','workspace'],'readwrite',tx=>{for(const n of backup.notes)tx.objectStore('notes').put(n);const store=tx.objectStore('workspace'),r=store.get('main');r.onsuccess=()=>{const w=r.result||{boards:[],profile:{name:'我的空间'},customTags:[]};w.boards.push(...backup.boards);w.customTags=normalizeTags([...w.customTags,...backup.customTags]);if(backup.profile&&(!w.profile||w.profile.name==='我的空间'&&!w.profile.handle&&!w.profile.bio&&!w.profile.avatar))w.profile=backup.profile;store.put(w,'main');};});}
async function expireTrash(){return transaction(['notes','workspace'],'readwrite',tx=>{const store=tx.objectStore('notes'),r=store.getAll();r.onsuccess=()=>{const ids=new Set(r.result.filter(n=>n.deletedAt&&Date.now()-Date.parse(n.deletedAt)>=30*86400000).map(n=>n.id));if(!ids.size)return;for(const id of ids)store.delete(id);const w=tx.objectStore('workspace'),q=w.get('main');q.onsuccess=()=>{if(q.result){for(const b of q.result.boards){b.cards=b.cards.filter(c=>!ids.has(c.noteID));b.connections=b.connections.filter(l=>!ids.has(l.from)&&!ids.has(l.to));}w.put(q.result,'main');}};};});}
