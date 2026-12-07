import assert from 'node:assert/strict';
import {mkdir,writeFile} from 'node:fs/promises';
const {chromium}=await import(process.env.PLAYWRIGHT_MODULE||'playwright');
const browser=await chromium.launch({channel:'chrome',headless:true});
const context=await browser.newContext({viewport:{width:402,height:874}}),page=await context.newPage(),errors=[];
const output=process.env.MOSAIC_SCREENSHOTS||'artifacts/hifi-refresh-20261205/web-uikit';await mkdir(output,{recursive:true});
page.on('pageerror',e=>errors.push(e.message));page.on('response',r=>{if(r.status()>=400)errors.push(`${r.status()} ${r.url()}`);});
const button=name=>page.getByRole('button',{name,exact:true}),tab=name=>page.getByRole('navigation').getByRole('button',{name,exact:true});
async function shot(name){const target={'01-home':'.record-home','02-find-groups':'.groups-heading','03-find-grid':'.record-columns','04-poster-detail':'.detail-materials .sample-graduation','05-find-list':'.list-layout .note-card','06-whitespace-detail':'.detail-materials .sample-whitespace','07-board':'.board-canvas','08-tags':'.tag-options'}[name]||(name.startsWith('09-boards')?'.boards-page':null);if(target)await page.locator(target).first().waitFor({state:'visible'});await page.locator('#dialog[open]').evaluateAll(async els=>Promise.all(els.flatMap(e=>e.getAnimations().map(a=>a.finished))));await page.evaluate(()=>new Promise(r=>requestAnimationFrame(()=>requestAnimationFrame(r))));await page.evaluate(()=>document.fonts.ready);await page.locator('img').evaluateAll(images=>Promise.all(images.map(img=>img.decode().catch(()=>{}))));await page.screenshot({path:`${output}/${name}.png`});}
try{
 await page.goto(process.env.MOSAIC_URL||'http://127.0.0.1:4195/');await button('Add record').waitFor();
 await shot('01-home');
 const nav=await page.locator('.workspace-tabs').evaluate(e=>({background:getComputedStyle(e).backgroundColor,blur:getComputedStyle(e).backdropFilter,radius:getComputedStyle(e).borderRadius}));
 assert.equal(nav.background,'rgba(255, 255, 255, 0.32)');assert.equal(nav.blur,'blur(9px)');assert.equal(nav.radius,'38px');assert.equal(await page.locator('.workspace-tabs button:not([aria-current]) .nav-icon').first().evaluate(e=>getComputedStyle(e).backgroundColor),'rgb(97, 98, 112)');
 const shape=await page.locator('.pixel-category .category-shape').first().evaluate(e=>({source:e.getAttribute('src'),width:e.naturalWidth,height:e.naturalHeight}));
 assert.match(shape.source,/823-7515-imgPixelSurfaceNote8PxGrid/);assert.deepEqual([shape.width,shape.height],[128,104]);
 await tab('Find').click();await page.locator('.groups-heading').waitFor();assert.equal(await page.locator('.find-search-row .search-box').evaluate(e=>getComputedStyle(e).backgroundColor),'rgb(243, 243, 245)');await shot('02-find-groups');
 assert.ok(await page.locator('.tag-preview .collage-poster img').count()>0);
 await page.locator('[data-action="filter-tag"][data-tag="Poster"]').first().click();
 await page.locator('.record-columns .sample-graduation img').waitFor();assert.equal(await page.locator('.workspace-tabs button:not([aria-current]) .nav-icon').first().evaluate(e=>getComputedStyle(e).backgroundColor),'rgb(97, 98, 112)');await shot('03-find-grid');
 const grid=await page.locator('.record-columns .sample-graduation img').evaluate(e=>({width:e.naturalWidth,height:e.naturalHeight,parent:e.parentElement.getBoundingClientRect().height,render:e.getBoundingClientRect().height,top:getComputedStyle(e).top}));
 assert.equal(grid.width,850);assert.equal(grid.height,1851);assert.ok(grid.render/grid.parent>2.27&&grid.render/grid.parent<2.29);assert.ok(parseFloat(grid.top)<0);
 await button('Open record: Graduation show poster').click();await page.locator('.detail-materials .sample-graduation').waitFor();await shot('04-poster-detail');
 await button('Back').click();await button('List view').click();await shot('05-find-list');
 await button('Open record: Large type & whitespace').click();await shot('06-whitespace-detail');
 const detail=await page.locator('.detail-materials .sample-whitespace img').evaluate(e=>({fit:getComputedStyle(e).objectFit,w:e.naturalWidth,h:e.naturalHeight}));assert.equal(detail.fit,'contain');assert.deepEqual([detail.w,detail.h],[736,1308]);
 await button('Back').click();await tab('Boards').click();await button('Visual style exploration').click();await page.locator('.canvas-card .sample-graduation img').waitFor();await shot('07-board');
 await button('Back').click();await tab('Record').click();await button('Add record').click();await page.locator('#save-note').waitFor();assert.equal(await page.locator('#save-note').evaluate(e=>getComputedStyle(e).backgroundColor),'rgb(128, 128, 128)');await button('Tags').click();await shot('08-tags');await button('Close').click();await button('Back').click();
 for(const width of [360,402,768,1280]){await page.setViewportSize({width,height:874});await tab('Boards').click();assert.ok(await page.evaluate(()=>document.documentElement.scrollWidth<=innerWidth));await shot(`09-boards-${width}`);await tab('Record').click();}
 assert.deepEqual(errors,[]);await writeFile(`${output}/verification.json`,JSON.stringify({nav,shape,grid,detail,errors},null,2));
 console.log('PASS: frosted navigation, exact pixel surfaces, demo-only images in groups/cards/detail/board, source crop, full detail image, tags and 360/402/768/1280 layouts');
}catch(e){await page.screenshot({path:`${output}/failure.png`});throw e;}finally{await context.close();await browser.close();}
