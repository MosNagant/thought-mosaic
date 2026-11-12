import test from 'node:test';
import assert from 'node:assert/strict';
import {ENTRY_ORDER,ENTRY_PLANS,entriesMarkup} from '../dist/entries.js';
test('all four prototype entry routes are available',()=>assert.deepEqual(ENTRY_ORDER,['a1','a2','b','c']));
test('Back Tap requires user setup and exposes an explicit browser simulation',()=>{assert.equal(ENTRY_PLANS.b.title,'轻点背面两下');const html=entriesMarkup('b','ready');assert.ok(html.includes('测试打开记录'));assert.ok(html.includes('设置'));assert.ok(!html.includes('gesture-surface'));assert.ok(ENTRY_PLANS.b.system.includes('不会监听'));});
