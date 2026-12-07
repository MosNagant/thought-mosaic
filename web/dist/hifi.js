// High-fidelity artwork from Group05 / 完整. User media always takes precedence.
export const hifiAsset = (node, name, extension = 'svg') => `./assets/figma/hifi/${node}-${name}.${extension}`;
export const hifiIcon = (node, name, className = '') => `<img class="design-icon ${className}" src="${hifiAsset(node,name)}" alt="">`;
export const palette = ['#d3bdfb','#fecf02','#85ebb4','#378dfc','#fe6867','#fe9f10'];
export function tagColor(tag) {
  const text=String(tag).toLowerCase();
  const rules=[[/poster|figure|note/,0],[/color|drawing|travel|reading/,3],[/show|street|feeling|everyday/,4],[/visual|vasual|style|composition/,2],[/idea|future/,1],[/paint|other/,5]];
  for(const [pattern,index] of rules)if(pattern.test(text))return palette[index];
  let hash=0n;for(const value of new TextEncoder().encode(text))hash=BigInt.asUintN(64,hash*31n+BigInt(value));return palette[Number(hash%6n)];
}
const tagSurfaces = ['#eadffc','#fff1b8','#cff5e1','#c9e3ff','#fdd7d7','#ffe2b9'];
const tagSelected = ['#d3bdfb','#ffe37a','#b2efcf','#9dc9ff','#fcb6b6','#ffd095'];
const tagBorders = ['#ba96ed','#d4b146','#72b88f','#6baaf9','#d18086','#dcaa66'];
export const tagStyle = tag => {
  const color=tagColor(tag),index=palette.indexOf(color);
  return `--tag-color:${color};--tag-surface:${tagSurfaces[index]};--tag-selected:${tagSelected[index]};--tag-border:${tagBorders[index]}`;
};
const sampleArtwork = {
  graduation: {title:'Graduation show poster',file:'graduation-poster.png'},
  whitespace: {title:'Large type & whitespace',file:'large-type-whitespace.png'}
};
function sampleKey(note) {
  const attachments=note?.attachments||[];
  // A placeholder is eligible only when it is an explicit demo attachment.
  // A real attachment always takes precedence, even if its title matches a demo.
  if(attachments.some(a=>a.blob))return '';
  const sample=attachments.find(a=>a.kind==='sample');
  if(!sample)return '';
  if(Object.hasOwn(sampleArtwork,sample.sampleKey))return sample.sampleKey;
  return Object.keys(sampleArtwork).find(key=>sampleArtwork[key].title===note.titleText)||'';
}
export function sampleImage(note) {
  const key=sampleKey(note);
  return key?`./assets/figma/uikit/${sampleArtwork[key].file}`:'';
}
export function sampleMarkup(note) {
  const key=sampleKey(note),src=sampleImage(note);
  return src?`<div class="sample-art hifi-sample sample-${key}"><div class="sample-crop"><img src="${src}" alt="${key==='graduation'?'Graduation show poster':'Large type and whitespace'}"></div></div>`:
    `<div class="sample-art hifi-sample hifi-placeholder">${hifiIcon('662-5100','imgEditableImageSymbol')}</div>`;
}
