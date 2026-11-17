import { archiveTags, selectedHomeTags, recordsWithTag, saveHomeTags, HOME_TAG_LIMIT } from './model.js';
import { profileMarkup, bindProfile } from './profile.js';
import { encodeBackup, decodeBackup } from './backup.js';
import { importWorkspace, seedWireframeExamples } from './model.js';
import { boardsMarkup, canvasMarkup, bindBoards } from './boards.js';
import { newBoard, addBoardCard, updateWorkspace, changeBoard } from './model.js';
import { structuredEditor, structuredContent, bindStructuredEditor, openSketch, extractText } from './editor-tools.js';
import { draftsMarkup, homeMarkup, workspaceNav, categoryPicker, findHeader, tagGroupsMarkup, detailMarkup, designIcon } from './workspace.js';
import { CATEGORIES, categoryOf, filterNotes, updateNoteMetadata } from './model.js';
import { ENTRY_PLANS, ENTRY_ORDER, entriesMarkup, makeDemoScreenshot } from './entries.js';
import { DEFAULT_TAGS, normalizeTags, newNote, hasContent, title, signature, matches, readArchive, putDraft, removeDraft, saveNote, deleteNote, importNotes } from './model.js';

const $ = (selector, root = document) => root.querySelector(selector);
const app = $('#app'), dialog = $('#dialog');
const state = { notes: [], drafts: [], boards:[], profile:{name:'My space'}, customTags:[], trash:[], view: 'home', category: '', favoritesOnly:false, since:null, layout:'grid', tagOverview:true, filter: 'all', tag: '', query: '', note: null, original: null, baseUpdatedAt: null, busy: false, storageError: '', recording: false, entryPlan: 'a1', entryStep: 'ready', entryScreenshot: null };
const paths = {
  plus: '<path d="M12 5v14M5 12h14"/>', back: '<path d="m15 5-7 7 7 7"/>', close: '<path d="m6 6 12 12M6 18 18 6"/>',
  grid: '<rect x="3" y="3" width="7" height="7" rx="1.5"/><rect x="14" y="3" width="7" height="7" rx="1.5"/><rect x="3" y="14" width="7" height="7" rx="1.5"/><rect x="14" y="14" width="7" height="7" rx="1.5"/>',
  edit: '<path d="M12 4H5a2 2 0 0 0-2 2v13a2 2 0 0 0 2 2h13a2 2 0 0 0 2-2v-7M15 3l6 6M8 16l1-5L18 2l4 4-9 9-5 1Z"/>',
  search: '<circle cx="10" cy="10" r="6"/><path d="m15 15 5 5"/>', camera: '<path d="M4 6h4l2-3h4l2 3h4a1 1 0 0 1 1 1v12a1 1 0 0 1-1 1H4a1 1 0 0 1-1-1V7a1 1 0 0 1 1-1Z"/><circle cx="12" cy="13" r="4"/>',
  image: '<rect x="3" y="3" width="18" height="18" rx="3"/><circle cx="8" cy="8" r="1.5"/><path d="m3 17 6-6 4 4 3-3 5 5"/>', mic: '<rect x="9" y="2" width="6" height="13" rx="3"/><path d="M5 10v2a7 7 0 0 0 14 0v-2M12 19v3M8 22h8"/>',
  check: '<path d="m5 12 4 4L19 6"/>', lock: '<rect x="5" y="10" width="14" height="11" rx="2"/><path d="M8 10V7a4 4 0 0 1 8 0v3M12 15v2"/>',
  arrow: '<path d="M4 12h16m-6-6 6 6-6 6"/>', clock: '<circle cx="12" cy="12" r="9"/><path d="M12 7v5l3 2"/>',
  download: '<path d="M12 3v12m-5-5 5 5 5-5M4 16v4a1 1 0 0 0 1 1h14a1 1 0 0 0 1-1v-4"/>', upload: '<path d="M12 16V4m-5 5 5-5 5 5M4 16v4a1 1 0 0 0 1 1h14a1 1 0 0 0 1-1v-4"/>',
  help: '<circle cx="12" cy="12" r="9"/><path d="M9.5 8a2.5 2.5 0 1 1 4 2l-1.5 1.5V14M12 17h.01"/>', trash: '<path d="M3 6h18M9 6V3h6v3M6 6l1 15h10l1-15M10 10v7M14 10v7"/>',
};
const icon = name => `<svg viewBox="0 0 24 24" aria-hidden="true">${paths[name] || paths.edit}</svg>`;
const esc = value => String(value).replace(/[&<>"']/g, c => ({ '&': '&amp;', '<': '&lt;', '>': '&gt;', '"': '&quot;', "'": '&#39;' }[c]));
const sampleArt = '<div class="sample-art" role="img" aria-label="Wireframe image placeholder"></div>';

let draftTimer, draftQueue = Promise.resolve(), pendingDraft = false, toastTimer;
let objectURLs = [], recorder = null, audioStream = null, recordingInterval, recordingStart, recordingPromise, audioRequest = 0, cameraRequest = 0, cameraStream = null, dialogCleanup = null, dialogReturnFocus;
const channel = typeof BroadcastChannel !== 'undefined' ? new BroadcastChannel('thought-mosaic-updates') : null;
function url(blob) { const value = URL.createObjectURL(blob); objectURLs.push(value); return value; }
function releaseURLs() { objectURLs.forEach(value => URL.revokeObjectURL(value)); objectURLs = []; }
function date(value, full = false) { return new Intl.DateTimeFormat('en-US', full ? { month: 'long', day: 'numeric', hour: '2-digit', minute: '2-digit' } : { month: '2-digit', day: '2-digit' }).format(new Date(value)); }
function allTags() { return normalizeTags([...archiveTags(state), ...state.drafts.flatMap(n => n.tags)]); }
function notify(message) { clearTimeout(toastTimer); $('#toast').textContent = message; $('#toast').classList.add('visible'); toastTimer = setTimeout(() => $('#toast').classList.remove('visible'), 4500); }
function report(error) { console.error(error); notify(error?.message || 'The action did not complete. Please try again.'); }
function storageFailed(error) { state.storageError = 'Content could not be saved. Check browser storage and available space. Your text is still on this page.'; updateDraftStatus('Draft could not be saved'); report(error); }
async function refresh() { Object.assign(state, await readArchive()); }
function changed() { return state.note && signature(state.note) !== signature(state.original); }
function editableUnsaved() { return ['editor','review'].includes(state.view) && (changed() || (!state.baseUpdatedAt && hasContent(state.note))); }

function render() {
  releaseURLs(); app.onclick=null;
  app.innerHTML = `<main class="phone-app view-${state.view}"><div class="workspace">${state.storageError?`<div class="error-banner" role="alert">${esc(state.storageError)}</div>`:''}${state.view==='drafts'?draftsMarkup(state.drafts,url):state.view==='detail'?detailMarkup(state.note,detailAttachments()):state.view==='home'?homeMarkup(state.notes,state.drafts,new Date(),state,url):state.view==='boards'?boardsMarkup(state):state.view==='board'?canvasMarkup(state):state.view==='profile'?profileMarkup(state,url):state.view==='editor'?editorMarkup():state.view==='review'?reviewMarkup():state.view==='entries'?entriesMarkup(state.entryPlan,state.entryStep,state.entryScreenshot?url(state.entryScreenshot):''):libraryMarkup()}</div>${['editor','review','detail','drafts'].includes(state.view)?'':workspaceNav(state.view==='board'?'boards':state.view)}</main>`;
  if (['home','profile'].includes(state.view)) bindProfile({state,render,refresh,openDialog,closeDialog,dialogHeader,report,notify,imageAttachment,exportBackup});
  if (state.view === 'boards' || state.view === 'board') bindBoards({state,app,render,refresh,openDialog,closeDialog,dialogHeader,report,notify,upload:async()=>{const boardID=state.boardID;await openEditor();state.captureBoard=boardID;$('#document-picker').click();},openNote:id=>{state.detailReturn='board';state.note=structuredClone(state.notes.find(n=>n.id===id));state.view='detail';render();}});
  if(state.view==='review')$('#note-category')?.addEventListener('change',e=>{state.note.category=e.target.value;scheduleDraft();});
  if (state.view === 'library') {
    $('#search').value = state.query;
    $('#search').addEventListener('input', event => { state.query = event.target.value; state.tagOverview=false; renderCards(); });
  }
  if (state.view === 'editor') {
    $('#thought').value = state.note.text;
    $('#thought').addEventListener('input', event => { state.note.text = event.target.value; $('#character-count').textContent = `${Array.from(state.note.text).length} characters`; updateSave(); scheduleDraft(); });
    bindStructuredEditor(state.note, ()=>{updateSave();scheduleDraft();});
    renderAttachments();
    $('#note-category')?.addEventListener('change', event => { state.note.category = event.target.value; scheduleDraft(); });
  }
}
function libraryMarkup() {
  const tags=archiveTags(state);
  return `${state.homeTagRoute?'<button class="text-button home-tag-back" data-action="home-tag-back">← Record</button>':''}${findHeader(state,tags)}${state.drafts.length?`<button class="home-draft" data-action="drafts">Resume draft · ${state.drafts.length}</button>`:''}<span id="result-count" class="sr-only"></span><div class="note-grid ${state.layout==='list'?'list-layout':'masonry-layout'}" id="note-grid">${cardsMarkup()}</div>`;
}
function filteredNotes() { return filterNotes(state.filter==='drafts'?state.drafts:state.notes, {query:state.query,tag:state.tag,category:state.category,favoritesOnly:state.favoritesOnly,since:state.since}); }
function detailAttachments() {
  return `<div class="detail-materials">${state.note.attachments.map(a=>a.kind==='sample'?sampleArt:a.kind==='file'?`<a class="btn" href="${url(a.blob)}" download="${esc(a.name||'Attachment')}">${esc(a.name||'Attachment')}</a>`:a.kind==='audio'?`<audio controls src="${url(a.blob)}" aria-label="Audio recording"></audio>`:`<img src="${url(a.blob)}" alt="Record attachment">`).join('')}</div>`;
}
function cardsMarkup() {
  const tags=archiveTags(state);
  if(state.filter!=='drafts' && state.tagOverview && state.layout==='grid' && !state.query && !state.tag && !state.category && !state.favoritesOnly && !state.since && tags.length) return tagGroupsMarkup(state.notes,tags);
  const items=filteredNotes();
  if (!items.length) return `<div class="empty"><h3>No records found</h3><p>Try a different search or add a new record.</p></div>`;
  const cards=items.map((n,i)=>{
    const first=n.attachments.find(a=>a.kind!=='audio')||n.attachments[0];
    const preview=first?`<div class="card-preview">${first.kind==='sample'?sampleArt:first.kind==='audio'?icon('mic'):first.kind==='file'?`<span class="file-preview">${esc(first.name||'File attachment')}</span>`:`<img src="${url(first.blob)}" alt="RecordImage" loading="lazy">`}</div>`:'';
    return `<article class="note-card" style="--card-height:${[238,186,148,200][i%4]}px" data-record-menu="${esc(n.id)}"><button class="note-open" data-action="open-note" data-id="${esc(n.id)}" aria-label="Open record: ${esc(title(n))}">${preview||'<div class="card-preview wireframe-placeholder"></div>'}<div class="note-card-copy">${state.filter==='drafts'?'<span class="draft-badge">Draft</span>':''}<h3>${esc(title(n))}</h3></div></button></article>`;
  });
  return state.layout==='list'?cards.join(''):`<div class="record-columns">${[0,1].map(col=>`<div class="masonry-column">${cards.filter((_,i)=>i%2===col).join('')}</div>`).join('')}</div>`;
}
function renderCards() { if (!$('#note-grid')) return; releaseURLs(); $('#note-grid').innerHTML=cardsMarkup(); $('#result-count').textContent=` / ${filteredNotes().length}`; }
function editorMarkup() {
  return `<section class="editor-paper"><header class="wire-header"><button class="icon-btn" data-action="exit" aria-label="Back">${designIcon('Wf200862IconBack')}</button><h1>${state.baseUpdatedAt?'Edit record':'New record'}</h1><button id="save-note" class="btn primary" data-action="review" ${hasContent(state.note)?'':'disabled'}>Save</button></header><div class="editor-body"><input id="note-title" class="note-title" aria-label="Record title" placeholder="To my future self" value="${esc(state.note.titleText||'')}"><div id="attachments" class="attachment-list"></div><textarea class="text-style-${state.note.textStyle||'body'}" id="thought" placeholder="Write what is on your mind..." aria-label="Record text"></textarea><div id="recording-area"></div>${structuredEditor(state.note)}<footer class="editor-status"><span id="character-count">${Array.from(state.note.text).length} characters</span><span id="draft-status" role="status">Draft saved locally</span></footer></div></section>`;
}
function reviewMarkup() {
 return `<section class="review-page"><header class="wire-header"><button class="icon-btn" data-action="review-back" aria-label="Back to editing">${designIcon('Wf200862IconBack')}</button><h1>${state.baseUpdatedAt?'Edit record':'New record'}</h1><button id="save-note" class="btn primary" data-action="save" aria-label="Confirm and save">${icon('check')}</button></header><div class="review-card"><button class="review-text" data-action="review-back"><h2>${esc(title(state.note))}</h2>${structuredContent(state.note)}</button>${detailAttachments()}</div><section class="review-tags"><button class="tag-heading" data-action="tags">${designIcon('Wf200862IconTag')}<span>Tags</span>${designIcon('Wf200862IconNext')}</button><div class="chips" id="selected-tags">${selectedTagsMarkup()}</div>${categoryPicker(state.note)}</section></section>`;
}
function selectedTagsMarkup() { return state.note.tags.map(t => `<button class="chip" data-action="tags">${esc(t)}</button>`).join('') + `<button class="chip" data-action="tags">${icon('plus')}Add tag</button>`; }
function renderAttachments() {
  const list = $('#attachments'); if (!list) return;
  releaseURLs();
  list.innerHTML = state.note.attachments.map((a, i) => `<div class="attachment"><div class="attachment-head"><span class="chip">${icon('check')}${a.kind === 'file' ? 'Files' : a.kind === 'drawing' ? 'Sketch' : a.kind === 'audio' ? 'Audio' : a.kind === 'screenshot' || a.kind === 'sample' && a.label !== 'Photos' ? 'Screenshot' : 'Image'}</span><button class="icon-btn" data-action="remove-attachment" data-id="${esc(a.id)}" aria-label="Remove attachment ${i + 1}">${icon('close')}</button></div>${a.kind === 'sample' ? sampleArt : a.kind === 'file' ? `<a class="btn" href="${url(a.blob)}" download="${esc(a.name||'Attachment')}">${esc(a.name||'Attachment')}</a>` : a.kind === 'audio' ? `<audio controls preload="metadata" src="${url(a.blob)}" aria-label="Audio recording ${i + 1}"></audio>` : `<img src="${url(a.blob)}" alt="Added image ${i + 1}">`}</div>`).join('');
}
function updateSave() { const button = $('#save-note'); if (button) button.disabled = !hasContent(state.note) || state.busy || state.recording; }
function updateDraftStatus(text) { if ($('#draft-status')) $('#draft-status').textContent = text; }
function scheduleDraft() {
  clearTimeout(draftTimer); pendingDraft = true; updateDraftStatus('Saving draft…');
  draftTimer = setTimeout(() => { persistDraft().catch(storageFailed); }, 350);
}
function persistDraft() {
  clearTimeout(draftTimer);
  if (!['editor','review'].includes(state.view)) return draftQueue;
  const snapshot = structuredClone(state.note), base = state.baseUpdatedAt;
  const shouldStore = hasContent(snapshot) && (changed() || !base);
  const queued = draftQueue.catch(() => {}).then(() => shouldStore ? putDraft(snapshot, base) : removeDraft(snapshot.id));
  draftQueue = queued;
  return queued.then(() => { if (draftQueue === queued) { pendingDraft = false; updateDraftStatus(shouldStore ? 'Draft saved' : 'No unsaved changes'); } });
}
async function openEditor(note = newNote(), base = null) {
  state.captureBoard=null;
  if(!['editor','review'].includes(state.view)){state.editorReturn=state.view;state.editorReturnNote=state.view==='detail'?state.note?.id:null;}
  state.note = structuredClone(note); state.original = structuredClone(state.notes.find(n => n.id === note.id) || (base ? note : newNote())); state.baseUpdatedAt = base; state.view = 'editor'; state.busy = false;
  render(); window.scrollTo(0, 0);
}
async function goLibrary(filter = state.filter, tag = '', category = '') {
  state.homeTagRoute=false;
  state.category = category;
  await refresh(); state.tagOverview=false; state.view = 'library'; state.note = null; state.original = null; state.filter = filter; state.tag = tag; state.query = ''; state.busy = false; render(); renderCards(); window.scrollTo(0, 0);
}
function openDialog(content, { className = '', cleanup = null } = {}) {
  if (dialog.open) closeDialog();
  dialogReturnFocus = document.activeElement;
  dialog.className = className; dialog.innerHTML = content; dialogCleanup = cleanup; dialog.showModal();
}
function closeDialog() { if (dialogCleanup) { dialogCleanup(); dialogCleanup = null; } dialog.close(); dialog.innerHTML = ''; if (dialogReturnFocus?.isConnected) dialogReturnFocus.focus({ preventScroll: true }); }
function dialogHeader(text) { return `<div class="dialog-header"><h2 id="dialog-title">${esc(text)}</h2><button class="icon-btn" data-dialog="close" aria-label="Close">${icon('close')}</button></div>`; }
dialog.addEventListener('cancel', event => { event.preventDefault(); closeDialog(); });
dialog.addEventListener('click', event => { if (event.target.closest('[data-dialog="close"]')) closeDialog(); else if (event.target===dialog && (dialog.classList.contains('overview-drawer') || dialog.classList.contains('overview-bottom'))) { const rect=dialog.getBoundingClientRect(); if(event.clientX<rect.left || event.clientX>rect.right || event.clientY<rect.top || event.clientY>rect.bottom)closeDialog(); } });
async function returnFromEditor(){await refresh();state.view=state.editorReturn||'home';if(state.view==='detail')state.note=structuredClone(state.notes.find(n=>n.id===state.editorReturnNote));if(state.view==='detail'&&!state.note)state.view='library';render();}
async function requestExit(next = returnFromEditor) {
  if (state.busy) { notify('Processing an attachment. Please wait.'); return; }
  if (state.recording) await stopRecording();
  audioRequest++; resetRecordButton();
  if (!editableUnsaved()) { if (state.view === 'editor') { clearTimeout(draftTimer); await draftQueue; } await next(); return; }
  const active = document.activeElement; active?.blur();
  openDialog(`${dialogHeader('Unsaved changes')}<div class="dialog-body"><p>What would you like to do with this record?<br>Keep a draft to continue later.</p><div class="dialog-buttons"><button class="btn primary" id="keep-draft">Keep draft</button><button class="btn danger" id="discard-draft">${state.baseUpdatedAt ? 'Discard changes' : 'Discard record'}</button><button class="btn" id="continue-edit">Keep editing</button></div></div>`);
  $('#continue-edit').onclick = () => { closeDialog(); if (active?.isConnected) active.focus({ preventScroll: true }); };
  $('#keep-draft').onclick = async () => {
    try { await persistDraft(); closeDialog(); await next(); } catch (e) { storageFailed(e); }
  };
  $('#discard-draft').onclick = async () => {
    try { clearTimeout(draftTimer); await draftQueue.catch(() => {}); await removeDraft(state.note.id); pendingDraft = false; closeDialog(); await next(); } catch (e) { report(e); }
  };
}
async function save() {
  if (state.view !== 'review' || !hasContent(state.note) || state.busy || state.recording) return;
  state.busy = true; updateSave(); $('#save-note').textContent = 'Saving…';
  try {
    clearTimeout(draftTimer); await draftQueue.catch(() => {});
    const saved = await saveNote(state.note, state.baseUpdatedAt);
    if(state.captureBoard)await changeBoard(state.captureBoard,b=>addBoardCard(b,saved.id));
    const editingSavedRecord = !!state.baseUpdatedAt;
    pendingDraft = false; state.storageError = ''; state.note = saved; state.original = structuredClone(saved); state.baseUpdatedAt = saved.updatedAt;
    if (state.captureBoard) { state.view = 'board'; await refresh(); render(); }
    else if (editingSavedRecord) await returnFromEditor();
    else { state.view = 'home'; await refresh(); render(); }
    state.captureBoard = null;
    channel?.postMessage('changed'); notify('Saved successfully'); window.scrollTo(0, 0);
  } catch (e) { report(e); updateDraftStatus('Not saved. Your content is still here.'); } finally { state.busy = false; updateSave(); if ($('#save-note')) $('#save-note').textContent = 'Save'; }
}

function openHomeTags(editing) {
  let chosen = selectedHomeTags(state);
  const tags=archiveTags(state);
  openDialog(`${dialogHeader(editing?'Home tags':'All tags')}<div class="dialog-body home-tags-dialog">${editing?'<p>Choose up to 6 tags for your home screen. Other tags and records stay in All tags.</p><p id="home-tag-count" role="status"></p>':''}<input id="home-tag-search" class="tag-search" type="search" placeholder="Search tags" aria-label="Search tags"><div class="dialog-scroll" id="home-tag-options"></div>${editing?'<button class="btn primary" id="save-home-tags">Done</button>':''}</div>`);
  const draw=()=>{
    const query=$('#home-tag-search').value.trim().toLocaleLowerCase();
    if(editing)$('#home-tag-count').textContent=`${chosen.length} of 6 selected`;
    $('#home-tag-options').innerHTML=tags.filter(t=>t.toLocaleLowerCase().includes(query)).map(tag=>{
      const selected=chosen.includes(tag),count=recordsWithTag(state.notes,tag).length;
      return `<button class="home-tag-option" data-home-option="${esc(tag)}" ${editing?`aria-pressed="${selected}" ${!selected&&chosen.length>=HOME_TAG_LIMIT?'disabled':''}`:''}>${editing?`<span aria-hidden="true">${selected?'●':'○'}</span>`:''}<strong>${esc(tag)}</strong><span>${count} records</span></button>`;
    }).join('')||'<p>No tags found. Create tags when saving a record or in Profile → Tag management.</p>';
    document.querySelectorAll('[data-home-option]').forEach(button=>button.onclick=async()=>{
      const tag=button.dataset.homeOption;
      if(editing){chosen=chosen.includes(tag)?chosen.filter(t=>t!==tag):[...chosen,tag].slice(0,HOME_TAG_LIMIT);draw();}
      else {closeDialog();state.favoritesOnly=false;state.since=null;await goLibrary('all',tag);state.homeTagRoute=true;render();}
    });
  };
  $('#home-tag-search').oninput=draw;
  if(editing)$('#save-home-tags').onclick=async()=>{try{await saveHomeTags(chosen);closeDialog();await refresh();render();channel?.postMessage('changed');notify('Home tags updated');}catch(error){report(error);}};
  draw();
}

function openTags() {
  let chosen = [...state.note.tags];
  openDialog(`${dialogHeader('Tags')}<div class="dialog-body"><input class="tag-search" id="tag-search" placeholder="Search or create tags" aria-label="Search or create tags" autocomplete="off" maxlength="48"><div class="dialog-scroll"><p class="dialog-label">Recent tags</p><div class="tag-options" id="tag-options"></div><div id="create-tag-area"></div></div><button class="btn primary tag-confirm" id="confirm-tags">Done</button></div>`, { className: 'tag-dialog' });
  const input = $('#tag-search');
  function draw() {
    const query = normalizeTags([input.value])[0] || '';
    const candidates = normalizeTags([...chosen, ...allTags()]).filter(t => t.toLocaleLowerCase().includes(query.toLocaleLowerCase()));
    $('#tag-options').innerHTML = candidates.map(t => `<button class="chip ${chosen.includes(t) ? 'selected' : ''}" data-tag-option="${esc(t)}" aria-pressed="${chosen.includes(t)}">${chosen.includes(t) ? icon('check') : ''}${esc(t)}</button>`).join('') || '<p class="dialog-label">No matching tags. Create a new one.</p>';
    $('#create-tag-area').innerHTML = query && !candidates.some(t => t.toLocaleLowerCase() === query.toLocaleLowerCase()) ? `<button class="btn create-tag" id="create-tag">${icon('plus')}Create “${esc(query)}”</button>` : '';
    $('#tag-options').onclick = event => { const button = event.target.closest('[data-tag-option]'); if (!button) return; const tag = button.dataset.tagOption; chosen = chosen.includes(tag) ? chosen.filter(t => t !== tag) : [...chosen, tag]; draw(); };
    if ($('#create-tag')) $('#create-tag').onclick = create;
  }
  function create() { const value = normalizeTags([input.value])[0]; if (!value) return; chosen = normalizeTags([...chosen, value]); input.value = ''; draw(); input.focus(); }
  input.addEventListener('input', draw);
  input.addEventListener('keydown', event => { if (event.key === 'Enter' && !event.isComposing) { event.preventDefault(); create(); } });
  $('#confirm-tags').onclick = () => { state.note.tags = normalizeTags(chosen); $('#selected-tags').innerHTML = selectedTagsMarkup(); closeDialog(); scheduleDraft(); };
  draw();
}
async function imageAttachment(file) {
  if (!/^image\/(jpeg|png|webp|gif|avif)$/.test(file.type)) throw new Error('Choose a JPG, PNG, WebP, GIF or AVIF image. Convert HEIC images to JPG first.');
  if (file.size > 20 * 1024 * 1024) throw new Error('Choose an image under 20 MB.');
  const source = URL.createObjectURL(file), img = new Image();
  try {
    img.src = source; await img.decode();
    const scale = Math.min(1, 2000 / Math.max(img.naturalWidth, img.naturalHeight));
    const canvas = document.createElement('canvas'); canvas.width = Math.max(1, Math.round(img.naturalWidth * scale)); canvas.height = Math.max(1, Math.round(img.naturalHeight * scale));
    const ctx = canvas.getContext('2d'); ctx.fillStyle = '#fff'; ctx.fillRect(0, 0, canvas.width, canvas.height); ctx.drawImage(img, 0, 0, canvas.width, canvas.height);
    const blob = await new Promise(resolve => canvas.toBlob(resolve, 'image/jpeg', .86));
    if (!blob) throw new Error('Image processing failed. Please try a different image.');
    return { id: crypto.randomUUID(), kind: 'image', name: file.name || 'photo.jpg', blob };
  } finally { URL.revokeObjectURL(source); }
}
async function addImages(files) {
  if (state.view !== 'editor' || state.busy) return;
  const values = Array.from(files); if (!values.length) return;
  if (state.note.attachments.length + values.length > 12) { notify('A record can contain up to 12 attachments.'); return; }
  state.busy = true; updateSave(); updateDraftStatus('Processing image…');
  let added = 0;
  try {
    for (const file of values) { state.note.attachments.push(await imageAttachment(file)); added++; }
  } catch (e) { report(e); } finally {
    state.busy = false; updateSave(); renderAttachments(); if (added) { scheduleDraft(); notify(`Added ${added} images`); } else updateDraftStatus('Ready to keep editing');
  }
}
$('#image-picker').addEventListener('change', async event => { await addImages(event.target.files); event.target.value = ''; });
document.addEventListener('paste', event => { if (state.view === 'editor' && !dialog.open && event.clipboardData.files.length) { event.preventDefault(); addImages(event.clipboardData.files); } });
let dragDepth = 0;
app.addEventListener('dragenter', event => { if (state.view === 'editor' && event.dataTransfer.types.includes('Files')) { event.preventDefault(); dragDepth++; document.body.classList.add('file-drop-active'); } });
app.addEventListener('dragover', event => { if (state.view === 'editor') event.preventDefault(); });
app.addEventListener('dragleave', () => { if (--dragDepth <= 0) document.body.classList.remove('file-drop-active'); });
app.addEventListener('drop', event => { if (state.view === 'editor') { event.preventDefault(); dragDepth = 0; document.body.classList.remove('file-drop-active'); addImages(event.dataTransfer.files); } });

async function openCamera() {
  if (state.busy) return;
  if (state.recording) await stopRecording();
  audioRequest++; resetRecordButton();
  const token = ++cameraRequest;
  function cleanup() { cameraRequest++; cameraStream?.getTracks().forEach(track => track.stop()); cameraStream = null; }
  openDialog(`${dialogHeader('Camera capture')}<div class="dialog-body"><video class="camera-video" id="camera-video" autoplay muted playsinline></video><p class="camera-status" id="camera-status">Opening the camera. Allow camera access to continue.</p><button class="btn primary tag-confirm" id="take-photo" disabled>Take photo</button><button class="btn tag-confirm" id="camera-upload">Choose from Photos</button></div>`, { cleanup });
  $('#camera-upload').onclick = () => { closeDialog(); $('#image-picker').click(); };
  try {
    if (!navigator.mediaDevices?.getUserMedia) throw new Error('Camera is unavailable in this browser. Choose a photo from your device.');
    const stream = await navigator.mediaDevices.getUserMedia({ video: { facingMode: 'environment' }, audio: false });
    if (cameraRequest !== token || !dialog.open) { stream.getTracks().forEach(track => track.stop()); return; }
    cameraStream = stream; const video = $('#camera-video'); video.srcObject = stream;
    await video.play();
    if (cameraRequest !== token) return;
    $('#camera-status').textContent = 'Ready.'; $('#take-photo').disabled = false;
    $('#take-photo').onclick = async () => {
      if (!video.videoWidth) { notify('The camera is not ready yet. Please wait.'); return; }
      const canvas = document.createElement('canvas'); canvas.width = video.videoWidth; canvas.height = video.videoHeight; canvas.getContext('2d').drawImage(video, 0, 0);
      const blob = await new Promise(resolve => canvas.toBlob(resolve, 'image/jpeg', .9));
      if (cameraRequest !== token) return;
      closeDialog(); if (blob) await addImages([new File([blob], 'camera.jpg', { type: 'image/jpeg' })]);
    };
  } catch (error) {
    if (cameraRequest !== token) return;
    cameraStream?.getTracks().forEach(track => track.stop()); cameraStream = null;
    $('#camera-status').textContent = error.name === 'NotAllowedError' ? 'Camera permission is off. Allow it in browser settings or choose a photo.' : 'No camera is available. Check the connection or choose a photo.';
  }
}
async function startRecording() {
  if (state.busy || state.recording) return;
  if (state.note.attachments.length >= 12) { notify('A record can contain up to 12 attachments.'); return; }
  if (!navigator.mediaDevices?.getUserMedia || !window.MediaRecorder) { notify('Recording is unavailable. Try an up-to-date Edge, Chrome or Safari browser.'); return; }
  const token = ++audioRequest, noteID = state.note.id;
  $('#record-audio').disabled = true; $('#record-audio').textContent = 'Waiting for microphone permission…';
  try {
    const stream = await navigator.mediaDevices.getUserMedia({ audio: true });
    if (token !== audioRequest || state.view !== 'editor' || state.note.id !== noteID) { stream.getTracks().forEach(track => track.stop()); return; }
    audioStream = stream;
    const mimeType = ['audio/webm;codecs=opus', 'audio/mp4', 'audio/ogg;codecs=opus'].find(t => MediaRecorder.isTypeSupported(t));
    recorder = new MediaRecorder(stream, mimeType ? { mimeType } : undefined);
    const chunks = []; recorder.ondataavailable = event => { if (event.data.size) chunks.push(event.data); };
    recordingStart = Date.now(); state.recording = true;
    recordingPromise = new Promise(resolve => {
      recorder.onstop = () => {
        clearInterval(recordingInterval); stream.getTracks().forEach(track => track.stop()); audioStream = null; state.recording = false;
        const blob = new Blob(chunks, { type: recorder.mimeType || chunks[0]?.type || 'audio/webm' });
        if (blob.size && state.view === 'editor' && state.note.id === noteID) {
          state.note.attachments.push({ id: crypto.randomUUID(), kind: 'audio', blob, duration: (Date.now() - recordingStart) / 1000 });
          renderAttachments(); scheduleDraft();
        }
        recorder = null; if ($('#recording-area')) $('#recording-area').innerHTML = ''; resetRecordButton(); updateSave(); resolve();
      };
      recorder.onerror = () => { notify('Recording was interrupted. Captured audio will be kept where possible.'); if (recorder?.state === 'recording') recorder.stop(); };
    });
    recorder.start(500); updateSave();
    $('#recording-area').innerHTML = `<div class="recording"><span class="recording-time"><span class="recording-dot"></span>Recording <span id="record-timer">00:00</span></span><button data-action="stop-recording">Stop recording</button></div>`;
    recordingInterval = setInterval(() => {
      const secs = Math.floor((Date.now() - recordingStart) / 1000);
      if ($('#record-timer')) $('#record-timer').textContent = `${String(Math.floor(secs / 60)).padStart(2, '0')}:${String(secs % 60).padStart(2, '0')}`;
      if (secs >= 300) { stopRecording(); notify('The five-minute limit was reached. Audio was added to the record.'); }
    }, 250);
  } catch (error) {
    audioStream?.getTracks().forEach(track => track.stop()); audioStream = null; state.recording = false;
    if (token === audioRequest) { resetRecordButton(); notify(error.name === 'NotAllowedError' ? 'Microphone permission is off. Allow it in browser settings and try again.' : 'No microphone is available. Check your device and try again.'); }
  }
}
function resetRecordButton() { if ($('#record-audio')) { $('#record-audio').disabled = false; $('#record-audio').innerHTML = `${icon('mic')}Audio`; } }
async function stopRecording() { if (recorder?.state === 'recording') { recorder.stop(); await recordingPromise; } }

function showHelp(){openDialog(`${dialogHeader('About this demo')}<div class="dialog-body"><p>Thought Mosaic is a local wireframe demo. Records stay in this browser. Export a backup from Profile → Data and privacy before clearing site data.</p><p>AI links are a local shared-tag demonstration. Cloud sync is not connected.</p><button class="btn" data-dialog="close">Done</button></div>`);}
async function exportBackup() {
  if (state.recording) await stopRecording();
  if (state.view === 'editor') await persistDraft();
  const archive = await readArchive();
  const blob = new Blob([await encodeBackup(archive)], {type:'application/json'});
  const href = URL.createObjectURL(blob), link = document.createElement('a'); link.href = href; link.download = `thought-mosaic-${new Date().toISOString().slice(0,10)}.json`; link.click(); setTimeout(() => URL.revokeObjectURL(href), 1000); notify('Backup exported with records, attachments, boards and profile details.');
}
$('#backup-picker').addEventListener('change', async event => {
  const file = event.target.files[0]; event.target.value = ''; if (!file) return;
  try {
    if (file.size > 100 * 1024 * 1024) throw new Error('Choose a backup file under 100 MB.');
    const backup = decodeBackup(await file.text());
    if (state.view === 'editor') await persistDraft();
    openDialog(`${dialogHeader('Import as separate copies？')}<div class="dialog-body"><p>${backup.notes.length} records (including recently deleted), ${backup.drafts.length} drafts and ${backup.boards.length} boards. Existing records and profile details will be kept.</p><button class="btn primary" id="confirm-import">Import backup</button><button class="btn" data-dialog="close">Cancel</button></div>`);
    $('#confirm-import').onclick=async()=>{try{await importWorkspace(backup);closeDialog();await refresh();if(state.view!=='editor')render();channel?.postMessage('changed');notify('Backup imported as separate copies.');}catch(error){report(error);}};

  } catch (error) { report(error instanceof SyntaxError ? new Error('Could not read the backup. Choose a complete JSON backup file.') : error); }
});

app.addEventListener('click', async event => {
  const button = event.target.closest('[data-action]'); if (!button || button.disabled) return;
  const action = button.dataset.action;
  try {
    switch (action) {
      case 'add-to-board': showAddToBoard(); break;
      case 'more-materials': showMaterials(); break;
      case 'find-filter': showFindFilter(); break;
      case 'clear-find-filters': state.favoritesOnly=false;state.since=null;state.category='';state.tag='';state.query='';state.tagOverview=false;render();renderCards();break;
      case 'find-layout': state.layout=button.dataset.layout; state.tagOverview=false; render();renderCards();break;
      case 'find-all-tags': state.tagMenu=!state.tagMenu;render();break;
      case 'close-tag-menu': state.tagMenu=false;render();break;
      case 'select-tag-menu': state.tag=button.dataset.tag;state.tagOverview=!state.tag;state.tagMenu=false;render();renderCards();break;
      case 'show-all-records': state.tagOverview=false;render();renderCards();break;
      case 'favorite': {
        const note=state.notes.find(n=>n.id===button.dataset.id); if(!note) break;
        await updateNoteMetadata(note.id,{isFavorite:!note.isFavorite}); await refresh();
        if(state.view==='detail') state.note=structuredClone(state.notes.find(n=>n.id===note.id));
        render();renderCards();channel?.postMessage('changed');break;
      }
      case 'edit-detail': {const n=state.notes.find(n=>n.id===state.note.id);await openEditor(n,n.updatedAt);break;}
      case 'detail-tags': openDetailTags();break;
      case 'entries': await requestExit(() => openEntries()); break;
      case 'next-entry': { const next = ENTRY_ORDER[(ENTRY_ORDER.indexOf(state.note.entryMethod) + 1) % ENTRY_ORDER.length]; await openEntries(next); break; }
      case 'home': await requestExit(async () => { await refresh(); state.view = 'home'; render(); window.scrollTo(0,0); }); break;
      case 'tab': await requestExit(async () => { await refresh(); if (button.dataset.view==='library') {await goLibrary('all');state.tagOverview=true;render();} else { state.view=button.dataset.view; render(); window.scrollTo(0,0); } }); break;
      case 'edit-home-tags': openHomeTags(true); break;
      case 'all-home-tags': openHomeTags(false); break;
      case 'home-tag': state.favoritesOnly=false;state.since=null;await goLibrary('all',button.dataset.tag);state.homeTagRoute=true;render(); break;
      case 'home-tag-back': state.view='home';state.homeTagRoute=false;render();break;
      case 'category': await requestExit(() => goLibrary('all', '', button.dataset.category)); break;
      case 'new-category': await requestExit(() => openEditor({...newNote(),category:state.category || 'daily'})); break;
      case 'done': case 'all': await requestExit(() => goLibrary('all')); break;
      case 'drafts': await requestExit(async()=>{state.draftsReturn=state.view==='library'?'library':'home';await refresh();state.view='drafts';render();window.scrollTo(0,0);});break;
      case 'drafts-back':state.view=state.draftsReturn||'home';render();break;
      case 'open-draft':{const draft=state.drafts.find(n=>n.id===button.dataset.id);if(draft)await openEditor(draft,draft.baseUpdatedAt);break;}
      case 'filter-tag': state.tagMenu=false; await requestExit(() => goLibrary('all', button.dataset.tag)); break;
      case 'new': await requestExit(() => openEditor()); break;
      case 'capture-new': await requestExit(async () => { await openEditor(); await openCamera(); }); break;
      case 'sample': await requestExit(async () => { const note = newNote(); note.text = 'Their gestures feel so natural. I want to use them in my next figure drawing.'; note.tags = ['Street observation', 'Drawing reference']; note.attachments = [{ id: crypto.randomUUID(), kind: 'sample' }]; await openEditor(note); scheduleDraft(); }); break;
      case 'open-note': {
        const n = (state.filter === 'drafts' ? state.drafts : state.notes).find(n => n.id === button.dataset.id);
        const draft = state.drafts.find(d => d.id === n.id);
        if (state.filter === 'drafts') await openEditor(n,n.baseUpdatedAt);
        else if (!draft) { state.detailReturn=state.view;state.note=structuredClone(n); state.view='detail'; render(); window.scrollTo(0,0); }
        else { await openEditor(draft, draft.baseUpdatedAt); notify('Unsaved edits were restored from a draft.'); }
        break;
      }
      case 'exit': await requestExit(); break;
      case 'review': if(hasContent(state.note)&&!state.busy&&!state.recording){await persistDraft();state.view='review';render();} break;
      case 'review-back': state.view='editor';render();break;
      case 'detail-back': state.view=state.detailReturn||'library';render();break;
      case 'save': await save(); break;
      case 'finish-typing': $('#thought').blur(); button.focus(); break;
      case 'tags': openTags(); break;
      case 'add-image': $('#thought').blur(); $('#image-picker').click(); break;
      case 'remove-attachment': state.note.attachments = state.note.attachments.filter(a => a.id !== button.dataset.id); renderAttachments(); updateSave(); scheduleDraft(); break;
      case 'record': await startRecording(); break;
      case 'stop-recording': await stopRecording(); break;
      case 'camera': await openCamera(); break;
      case 'help': showHelp(); break;
      case 'delete': {
        if (state.busy) { notify('Processing an attachment. Please wait.'); break; }
        openDialog(`${dialogHeader('Delete record？')}<div class="dialog-body"><p>This record will move to Profile → Recently deleted, where it can be restored for 30 days.</p><div class="dialog-buttons"><button class="btn danger" id="confirm-delete">Delete record</button><button class="btn" data-dialog="close">Cancel</button></div></div>`);
        $('#confirm-delete').onclick = async () => { try { clearTimeout(draftTimer); if (state.recording) await stopRecording(); clearTimeout(draftTimer); await draftQueue; await deleteNote(state.note.id); pendingDraft = false; closeDialog(); await goLibrary('all'); channel?.postMessage('changed'); notify('Record deleted'); } catch (e) { report(e); } };
        break;
      }
    }
  } catch (error) { report(error); }
});

async function openEntries(plan = state.entryPlan) {
  state.entryPlan = ENTRY_PLANS[plan] ? plan : 'a1'; state.entryStep = 'ready'; state.entryScreenshot = null; state.view = 'entries'; state.note = null; state.busy = false;
  render(); window.scrollTo(0, 0);
}
async function enterFromPlan(plan, realCamera = false) {
  const note = newNote(); note.entryMethod = plan;
  if (plan === 'a1') {
    if (!state.entryScreenshot) throw new Error('Simulate a screenshot before opening a record.');
    note.attachments = [{ id: crypto.randomUUID(), kind: 'screenshot', name: 'prototype-screenshot.png', blob: state.entryScreenshot }];
  }
  if (plan === 'a2' && !realCamera) note.attachments = [{ id: crypto.randomUUID(), kind: 'sample', label: 'Photos' }];
  await openEditor(note); if (hasContent(note)) scheduleDraft();
  if (realCamera) await openCamera();
}
app.addEventListener('click', async event => {
  const planButton = event.target.closest('[data-entry-plan]'), actionButton = event.target.closest('[data-entry]');
  try {
    if (planButton) { await openEntries(planButton.dataset.entryPlan); return; }
    if (!actionButton || state.view !== 'entries' || state.busy) return;
    switch (actionButton.dataset.entry) {
      case 'restart': await openEntries(); break;
      case 'take-screenshot':
        state.busy = true; actionButton.disabled = true;
        try { state.entryScreenshot = await makeDemoScreenshot(); state.entryStep = 'captured'; render(); }
        finally { state.busy = false; if (actionButton.isConnected) actionButton.disabled = false; }
        break;
      case 'capture-screenshot': await enterFromPlan('a1'); break;
      case 'widget': state.entryStep = 'camera'; render(); break;
      case 'sample-photo': await enterFromPlan('a2'); break;
      case 'real-camera': await enterFromPlan('a2', true); break;
      case 'swipe': await enterFromPlan('b'); break;
      case 'direct': await enterFromPlan('c'); break;
    }
  } catch (e) { report(e); }
});

document.addEventListener('keydown', event => {
  if (event.isComposing || dialog.open) return;
  if ((event.ctrlKey || event.metaKey) && event.key === 'Enter' && ['editor','review'].includes(state.view)) { event.preventDefault(); if(state.view==='review')save();else if(hasContent(state.note)&&!state.busy&&!state.recording)persistDraft().then(()=>{state.view='review';render();}).catch(report); }
  if (event.key === 'Escape' && ['editor','review'].includes(state.view)) { event.preventDefault(); requestExit().catch(report); }
});
window.addEventListener('beforeunload', event => { if (pendingDraft || state.busy || state.recording) { event.preventDefault(); event.returnValue = ''; } });
document.addEventListener('visibilitychange', () => { if (document.visibilityState === 'hidden' && state.view === 'editor') { stopRecording().then(() => persistDraft()).catch(storageFailed); } });
window.addEventListener('pagehide', () => { audioRequest++; cameraRequest++; audioStream?.getTracks().forEach(t => t.stop()); cameraStream?.getTracks().forEach(t => t.stop()); });
async function refreshVisibleRecords() { if (['home','library','profile'].includes(state.view) && !dialog.open) { await refresh(); render(); } }
if (channel) channel.onmessage = () => refreshVisibleRecords().catch(report);
document.addEventListener('visibilitychange',()=>{if(document.visibilityState==='visible')refreshVisibleRecords().catch(report);});
try { await seedWireframeExamples(); await refresh(); const entry = new URL(location.href).searchParams.get('entry'); if (ENTRY_PLANS[entry]) await openEntries(entry); else { render(); renderCards(); } } catch (error) { state.storageError = 'Browser storage is unavailable. Allow this site to save local data and reopen it.'; render(); report(error); }

function showFindFilter() {
  openDialog(`${dialogHeader('Filter records')}<form class="dialog-body" id="find-filter-form"><label class="filter-check"><input name="favorites" type="checkbox" ${state.favoritesOnly?'checked':''}>Favorites only</label><label class="category-picker">Category<select name="category"><option value="">All categories</option>${CATEGORIES.map(c=>`<option value="${c.id}" ${state.category===c.id?'selected':''}>${c.title}</option>`).join('')}</select></label><label class="filter-check"><input name="recent" type="checkbox" ${state.since?'checked':''}>Last 7 days</label><button class="btn primary" type="submit">Apply filters</button></form>`);
  $('#find-filter-form').onsubmit=event=>{event.preventDefault();const data=new FormData(event.currentTarget);state.favoritesOnly=data.has('favorites');state.category=data.get('category');state.since=data.has('recent')?new Date(Date.now()-7*86400000).toISOString():null;state.tagOverview=false;closeDialog();render();renderCards();};
}
function openDetailTags() {
  const note=state.notes.find(n=>n.id===state.note.id);
  openDialog(`${dialogHeader('Edit tags')}<form class="dialog-body" id="detail-tags-form"><p>Separate tags with commas.</p><input class="tag-search" name="tags" aria-label="RecordTags" value="${esc(note.tags.join(', '))}"><button class="btn primary" type="submit">Save tags</button></form>`);
  $('#detail-tags-form').onsubmit=async event=>{event.preventDefault();try{const tags=new FormData(event.currentTarget).get('tags').split(/[,，]/);await updateNoteMetadata(note.id,{tags});await refresh();state.note=structuredClone(state.notes.find(n=>n.id===note.id));closeDialog();render();channel?.postMessage('changed');}catch(error){report(error);}};
}

function showMaterials() {
  if (state.busy || state.recording) { notify('Finish processing or recording before continuing.'); return; }
  document.activeElement?.blur();
  openDialog(`${dialogHeader('Add')}<div class="material-grid">${[['image','Image','Image'],['camera','Camera','Camera'],['sketch','Sketch','Pen'],['table','Table','Table'],['file','Files','Folder'],['scan','Scan','Scan'],['ocr','Extract text','Text']].map(([id,label,asset])=>`<button data-material="${id}">${designIcon('EditorAddIcon'+asset)}${label}</button>`).join('')}</div>`);
  dialog.querySelectorAll('[data-material]').forEach(button=>button.onclick=async()=>{
    const kind=button.dataset.material;closeDialog();
    if(kind==='image') $('#image-picker').click();
    if(kind==='camera') await openCamera();
    if(kind==='scan') { await openCamera(); if($('#dialog-title')) $('#dialog-title').textContent='Scan'; if($('#camera-status')) $('#camera-status').textContent='Place the document flat and take a photo. Use Extract text to recognize its contents.'; }
    if(kind==='file') $('#document-picker').click();
    if(kind==='ocr') $('#ocr-picker').click();
    if(kind==='table') { state.note.table ||= [['',''],['','']]; render(); scheduleDraft(); }
    if(kind==='sketch') openSketch({openDialog,closeDialog,dialogHeader,save:blob=>{state.note.attachments.push({id:crypto.randomUUID(),kind:'drawing',name:'Sketch.png',blob});renderAttachments();updateSave();scheduleDraft();}});
  });
}
$('#document-picker').onchange=async event=>{
  const file=event.target.files[0];event.target.value='';if(!file)return;
  if(file.size>25*1024*1024||!['application/pdf','text/plain'].includes(file.type)){notify('Choose a PDF or TXT file under 25 MB.');return;}
  state.note.attachments.push({id:crypto.randomUUID(),kind:'file',name:file.name,blob:file});renderAttachments();updateSave();scheduleDraft();
};
$('#ocr-picker').onchange=async event=>{
  const file=event.target.files[0];event.target.value='';if(!file)return;
  if(file.size>20*1024*1024){notify('Choose an image under 20 MB.');return;}
  await extractText(file,{openDialog,closeDialog,dialogHeader,report,append:text=>{state.note.text+=(state.note.text?'\n':'')+text;render();updateSave();scheduleDraft();}});
};

function showAddToBoard(){
 openDialog(`${dialogHeader('Add to board')}<div class="dialog-body">${state.boards.map(b=>`<button class="import-record" data-add-board="${b.id}">${esc(b.title)} ${b.cards.some(c=>c.noteID===state.note.id)?'✓':''}</button>`).join('')}<form id="new-board-note"><input class="tag-search" name="name" placeholder="New board name" aria-label="New board name" required><button class="btn primary">Create and add</button></form></div>`);
 document.querySelectorAll('[data-add-board]').forEach(b=>b.onclick=async()=>{try{await changeBoard(b.dataset.addBoard,x=>addBoardCard(x,state.note.id));await refresh();closeDialog();notify('Added to board');}catch(e){report(e);}});
 $('#new-board-note').onsubmit=async e=>{e.preventDefault();const name=new FormData(e.currentTarget).get('name').trim();if(!name)return;try{await updateWorkspace(w=>w.boards.push(addBoardCard(newBoard(name),state.note.id)));await refresh();closeDialog();notify('Board created and record added');}catch(e){report(e);}};
}

let holdTimer;app.addEventListener('contextmenu',e=>{const c=e.target.closest('[data-record-menu]');if(c){e.preventDefault();recordMenu(c.dataset.recordMenu);}});
app.addEventListener('pointerdown',e=>{const c=e.target.closest('[data-record-menu]');if(c)holdTimer=setTimeout(()=>recordMenu(c.dataset.recordMenu),600);});
for(const event of ['pointerup','pointercancel','pointermove'])app.addEventListener(event,()=>clearTimeout(holdTimer));
function recordMenu(id){const n=state.notes.find(n=>n.id===id);if(!n)return;openDialog(`${dialogHeader('Record actions')}<div class="dialog-body record-actions"><button id="action-favorite" class="btn">${designIcon('ActionIconStar')}${n.isFavorite?'Remove favorite':'Favorite record'}</button><button id="action-tag" class="btn">${designIcon('ActionIconTag')}Edit tags</button><button id="action-delete" class="btn">${designIcon('ActionIconTrash')}Delete record</button></div>`);$('#action-favorite').onclick=async()=>{await updateNoteMetadata(id,{isFavorite:!n.isFavorite});await refresh();closeDialog();render();};$('#action-tag').onclick=()=>{state.note=structuredClone(n);openDetailTags();};$('#action-delete').onclick=async()=>{await deleteNote(id);await refresh();closeDialog();render();notify('Moved to Recently deleted');};}

app.addEventListener('contextmenu',e=>{if(e.target.closest('.category-new')){e.preventDefault();openDialog(`${dialogHeader('Quick capture demo')}<div class="dialog-body">${ENTRY_ORDER.map(id=>`<button class="btn" data-quick-plan="${id}">${ENTRY_PLANS[id].code} · ${ENTRY_PLANS[id].title}</button>`).join('')}</div>`);document.querySelectorAll('[data-quick-plan]').forEach(b=>b.onclick=()=>{closeDialog();openEntries(b.dataset.quickPlan);});}});

app.addEventListener('contextmenu',e=>{if(e.target.closest('[data-action="find-all-tags"]')){e.preventDefault();state.tagMenu=true;render();}});
