import test from 'node:test';
import assert from 'node:assert/strict';
import { bindProfile } from '../dist/profile.js';

test('overview opens over home and browsing clears stale Find filters', () => {
  const entry={dataset:{profile:'overview'}}, records={dataset:{stat:'records'}}, boards={dataset:{stat:'boards'}}, jump={dataset:{jump:'library'}};
  const header={}, content={};records.focus=boards.focus=()=>{};
  const previous=globalThis.document;
  globalThis.document={querySelector:s=>({'#overview-content':content,'[data-stat="boards"]':boards,'[data-stat="records"]':records}[s]||header),querySelectorAll:selector=>({'[data-profile]':[entry],'[data-stat]':[records,boards],'[data-jump]':[jump]}[selector]||[])};
  try {
    const state={view:'home',notes:[],boards:[],tag:'Hidden tag',category:'travel',query:'old query',filter:'drafts',favoritesOnly:true,since:'2026-11-16',homeTagRoute:true};
    let modal,closed=0,rendered=0,opened=0;
    bindProfile({state,dialogHeader:title=>`<h2>${title}</h2>`,openDialog:(html,options)=>{modal={html,options};opened++;},closeDialog:()=>closed++,render:()=>rendered++});
    entry.onclick();
    assert.equal(state.view,'home');
    assert.equal(modal.options.className,'overview-drawer');
    assert.match(content.innerHTML,/Monthly record trend/);
    header.onpointerdown({clientX:130,clientY:20,target:{closest:()=>null},pointerId:1});
    header.onpointerup({clientX:20,clientY:25});
    assert.equal(closed,1);assert.equal(state.view,'home');closed=0;entry.onclick();
    const beforeSwitch=opened;boards.onclick();assert.equal(opened,beforeSwitch);assert.equal(state.view,'home');assert.match(content.innerHTML,/New boards by month/);
    records.onclick();jump.onclick();
    assert.equal(closed,1);assert.equal(rendered,1);assert.equal(state.view,'library');
    assert.equal(state.tag,'');assert.equal(state.query,'');assert.equal(state.category,'');
    assert.equal(state.filter,'all');assert.equal(state.favoritesOnly,false);assert.equal(state.since,null);assert.equal(state.homeTagRoute,false);
  } finally { globalThis.document=previous; }
});
