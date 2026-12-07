// Run against a local server with Playwright installed; each run uses an isolated browser profile.
import assert from 'node:assert/strict';
import { mkdir } from 'node:fs/promises';
const { chromium } = await import(process.env.PLAYWRIGHT_MODULE || 'playwright');
const browser = await chromium.launch({ channel: 'chrome', headless: true });
const context = await browser.newContext({ viewport: { width: 402, height: 874 } });
const page = await context.newPage();
const errors = [];
page.on('pageerror', error => errors.push(error.message));
const output = process.env.MOSAIC_SCREENSHOTS;
if (output) await mkdir(output, { recursive: true });
const button = name => page.getByRole('button', { name, exact: true });
const tab = name => page.getByRole('navigation').getByRole('button', { name, exact: true });
const visible = selector => page.locator(selector).waitFor({ state: 'visible' });
const shot = async name => { if (output) { await page.locator('#toast.visible').waitFor({state:'hidden'});await page.locator('#dialog[open]').evaluateAll(async els => { await Promise.all(els.flatMap(el=>el.getAnimations().map(a=>a.finished))); }); await page.screenshot({ path: `${output}/${name}.png` }); } };
const heading = async text => page.getByRole('heading', { name: text, exact: true }).waitFor();
try {
  await page.goto(process.env.MOSAIC_URL || 'http://127.0.0.1:4175/');
  await button('Add record').waitFor();
  await button('Settings').click();
  await heading('Data and privacy');
  await button('Close').click();
  assert.equal(await button('Settings').evaluate(el => el === document.activeElement), true);
  await button('Add record').click();
  await page.getByLabel('Record title', { exact: true }).fill('Interaction test');
  await page.getByLabel('Record text', { exact: true }).fill('First line\nSecond line kept.');
  await page.locator('#save-note').click();await page.locator('.view-editor').waitFor({state:'hidden'});if(await page.locator('.view-review').count())await button('Confirm and save').click();if(await page.locator('#record-saved-done').count())await page.locator('#record-saved-done').click();
  await button('Add record').waitFor();

  // Editing preserves both the detail and the underlying filtered list.
  await tab('Find').click();
  await page.getByPlaceholder('Search ideas').fill('Interaction test');
  await button('Open record: Interaction test').click();
  await button('Edit record').click();
  await heading('Edit record');
  await page.getByLabel('Record title', { exact: true }).fill('Interaction test revised');
  await page.locator('#save-note').click();await page.locator('.view-editor').waitFor({state:'hidden'});if(await page.locator('.view-review').count())await button('Confirm and save').click();if(await page.locator('#record-saved-done').count())await page.locator('#record-saved-done').click();
  await heading('Interaction test revised');
  await shot('01-save-returns-to-detail');
  await button('Edit record').click();
  await page.getByLabel('Record text', { exact: true }).fill('Unsaved content');
  await button('Back').click();
  await button('Keep editing').click();
  assert.equal(await page.getByLabel('Record text', { exact: true }).inputValue(), 'Unsaved content');
  await button('Back').click();
  await button('Discard changes').click();
  await heading('Interaction test revised');
  assert.match(await page.locator('.detail-copy').innerText(), /Second line kept/);
  await button('Back').click();
  assert.equal(await page.getByPlaceholder('Search ideas').inputValue(), 'Interaction test');

  // New drafts can be kept, resumed and explicitly discarded.
  await tab('Record').click();
  await button('Add record').click();
  await page.getByLabel('Record text', { exact: true }).fill('Draft to resume');
  await button('Back').click();
  await button('Keep draft').click();
  await page.locator('[data-action="drafts"]').click();
  await button('Continue editing Draft to resume').click();
  assert.equal(await page.getByLabel('Record text', { exact: true }).inputValue(), 'Draft to resume');
  await button('Back').click();
  await button('Discard record').click();
  assert.equal(await button('Continue editing Draft to resume').count(), 0);
  await heading('No drafts yet');
  await button('Back').click();
  for (const text of ['Draft one', 'Draft two']) {
    await button('Add record').click();
    await page.getByLabel('Record text', {exact:true}).fill(text);
    await button('Back').click();
    await button('Keep draft').click();
  }
  await page.reload();
  await shot('05-home-drafts-entry');
  await button('Drafts').click();
  await button('Continue editing Draft one').waitFor();
  await button('Continue editing Draft two').waitFor();
  await shot('06-drafts-list');
  for (const [asset,width,height] of [['DraftPlaceholder',24,21],['DraftContinue',16,16]]) {
    const rect=await page.locator(`.draft-row img[src$="${asset}.svg"]`).first().boundingBox();
    assert.equal(rect.width,width);assert.equal(rect.height,height);
  }
  await button('Continue editing Draft one').click();
  await page.locator('#save-note').click();await page.locator('.view-editor').waitFor({state:'hidden'});if(await page.locator('.view-review').count())await button('Confirm and save').click();if(await page.locator('#record-saved-done').count())await page.locator('#record-saved-done').click();
  await button('Drafts').click();
  assert.equal(await button('Continue editing Draft one').count(),0);
  await button('Continue editing Draft two').click();
  await button('Back').click();await button('Discard record').click();
  await heading('No drafts yet');
  await shot('07-drafts-empty');
  await button('Back').click();

  // The final overview is one left drawer with color activity, recent links and trends.
  await tab('Record').click();
  await button('Record overview').click();
  await visible('.contribution-grid');
  assert.equal(await page.locator('.contribution-grid>i').count(),91);
  await shot('02-overview-final-drawer');
  await button('Trends ›').click();
  await heading('Monthly record trend');
  await page.locator('[data-stat="boards"]').click();
  await heading('New boards by month');
  await page.locator('[data-stat="records"]').click();
  await heading('Monthly record trend');
  await page.keyboard.press('Escape');
  await button('Record overview').click();
  await page.locator('#dialog').evaluate(async el=>{await Promise.all(el.getAnimations().map(a=>a.finished));});
  const menuHeader=await page.locator('.drawer-identity').boundingBox();
  await page.mouse.move(menuHeader.x+210,menuHeader.y+28);await page.mouse.down();
  await page.mouse.move(menuHeader.x+60,menuHeader.y+28,{steps:8});await page.mouse.up();
  await page.locator('#dialog').waitFor({state:'hidden'});

  // Board search has a visible close action and cannot leave a hidden filter behind.
  await tab('Boards').click();
  await button('Search boards').click();
  await page.getByRole('textbox', { name: 'Search boards' }).fill('does not exist');
  assert.equal(await button('Visual style exploration').count(), 0);
  await button('Close board search').click();
  await button('Visual style exploration').waitFor();
  await button('Visual style exploration').click();
  await button('Graduation show poster').click();
  await button('Edit record').click();
  await page.getByLabel('Record title', { exact: true }).fill('Board record revised');
  await page.locator('#save-note').click();await page.locator('.view-editor').waitFor({state:'hidden'});if(await page.locator('.view-review').count())await button('Confirm and save').click();if(await page.locator('#record-saved-done').count())await page.locator('#record-saved-done').click();
  await heading('Board record revised');
  await button('Back').click();
  await button('Add post').waitFor();
  await shot('03-board-return');
  await button('Back').click();

  // Profile overview hands off to the actual Find root.
  await tab('Profile').click();
  await button('Record overview').click();
  await button('View all records ›').click();
  await visible('.view-library');
  assert.equal(await page.getByPlaceholder('Search ideas').inputValue(), '');

  // Renaming a tag survives sorting/reordering before Done commits it.
  await tab('Profile').click();
  await button('Tag management').click();
  await page.locator('#tag-edit-mode').click();
  await page.getByLabel('Rename Poster', {exact:true}).fill('Poster revised');
  await page.getByText('Most used', {exact:true}).click();
  assert.equal(await page.getByLabel('Rename Poster', {exact:true}).inputValue(), 'Poster revised');
  await button('Move Poster up').click();
  assert.equal(await page.getByLabel('Rename Poster', {exact:true}).inputValue(), 'Poster revised');
  await page.locator('#tag-edit-mode').click();
  await page.locator('[data-tag-view="Poster revised"]').click();
  await button('Open record: Board record revised').waitFor();
  await shot('04-tag-linked-records');

  // Exercise compact and desktop widths without moving any real user data.
  for (const width of [360, 402, 1280]) {
    await page.setViewportSize({ width, height: 874 });
    await tab('Record').click();
    assert.equal(await page.evaluate(() => document.documentElement.scrollWidth <= innerWidth), true, `home overflow at ${width}`);
    await button('Record overview').click();
    await visible('.contribution-grid');
    await page.locator('#dialog').evaluate(async el => { await Promise.all(el.getAnimations().map(animation => animation.finished)); });
    const rect = await page.locator('#dialog').boundingBox();
    assert.ok(rect.x >= 0 && rect.x + rect.width <= width + 1, `drawer overflow at ${width}`);
    assert.ok(Math.abs(rect.x - Math.max(0,(width-402)/2)) < 1.5, `drawer must open from the left at ${width}`);
    await button('Close').click();
  }
  await page.reload();
  await tab('Find').click();
  await page.getByPlaceholder('Search ideas').fill('Interaction test revised');
  await button('Open record: Interaction test revised').waitFor();
  assert.deepEqual(errors, []);
  console.log('PASS: save/back, draft/exit, overview, board search/return, profile routing, persistence and 360/402/1280 widths');
} catch (error) {
  await shot('failure');
  throw error;
} finally {
  await context.close();
  await browser.close();
}
