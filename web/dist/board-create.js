import { record2Asset, record2Icon } from './record2.js';
import { newBoard, newNote, addBoardCard, saveBoardDraft, title } from './model.js';
import { escapeHTML as esc } from './workspace.js';

// Nothing is persisted until Save board commits the board and its new records together.
export function openBoardCreator(ctx) {
  const {state,openDialog,closeDialog,refresh,render,report,notify,imageAttachment}=ctx;
  const board=newBoard(''),pending=[],$=selector=>document.querySelector(selector);
  const header=(name,back='board-creator-back')=>`<div class="dialog-header"><button class="icon-btn" id="${back}" aria-label="Back">${record2Icon('885-12841','imgIconBack')}</button><h2 id="dialog-title">${name}</h2></div>`;
  const addPending=note=>{pending.push(note);addBoardCard(board,note.id);};
  function form(){
    openDialog(`${header('Name your board')}<form id="new-board-form"><div class="board-create-copy"><input name="title" aria-label="Board name" placeholder="Add a title..." maxlength="80" value="${esc(board.title)}" required><textarea name="detail" aria-label="Description" placeholder="Add a description...">${esc(board.detail)}</textarea></div><div class="board-create-art" aria-hidden="true">${['imgBackingNote','imgMainFoldedNote','imgFoldedCorner'].map(name=>`<img class="board-paper-layer" src="${record2Asset('885-12841',name)}" alt="">`).join('')}<span class="board-paper-line line-one"><i></i></span><span class="board-paper-line line-two"><i></i></span><img class="board-paper-corner" src="${record2Asset('885-12841','imgCroppedLowerRightPaper')}" alt=""><span class="board-photo-position"><span class="board-photo-rotation"><img src="${record2Asset('885-12841','imgForegroundPhotoCard')}" alt=""></span></span></div><div class="board-create-actions">${[['post','Add post','imgIconAddPost'],['file','Upload file','imgIconUploadFile'],['link','Add link','imgIconAddLink'],['voice','Add voice','imgIconAddVoice']].map(([id,label,icon])=>`<button type="button" data-create-action="${id}">${record2Icon('885-12841',icon)}${label}</button>`).join('')}</div><input id="new-board-file" type="file" accept="image/jpeg,image/png,image/webp,application/pdf,text/plain,audio/*" hidden><div class="board-create-save"><p>${board.cards.length?`${board.cards.length} ${board.cards.length===1?'item':'items'} ready to add`:''}</p><button class="btn primary" type="submit" ${board.title.trim()?'':'disabled'}>Save board</button></div></form>`,{className:'full-page new-board-page'});
    $('#board-creator-back').onclick=closeDialog;
    $('#new-board-form').oninput=event=>{if(event.target.name==='title')board.title=event.target.value;if(event.target.name==='detail')board.detail=event.target.value;$('#new-board-form button[type=submit]').disabled=!board.title.trim();};
    $('#new-board-form').onsubmit=async event=>{event.preventDefault();const button=$('#new-board-form button[type=submit]');button.disabled=true;try{await saveBoardDraft(board,pending);closeDialog();await refresh();state.boardID=board.id;state.view='board';render();notify('Board created');}catch(error){report(error);button.disabled=false;}};
    document.querySelectorAll('[data-create-action]').forEach(button=>button.onclick=()=>({post:selectPosts,file:()=>$('#new-board-file').click(),link:addLink,voice:recordVoice}[button.dataset.createAction])());
    $('#new-board-file').onchange=async event=>{
      const file=event.target.files[0];if(!file)return;
      if(file.size>25*1024*1024||!(/^image\/(jpeg|png|webp)$/.test(file.type)||/^audio\//.test(file.type)||['application/pdf','text/plain'].includes(file.type))){notify('Choose an image, audio, PDF or TXT file under 25 MB.');return;}
      try{const attachment=file.type.startsWith('image/')?await imageAttachment(file):{id:crypto.randomUUID(),kind:file.type.startsWith('audio/')?'audio':'file',blob:file,name:file.name};const note={...newNote(),titleText:file.name,attachments:[attachment]};addPending(note);form();}catch(error){report(error);}
    };
  }
  function selectPosts(){
    const selected=new Set(board.cards.map(c=>c.noteID));
    openDialog(`${header('Add post','board-creator-return')}<div class="dialog-body"><p>Choose existing records for this board.</p><input class="tag-search" id="create-post-search" placeholder="Search records" aria-label="Search records"><div id="create-post-list" class="board-import-list"></div><button class="btn primary" id="create-post-confirm">Add selected post</button></div>`,{className:'final-sheet board-import-sheet',onCancel:form});
    const list=()=>{const q=$('#create-post-search').value.toLowerCase();$('#create-post-list').innerHTML=state.notes.filter(n=>(title(n)+' '+n.text).toLowerCase().includes(q)).map(n=>`<button class="import-record ${selected.has(n.id)?'selected':''}" data-create-post="${n.id}" aria-pressed="${selected.has(n.id)}"><strong>${esc(title(n))}</strong><span>${selected.has(n.id)?'✓':'□'}</span></button>`).join('')||'<p>No matching records.</p>';document.querySelectorAll('[data-create-post]').forEach(button=>button.onclick=()=>{selected.has(button.dataset.createPost)?selected.delete(button.dataset.createPost):selected.add(button.dataset.createPost);list();});};
    $('#board-creator-return').onclick=form;$('#create-post-search').oninput=list;$('#create-post-confirm').onclick=()=>{const pendingIDs=new Set(pending.map(n=>n.id));board.cards=board.cards.filter(c=>pendingIDs.has(c.noteID)||selected.has(c.noteID));selected.forEach(id=>addBoardCard(board,id));form();};list();
  }
  function addLink(){
    openDialog(`${header('Add link','board-creator-return')}<form class="dialog-body" id="create-link-form"><label>Link<input name="url" type="url" class="tag-search" aria-label="Link" placeholder="https://example.com/visual-study" required></label><div class="filter-buttons"><button class="btn" id="cancel-create-link" type="button">Cancel</button><button class="btn primary" type="submit">Add link</button></div></form>`,{className:'final-sheet board-link-sheet',onCancel:form});
    $('#board-creator-return').onclick=$('#cancel-create-link').onclick=form;
    $('#create-link-form').onsubmit=event=>{event.preventDefault();const input=$('#create-link-form input');let url;try{url=new URL(input.value);if(!['http:','https:'].includes(url.protocol))throw new Error();}catch{input.setCustomValidity('Enter an http or https link.');input.reportValidity();input.oninput=()=>input.setCustomValidity('');return;}addPending({...newNote(),titleText:url.hostname,text:url.href});form();};
  }
  async function recordVoice(){
    if(!navigator.mediaDevices?.getUserMedia||!window.MediaRecorder){notify('Voice recording is unavailable in this browser.');return;}
    let active=true,stream,recorder,timer,started,chunks=[];
    const cleanup=()=>{active=false;clearInterval(timer);if(recorder?.state==='recording')recorder.stop();stream?.getTracks().forEach(track=>track.stop());};
    openDialog(`${header('Add voice','board-creator-return')}<div class="dialog-body board-voice-body"><div class="voice-orb">${record2Icon('885-12841','imgIconAddVoice')}</div><strong id="board-voice-time">00:00</strong><p id="board-voice-status" role="status">Waiting for microphone permission…</p><div class="filter-buttons"><button class="btn" id="cancel-board-voice">Cancel</button><button class="btn primary" id="stop-board-voice" disabled>Stop</button></div></div>`,{className:'final-sheet board-voice-sheet',cleanup,onCancel:form});
    $('#board-creator-return').onclick=$('#cancel-board-voice').onclick=form;
    try{
      stream=await navigator.mediaDevices.getUserMedia({audio:true});if(!active){stream.getTracks().forEach(track=>track.stop());return;}
      const mime=['audio/webm;codecs=opus','audio/mp4','audio/ogg;codecs=opus'].find(type=>MediaRecorder.isTypeSupported(type));
      recorder=new MediaRecorder(stream,mime?{mimeType:mime}:undefined);started=Date.now();
      recorder.ondataavailable=event=>{if(event.data.size)chunks.push(event.data);};
      recorder.onstop=()=>{clearInterval(timer);stream.getTracks().forEach(track=>track.stop());if(!active)return;const blob=new Blob(chunks,{type:recorder.mimeType||'audio/webm'});if(blob.size)addPending({...newNote(),attachments:[{id:crypto.randomUUID(),kind:'audio',blob,duration:(Date.now()-started)/1000}]});form();};
      recorder.onerror=()=>{if(active){notify('Recording was interrupted. Please try again.');form();}};
      recorder.start(250);$('#board-voice-status').textContent='Recording…';$('#stop-board-voice').disabled=false;$('#stop-board-voice').onclick=()=>{if(recorder.state==='recording')recorder.stop();};
      timer=setInterval(()=>{const sec=Math.floor((Date.now()-started)/1000);if($('#board-voice-time'))$('#board-voice-time').textContent=String(Math.floor(sec/60)).padStart(2,'0')+':'+String(sec%60).padStart(2,'0');if(sec>=300&&recorder.state==='recording')recorder.stop();},250);
    }catch(error){if(active){form();notify(error.name==='NotAllowedError'?'Microphone permission is off. Allow it in browser settings and try again.':'No microphone is available. Check your device and try again.');}}
  }
  form();
}
