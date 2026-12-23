// Minimal runtime for the frozen prototypes in this folder.
class DCLogic{constructor(p){this.props=p||{};this.state={}}setState(o){Object.assign(this.state,typeof o==='function'?o(this.state):o);if(window.__draw)window.__draw()}forceUpdate(){window.__draw()}}
const get=(s,p)=>{p=p.trim();if(p==='true')return true;if(p==='false')return false;return p.split('.').reduce((a,k)=>a==null?undefined:a[k],s)};
const R=/\{\{\s*([^}]+?)\s*\}\}/g;const miss=new Set();
const val=(s,p)=>{const v=get(s,p);if(v===undefined)miss.add(p);return v};
function walk(n,s,out){if(n.nodeType===3){out.append(document.createTextNode(n.data.replace(R,(m,p)=>val(s,p))));return}
if(n.nodeType!==1)return;const t=n.localName;
if(t==='sc-for'){const l=val(s,n.getAttribute('list').replace(/[{}]/g,''))||[];l.forEach((x,i)=>{const c={...s,[n.getAttribute('as')]:x,$index:i};n.childNodes.forEach(k=>walk(k,c,out))});return}
if(t==='sc-if'){if(val(s,n.getAttribute('value').replace(/[{}]/g,'')))n.childNodes.forEach(k=>walk(k,s,out));return}
if(t==='helmet')return;const e=n.cloneNode(false);
for(const a of [...e.attributes]){if(a.name==='ref'){const g=val(s,a.value.replace(/[{}]/g,''));e.removeAttribute('ref');(window.__refs=window.__refs||[]).push([g,e]);continue}const w=a.value.match(/^\{\{\s*([^}]+?)\s*\}\}$/);if(a.name.startsWith('on')&&w){e.removeAttribute(a.name);e.addEventListener(a.name.slice(2),val(s,w[1]))}else if(a.value.includes('{{'))e.setAttribute(a.name,a.value.replace(R,(m,p)=>val(s,p)))}
n.childNodes.forEach(k=>walk(k,s,e));out.append(e);if(e.localName==='textarea')e.value=e.getAttribute('value')||''}
