import assert from 'node:assert/strict';
import {mkdir,writeFile} from 'node:fs/promises';
const {chromium}=await import(process.env.PLAYWRIGHT_MODULE||'playwright');
const browser=await chromium.launch({channel:'chrome',headless:true,args:['--use-fake-device-for-media-stream','--use-fake-ui-for-media-stream']});
const context=await browser.newContext({viewport:{width:402,height:874},permissions:['microphone']});
const page=await context.newPage(),errors=[],assets=new Set();
page.on('pageerror',e=>errors.push(e.message));page.on('response',r=>{if(r.url().includes('/assets/figma/hifi/'))assets.add(r.url().split('/assets/figma/hifi/')[1]);if(r.status()>=400)errors.push(`${r.status()} ${r.url()}`);});
const output=process.env.MOSAIC_SCREENSHOTS||'artifacts/high-fidelity-20261204/web-verified';await mkdir(output,{recursive:true});
const button=name=>page.getByRole('button',{name,exact:true}),tab=name=>page.getByRole('navigation').getByRole('button',{name,exact:true});
const archive=()=>page.evaluate(async()=>{const m=await import('./model.js');const a=await m.readArchive();return{notes:a.notes.map(n=>({id:n.id,title:m.title(n),tags:n.tags,attachments:n.attachments.map(x=>({kind:x.kind,size:x.blob?.size}))})),boards:a.boards,profile:a.profile};});
const shotTargets={
 '01-home':'.record-home','02-home-overview':'.overview-drawer',
 '03-find-groups':'.tag-groups','04-find-grid':'#note-grid .note-card',
 '05-profile':'.profile-page','06-profile-record-overview':'.activity-stats',
 '07-profile-board-overview':'.board-stats','08-edit-profile':'#profile-form',
 '09-tag-management':'.manage-tag:not(.editing)','10-tag-edit':'.manage-tag.editing',
 '11-table-picker':'#insert-table','12-record-saved':'#record-saved-done',
 '13-boards':'.boards-page','14-name-board':'#new-board-form',
 '15-board-voice':'#stop-board-voice','16-add-post-selection':'.import-record.selected',
 '17-quick-note-options':'.quick-note-options','18-spark':'.spark-dialog'
};
const shot=async name=>{
 if(shotTargets[name])await page.locator(shotTargets[name]).first().waitFor({state:'visible'});
 await page.locator('#toast.visible').waitFor({state:'hidden'});
 await page.evaluate(()=>document.fonts.ready);
 await page.locator('img').evaluateAll(images=>Promise.all(images.map(img=>img.decode().catch(()=>{}))));
 await page.locator('#dialog[open]').evaluateAll(async els=>{await Promise.all(els.flatMap(e=>e.getAnimations().map(a=>a.finished)));});
 await page.evaluate(()=>new Promise(resolve=>requestAnimationFrame(()=>requestAnimationFrame(resolve))));
 await page.screenshot({path:`${output}/${name}.png`});
};
try{
 await page.goto(process.env.MOSAIC_URL||'http://127.0.0.1:4186/');await button('Add record').waitFor();await shot('01-home');
 await button('Record overview').click();assert.equal(await page.locator('.contribution-grid>i').count(),91);await shot('02-home-overview');await button('Close').click();
 await tab('Find').click();await shot('03-find-groups');await page.locator('[data-action="filter-tag"][data-tag="Poster"]').first().click();await shot('04-find-grid');
 await tab('Profile').click();await shot('05-profile');await button('Record overview').click();assert.equal(await page.locator('.overview-drawer').count(),0);await page.getByRole('heading',{name:'Monthly record trend',exact:true}).waitFor();await shot('06-profile-record-overview');await page.locator('[data-stat="boards"]').click();await shot('07-profile-board-overview');await button('Close').click();
 await button('Edit profile').click();await page.getByLabel('Bio',{exact:true}).fill('A place to collect the details.');assert.equal(await page.locator('#profile-progress').getAttribute('value'),'80');assert.equal(await page.locator('#completion-value').innerText(),'80%');await shot('08-edit-profile');await button('Save changes').click();assert.equal((await archive()).profile.bio,'A place to collect the details.');
 await button('Tag management').click();await shot('09-tag-management');await page.locator('#tag-edit-mode').click();await page.getByLabel('Rename Poster',{exact:true}).fill('Colors');await page.getByLabel('Rename Colors',{exact:true}).fill('Palette');await shot('10-tag-edit');await page.getByLabel('Search tags',{exact:true}).fill('Colors');await page.locator('#tag-sort').check();await page.locator('#tag-edit-mode').click();const renamed=(await archive()).notes.find(n=>n.title==='Graduation show poster');assert.deepEqual(renamed.tags,['Colors','Palette']);await button('Close').click();
 await tab('Record').click();await button('Add record').click();await page.getByLabel('Record title',{exact:true}).fill('Table exercise');await button('Table').click();await button('3 × 4').click();await shot('11-table-picker');await button('Insert table').click();assert.equal(await page.locator('.note-table input').count(),12);await page.getByLabel('Row 1, column 1',{exact:true}).fill('First cell');await page.locator('#save-note').click();await button('Confirm and save').click();await page.getByRole('heading',{name:'Record saved',exact:true}).waitFor();await shot('12-record-saved');await button('Done').click();
 await tab('Boards').click();await shot('13-boards');const baseline=await archive();await button('New board').click();await page.getByLabel('Board name',{exact:true}).fill('Pending board');await button('Add link').click();await page.getByLabel('Link',{exact:true}).fill('https://example.com/reference');await button('Add link').click();assert.equal((await archive()).notes.length,baseline.notes.length);await shot('14-name-board');await button('Back').click();assert.equal((await archive()).boards.length,baseline.boards.length);assert.equal((await archive()).notes.length,baseline.notes.length);
 await button('New board').click();await page.getByLabel('Board name',{exact:true}).fill('Research board');await page.getByLabel('Description',{exact:true}).fill('Images, links and short voice notes.');await button('Add link').click();await page.getByLabel('Link',{exact:true}).fill('https://example.com/reference');await button('Add link').click();await button('Add voice').click();await button('Stop').waitFor({state:'visible'});await page.waitForFunction(()=>!document.querySelector('#stop-board-voice').disabled);await page.waitForTimeout(500);await shot('15-board-voice');await button('Stop').click();await page.getByRole('heading',{name:'Name your board',exact:true}).waitFor();await button('Save board').click();await button('Add post').waitFor();let saved=await archive();const newBoard=saved.boards.find(b=>b.title==='Research board');assert.equal(newBoard.cards.length,2);assert.equal(saved.notes.length,baseline.notes.length+2);assert.ok(saved.notes.some(n=>n.attachments.some(a=>a.kind==='audio'&&a.size>0)));
 await button('Add post').click();await page.getByPlaceholder('Search records').fill('Table exercise');await page.locator('[data-import]').click();assert.equal((await archive()).boards.find(b=>b.id===newBoard.id).cards.length,2);await shot('16-add-post-selection');await button('Add selected post').click();assert.equal((await archive()).boards.find(b=>b.id===newBoard.id).cards.length,3);
 await button('+ Quick note').click();await shot('17-quick-note-options');await button('Draw').click();const canvas=page.locator('#sketch'),r=await canvas.boundingBox();await page.mouse.move(r.x+20,r.y+30);await page.mouse.down();await page.mouse.move(r.x+80,r.y+80,{steps:8});await page.mouse.up();await button('Add to record').click();await page.locator('#save-note').click();await button('Confirm and save').click();await button('Add post').waitFor();assert.equal((await archive()).boards.find(b=>b.id===newBoard.id).cards.length,4);
 await button('AI Idea Spark').click();await button('Skip').click();await shot('18-spark');await button('Add to board').click();await button('Change the viewpoint').waitFor();
 await button('Back').click();await tab('Profile').click();await button('Edit profile').click();await page.setViewportSize({width:360,height:480});await page.getByLabel('Bio',{exact:true}).fill('Compact layout');await button('Save changes').click();await tab('Boards').click();await button('New board').click();await page.getByLabel('Board name',{exact:true}).fill('Compact board');assert.equal(await page.locator('.new-board-page').evaluate(e=>getComputedStyle(e).overflowY),'auto');await button('Save board').click();await button('Add post').waitFor();
 for(const width of [360,402,1280]){await page.setViewportSize({width,height:874});await button('Back').click();await tab('Record').click();assert.ok(await page.evaluate(()=>document.documentElement.scrollWidth<=innerWidth));await tab('Boards').click();await button('Research board').click();}
 assert.deepEqual(errors,[]);await writeFile(`${output}/loaded-assets.json`,JSON.stringify([...assets],null,2));
 console.log('PASS: formal high-fidelity pages; drawer/full overview routes; profile changes; atomic tag swap; table presets; saved confirmation; board Cancel atomicity; staged link/real audio; selected Add post; drawing; Spark; compact layouts; all asset responses');
}catch(error){await shot('failure');console.log(JSON.stringify({errors}));throw error;}finally{await context.close();await browser.close();}
