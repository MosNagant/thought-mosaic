import test from 'node:test';
import assert from 'node:assert/strict';
import {addBoardCard,boardCanvasSize,newBoard,BOARD_CARD_WIDTH,BOARD_CARD_HEIGHT,BOARD_ACTION_REGION} from '../dist/model.js';
const overlaps=(a,b)=>a.x<b.x+BOARD_CARD_WIDTH&&a.x+BOARD_CARD_WIDTH>b.x&&a.y<b.y+BOARD_CARD_HEIGHT&&a.y+BOARD_CARD_HEIGHT>b.y;
test('adding the sixth and later cards finds empty space without moving the original layout',()=>{
 const board=newBoard('Layout test');board.cards=[[10,0],[234,0],[125,116],[6,260],[234,260]].map(([x,y],i)=>({id:'card'+i,noteID:'note'+i,x,y}));const original=structuredClone(board.cards);
 for(let i=5;i<20;i++){addBoardCard(board,'note'+i);const added=board.cards.at(-1);assert.equal(board.cards.slice(0,-1).some(c=>overlaps(c,added)),false,`card ${i+1} overlaps`);const a=BOARD_ACTION_REGION;assert.ok(!(added.x<a.x+a.width&&added.x+BOARD_CARD_WIDTH>a.x&&added.y<a.y+a.height&&added.y+BOARD_CARD_HEIGHT>a.y),`card ${i+1} covers an action`);}
 assert.deepEqual(board.cards.slice(0,5),original);
 assert.deepEqual({x:board.cards[5].x,y:board.cards[5].y},{x:12,y:484});
 const last=board.cards.at(-1),size=boardCanvasSize(board.cards);assert.ok(size.height>=last.y+BOARD_CARD_HEIGHT);assert.ok(size.height>430);
 addBoardCard(board,'note5');assert.equal(board.cards.length,20);
});
test('freeform and legacy wide positions stay visible and reserve their occupied area',()=>{
 const board=newBoard('Wide legacy board');board.cards=[{id:'a',noteID:'a',x:435,y:195},{id:'b',noteID:'b',x:630,y:900},{id:'c',noteID:'c',x:52,y:70}];const original=structuredClone(board.cards);
 addBoardCard(board,'new');assert.deepEqual(board.cards.slice(0,3),original);assert.equal(original.some(c=>overlaps(c,board.cards.at(-1))),false);
 const size=boardCanvasSize(board.cards);assert.ok(size.width>=758);assert.ok(size.height>=994);
});
