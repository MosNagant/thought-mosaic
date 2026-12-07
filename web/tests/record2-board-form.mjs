import assert from 'node:assert/strict';
import {mkdir,writeFile} from 'node:fs/promises';
const {chromium}=await import(process.env.PLAYWRIGHT_MODULE||'playwright');
const browser=await chromium.launch({channel:'chrome',headless:true}),context=await browser.newContext(),page=await context.newPage(),errors=[];
const output=process.env.MOSAIC_SCREENSHOTS;if(output)await mkdir(output,{recursive:true});
page.on('pageerror',e=>errors.push(e.message));page.on('response',r=>{if(r.status()>=400)errors.push(`${r.status()} ${r.url()}`);});
const button=name=>page.getByRole('button',{name,exact:true});
const ready=async()=>{await page.evaluate(()=>document.fonts.ready);await page.locator('img').evaluateAll(images=>Promise.all(images.map(i=>i.decode().catch(()=>{}))));await page.evaluate(()=>new Promise(r=>requestAnimationFrame(()=>requestAnimationFrame(r))));};
const archive=()=>page.evaluate(async()=>{const a=await(await import('./model.js')).readArchive();return{notes:a.notes.length,boards:a.boards.length};});
try{
 await page.goto(process.env.MOSAIC_URL||'http://127.0.0.1:4198');await button('Add record').waitFor();await page.getByRole('navigation').getByRole('button',{name:'Boards',exact:true}).click();const baseline=await archive();await button('New board').click();await page.getByLabel('Board name',{exact:true}).fill('Viewport-aware board');await page.getByLabel('Description',{exact:true}).fill('Four actions stay reachable.');
 await button('Add link').click();await page.getByLabel('Link',{exact:true}).fill('https://example.com/reference');await button('Add link').click();assert.deepEqual(await archive(),baseline);
 const checks=[];
 for(const [width,height]of[[402,874],[360,640],[360,480],[1280,800]]){
  await page.setViewportSize({width,height});await ready();
  const layout=await page.locator('.new-board-page').evaluate(e=>({height:e.clientHeight,scroll:e.scrollHeight,bottom:e.getBoundingClientRect().bottom,controls:[...e.querySelectorAll('.board-create-actions>button,.board-create-save>button,.dialog-header>button')].map(x=>({name:x.textContent,...x.getBoundingClientRect().toJSON()})),saveTop:e.querySelector('.board-create-save').getBoundingClientRect().top,actionsBottom:e.querySelector('.board-create-actions').getBoundingClientRect().bottom}));
  assert.ok(layout.scroll<=layout.height+1,`Unnecessary scroll at ${width}x${height}`);for(const r of layout.controls)assert.ok(r.width>=44&&r.height>=44&&r.y>=0&&r.bottom<=layout.bottom,JSON.stringify(r));assert.ok(layout.actionsBottom<=layout.saveTop-4,'Pending item count must not overlap material actions');checks.push({width,height,...layout});if(output)await page.screenshot({path:`${output}/new-board-${width}-${height}.png`});
 }
 await button('Back').click();assert.deepEqual(await archive(),baseline);await button('New board').click();await page.getByLabel('Board name',{exact:true}).fill('Saved compact board');await button('Save board').click();await button('Add post').waitFor();assert.equal((await archive()).boards,baseline.boards+1);assert.equal((await archive()).notes,baseline.notes);assert.deepEqual(errors,[]);if(output)await writeFile(`${output}/verification.json`,JSON.stringify({checks,errors},null,2));console.log('PASS: New Board fits four viewport sizes with44px material actions and pending count; Cancel stays atomic; Save remains reachable');
}finally{await context.close();await browser.close();}
