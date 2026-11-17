import test from 'node:test';
import assert from 'node:assert/strict';
import {newNote,newBoard,addBoardCard,demoSuggestions,hasContent,signature,matches} from '../dist/model.js';
import {encodeBackup,decodeBackup} from '../dist/backup.js';
test('structured-only records remain saveable, searchable and dirty after cell or completion edits',()=>{
 const a={...newNote(),checklist:[{id:'1',text:'Buy paint',isDone:false}],table:[['Friday','']]};assert.ok(hasContent(a));assert.ok(matches(a,'Friday'));const b=structuredClone(a);b.checklist[0].isDone=true;assert.notEqual(signature(a),signature(b));b.table[0][0]='Monday';assert.ok(matches(b,'Monday'));
});
test('local link suggestions explain shared tags and never duplicate existing pairs',()=>{
 const a={...newNote(),text:'A',tags:['Color']},b={...newNote(),text:'B',tags:['color']},c={...newNote(),text:'C'};const board=newBoard('Ideas');[a,b,c,a].forEach(n=>addBoardCard(board,n.id));assert.equal(board.cards.length,3);const suggestions=demoSuggestions(board,[a,b,c]);assert.equal(suggestions.length,1);assert.equal(suggestions[0].reason,'Shared tags: Color');assert.equal(suggestions[0].isDemo,true);board.connections=suggestions;assert.deepEqual(demoSuggestions(board,[a,b,c]),[]);
});
test('backup remaps IDs consistently and keeps favorite, title, table and trash metadata',()=>{
 const a={...newNote(),text:'A',titleText:'Title',isFavorite:true,table:[['data']],tags:['Tag']},b={...newNote(),text:'B',deletedAt:new Date().toISOString()};const board=newBoard('Ideas');[a,b].forEach(n=>addBoardCard(board,n.id));board.connections=[{from:a.id,to:b.id,reason:'manual',isDemo:false}];const data={format:'thought-mosaic-web',version:2,notes:[a,b],boards:[board],profile:{name:'Tester'},customTags:['Tag']};const decoded=decodeBackup(JSON.stringify(data));assert.notEqual(decoded.notes[0].id,a.id);assert.equal(decoded.boards[0].cards[0].noteID,decoded.notes[0].id);assert.equal(decoded.boards[0].connections[0].to,decoded.notes[1].id);assert.equal(decoded.notes[0].isFavorite,true);assert.deepEqual(decoded.notes[0].table,a.table);assert.equal(decoded.notes[1].deletedAt,b.deletedAt);data.boards[0].cards[0].x=Infinity;assert.throws(()=>decodeBackup(JSON.stringify(data)));
});
test('backup rejects unsupported executable attachments before any database write',()=>{
 const note={...newNote(),text:'Test',attachments:[{kind:'file',data:'data:text/html;base64,PGgxPmhpPC9oMT4='}]};assert.throws(()=>decodeBackup(JSON.stringify({format:'thought-mosaic-web',version:1,notes:[note]})));
});
test('backup restores unfinished records as drafts and links edited drafts to their saved copy',async()=>{
 const saved={...newNote(),text:'Saved content'},draft={...saved,text:'Unfinished revision',baseUpdatedAt:saved.updatedAt},other={...newNote(),text:'Another unfinished idea'};
 const backup=await encodeBackup({notes:[saved],trash:[],drafts:[draft,other],boards:[],profile:{name:'Tester'},customTags:[]});
 const restored=decodeBackup(backup);
 assert.equal(restored.notes.length,1);assert.equal(restored.drafts.length,2);
 assert.equal(restored.notes[0].text,'Saved content');
 assert.equal(restored.drafts[0].id,restored.notes[0].id);
 assert.equal(restored.drafts[0].baseUpdatedAt,restored.notes[0].updatedAt);
 assert.notEqual(restored.drafts[1].id,other.id);
 assert.equal(restored.drafts[1].baseUpdatedAt,null);
});
