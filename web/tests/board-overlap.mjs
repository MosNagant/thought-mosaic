import assert from 'node:assert/strict';
import {mkdir} from 'node:fs/promises';
const {chromium}=await import(process.env.PLAYWRIGHT_MODULE||'playwright');
const browser=await chromium.launch({channel:'chrome',headless:true});const context=await browser.newContext({viewport:{width:402,height:874}}),page=await context.newPage(),errors=[];
page.on('pageerror',e=>errors.push(e.message));
const button=name=>page.getByRole('button',{name,exact:true});
const positions=()=>page.locator('.canvas-card').evaluateAll(cards=>cards.map(c=>({id:c.dataset.card,x:parseFloat(c.style.left),y:parseFloat(c.style.top),width:c.offsetWidth,height:c.offsetHeight})));
try{
 await page.goto(process.env.MOSAIC_URL||'http://127.0.0.1:4186/');await button('Add record').waitFor();await page.getByRole('navigation').getByRole('button',{name:'Boards',exact:true}).click();await button('Visual style exploration').click();await button('+ Quick note').waitFor();const before=await positions();assert.equal(before.length,5);
 await button('+ Quick note').click();await button('Text').click();await page.getByLabel('Record text',{exact:true}).fill('Sixth card remains accessible');await page.locator('#save-note').click();await button('Confirm and save').click();await page.locator('#dialog').waitFor({state:'hidden'});await button('Sixth card remains accessible').waitFor();
 const after=await positions();assert.equal(after.length,6);assert.deepEqual(after.slice(0,5),before);const added=after.at(-1);for(const old of before)assert.ok(!(added.x<old.x+old.width&&added.x+added.width>old.x&&added.y<old.y+old.height&&added.y+added.height>old.y),`overlap with ${old.id}`);
 await button('Sixth card remains accessible').click();await page.getByRole('heading',{name:'Sixth card remains accessible',exact:true}).waitFor();await button('Back').click();await button('Stage lighting study').click();await page.getByRole('heading',{name:'Stage lighting study',exact:true}).waitFor();await button('Back').click();
 await button('Add post').click();await page.getByRole('heading',{name:'Add post',exact:true}).waitFor();await button('Close').click();await button('AI Idea Spark').click();await page.getByRole('heading',{name:/Spark Ideas/}).waitFor();await button('Back to board').click();
 await mkdir('artifacts/final-web-20261202',{recursive:true});await page.locator('.canvas-scroll').evaluate(e=>e.scrollTop=e.scrollHeight);await page.screenshot({path:'artifacts/final-web-20261202/23-sixth-board-card.png'});
 // A legacy coordinate beyond the old 234/330 clamps must render and remain independently reachable.
 await page.evaluate(async()=>{const m=await import('./model.js');const w=await m.readArchive();const b=w.boards.find(b=>b.title==='Visual style exploration');await m.changeBoard(b.id,x=>{x.cards[0].x=630;x.cards[0].y=900;});});
 await page.reload();await page.getByRole('navigation').getByRole('button',{name:'Boards',exact:true}).click();await button('Visual style exploration').click();const old=await page.locator('.canvas-card').first().evaluate(e=>({x:parseFloat(e.style.left),y:parseFloat(e.style.top)}));assert.deepEqual(old,{x:630,y:900});await button('Graduation show poster').click();await page.getByRole('heading',{name:'Graduation show poster',exact:true}).waitFor();await button('Back').click();await button('Sixth card remains accessible').click();await page.getByRole('heading',{name:'Sixth card remains accessible',exact:true}).waitFor();
 assert.deepEqual(errors,[]);console.log('PASS: 6th card nonoverlap, existing positions preserved, both old/new records reachable, actions unobscured, legacy x630/y900 accessible');
}finally{await context.close();await browser.close();}
