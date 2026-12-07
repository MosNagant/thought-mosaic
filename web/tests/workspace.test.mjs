import test from 'node:test';
import assert from 'node:assert/strict';
import { categoryOf, newNote, prepareSave, signature, filterNotes, archiveTags, selectedHomeTags, recordsWithTag } from '../dist/model.js';
import { homeMarkup } from '../dist/workspace.js';

test('legacy records stay in daily notes and category edits are dirty', () => {
  const old = { ...newNote(), text: 'Old note' }; delete old.category;
  assert.equal(categoryOf(old), 'daily');
  const moved = { ...old, category: 'travel' };
  assert.notEqual(signature(old), signature(moved));
  assert.equal(prepareSave(moved).category, 'travel');
  assert.equal(prepareSave(moved).id, old.id);
});
test('home uses saved tags, case-insensitive counts and keeps the original quote', () => {
  const notes=[{...newNote(),text:'A',tags:['Poster','Colors']},{...newNote(),text:'B',tags:['poster']},{...newNote(),text:'Trash',tags:['Poster'],deletedAt:'2026-11-17T00:00:00Z'}];
  const prefs={customTags:['Poster','Colors','Unused','<img onerror=bad>'],homeTags:['Poster','Colors','Unused','<img onerror=bad>']};
  const html=homeMarkup(notes,[],new Date('2026-11-17T12:00:00'),prefs);
  assert.match(html,/A falling leaf holds the turning world/);
  assert.match(html,/Poster, 2 records/);assert.match(html,/Colors, 1 records/);
  assert.match(html,/Unused, 0 records/);assert.doesNotMatch(html,/<img onerror/);
  assert.deepEqual(recordsWithTag(notes,'POSTER').map(n=>n.text),['A','B']);
  assert.equal(filterNotes(notes.filter(n=>!n.deletedAt),{tag:'POSTER'}).length,2);
});
test('home tag preferences distinguish defaults, empty selection, long lists and hidden records',()=>{
  const archive={notes:[{...newNote(),text:'Hidden record',tags:['Tag8']}],customTags:Array.from({length:12},(_,i)=>`Tag${i}`)};
  assert.equal(selectedHomeTags(archive).length,6);
  assert.deepEqual(selectedHomeTags({...archive,homeTags:[]}),[]);
  assert.deepEqual(selectedHomeTags(archive,['tag8','Tag8','Tag11','missing']),['Tag8','Tag11']);
  assert.equal(archiveTags(archive).length,12);
  assert.equal(recordsWithTag(archive.notes,'Tag8').length,1);
  assert.equal(selectedHomeTags(JSON.parse(JSON.stringify({...archive,homeTags:['Tag8']})))[0],'Tag8');
});
test('find combines category, tag, search, favorites and date', () => {
  const n={...newNote(),text:'Poster colors',tags:['Poster'],category:'ideas',isFavorite:true,createdAt:'2026-11-13T00:00:00Z'};
  const f={query:' colors ',tag:'Poster',category:'ideas',favoritesOnly:true,since:'2026-11-12T00:00:00Z'};
  assert.equal(filterNotes([n],f).length,1);
  assert.equal(filterNotes([n],{...f,category:'travel'}).length,0);
  assert.equal(filterNotes([{...n,isFavorite:false}],f).length,0);
  assert.equal(filterNotes([n],{...f,since:'2026-11-14T00:00:00Z'}).length,0);
});
test('recent views use actual lastViewedAt, preserve legacy notes and combine date/star filters',()=>{
  const now=new Date('2026-12-02T12:00:00').getTime(),base={...newNote(),text:'Viewed',isFavorite:true,createdAt:'2026-12-01T00:00:00'};
  const legacy={...base,id:'legacy'},old={...base,id:'old',lastViewedAt:'2026-11-20T12:00:00'},earlier={...base,id:'earlier',lastViewedAt:'2026-11-26T00:00:00'},latest={...base,id:'latest',lastViewedAt:'2026-12-02T11:00:00'};
  const records=[legacy,old,earlier,latest];
  assert.deepEqual(filterNotes(records,{recentlyViewed:true,now}).map(n=>n.id),['latest','earlier']);
  assert.deepEqual(filterNotes(records,{recentlyViewed:true,now,favoritesOnly:true,since:'2026-12-02T00:00:00'}),[]);
  assert.equal(filterNotes(records).length,4);
});
