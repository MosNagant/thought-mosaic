import test from 'node:test';
import assert from 'node:assert/strict';
import { categoryOf, newNote, prepareSave, signature, filterNotes } from '../dist/model.js';
import { homeMarkup } from '../dist/workspace.js';

test('legacy records stay in daily notes and category edits are dirty', () => {
  const old = { ...newNote(), text: 'Old note' }; delete old.category;
  assert.equal(categoryOf(old), 'daily');
  const moved = { ...old, category: 'travel' };
  assert.notEqual(signature(old), signature(moved));
  assert.equal(prepareSave(moved).category, 'travel');
  assert.equal(prepareSave(moved).id, old.id);
});
test('home uses actual counts and preserves the original wireframe quote', () => {
  const notes = [{...newNote(), text:'<script>alert(1)</script>',category:'travel'}, {...newNote(),text:'Idea',category:'ideas'}];
  const html=homeMarkup(notes,[],new Date('2026-11-13T12:00:00'));
  assert.match(html,/A falling leaf holds the turning world/);
  assert.doesNotMatch(html,/<script>/);
  assert.equal((html.match(/1 records/g)||[]).length,2);
  assert.equal((html.match(/0 records/g)||[]).length,4);
});
test('find combines category, tag, search, favorites and date', () => {
  const n={...newNote(),text:'Poster colors',tags:['Poster'],category:'ideas',isFavorite:true,createdAt:'2026-11-13T00:00:00Z'};
  const f={query:' colors ',tag:'Poster',category:'ideas',favoritesOnly:true,since:'2026-11-12T00:00:00Z'};
  assert.equal(filterNotes([n],f).length,1);
  assert.equal(filterNotes([n],{...f,category:'travel'}).length,0);
  assert.equal(filterNotes([{...n,isFavorite:false}],f).length,0);
  assert.equal(filterNotes([n],{...f,since:'2026-11-14T00:00:00Z'}).length,0);
});
