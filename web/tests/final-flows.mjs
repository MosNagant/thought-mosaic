// Final wireframe paths; isolated browser data only.
import assert from 'node:assert/strict';
import { mkdir } from 'node:fs/promises';
const {chromium}=await import(process.env.PLAYWRIGHT_MODULE||'playwright');
const browser=await chromium.launch({channel:'chrome',headless:true});
const context=await browser.newContext({viewport:{width:402,height:874}}),page=await context.newPage();
const errors=[];page.on('pageerror',e=>errors.push(e.message));
const button=name=>page.getByRole('button',{name,exact:true}),tab=name=>page.getByRole('navigation').getByRole('button',{name,exact:true});
const output=process.env.MOSAIC_SCREENSHOTS||'artifacts/final-web-20261202';await mkdir(output,{recursive:true});
const shot=async name=>{if(!name.includes('delete-undo'))await page.locator('#toast.visible').waitFor({state:'hidden'});await page.locator('#dialog[open]').evaluateAll(async els=>{await Promise.all(els.flatMap(el=>el.getAnimations().map(a=>a.finished)));});await page.screenshot({path:`${output}/${name}.png`});};
try{
 await page.goto(process.env.MOSAIC_URL||'http://127.0.0.1:4186/');await button('Add record').waitFor();
 // One-step save, pinned selected tags, explicit creation and lossless Cancel/Escape.
 await button('Add record').click();assert.equal(await page.getByLabel('Record text',{exact:true}).evaluate(el=>el===document.activeElement),true);
 await page.getByLabel('Record title',{exact:true}).fill('A poster in two colors');
 await page.getByLabel('Record text',{exact:true}).fill('A bus stop poster used just two colors. The empty space made the headline stand out.');
 await page.getByText('Draft saved',{exact:true}).waitFor();await shot('08-final-editor');await button('Tags').click();
 await page.locator('[data-tag-option="Poster"]').click();await page.getByLabel('Search or create tags').fill('Research');
 assert.match(await page.locator('#chosen-tag-options').innerText(),/Poster/);await shot('09-final-tags-search');
 await button('Done').click();await page.getByRole('heading',{name:'New tag',exact:true}).waitFor();
 await button('Cancel').click();assert.equal(await page.getByLabel('Search or create tags').inputValue(),'Research');
 assert.match(await page.locator('#chosen-tag-options').innerText(),/Poster/);
 await button('Done').click();await page.keyboard.press('Escape');assert.equal(await page.getByLabel('Search or create tags').inputValue(),'Research');
 await button('Done').click();await shot('10-final-new-tag');await button('Create tag').click();
 assert.match(await page.locator('#selected-tags').innerText(),/Research/);await page.locator('#save-note').click();await button('Confirm and save').click();await page.locator('.view-editor').waitFor({state:'hidden'});if(await page.locator('#record-saved-done').count())await page.locator('#record-saved-done').click();await button('Add record').waitFor();
 await button('Poster, 5 records').waitFor();
 // Exact tag input is selected by Done; composition Enter must not commit.
 await button('Add record').click();await page.getByLabel('Record title',{exact:true}).fill('Exact tag test');await page.getByLabel('Record text',{exact:true}).fill('Input preserved.');await button('Tags').click();
 await page.getByLabel('Search or create tags').fill('poster');
 await page.getByLabel('Search or create tags').dispatchEvent('keydown',{key:'Enter',isComposing:true});assert.equal(await page.locator('#dialog').evaluate(el=>el.open),true);
 await button('Done').click();assert.equal(await page.locator('#selected-tags').innerText(),'Poster');await page.locator('#save-note').click();await button('Confirm and save').click();await page.locator('.view-editor').waitFor({state:'hidden'});if(await page.locator('#record-saved-done').count())await page.locator('#record-saved-done').click();await button('Add record').waitFor();
 // Untagged is a real dynamic group. Opening/editing/deleting retains the source list.
 await button('Add record').click();await page.getByLabel('Record title',{exact:true}).fill('A quieter bus stop');await page.getByLabel('Record text',{exact:true}).fill('The poster felt calm because it left room for the message.\n\nMaybe less really is enough.');await page.locator('#save-note').click();await button('Confirm and save').click();await page.locator('.view-editor').waitFor({state:'hidden'});if(await page.locator('#record-saved-done').count())await page.locator('#record-saved-done').click();
 await tab('Find').click();await page.getByRole('heading',{name:'Your groups',exact:true}).waitFor();await shot('11-final-find-groups');await page.locator('[data-action="untagged"]').click();await button('Open record: A quieter bus stop').waitFor();await shot('12-final-untagged-list');
 await button('Open record: A quieter bus stop').click();assert.equal(await page.locator('.detail-hero').count(),0);await shot('13-final-text-detail');
 await button('Add record').click();await shot('14-final-record-actions');await button('Delete record').click();
 assert.equal(await button('Open record: A quieter bus stop').count(),0);await shot('15-final-delete-undo');await button('Undo').click();await button('Open record: A quieter bus stop').waitFor();
 // Board selection waits for confirmation and successful addition gives a clear return route.
 await button('Open record: A quieter bus stop').click();await button('Add record').click();await button('Add to board').click();
 assert.equal(await page.locator('#confirm-add-board').isDisabled(),true);await button('Visual style exploration').click();assert.equal(await page.locator('#confirm-add-board').isEnabled(),true);await shot('16-final-add-board');await page.locator('#confirm-add-board').click();await shot('17-final-board-confirmation');await button('Back to Find').click();await page.getByRole('heading',{name:'Your groups'}).waitFor();
 // Two-layer filters keep pending choices and use real viewing history, not creation date.
 await button('Filter records').click();await shot('19-final-filter-sheet');await page.getByLabel('Recently viewed',{exact:true}).check();
 await button('Date Any time ›').click();await button('Last 7 days').click();await shot('20-final-date-range');await button('Cancel').click();
 await button('Date Any time ›').waitFor();assert.equal(await page.getByLabel('Recently viewed',{exact:true}).isChecked(),true);
 await button('Date Any time ›').click();await button('Today').click();await button('Apply').click();await button('Date Today ›').waitFor();await button('Apply').click();
 await button('Open record: A quieter bus stop').waitFor();assert.equal(await button('Open record: A poster in two colors').count(),0);
 await button('Filter records').click();await button('Clear').click();await button('Apply').click();await button('Open record: A poster in two colors').waitFor();
 // Home counts and chosen tags reflect saved tags without destroying hidden tags.
 await tab('Record').click();await button('Edit home tags').click();await page.locator('[data-home-option="Sketches"]').click();await page.locator('[data-home-option="Research"]').click();await button('Done').click();await button('Research, 1 records').click();await button('Open record: A poster in two colors').waitFor();
 // AI Idea Spark remains an explicit local demo with real add/skip interactions.
 await tab('Boards').click();await button('Visual style exploration').click();await button('AI Idea Spark').click();await button('Skip').click();await shot('18-final-spark-idea');await button('Add to board').click();await button('Change the viewpoint').waitFor();
 // Persisted records and home-tag choice survive reload.
 await page.reload();await button('Research, 1 records').waitFor();await tab('Find').click();await page.getByPlaceholder('Search ideas').fill('A quieter bus stop');await button('Open record: A quieter bus stop').waitFor();
 for(const width of [360,402,1280]){await page.setViewportSize({width,height:874});await tab('Record').click();await button('Add record').click();await button('Tags').click();await page.locator('#dialog').evaluate(async el=>{await Promise.all(el.getAnimations().map(a=>a.finished));});const r=await page.locator('#dialog').boundingBox();assert.ok(r.x>=-1&&r.x+r.width<=width+1,`tag sheet overflow ${width}`);await button('Close').click();await button('Back').click();assert.ok(await page.evaluate(()=>document.documentElement.scrollWidth<=innerWidth),`page overflow ${width}`);}
 // Small viewport stands in for keyboard-reduced space; it does not emulate the iOS keyboard.
 await page.setViewportSize({width:360,height:480});await tab('Record').click();await button('Add record').click();await page.getByLabel('Record text',{exact:true}).fill('Keyboard viewport check');await page.getByText('Draft saved',{exact:true}).waitFor();await shot('21-small-editor-viewport');await button('Tags').click();await page.getByLabel('Search or create tags').fill('Small screen');await page.locator('#dialog').evaluate(async el=>{await Promise.all(el.getAnimations().map(a=>a.finished));});const done=await button('Done').boundingBox();assert.ok(done.y>=0&&done.y+done.height<=480,'Done must stay above keyboard-reduced viewport');await shot('22-small-tag-viewport');await button('Done').click();await button('Create tag').click();await page.locator('#save-note').click();await button('Confirm and save').click();await page.locator('.view-editor').waitFor({state:'hidden'});if(await page.locator('#record-saved-done').count())await page.locator('#record-saved-done').click();await button('Add record').waitFor();
 assert.deepEqual(errors,[]);console.log('PASS: one-step save, tag query/IME/Cancel/exact match, home counts and selection, Untagged, text detail, delete Undo, board confirmation, local Spark, persistence, responsive widths');
}catch(error){await shot('final-flow-failure');throw error;}finally{await context.close();await browser.close();}
