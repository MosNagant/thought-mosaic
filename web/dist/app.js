import { profileMarkup, bindProfile } from './profile.js';
import { encodeBackup, decodeBackup } from './backup.js';
import { importWorkspace } from './model.js';
import { boardsMarkup, canvasMarkup, bindBoards } from './boards.js';
import { newBoard, addBoardCard, updateWorkspace, changeBoard } from './model.js';
import { structuredEditor, structuredContent, bindStructuredEditor, openSketch, extractText } from './editor-tools.js';
import { homeMarkup, workspaceNav, categoryPicker, findHeader, tagGroupsMarkup, detailMarkup, designIcon } from './workspace.js';
import { CATEGORIES, categoryOf, filterNotes, updateNoteMetadata } from './model.js';
import { ENTRY_PLANS, ENTRY_ORDER, entriesMarkup, makeDemoScreenshot } from './entries.js';
import { DEFAULT_TAGS, normalizeTags, newNote, hasContent, title, signature, matches, readArchive, putDraft, removeDraft, saveNote, deleteNote, importNotes } from './model.js';

const $ = (selector, root = document) => root.querySelector(selector);
const app = $('#app'), dialog = $('#dialog');
const state = { notes: [], drafts: [], boards:[], profile:{name:'我的空间'}, customTags:[], trash:[], view: 'home', category: '', favoritesOnly:false, since:null, layout:'grid', tagOverview:true, filter: 'all', tag: '', query: '', note: null, original: null, baseUpdatedAt: null, busy: false, storageError: '', recording: false, entryPlan: 'a1', entryStep: 'ready', entryScreenshot: null };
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
const sampleArt = '<div class="sample-art" role="img" aria-label="Figma 原型中的人物和场景灰色示意图"><i></i><i></i><i></i></div>';
const brand = `<button class="brand" data-action="home" aria-label="Thought Mosaic 首页"><span class="brand-mark" aria-hidden="true"><i></i><i></i><i></i><i></i></span><span class="brand-name">Thought Mosaic<span class="brand-sub">灵感，从此刻开始</span></span></button>`;
let draftTimer, draftQueue = Promise.resolve(), pendingDraft = false, toastTimer;
let objectURLs = [], recorder = null, audioStream = null, recordingInterval, recordingStart, recordingPromise, audioRequest = 0, cameraRequest = 0, cameraStream = null, dialogCleanup = null, dialogReturnFocus;
const channel = typeof BroadcastChannel !== 'undefined' ? new BroadcastChannel('thought-mosaic-updates') : null;
function url(blob) { const value = URL.createObjectURL(blob); objectURLs.push(value); return value; }
function releaseURLs() { objectURLs.forEach(value => URL.revokeObjectURL(value)); objectURLs = []; }
function date(value, full = false) { return new Intl.DateTimeFormat('zh-CN', full ? { month: 'long', day: 'numeric', hour: '2-digit', minute: '2-digit' } : { month: '2-digit', day: '2-digit' }).format(new Date(value)); }
function allTags() { return normalizeTags([...state.notes.flatMap(n => n.tags), ...state.drafts.flatMap(n => n.tags), ...DEFAULT_TAGS]); }
function notify(message) { clearTimeout(toastTimer); $('#toast').textContent = message; $('#toast').classList.add('visible'); toastTimer = setTimeout(() => $('#toast').classList.remove('visible'), 4500); }
function report(error) { console.error(error); notify(error?.message || '操作没有完成，请重试。'); }
function storageFailed(error) { state.storageError = '内容未能写入浏览器。请检查可用空间或浏览器存储设置，当前页面的文字仍然保留。'; updateDraftStatus('草稿保存失败'); report(error); }
async function refresh() { Object.assign(state, await readArchive()); }
function changed() { return state.note && signature(state.note) !== signature(state.original); }
function editableUnsaved() { return state.view === 'editor' && (changed() || (!state.baseUpdatedAt && hasContent(state.note))); }

function render() {
  releaseURLs();
  app.innerHTML = `<div class="shell"><aside class="sidebar">${brand}<button class="btn primary new-button" data-action="new">${icon('plus')}新建记录</button>
    <nav class="sidebar-nav" aria-label="记录导航"><button class="nav-item ${state.view === 'home' ? 'active' : ''}" data-action="home">${icon('edit')}记录首页</button><button class="nav-item ${state.view === 'library' && state.filter === 'all' && !state.tag ? 'active' : ''}" data-action="all">${icon('grid')}全部记录<span class="count">${state.notes.length}</span></button><button class="nav-item ${state.filter === 'drafts' ? 'active' : ''}" data-action="drafts">${icon('edit')}我的草稿<span class="count">${state.drafts.length}</span></button></nav>
    <button class="nav-item ${state.view === 'entries' ? 'active' : ''}" data-action="entries">${icon('arrow')}快捷唤醒体验</button><div class="side-label">灵感标签</div><div class="side-tags">${allTags().slice(0,10).map(t => `<button class="side-tag ${state.tag === t ? 'active' : ''}" data-action="filter-tag" data-tag="${esc(t)}"><span>#</span>${esc(t)}</button>`).join('')}</div>
    <div class="sidebar-bottom"><button class="nav-item" data-action="sample">${icon('grid')}体验原型示例</button><button class="nav-item" data-action="help">${icon('help')}使用说明与备份</button><div class="local-label">${icon('lock')}仅保存在此浏览器</div><p class="sidebar-footnote">THOUGHT MOSAIC · WEB DEMO</p></div></aside>
    <main class="main"><header class="mobile-header">${brand}<button class="icon-btn" data-action="help" aria-label="使用说明与备份">${icon('help')}</button></header><header class="topbar"><div class="path">我的空间<span>/</span><strong>${state.view === 'home' ? '记录首页' : ['boards','board'].includes(state.view) ? '灵感板' : state.view === 'profile' ? '我的' : state.view === 'editor' ? '快速记录' : state.view === 'saved' ? '已保存' : state.view === 'entries' ? '快捷唤醒体验' : '灵感库'}</strong></div><div class="edition"><span class="dot"></span>浏览器体验版</div></header><div class="workspace ${state.view === 'editor' ? 'editor-workspace' : ''}">${state.storageError ? `<div class="error-banner" role="alert">${esc(state.storageError)}</div>` : ''}${state.view === 'detail' ? detailMarkup(state.note, detailAttachments()) : state.view === 'home' ? homeMarkup(state.notes, state.drafts) : state.view === 'boards' ? boardsMarkup(state) : state.view === 'board' ? canvasMarkup(state) : state.view === 'profile' ? profileMarkup(state,url) : state.view === 'editor' ? editorMarkup() : state.view === 'saved' ? savedMarkup() : state.view === 'entries' ? entriesMarkup(state.entryPlan, state.entryStep, state.entryScreenshot ? url(state.entryScreenshot) : '') : libraryMarkup()}</div></main>${['editor','saved','detail'].includes(state.view) ? '' : workspaceNav(state.view)}</div>`;
  if (state.view === 'profile') bindProfile({state,render,refresh,openDialog,closeDialog,dialogHeader,report,notify,imageAttachment,exportBackup});
  if (state.view === 'boards' || state.view === 'board') bindBoards({state,app,render,refresh,openDialog,closeDialog,dialogHeader,report,notify,openNote:id=>{state.note=structuredClone(state.notes.find(n=>n.id===id));state.view='detail';render();}});
  if (state.view === 'library') {
    $('#search').value = state.query;
    $('#search').addEventListener('input', event => { state.query = event.target.value; state.tagOverview=false; renderCards(); });
  }
  if (state.view === 'editor') {
    $('#thought').value = state.note.text;
    $('#thought').addEventListener('input', event => { state.note.text = event.target.value; $('#character-count').textContent = `${Array.from(state.note.text).length} 字`; updateSave(); scheduleDraft(); });
    bindStructuredEditor(state.note, ()=>{updateSave();scheduleDraft();});
    renderAttachments();
    $('#note-category').addEventListener('change', event => { state.note.category = event.target.value; scheduleDraft(); });
  }
}
function libraryMarkup() {
  const tags=normalizeTags(state.notes.flatMap(n=>n.tags));
  return `${findHeader(state,tags)}${state.drafts.length?`<button class="btn compact" data-action="drafts">继续草稿 · ${state.drafts.length}</button>`:''}<div class="find-count">${state.filter==='drafts'?'我的草稿':'记录'}<span id="result-count"></span></div><div class="note-grid ${state.layout==='list'?'list-layout':'masonry-layout'}" id="note-grid">${cardsMarkup()}</div><div class="find-footer"><button class="btn" data-action="new">新增记录</button><button class="text-button" data-action="entries">快捷唤醒体验 · A1 / A2 / B / C</button><button class="text-button" data-action="sample">体验 Figma 原型示例</button></div>`;
}
function filteredNotes() { return filterNotes(state.filter==='drafts'?state.drafts:state.notes, {query:state.query,tag:state.tag,category:state.category,favoritesOnly:state.favoritesOnly,since:state.since}); }
function detailAttachments() {
  return `<div class="detail-materials">${state.note.attachments.map(a=>a.kind==='sample'?sampleArt:a.kind==='file'?`<a class="btn" href="${url(a.blob)}" download="${esc(a.name||'附件')}">${esc(a.name||'附件')}</a>`:a.kind==='audio'?`<audio controls src="${url(a.blob)}" aria-label="语音录音"></audio>`:`<img src="${url(a.blob)}" alt="记录素材">`).join('')}</div>`;
}
function cardsMarkup() {
  const tags=normalizeTags(state.notes.flatMap(n=>n.tags));
  if(state.filter!=='drafts' && state.tagOverview && state.layout==='grid' && !state.query && !state.tag && !state.category && !state.favoritesOnly && !state.since && tags.length) return tagGroupsMarkup(state.notes,tags);
  const items=filteredNotes();
  if (!items.length) return `<div class="empty"><h3>没有找到记录</h3><p>试试其他文字或筛选条件，也可以先新增一条。</p></div>`;
  return items.map(n=>{
    const first=n.attachments.find(a=>a.kind!=='audio')||n.attachments[0];
    const preview=first?`<div class="card-preview">${first.kind==='sample'?sampleArt:first.kind==='audio'?icon('mic'):first.kind==='file'?`<span class="file-preview">${esc(first.name||'文件附件')}</span>`:`<img src="${url(first.blob)}" alt="记录图片" loading="lazy">`}</div>`:'';
    return `<article class="note-card"><button class="note-open" data-action="open-note" data-id="${esc(n.id)}" aria-label="打开记录：${esc(title(n))}">${preview}<div class="note-card-copy">${state.filter==='drafts'?'<span class="draft-badge">草稿 · 继续编辑</span>':''}<h3>${esc(title(n))}</h3><div class="card-tags">${n.tags.map(t=>`<span class="tiny-tag"># ${esc(t)}</span>`).join('')}</div><div class="card-meta">${date(n.createdAt,true)}</div></div></button>${state.filter==='drafts'?'':`<button class="record-star ${n.isFavorite?'is-favorite':''}" data-action="favorite" data-id="${esc(n.id)}" aria-label="${n.isFavorite?'取消收藏':'收藏记录'}">${designIcon('ActionIconStar')}</button>`}</article>`;
  }).join('');
}
function renderCards() { if (!$('#note-grid')) return; releaseURLs(); $('#note-grid').innerHTML=cardsMarkup(); $('#result-count').textContent=` / ${filteredNotes().length}`; }
function editorMarkup() {
  return `<div class="page-heading"><div><div class="eyebrow">CAPTURE THE MOMENT</div><h1>让想法，落在这里。</h1></div></div><div class="editor-wrap"><section class="editor-paper" aria-label="快速记录编辑器"><header class="editor-nav"><button class="icon-btn" data-action="exit" aria-label="返回灵感库">${icon('back')}</button><h1>快速记录</h1><button id="save-note" class="btn primary" data-action="save" ${hasContent(state.note) ? '' : 'disabled'}>保存</button></header><div class="editor-body">${state.note.entryMethod && ENTRY_PLANS[state.note.entryMethod] ? `<div class="entry-origin">来自方案 ${ENTRY_PLANS[state.note.entryMethod].code} · ${ENTRY_PLANS[state.note.entryMethod].title}</div>` : ''}<div id="attachments" class="attachment-list"></div><input id="note-title" class="note-title" aria-label="记录标题" placeholder="标题（可选）" value="${esc(state.note.titleText||'')}"><h2><label for="thought">想记住什么？一句话也可以。</label></h2><div class="text-box"><textarea class="text-style-${state.note.textStyle||'body'}" id="thought" placeholder="刚刚想到了什么？" aria-label="想法内容" spellcheck="false"></textarea><div class="input-footer"><span id="character-count">${Array.from(state.note.text).length} 字</span><button data-action="finish-typing">完成输入</button><button id="record-audio" data-action="record">${icon('mic')}语音</button></div><div id="recording-area"></div></div>${structuredEditor(state.note)}<div class="material-actions"><button class="btn" data-action="more-materials">${designIcon('EditorKeyboardIconPlus')}更多素材</button><button class="btn" data-action="camera">${icon('camera')}拍照</button><button class="btn" data-action="add-image">${icon('image')}添加图片</button></div>${categoryPicker(state.note)}<div class="tag-section"><h3>标签 <span>（可选）</span></h3><div class="chips" id="selected-tags">${selectedTagsMarkup()}</div></div><div class="editor-foot"><span>${date(state.note.createdAt, true)}</span><span id="draft-status" role="status">${state.drafts.some(n => n.id === state.note.id) ? '已恢复草稿' : '随时记下，不用着急'}</span></div>${state.baseUpdatedAt ? `<button class="btn ghost compact danger" data-action="delete">${icon('trash')}删除这条记录</button>` : ''}</div></section><aside class="editor-aside"><div class="eyebrow">A LITTLE SPACE FOR YOU</div><h2>想法还很零散，<br>也没关系。</h2><p>留下当时的画面、声音和心情。<br>将来的某一天，它们也许会连成新的灵感。</p><div class="aside-line"></div><div class="shortcut"><kbd>${navigator.platform.includes('Mac') ? '⌘' : 'Ctrl'} + Enter</kbd>保存记录</div><p>图片可以拖进来，也可以直接粘贴。编辑会自动保留为草稿。</p></aside></div>`;
}
function selectedTagsMarkup() { return state.note.tags.map(t => `<button class="chip" data-action="tags">${esc(t)}</button>`).join('') + `<button class="chip" data-action="tags">${icon('plus')}添加标签</button>`; }
function renderAttachments() {
  const list = $('#attachments'); if (!list) return;
  releaseURLs();
  list.innerHTML = state.note.attachments.map((a, i) => `<div class="attachment"><div class="attachment-head"><span class="chip">${icon('check')}${a.kind === 'file' ? '文件' : a.kind === 'drawing' ? '手绘' : a.kind === 'audio' ? '语音' : a.kind === 'screenshot' || a.kind === 'sample' && a.label !== '照片' ? '截图' : '图片'}</span><button class="icon-btn" data-action="remove-attachment" data-id="${esc(a.id)}" aria-label="移除第 ${i + 1} 份素材">${icon('close')}</button></div>${a.kind === 'sample' ? sampleArt : a.kind === 'file' ? `<a class="btn" href="${url(a.blob)}" download="${esc(a.name||'附件')}">${esc(a.name||'附件')}</a>` : a.kind === 'audio' ? `<audio controls preload="metadata" src="${url(a.blob)}" aria-label="语音录音 ${i + 1}"></audio>` : `<img src="${url(a.blob)}" alt="添加的图片 ${i + 1}">`}</div>`).join('');
}
function savedMarkup() { const n = state.note; return `<section class="saved-view"><div class="check-circle">${icon('check')}</div><div class="eyebrow">ONE MORE PIECE OF INSPIRATION</div><h1>已保存</h1><p>这个小小的念头，已经被好好留下。</p><div class="saved-summary"><strong>本次保存内容</strong>${[n.text.trim() ? '想法文字' : '', n.attachments.length ? `${n.attachments.length} 份素材` : '', n.tags.length ? `${n.tags.length} 个标签` : ''].filter(Boolean).join('、')}<div class="saved-title">${esc(title(n))}</div></div><button class="btn primary" data-action="done">完成，回到灵感库 ${icon('arrow')}</button><button class="btn" data-action="new">继续记录</button><p class="storage-copy">已保存在此浏览器。其他设备上的记录互相独立。</p>${state.note.entryMethod && ENTRY_PLANS[state.note.entryMethod] ? `<div class="entry-saved-actions"><p>方案 ${ENTRY_PLANS[state.note.entryMethod].code} 已完成：唤醒 → 记录 → 保存</p><button class="btn" data-action="next-entry">体验下一种入口 →</button><button class="btn ghost" data-action="entries">返回方案选择</button></div>` : ''}</section>`; }
function updateSave() { const button = $('#save-note'); if (button) button.disabled = !hasContent(state.note) || state.busy || state.recording; }
function updateDraftStatus(text) { if ($('#draft-status')) $('#draft-status').textContent = text; }
function scheduleDraft() {
  clearTimeout(draftTimer); pendingDraft = true; updateDraftStatus('正在保留…');
  draftTimer = setTimeout(() => { persistDraft().catch(storageFailed); }, 350);
}
function persistDraft() {
  clearTimeout(draftTimer);
  if (state.view !== 'editor') return draftQueue;
  const snapshot = structuredClone(state.note), base = state.baseUpdatedAt;
  const shouldStore = hasContent(snapshot) && (changed() || !base);
  const queued = draftQueue.catch(() => {}).then(() => shouldStore ? putDraft(snapshot, base) : removeDraft(snapshot.id));
  draftQueue = queued;
  return queued.then(() => { if (draftQueue === queued) { pendingDraft = false; updateDraftStatus(shouldStore ? '草稿已保留' : '尚无未保存内容'); } });
}
async function openEditor(note = newNote(), base = null) {
  state.note = structuredClone(note); state.original = structuredClone(state.notes.find(n => n.id === note.id) || (base ? note : newNote())); state.baseUpdatedAt = base; state.view = 'editor'; state.busy = false;
  render(); window.scrollTo(0, 0);
}
async function goLibrary(filter = state.filter, tag = '', category = '') {
  state.category = category;
  await refresh(); state.tagOverview=false; state.view = 'library'; state.note = null; state.original = null; state.filter = filter; state.tag = tag; state.query = ''; state.busy = false; render(); renderCards(); window.scrollTo(0, 0);
}
function openDialog(content, { className = '', cleanup = null } = {}) {
  if (dialog.open) closeDialog();
  dialogReturnFocus = document.activeElement;
  dialog.className = className; dialog.innerHTML = content; dialogCleanup = cleanup; dialog.showModal();
}
function closeDialog() { if (dialogCleanup) { dialogCleanup(); dialogCleanup = null; } dialog.close(); dialog.innerHTML = ''; if (dialogReturnFocus?.isConnected) dialogReturnFocus.focus({ preventScroll: true }); }
function dialogHeader(text) { return `<div class="dialog-header"><h2 id="dialog-title">${esc(text)}</h2><button class="icon-btn" data-dialog="close" aria-label="关闭">${icon('close')}</button></div>`; }
dialog.addEventListener('cancel', event => { event.preventDefault(); closeDialog(); });
dialog.addEventListener('click', event => { if (event.target.closest('[data-dialog="close"]')) closeDialog(); });
async function requestExit(next = () => goLibrary('all')) {
  if (state.busy) { notify('正在处理素材，请稍等一下。'); return; }
  if (state.recording) await stopRecording();
  audioRequest++; resetRecordButton();
  if (!editableUnsaved()) { if (state.view === 'editor') { clearTimeout(draftTimer); await draftQueue; } await next(); return; }
  const active = document.activeElement; active?.blur();
  openDialog(`${dialogHeader('有未保存内容')}<div class="dialog-body"><p>你想怎么处理这次记录？<br>保留草稿，下次可以接着写。</p><div class="dialog-buttons"><button class="btn primary" id="keep-draft">保留草稿</button><button class="btn danger" id="discard-draft">${state.baseUpdatedAt ? '放弃修改' : '放弃记录'}</button><button class="btn" id="continue-edit">继续编辑</button></div></div>`);
  $('#continue-edit').onclick = () => { closeDialog(); if (active?.isConnected) active.focus({ preventScroll: true }); };
  $('#keep-draft').onclick = async () => {
    try { await persistDraft(); closeDialog(); await next(); } catch (e) { storageFailed(e); }
  };
  $('#discard-draft').onclick = async () => {
    try { clearTimeout(draftTimer); await draftQueue.catch(() => {}); await removeDraft(state.note.id); pendingDraft = false; closeDialog(); await next(); } catch (e) { report(e); }
  };
}
async function save() {
  if (state.view !== 'editor' || !hasContent(state.note) || state.busy || state.recording) return;
  state.busy = true; updateSave(); $('#save-note').textContent = '保存中…';
  try {
    clearTimeout(draftTimer); await draftQueue.catch(() => {});
    const saved = await saveNote(state.note, state.baseUpdatedAt);
    pendingDraft = false; state.storageError = ''; state.note = saved; state.original = structuredClone(saved); state.baseUpdatedAt = saved.updatedAt; state.view = 'saved';
    await refresh(); channel?.postMessage('changed'); render(); window.scrollTo(0, 0);
  } catch (e) { report(e); updateDraftStatus('保存未完成，内容仍在'); } finally { state.busy = false; updateSave(); if ($('#save-note')) $('#save-note').textContent = '保存'; }
}

function openTags() {
  let chosen = [...state.note.tags];
  openDialog(`${dialogHeader('添加标签')}<div class="dialog-body"><input class="tag-search" id="tag-search" placeholder="搜索或创建标签" aria-label="搜索或创建标签" autocomplete="off" maxlength="48"><div class="dialog-scroll"><p class="dialog-label">最近使用</p><div class="tag-options" id="tag-options"></div><div id="create-tag-area"></div></div><button class="btn primary tag-confirm" id="confirm-tags">完成</button></div>`, { className: 'tag-dialog' });
  const input = $('#tag-search');
  function draw() {
    const query = normalizeTags([input.value])[0] || '';
    const candidates = normalizeTags([...chosen, ...allTags()]).filter(t => t.toLocaleLowerCase().includes(query.toLocaleLowerCase()));
    $('#tag-options').innerHTML = candidates.map(t => `<button class="chip ${chosen.includes(t) ? 'selected' : ''}" data-tag-option="${esc(t)}" aria-pressed="${chosen.includes(t)}">${chosen.includes(t) ? icon('check') : ''}${esc(t)}</button>`).join('') || '<p class="dialog-label">没有匹配的标签，可以创建一个。</p>';
    $('#create-tag-area').innerHTML = query && !candidates.some(t => t.toLocaleLowerCase() === query.toLocaleLowerCase()) ? `<button class="btn create-tag" id="create-tag">${icon('plus')}创建“${esc(query)}”</button>` : '';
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
  if (!/^image\/(jpeg|png|webp|gif|avif)$/.test(file.type)) throw new Error('请选择 JPG、PNG、WebP、GIF 或 AVIF 图片。HEIC 请先转换为 JPG。');
  if (file.size > 20 * 1024 * 1024) throw new Error('单张图片请小于 20 MB。');
  const source = URL.createObjectURL(file), img = new Image();
  try {
    img.src = source; await img.decode();
    const scale = Math.min(1, 2000 / Math.max(img.naturalWidth, img.naturalHeight));
    const canvas = document.createElement('canvas'); canvas.width = Math.max(1, Math.round(img.naturalWidth * scale)); canvas.height = Math.max(1, Math.round(img.naturalHeight * scale));
    const ctx = canvas.getContext('2d'); ctx.fillStyle = '#fff'; ctx.fillRect(0, 0, canvas.width, canvas.height); ctx.drawImage(img, 0, 0, canvas.width, canvas.height);
    const blob = await new Promise(resolve => canvas.toBlob(resolve, 'image/jpeg', .86));
    if (!blob) throw new Error('图片处理失败，请换一张重试。');
    return { id: crypto.randomUUID(), kind: 'image', name: file.name || 'photo.jpg', blob };
  } finally { URL.revokeObjectURL(source); }
}
async function addImages(files) {
  if (state.view !== 'editor' || state.busy) return;
  const values = Array.from(files); if (!values.length) return;
  if (state.note.attachments.length + values.length > 12) { notify('每条记录最多添加 12 份素材。'); return; }
  state.busy = true; updateSave(); updateDraftStatus('正在处理图片…');
  let added = 0;
  try {
    for (const file of values) { state.note.attachments.push(await imageAttachment(file)); added++; }
  } catch (e) { report(e); } finally {
    state.busy = false; updateSave(); renderAttachments(); if (added) { scheduleDraft(); notify(`已添加 ${added} 张图片`); } else updateDraftStatus('可以继续编辑');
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
  openDialog(`${dialogHeader('拍照记录')}<div class="dialog-body"><video class="camera-video" id="camera-video" autoplay muted playsinline></video><p class="camera-status" id="camera-status">正在打开相机，请允许浏览器使用摄像头。</p><button class="btn primary tag-confirm" id="take-photo" disabled>拍下这一刻</button><button class="btn tag-confirm" id="camera-upload">从设备添加图片</button></div>`, { cleanup });
  $('#camera-upload').onclick = () => { closeDialog(); $('#image-picker').click(); };
  try {
    if (!navigator.mediaDevices?.getUserMedia) throw new Error('当前浏览器不支持相机。可以从设备添加图片。');
    const stream = await navigator.mediaDevices.getUserMedia({ video: { facingMode: 'environment' }, audio: false });
    if (cameraRequest !== token || !dialog.open) { stream.getTracks().forEach(track => track.stop()); return; }
    cameraStream = stream; const video = $('#camera-video'); video.srcObject = stream;
    await video.play();
    if (cameraRequest !== token) return;
    $('#camera-status').textContent = '准备好了。'; $('#take-photo').disabled = false;
    $('#take-photo').onclick = async () => {
      if (!video.videoWidth) { notify('相机画面还没准备好，请稍等。'); return; }
      const canvas = document.createElement('canvas'); canvas.width = video.videoWidth; canvas.height = video.videoHeight; canvas.getContext('2d').drawImage(video, 0, 0);
      const blob = await new Promise(resolve => canvas.toBlob(resolve, 'image/jpeg', .9));
      if (cameraRequest !== token) return;
      closeDialog(); if (blob) await addImages([new File([blob], 'camera.jpg', { type: 'image/jpeg' })]);
    };
  } catch (error) {
    if (cameraRequest !== token) return;
    cameraStream?.getTracks().forEach(track => track.stop()); cameraStream = null;
    $('#camera-status').textContent = error.name === 'NotAllowedError' ? '相机权限未开启。可在地址栏的网站设置中允许，或直接添加图片。' : '没有可用的相机。请检查摄像头连接，或从设备添加图片。';
  }
}
async function startRecording() {
  if (state.busy || state.recording) return;
  if (state.note.attachments.length >= 12) { notify('每条记录最多添加 12 份素材。'); return; }
  if (!navigator.mediaDevices?.getUserMedia || !window.MediaRecorder) { notify('此浏览器不支持录音，请使用新版 Edge、Chrome 或 Safari。'); return; }
  const token = ++audioRequest, noteID = state.note.id;
  $('#record-audio').disabled = true; $('#record-audio').textContent = '等待麦克风权限…';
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
      recorder.onerror = () => { notify('录音发生中断，已录到的部分会尽量保留。'); if (recorder?.state === 'recording') recorder.stop(); };
    });
    recorder.start(500); updateSave();
    $('#recording-area').innerHTML = `<div class="recording"><span class="recording-time"><span class="recording-dot"></span>录音中 <span id="record-timer">00:00</span></span><button data-action="stop-recording">停止录音</button></div>`;
    recordingInterval = setInterval(() => {
      const secs = Math.floor((Date.now() - recordingStart) / 1000);
      if ($('#record-timer')) $('#record-timer').textContent = `${String(Math.floor(secs / 60)).padStart(2, '0')}:${String(secs % 60).padStart(2, '0')}`;
      if (secs >= 300) { stopRecording(); notify('已录满 5 分钟，声音已加入记录。'); }
    }, 250);
  } catch (error) {
    audioStream?.getTracks().forEach(track => track.stop()); audioStream = null; state.recording = false;
    if (token === audioRequest) { resetRecordButton(); notify(error.name === 'NotAllowedError' ? '麦克风权限未开启。可在地址栏的网站设置中允许后重试。' : '没有可用的麦克风，请检查设备后重试。'); }
  }
}
function resetRecordButton() { if ($('#record-audio')) { $('#record-audio').disabled = false; $('#record-audio').innerHTML = `${icon('mic')}语音`; } }
async function stopRecording() { if (recorder?.state === 'recording') { recorder.stop(); await recordingPromise; } }

function showHelp() {
  openDialog(`${dialogHeader('随手记录，安心留下')}<div class="dialog-body"><div class="dialog-scroll"><div class="help-row"><strong>Windows、Mac 和手机都可以</strong>用浏览器打开即可，建议使用新版 Edge、Chrome 或 Safari。保存快捷键为 Ctrl / ⌘ + Enter。</div><div class="help-row"><strong>记录保存在当前浏览器</strong>文字、图片和声音不会上传。不同设备、浏览器的记录互相独立；清除网站数据或无痕窗口关闭后可能丢失，请及时导出备份。</div><div class="help-row"><strong>图片与录音</strong>支持选择、拖入和粘贴图片。相机与麦克风需要浏览器授权；录音保留声音，不自动转成文字。</div><div class="help-row"><strong>这是一个可操作的 Demo</strong>保留 Figma 的记录、标签、草稿和保存流程。“快捷唤醒体验”包含 A1 截图、A2 拍照组件、B 轻点背面两下和 C 直接打开的完整原型流程；场景模拟不会修改系统界面或监听其他 App。</div></div><div class="dialog-buttons" style="margin-top:18px"><button class="btn primary" id="export-backup">${icon('download')}导出记录与草稿</button><button class="btn" id="import-backup">${icon('upload')}导入备份</button></div></div>`);
  $('#export-backup').onclick = () => exportBackup().catch(report);
  $('#import-backup').onclick = () => $('#backup-picker').click();
}
async function blobToData(blob) { return new Promise((resolve, reject) => { const reader = new FileReader(); reader.onload = () => resolve(reader.result); reader.onerror = () => reject(reader.error); reader.readAsDataURL(blob); }); }
async function exportBackup() {
  if (state.recording) await stopRecording();
  if (state.view === 'editor') await persistDraft();
  const archive = await readArchive();
  const blob = new Blob([await encodeBackup(archive)], {type:'application/json'});
  const href = URL.createObjectURL(blob), link = document.createElement('a'); link.href = href; link.download = `thought-mosaic-${new Date().toISOString().slice(0,10)}.json`; link.click(); setTimeout(() => URL.revokeObjectURL(href), 1000); notify('备份已导出，包含记录、素材、灵感板和本地资料。');
}
$('#backup-picker').addEventListener('change', async event => {
  const file = event.target.files[0]; event.target.value = ''; if (!file) return;
  try {
    if (file.size > 100 * 1024 * 1024) throw new Error('备份文件过大，请选择小于 100 MB 的文件。');
    const backup = decodeBackup(await file.text());
    if (state.view === 'editor') await persistDraft();
    openDialog(`${dialogHeader('导入为独立副本？')}<div class="dialog-body"><p>${backup.notes.length} 条记录（含草稿和最近删除）、${backup.boards.length} 个灵感板。不会覆盖现有记录；已设置的个人资料继续保留。</p><button class="btn primary" id="confirm-import">导入备份</button><button class="btn" data-dialog="close">取消</button></div>`);
    $('#confirm-import').onclick=async()=>{try{await importWorkspace(backup);closeDialog();await refresh();if(state.view!=='editor')render();channel?.postMessage('changed');notify('备份已导入为独立副本。');}catch(error){report(error);}};

  } catch (error) { report(error instanceof SyntaxError ? new Error('备份文件无法读取，请选择完整的 JSON 备份。') : error); }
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
      case 'find-all-tags': state.tag='';state.tagOverview=true;render();renderCards();break;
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
      case 'tab': await requestExit(async () => { await refresh(); if (button.dataset.view==='library') await goLibrary('all'); else { state.view=button.dataset.view; render(); window.scrollTo(0,0); } }); break;
      case 'category': await requestExit(() => goLibrary('all', '', button.dataset.category)); break;
      case 'new-category': await requestExit(() => openEditor({...newNote(),category:state.category || 'daily'})); break;
      case 'done': case 'all': await requestExit(() => goLibrary('all')); break;
      case 'drafts': await requestExit(() => goLibrary('drafts')); break;
      case 'filter-tag': await requestExit(() => goLibrary('all', button.dataset.tag)); break;
      case 'new': await requestExit(() => openEditor()); break;
      case 'capture-new': await requestExit(async () => { await openEditor(); await openCamera(); }); break;
      case 'sample': await requestExit(async () => { const note = newNote(); note.text = '两个人的手势很自然，想用在下一张人物画里。'; note.tags = ['街头观察', '绘画参考']; note.attachments = [{ id: crypto.randomUUID(), kind: 'sample' }]; await openEditor(note); scheduleDraft(); }); break;
      case 'open-note': {
        const n = (state.filter === 'drafts' ? state.drafts : state.notes).find(n => n.id === button.dataset.id);
        const draft = state.drafts.find(d => d.id === n.id);
        if (state.filter === 'drafts') await openEditor(n,n.baseUpdatedAt);
        else if (!draft) { state.note=structuredClone(n); state.view='detail'; render(); window.scrollTo(0,0); }
        else { await openEditor(draft, draft.baseUpdatedAt); notify('这条记录有未完成修改，已为你恢复草稿。'); }
        break;
      }
      case 'exit': await requestExit(); break;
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
        if (state.busy) { notify('正在处理素材，请稍等一下。'); break; }
        openDialog(`${dialogHeader('删除这条记录？')}<div class="dialog-body"><p>这条记录将移到“我的 → 最近删除”，30 天内可以恢复。</p><div class="dialog-buttons"><button class="btn danger" id="confirm-delete">删除记录</button><button class="btn" data-dialog="close">取消</button></div></div>`);
        $('#confirm-delete').onclick = async () => { try { clearTimeout(draftTimer); if (state.recording) await stopRecording(); clearTimeout(draftTimer); await draftQueue; await deleteNote(state.note.id); pendingDraft = false; closeDialog(); await goLibrary('all'); channel?.postMessage('changed'); notify('记录已删除'); } catch (e) { report(e); } };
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
    if (!state.entryScreenshot) throw new Error('请先模拟截图，再开始记录。');
    note.attachments = [{ id: crypto.randomUUID(), kind: 'screenshot', name: '原型截图.png', blob: state.entryScreenshot }];
  }
  if (plan === 'a2' && !realCamera) note.attachments = [{ id: crypto.randomUUID(), kind: 'sample', label: '照片' }];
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
  if ((event.ctrlKey || event.metaKey) && event.key === 'Enter' && state.view === 'editor') { event.preventDefault(); save(); }
  if (event.key === 'Escape' && state.view === 'editor') { event.preventDefault(); requestExit().catch(report); }
});
window.addEventListener('beforeunload', event => { if (pendingDraft || state.busy || state.recording) { event.preventDefault(); event.returnValue = ''; } });
document.addEventListener('visibilitychange', () => { if (document.visibilityState === 'hidden' && state.view === 'editor') { stopRecording().then(() => persistDraft()).catch(storageFailed); } });
window.addEventListener('pagehide', () => { audioRequest++; cameraRequest++; audioStream?.getTracks().forEach(t => t.stop()); cameraStream?.getTracks().forEach(t => t.stop()); });
if (channel) channel.onmessage = async () => { if (state.view === 'library') { await refresh(); render(); renderCards(); } };
try { await refresh(); const entry = new URL(location.href).searchParams.get('entry'); if (ENTRY_PLANS[entry]) await openEntries(entry); else { render(); renderCards(); } } catch (error) { state.storageError = '浏览器存储不可用。请允许网站保存本地数据，再重新打开页面。'; render(); report(error); }

function showFindFilter() {
  openDialog(`${dialogHeader('筛选记录')}<form class="dialog-body" id="find-filter-form"><label class="filter-check"><input name="favorites" type="checkbox" ${state.favoritesOnly?'checked':''}>只看收藏</label><label class="category-picker">分类<select name="category"><option value="">全部分类</option>${CATEGORIES.map(c=>`<option value="${c.id}" ${state.category===c.id?'selected':''}>${c.title}</option>`).join('')}</select></label><label class="filter-check"><input name="recent" type="checkbox" ${state.since?'checked':''}>最近 7 天</label><button class="btn primary" type="submit">应用筛选</button></form>`);
  $('#find-filter-form').onsubmit=event=>{event.preventDefault();const data=new FormData(event.currentTarget);state.favoritesOnly=data.has('favorites');state.category=data.get('category');state.since=data.has('recent')?new Date(Date.now()-7*86400000).toISOString():null;state.tagOverview=false;closeDialog();render();renderCards();};
}
function openDetailTags() {
  const note=state.notes.find(n=>n.id===state.note.id);
  openDialog(`${dialogHeader('修改标签')}<form class="dialog-body" id="detail-tags-form"><p>用逗号分隔多个标签。</p><input class="tag-search" name="tags" aria-label="记录标签" value="${esc(note.tags.join(', '))}"><button class="btn primary" type="submit">保存标签</button></form>`);
  $('#detail-tags-form').onsubmit=async event=>{event.preventDefault();try{const tags=new FormData(event.currentTarget).get('tags').split(/[,，]/);await updateNoteMetadata(note.id,{tags});await refresh();state.note=structuredClone(state.notes.find(n=>n.id===note.id));closeDialog();render();channel?.postMessage('changed');}catch(error){report(error);}};
}

function showMaterials() {
  if (state.busy || state.recording) { notify('请先完成当前素材处理或录音。'); return; }
  document.activeElement?.blur();
  openDialog(`${dialogHeader('添加内容')}<div class="material-grid">${[['image','图片','Image'],['camera','相机','Camera'],['sketch','手绘','Pen'],['table','表格','Table'],['file','文件','Folder'],['scan','扫描文档','Scan'],['ocr','提取文字','Text']].map(([id,label,asset])=>`<button data-material="${id}">${designIcon('EditorAddIcon'+asset)}${label}</button>`).join('')}</div>`);
  dialog.querySelectorAll('[data-material]').forEach(button=>button.onclick=async()=>{
    const kind=button.dataset.material;closeDialog();
    if(kind==='image') $('#image-picker').click();
    if(kind==='camera') await openCamera();
    if(kind==='scan') { await openCamera(); if($('#dialog-title')) $('#dialog-title').textContent='拍摄文档'; if($('#camera-status')) $('#camera-status').textContent='将文档平放并拍摄；网页版保留原照片，可继续用提取文字识别。'; }
    if(kind==='file') $('#document-picker').click();
    if(kind==='ocr') $('#ocr-picker').click();
    if(kind==='table') { state.note.table ||= [['',''],['','']]; render(); scheduleDraft(); }
    if(kind==='sketch') openSketch({openDialog,closeDialog,dialogHeader,save:blob=>{state.note.attachments.push({id:crypto.randomUUID(),kind:'drawing',name:'手绘.png',blob});renderAttachments();updateSave();scheduleDraft();}});
  });
}
$('#document-picker').onchange=async event=>{
  const file=event.target.files[0];event.target.value='';if(!file)return;
  if(file.size>25*1024*1024||!['application/pdf','text/plain'].includes(file.type)){notify('请选择 25 MB 以内的 PDF 或 TXT 文件。');return;}
  state.note.attachments.push({id:crypto.randomUUID(),kind:'file',name:file.name,blob:file});renderAttachments();updateSave();scheduleDraft();
};
$('#ocr-picker').onchange=async event=>{
  const file=event.target.files[0];event.target.value='';if(!file)return;
  if(file.size>20*1024*1024){notify('图片请小于 20 MB。');return;}
  await extractText(file,{openDialog,closeDialog,dialogHeader,report,append:text=>{state.note.text+=(state.note.text?'\n':'')+text;render();updateSave();scheduleDraft();}});
};

function showAddToBoard(){
 openDialog(`${dialogHeader('加入灵感板')}<div class="dialog-body">${state.boards.map(b=>`<button class="import-record" data-add-board="${b.id}">${esc(b.title)} ${b.cards.some(c=>c.noteID===state.note.id)?'✓':''}</button>`).join('')}<form id="new-board-note"><input class="tag-search" name="name" placeholder="新灵感板名称" aria-label="新灵感板名称" required><button class="btn primary">创建并加入</button></form></div>`);
 document.querySelectorAll('[data-add-board]').forEach(b=>b.onclick=async()=>{try{await changeBoard(b.dataset.addBoard,x=>addBoardCard(x,state.note.id));await refresh();closeDialog();notify('已加入灵感板');}catch(e){report(e);}});
 $('#new-board-note').onsubmit=async e=>{e.preventDefault();const name=new FormData(e.currentTarget).get('name').trim();if(!name)return;try{await updateWorkspace(w=>w.boards.push(addBoardCard(newBoard(name),state.note.id)));await refresh();closeDialog();notify('已创建灵感板并加入记录');}catch(e){report(e);}};
}
