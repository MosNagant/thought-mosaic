import test from 'node:test';
import assert from 'node:assert/strict';
import {sampleImage, sampleMarkup} from '../dist/hifi.js';
import {tagGroupsMarkup} from '../dist/workspace.js';

test('UI Kit artwork is limited to explicit demo records and never replaces real media',()=>{
  const base={titleText:'Graduation show poster',tags:['Poster'],attachments:[]};
  assert.equal(sampleImage(base),'');
  const legacy={...base,attachments:[{kind:'sample'}]};
  assert.match(sampleImage(legacy),/graduation-poster\.png$/);
  assert.match(sampleMarkup(legacy),/sample-crop/);
  const renamed={...legacy,titleText:'My renamed demo',attachments:[{kind:'sample',sampleKey:'graduation'}]};
  assert.equal(sampleImage(renamed),sampleImage(legacy));
  const withPhoto={...legacy,attachments:[...legacy.attachments,{kind:'image',blob:new Blob(['photo'])}]};
  assert.equal(sampleImage(withPhoto),'');
  assert.doesNotMatch(sampleMarkup(withPhoto),/graduation-poster/);
  const groups=tagGroupsMarkup([legacy,withPhoto],['Poster'],()=>'blob:user-photo');
  assert.match(groups,/blob:user-photo/);
  assert.doesNotMatch(groups,/graduation-poster/);
  assert.match(tagGroupsMarkup([legacy],['Poster']),/reference-collage collage-poster/);
  assert.doesNotMatch(groups,/reference-collage/);
  assert.doesNotMatch(tagGroupsMarkup([base],['Poster']),/reference-collage/);
  assert.equal(sampleImage({...legacy,titleText:'Unrelated sample'}),'');
});
