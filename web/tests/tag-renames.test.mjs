import test from 'node:test';
import assert from 'node:assert/strict';
import {applyTagRenameMap} from '../dist/model.js';

test('batch renaming maps original names once, preserving chains and swaps',()=>{
  assert.deepEqual(applyTagRenameMap(['A','B','Untouched'],[['A','B'],['B','C']]),['B','C','Untouched']);
  assert.deepEqual(applyTagRenameMap(['A','B'],[['A','B'],['B','A']]),['B','A']);
});
test('batch renaming keeps Unicode, merges duplicates and ignores empty replacement',()=>{
  assert.deepEqual(applyTagRenameMap(['海报','Colors','colors','Other'],[['海报','视觉'],['Colors','视觉'],['Other','   ']]),['视觉','Other']);
});
