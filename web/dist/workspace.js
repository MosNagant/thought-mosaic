import { structuredContent } from './editor-tools.js';
import { CATEGORIES, categoryOf, title } from './model.js';
export const escapeHTML = value => String(value).replace(/[&<>"']/g, c => ({'&':'&amp;','<':'&lt;','>':'&gt;','"':'&quot;',"'":'&#39;'}[c]));
export const designIcon = name => `<img class="design-icon" src="./assets/figma/${name}.svg" alt="">`;
export function workspaceNav(view) {
  const tabs = [['home','记录','HomeIconEdit'],['library','查找','HomeIconSearch'],['boards','灵感板','HomeIconBoard'],['profile','我的','HomeIconUser']];
  return `<nav class="workspace-tabs" aria-label="主要导航">${tabs.map(([id,title,icon]) => `<button data-action="tab" data-view="${id}" ${view === id ? 'aria-current="page"' : ''}>${designIcon(icon)}<span>${title}</span></button>`).join('')}</nav>`;
}
export function homeMarkup(notes, drafts, now = new Date()) {
  const latest = notes[0];
  const category = id => {
    const c = CATEGORIES.find(c => c.id === id);
    return `<button class="category-bubble category-${id}" data-action="category" data-category="${id}" style="--category-art:url('./assets/figma/${c.asset}.svg')"><strong>${c.title}</strong><span>${notes.filter(n => categoryOf(n) === id).length} 条记录</span></button>`;
  };
  return `<section class="record-home" aria-label="记录首页"><div class="home-date"><strong>${now.getDate()}</strong><span>${new Intl.DateTimeFormat('zh-CN',{month:'long',weekday:'long'}).format(now)}</span></div><div class="home-memory"><p>${escapeHTML((latest ? title(latest).slice(0,90) : '') || '一片落叶，也能留住世界转动时的细小念头。')}</p><span>${latest ? new Intl.DateTimeFormat('zh-CN',{year:'numeric',month:'long',day:'numeric'}).format(new Date(latest.createdAt)) : '从今天的第一条记录开始'}</span></div><div class="category-mosaic"><div class="category-row first">${category('daily')}<button class="category-bubble category-new" data-action="new">${designIcon('HomeIconPlus')}<span>新增记录</span></button>${category('ideas')}</div><div class="category-row middle">${category('travel')}${category('reading')}</div><div class="category-row last">${category('feelings')}${category('plans')}</div></div>${drafts.length ? `<button class="btn home-draft" data-action="drafts">继续上次的草稿 · ${drafts.length}</button>` : ''}</section>`;
}
export function categoryPicker(note) {
  return `<label class="category-picker">分类<select id="note-category" aria-label="记录分类">${CATEGORIES.map(c=>`<option value="${c.id}" ${categoryOf(note)===c.id?'selected':''}>${c.title}</option>`).join('')}</select></label>`;
}

export function findHeader(state, tags) {
  const esc=escapeHTML;
  return `<section class="find-page-heading"><h1>查找</h1><div class="find-search-row"><label class="search-box">${designIcon('FindIconSearch1')}<input id="search" type="search" placeholder="搜索想法或标签" aria-label="搜索想法或标签" autocomplete="off"></label><button class="icon-btn" data-action="find-filter" aria-label="筛选记录">${designIcon('FindIconFilter')}</button></div><div class="find-controls"><div class="find-tags"><button data-action="find-all-tags" class="${!state.tag?'selected':''}">全部</button>${tags.map(t=>`<button data-action="filter-tag" data-tag="${esc(t)}" class="${state.tag===t?'selected':''}">${esc(t)}</button>`).join('')}</div><button class="icon-btn ${state.layout==='grid'?'selected':''}" data-action="find-layout" data-layout="grid" aria-label="瀑布流视图">${designIcon('FindIconGrid')}</button><button class="icon-btn ${state.layout==='list'?'selected':''}" data-action="find-layout" data-layout="list" aria-label="列表视图">${designIcon('FindIconList')}</button></div><div class="find-active-filters">${state.favoritesOnly?'<span>仅显示收藏</span>':''}${state.category?`<span>${CATEGORIES.find(c=>c.id===state.category)?.title}</span>`:''}${state.since?'<span>最近 7 天</span>':''}${state.category||state.favoritesOnly||state.since?'<button class="text-button" data-action="clear-find-filters">清除筛选</button>':''}${state.category?'<button class="text-button" data-action="new-category">在此分类新增</button>':''}</div></section>`;
}

export function tagGroupsMarkup(notes, tags) {
  return `<div class="tag-groups">${tags.map(tag=>`<button class="tag-group" data-action="filter-tag" data-tag="${escapeHTML(tag)}"><div class="tag-preview" aria-hidden="true"><i></i><i></i></div><strong>${escapeHTML(tag)}</strong><span>${notes.filter(n=>n.tags.includes(tag)).length} 条记录</span></button>`).join('')}</div><button class="btn show-all-records" data-action="show-all-records">查看全部 ${notes.length} 条记录</button>`;
}

export function detailMarkup(note, attachments) {
  return `<article class="record-detail"><header><button class="icon-btn" data-action="all" aria-label="返回查找">←</button><button class="icon-btn ${note.isFavorite?'is-favorite':''}" data-action="favorite" data-id="${escapeHTML(note.id)}" aria-label="${note.isFavorite?'取消收藏':'收藏记录'}">${designIcon('ActionIconStar')}</button></header>${attachments}<section class="detail-copy"><div class="detail-title"><h1>${escapeHTML(title(note))}</h1><button class="btn compact" data-action="edit-detail">编辑</button></div>${structuredContent(note)}<div class="chips">${note.tags.map(t=>`<span class="chip">${escapeHTML(t)}</span>`).join('')}</div><div class="detail-meta">${CATEGORIES.find(c=>c.id===categoryOf(note)).title} · ${new Intl.DateTimeFormat('zh-CN',{dateStyle:'medium',timeStyle:'short'}).format(new Date(note.createdAt))}</div><button class="btn" data-action="add-to-board">加入灵感板</button><button class="btn" data-action="detail-tags">修改标签</button><button class="btn danger" data-action="delete">删除记录</button></section></article>`;
}
