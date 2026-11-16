import test from 'node:test';
import assert from 'node:assert/strict';
import {ENTRY_ORDER,ENTRY_PLANS,entriesMarkup} from '../dist/entries.js';
test('all four prototype entry routes are available',()=>assert.deepEqual(ENTRY_ORDER,['a1','a2','b','c']));
test('Back Tap requires user setup and exposes an explicit browser simulation',()=>{assert.equal(ENTRY_PLANS.b.title,'Double Back Tap');const html=entriesMarkup('b','ready');assert.ok(html.includes('Test opening a record'));assert.ok(html.includes('Settings'));assert.ok(!html.includes('gesture-surface'));assert.ok(ENTRY_PLANS.b.system.includes('cannot detect'));});
