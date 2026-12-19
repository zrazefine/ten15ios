const vm = require('node:vm');
const fs = require('node:fs');
const assert = require('node:assert/strict');
const script = fs.readFileSync(__dirname + '/polyfills.js','utf8');
const sandbox = vm.createContext({URL: class URLFixture extends URL {}, console, location: {protocol:'https:',hostname:'example.org'}, ZW_CONFIG:{enabled:true,blocked:[],diagnostics:false}});
const run = s => vm.runInContext(s,sandbox);
run("delete Object.hasOwn;delete Object.groupBy;delete Map.groupBy;delete Promise.withResolvers;delete Array.prototype.at;delete Array.prototype.findLast;delete Array.prototype.findLastIndex;delete Array.prototype.toSorted;delete Array.prototype.toReversed;delete Array.prototype.toSpliced;delete Array.prototype.with;delete String.prototype.at;delete String.prototype.isWellFormed;delete String.prototype.toWellFormed;Object.defineProperty(URL,'canParse',{value:undefined,configurable:true})");
run("delete Promise.try;Object.defineProperty(URL,'parse',{value:undefined,configurable:true});for(const k of ['union','intersection','difference','symmetricDifference','isSubsetOf','isSupersetOf','isDisjointFrom'])delete Set.prototype[k];for(const k of ['at','findLast','findLastIndex'])delete Object.getPrototypeOf(Uint8Array.prototype)[k];");
run("globalThis.nativeMapGet=Map.prototype.get;");
run(script);
assert.equal(run("Object.hasOwn({x:1},'x')"), true);
assert.equal(run("[1,2,3].at(-1)"),3);
assert.equal(run("[1,2,3].findLast(x=>x<3)"),2);
assert.equal(run("[1,2,3].findLastIndex(x=>x<3)"),1);
assert.equal(run("JSON.stringify([3,1,2].toSorted((a,b)=>a-b))"),"[1,2,3]");
assert.equal(run("JSON.stringify([1,2,3].toReversed())"),"[3,2,1]");
assert.equal(run("JSON.stringify([1,2,3].toSpliced(1,1,8,9))"),"[1,8,9,3]");
assert.equal(run("JSON.stringify([1,2,3].with(-1,9))"),"[1,2,9]");
assert.equal(run("JSON.stringify([1,2,3].toSpliced())"),"[1,2,3]");
assert.equal(run("'abc'.at(-1)"),'c');
assert.equal(run("URL.canParse('/path','https://example.org')"),true);
assert.equal(run("URL.canParse('not a url')"),false);
assert.equal(run("'\\uD800'.isWellFormed()"),false);
assert.equal(run("'\\uD800'.toWellFormed()"),'\uFFFD');
assert.equal(run("Object.groupBy([1,2,3], x=>x%2)[1].join(',')"),'1,3');
assert.equal(run("Map.groupBy([1,2,3],x=>x%2).get(1).join(',')"),'1,3');
assert.equal(run("typeof Promise.withResolvers().resolve"),'function');
assert.equal(run("(()=>{const a=[3,2,1];a.toSorted();return a.join(',')})()"),'3,2,1');
assert.equal(run("Map.prototype.get === nativeMapGet"),true);
assert.equal(run("new Uint8Array([4,7,9]).at(-1)"),9);
assert.equal(run("new Uint8Array([4,7,9]).findLast(v=>v<9)"),7);
assert.equal(run("new Uint8Array([4,7,9]).findLastIndex(v=>v<9)"),1);
assert.equal(run("URL.parse('/path','https://example.org').href"),'https://example.org/path');
assert.equal(run("URL.parse('invalid url')"),null);
assert.equal(run("JSON.stringify([...new Set([1,2]).union(new Set([2,3]))])"),'[1,2,3]');
assert.equal(run("JSON.stringify([...new Set([1,2,3]).intersection(new Set([3,1]))])"),'[3,1]');
assert.equal(run("JSON.stringify([...new Set([1,2,3]).difference(new Set([2]))])"),'[1,3]');
assert.equal(run("JSON.stringify([...new Set([1,2]).symmetricDifference(new Set([2,3]))])"),'[1,3]');
assert.equal(run("new Set([1]).isSubsetOf(new Set([1,2]))"),true);
assert.equal(run("new Set([1,2]).isSupersetOf(new Map([[1,'x']]))"),true);
assert.equal(run("new Set([1,2]).isDisjointFrom(new Set([3]))"),true);
assert.equal(run("new Set([1,2]).isDisjointFrom(new Set([2]))"),false);
assert.throws(()=>run("new Set().union([1,2])"),/Invalid set-like size/);
assert.equal(run("(()=>{let n=0;const key={toString(){n++;return 'k'}};Object.groupBy([1],()=>key);return n})()"),1);
assert.equal(run("(()=>{let n=0;Promise.try(()=>{n=1});return n})()"),1);
(async()=>{
  assert.equal(await run("Promise.try((a,b)=>a+b,2,3)"),5);
  await assert.rejects(run("Promise.try(()=>{throw Error('test')})"),/test/);
})().catch(error=>{console.error(error);process.exitCode=1;});
const blocked=vm.createContext({URL,console,location:{protocol:'https:',hostname:'example.org'},ZW_CONFIG:{enabled:true,blocked:['example.org']}});
vm.runInContext('delete Object.hasOwn;',blocked);
vm.runInContext(script,blocked);
assert.equal(vm.runInContext('typeof Object.hasOwn',blocked),'undefined');
const off=vm.createContext({URL,console,location:{protocol:'https:',hostname:'example.org'},ZW_CONFIG:{enabled:false,blocked:[]}});
vm.runInContext('delete Object.hasOwn;',off);
vm.runInContext(script,off);
assert.equal(vm.runInContext('typeof Object.hasOwn',off),'undefined');
console.log('Compatibility smoke tests passed.');

const web = vm.createContext({URL:class extends URL {},console,location:{protocol:'https:',hostname:'example.org'},ZW_CONFIG:{enabled:true,blocked:[],diagnostics:false}});
const w = s=>vm.runInContext(s,web);
w("class Body {arrayBuffer(){return Promise.resolve(new Uint8Array([1,2,255]).buffer);}};globalThis.Blob=class extends Body {};globalThis.Request=class extends Body {};globalThis.Response=class extends Body {};globalThis.URLSearchParams=class {forEach(cb){cb('a','x');cb('b','x');cb('c','y');}};globalThis.AbortSignal=class {get aborted(){return this._aborted;}get reason(){return this._reason;}};globalThis.CSSStyleDeclaration=class {constructor(){this.values={};}getPropertyValue(k){return this.values[k]||'';}setProperty(k,v){this.values[k]=v;}};globalThis.CSS={supports:(p,v)=>p==='-webkit-backdrop-filter'||p==='user-select'||p==='-webkit-user-select'};globalThis.document={createElement:()=>({style:new CSSStyleDeclaration()})};");
w(script);
assert.equal(w("new URLSearchParams().size"),3);
assert.equal(w("(()=>{const s=new AbortSignal();s._aborted=false;s.throwIfAborted();return true;})()"),true);
assert.equal(w("(()=>{const s=new AbortSignal();s._aborted=true;s._reason='reason';try{s.throwIfAborted();}catch(e){return e;}})()"),'reason');
assert.equal(w("CSS.escape('0foo')"),'\\30 foo');
assert.equal(w("CSS.escape('a b')"),'a\\ b');
assert.equal(w("CSS.escape('-')"),'\\-');
assert.equal(w("CSS.escape('\\u0000')"),'\uFFFD');
assert.equal(w("(()=>{const s=new CSSStyleDeclaration();s.backdropFilter='blur(2px)';return s.getPropertyValue('-webkit-backdrop-filter');})()"),'blur(2px)');
assert.equal(w("'userSelect' in CSSStyleDeclaration.prototype"),false);
(async()=>{
  for(const name of ['Blob','Request','Response']){
    const bytes=await w("new "+name+"().bytes()");
    assert.equal(Array.from(bytes).join(','),'1,2,255');
  }
  console.log('Web API and CSSOM smoke tests passed.');
})().catch(error=>{console.error(error);process.exitCode=1;});

function profileFixture(host,disabledProfiles=[],native=false){
  let clock=0,sequence=0;
  const timers=new Map();
  const window={performance:{now:()=>clock},setTimeout(fn,delay){const id=++sequence;timers.set(id,{fn,delay});return id;},clearTimeout(id){timers.delete(id);}};
  const original=()=>123;
  if(native){window.requestIdleCallback=original;window.cancelIdleCallback=()=>{};}
  const context=vm.createContext({URL:class extends URL {},console,window,location:{protocol:'https:',hostname:host},ZW_CONFIG:{enabled:true,blocked:[],disabledProfiles,diagnostics:false}});
  vm.runInContext(script,context);
  return {window,original,timers,tick(ms){clock+=ms;for(const [id,t] of [...timers])if(t.delay<=ms){timers.delete(id);t.fn();}}};
}
for(const host of ['www.google.com','google.ru','github.com','chatgpt.com','m.youtube.com','discord.com','www.reddit.com']){
  const p=profileFixture(host);
  assert.equal(typeof p.window.requestIdleCallback,'function');
  let result;
  p.window.requestIdleCallback(d=>{result=d;});
  p.tick(16);
  assert.equal(result.didTimeout,false);
  assert.equal(result.timeRemaining(),8);
}
for(const host of ['notgithub.com','github.com.example.org','accounts.google.com','auth.discord.com','example.org']){
  assert.equal(typeof profileFixture(host).window.requestIdleCallback,'undefined');
}
assert.equal(typeof profileFixture('github.com',['github.com']).window.requestIdleCallback,'undefined');
const native=profileFixture('github.com',[],true);
assert.equal(native.window.requestIdleCallback,native.original);
const p=profileFixture('github.com');
let ran=false;
const handle=p.window.requestIdleCallback(()=>{ran=true;});
p.window.cancelIdleCallback(handle);p.tick(16);
assert.equal(ran,false);
let deadline;
p.window.requestIdleCallback(d=>{deadline=d;},{timeout:1});p.tick(1);
assert.equal(deadline.didTimeout,true);
assert.equal(deadline.timeRemaining(),0);
console.log('Site profile matching and scheduling tests passed.');

function groupFixture(disabledGroups){
  const window={setTimeout:()=>1,clearTimeout:()=>{},performance:{now:()=>0}};
  const ctx=vm.createContext({URL:class extends URL {},console,window,location:{protocol:'https:',hostname:'github.com'},ZW_CONFIG:{enabled:true,blocked:[],disabledGroups,diagnostics:false}});
  const r=s=>vm.runInContext(s,ctx);
  r("delete Object.hasOwn;globalThis.URLSearchParams=class {forEach(cb){cb('a','x');}};globalThis.CSS={};");
  r(script);
  return [r("typeof Object.hasOwn"),r("typeof new URLSearchParams().size"),r("typeof CSS.escape"),typeof window.requestIdleCallback];
}
assert.deepEqual(groupFixture([]),['function','number','function','function']);
assert.deepEqual(groupFixture(['javascript']),['undefined','number','function','function']);
assert.deepEqual(groupFixture(['webapi']),['function','undefined','function','function']);
assert.deepEqual(groupFixture(['css']),['function','number','undefined','function']);
assert.deepEqual(groupFixture(['profiles']),['function','number','function','undefined']);
assert.deepEqual(groupFixture(['javascript','webapi','css','profiles']),['undefined','undefined','undefined','undefined']);
console.log('Independent settings group tests passed.');

function diagnosticFixture(enabled=true,diagnostics=true,blocked=[]){
  const events={},messages=[];
  const window={addEventListener(name,fn){events[name]=fn;},setTimeout:()=>1,clearTimeout:()=>{},performance:{now:()=>0}};
  const ctx=vm.createContext({URL:class extends URL {},console:{info(...args){messages.push(args.join(' '));}},window,location:{protocol:'https:',hostname:'github.com'},ZW_CONFIG:{enabled,blocked,diagnostics}});
  vm.runInContext('delete Object.hasOwn;',ctx);
  vm.runInContext(script,ctx);
  return {window,events,messages,report:()=>window.__ZrazeWebFixLocalReportV1?.()};
}
const localReport=diagnosticFixture();
assert.equal(localReport.report().profile,'GitHub');
assert.ok(localReport.report().patches.includes('hasOwn'));
assert.ok(localReport.report().patches.includes('profile.idleCallbackApproximation'));
localReport.events.error({target:localReport.window,message:'private test marker'});
localReport.events.error({target:{src:'https://example.org/private-test-marker'}});
localReport.events.unhandledrejection({reason:'private test marker'});
assert.equal(localReport.report().errors.script,1);
assert.equal(localReport.report().errors.resource,1);
assert.equal(localReport.report().errors.rejection,1);
assert.equal(JSON.stringify(localReport.report()).includes('private'),false);
const snapshot=localReport.report();snapshot.patches.length=0;snapshot.errors.script=0;
assert.ok(localReport.report().patches.length>0);
assert.equal(localReport.report().errors.script,1);
for(let i=0;i<10001;i++)localReport.events.unhandledrejection({});
assert.equal(localReport.report().errors.rejection,9999);
assert.equal(diagnosticFixture(true,false).report(),undefined);
assert.equal(diagnosticFixture(false,true).report(),undefined);
assert.equal(diagnosticFixture(true,true,['github.com']).report(),undefined);
assert.equal(Object.keys(localReport.window).includes('__ZrazeWebFixLocalReportV1'),false);
console.log('Local diagnostic privacy and counter tests passed.');

const repeatedWindow={addEventListener(){this.calls=(this.calls||0)+1;},setTimeout:()=>1,clearTimeout:()=>{}};
const repeatedCtx=vm.createContext({URL:class extends URL {},console:{info(){}},window:repeatedWindow,location:{protocol:'https:',hostname:'github.com'},ZW_CONFIG:{enabled:true,blocked:[],diagnostics:true}});
vm.runInContext('delete Object.hasOwn;',repeatedCtx);
vm.runInContext(script,repeatedCtx);
const firstReport=repeatedWindow.__ZrazeWebFixLocalReportV1;
const firstIdle=repeatedWindow.requestIdleCallback;
vm.runInContext(script,repeatedCtx);
assert.equal(repeatedWindow.__ZrazeWebFixLocalReportV1,firstReport);
assert.equal(repeatedWindow.requestIdleCallback,firstIdle);
assert.equal(repeatedWindow.calls,2);
for(const config of [null,undefined,{}, {enabled:true}, {enabled:true,blocked:'github.com'}]){
  const win={};
  const ctx=vm.createContext({URL:class extends URL {},console,window:win,location:{protocol:'https:',hostname:'github.com'},ZW_CONFIG:config});
  vm.runInContext('delete Object.hasOwn;',ctx);
  assert.doesNotThrow(()=>vm.runInContext(script,ctx));
  assert.equal(vm.runInContext('typeof Object.hasOwn',ctx),'undefined');
}
console.log('Duplicate document and malformed config tests passed.');


// Legacy APIs that GitHub has used since its December 2026 frontend update.
const legacy=vm.createContext({URL:class extends URL {},console,window:{},setTimeout,DOMException,location:{protocol:'https:',hostname:'github.com'},ZW_CONFIG:{enabled:true,blocked:[],diagnostics:false}});
const l=s=>vm.runInContext(s,legacy);
l("delete Array.fromAsync;delete RegExp.escape;globalThis.AbortSignal=class {constructor(){this.listeners=new Set();this._aborted=false;}get aborted(){return this._aborted;}get reason(){return this._reason;}addEventListener(n,f){this.listeners.add(f);}removeEventListener(n,f){this.listeners.delete(f);}};globalThis.AbortController=class {constructor(){this.signal=new AbortSignal();}abort(reason){const s=this.signal;if(s.aborted)return;s._aborted=true;s._reason=reason;for(const f of [...s.listeners])f();}};");
l(script);
assert.equal(l("window.__ZrazeWebFixStateV2().complete"),true);
assert.equal(l("new RegExp(RegExp.escape('a-b [x]'),'u').test('a-b [x]')"),true);
assert.equal(l("RegExp.escape('foo')"),'\\x66oo');
assert.equal(l("(()=>{const a=new AbortController(),b=new AbortController(),s=AbortSignal.any([a.signal,b.signal]);b.abort('done');return [s.aborted,s.reason,a.signal.listeners.size,b.signal.listeners.size].join(',')})()"),'true,done,0,0');
assert.equal(l("(()=>{const a=new AbortController();a.abort('early');return AbortSignal.any([a.signal]).reason;})()"),'early');
(async()=>{
  assert.equal(Array.from(await l("Array.fromAsync([Promise.resolve(1),2],async(x,i)=>x+i)")).join(','),'1,3');
  assert.equal(Array.from(await l("Array.fromAsync({0:Promise.resolve(4),length:1})")).join(','),'4');
  assert.equal(Array.from(await l("Array.fromAsync((async function*(){yield 5;yield 6;})())")).join(','),'5,6');
  await assert.rejects(l("Array.fromAsync(null)"),/Expected iterable/);
  const signal=l("AbortSignal.timeout(0)");
  await new Promise(resolve=>setTimeout(resolve,20));
  assert.equal(signal.aborted,true);
  assert.equal(signal.reason.name,'TimeoutError');
  console.log('Legacy GitHub API and execution marker tests passed.');
})().catch(error=>{console.error(error);process.exitCode=1;});


// Legacy visibility fallback and scoped UI bundle.
function uiFixture(host,groups=[],disabledProfiles=[]){
  let loads=0;
  const window={};
  const ctx=vm.createContext({URL:class extends URL {},console,window,location:{protocol:'https:',hostname:host},ZW_CONFIG:{enabled:true,blocked:[],disabledGroups:groups,disabledProfiles,diagnostics:false},ZW_GITHUB_UI(){loads++;vm.runInContext('HTMLElement.prototype.showPopover=function(){};',ctx);}});
  const r=s=>vm.runInContext(s,ctx);
  r("globalThis.Element=class {constructor(){this.isConnected=true;this.style={display:'block',visibility:'visible',opacity:'1'};}getClientRects(){return [1];}};globalThis.HTMLElement=class extends Element {};globalThis.getComputedStyle=e=>e.style;");
  r(script);
  return {r,loads};
}
const ui=uiFixture('github.com');
assert.equal(ui.loads,1);
assert.equal(ui.r("new Element().checkVisibility()"),true);
assert.equal(ui.r("(()=>{const e=new Element();e.style.opacity='0';return e.checkVisibility({checkOpacity:true})})()"),false);
assert.equal(ui.r("(()=>{const e=new Element();e.parentElement=new Element();e.parentElement.style.display='none';return e.checkVisibility()})()"),false);
assert.equal(ui.r("(()=>{const e=new Element();e.isConnected=false;return e.checkVisibility()})()"),false);
assert.equal(uiFixture('example.org').loads,0);
assert.equal(uiFixture('github.com',['profiles']).loads,0);
assert.equal(uiFixture('github.com',[],['github.com']).loads,0);
assert.equal(uiFixture('github.com',['webapi']).r("typeof Element.prototype.checkVisibility"),'undefined');
console.log('Visibility and scoped UI integration fixtures passed.');


// Google cosmetic profile: no modifications to login or unrelated pages.
function googleAppearanceFixture(host,path='/search',groups=[],profiles=[],late=false,googleLook=true){
  const nodes=[],listeners={},candidates=[];
  let ready=!late;
  function candidate(parent,hasLink=true,hasTitle=true){
    const attrs={};
    const node={tagName:'DIV',parentElement:parent,attrs,
      querySelector(s){if(s.startsWith('button,'))return null;return (s==='a[href]'?hasLink:hasTitle)?{}:null;},
      setAttribute(k,v){attrs[k]=v;},removeAttribute(k){delete attrs[k];},
      contains(n){for(let p=n;p;p=p.parentElement){if(p===this)return true;}return false;}};
    candidates.push(node);return node;
  }
  const first=candidate(null),nested=candidate(first),second=candidate(null),nonResult=candidate(null,false,true);
  const makeRect=(width,height,left=0,top=0)=>({width,height,left,top,right:left+width,bottom:top+height});
  const plainSurface={tagName:'DIV',parentElement:first,attrs:{},
    getBoundingClientRect(){return makeRect(300,260,5,5);},
    setAttribute(k,v){this.attrs[k]=v;},removeAttribute(k){delete this.attrs[k];},
    hasAttribute(){return false;},closest(){return null;},
    computed:{backgroundColor:'rgb(32, 33, 36)',backgroundImage:'none',position:'static'}};
  const smallSurface={...plainSurface,attrs:{},getBoundingClientRect(){return makeRect(44,40,5,5);}};
  const popup={...plainSurface,attrs:{},computed:{display:'none',visibility:'visible',opacity:'1'},getBoundingClientRect(){return makeRect(120,100,5,5);}};
  const module={tagName:'DIV',attrs:{},querySelector(s){return {};},querySelectorAll(){return [];},
    getBoundingClientRect(){return makeRect(310,180);},
    setAttribute(k,v){this.attrs[k]=v;},removeAttribute(k){delete this.attrs[k];},
    contains(n){return n===this;}};
  const interactiveSurface={...plainSurface,attrs:{},closest(){return {};}};
  first.getBoundingClientRect=()=>makeRect(310,270);
  first.style={values:{},setProperty(k,v){this.values[k]=v;},removeProperty(k){delete this.values[k];}};
  first.querySelectorAll=s=>s.startsWith('[aria-haspopup]')?[popup]:[plainSurface,smallSurface,interactiveSurface];
  const head={appendChild(n){nodes.push(n);}};
  const document={head:late?null:head,readyState:late?'loading':'complete',
    contentType:'text/html',body:{},
    querySelectorAll(selector){
      if(!ready)return [];
      if(selector==='h2,h3,[role="heading"]')return [{parentElement:{tagName:'A',parentElement:{tagName:'DIV'}},closest(){return {};}}];
      if(selector==='[data-zw-google-card="1"]')return [...candidates,module].filter(n=>n.attrs['data-zw-google-card']==='1');
      if(selector==='[data-zw-google-open="1"]')return [...candidates,module].filter(n=>n.attrs['data-zw-google-open']==='1');
      if(selector.startsWith('#rso > div'))return [module];
      if(selector==='[data-zw-google-surface="1"]')return [plainSurface,smallSurface,interactiveSurface].filter(n=>n.attrs['data-zw-google-surface']==='1');
      if(selector==='[data-zw-google-edge="1"]')return [plainSurface,smallSurface,interactiveSurface].filter(n=>n.attrs['data-zw-google-edge']==='1');
      if(selector==='[data-zw-google-panel="1"]')return [plainSurface,smallSurface,interactiveSurface].filter(n=>n.attrs['data-zw-google-panel']==='1');
      if(selector==='[data-zw-google-shell="1"]')return candidates.filter(n=>n.attrs['data-zw-google-shell']==='1');
      if(selector.startsWith('#rso .MjjYud'))return candidates;
      if(selector==='iframe'||selector==='#rso')return [];
      return [{},{}];
    },
    getElementById(id){return nodes.find(n=>n.id===id);},
    createElement(tag){return {tag,style:{}};},addEventListener(n,fn){listeners[n]=fn;}};
  const window={};
  const ctx=vm.createContext({URL:class extends URL {},console,window,document,getComputedStyle(n){return n.computed||{backgroundColor:'transparent',backgroundImage:'none',position:'static'};},
    location:{protocol:'https:',hostname:host,pathname:path},
    ZW_CONFIG:{enabled:true,blocked:[],disabledGroups:groups,disabledProfiles:profiles,diagnostics:true,googleLook}});
  vm.runInContext(script,ctx);
  return {nodes,window,first,nested,second,nonResult,module,popup,plainSurface,smallSurface,interactiveSurface,ready(){ready=true;document.head=head;if(listeners.DOMContentLoaded)listeners.DOMContentLoaded();}};
}
const googleLook=googleAppearanceFixture('www.google.com');
assert.equal(googleLook.nodes.length,1);
const structure=googleLook.window.__ZWGoogleAppearanceV2();
assert.equal(structure.matches,3);
assert.equal(googleLook.module.attrs['data-zw-google-card'],'1');
assert.equal(googleLook.first.attrs['data-zw-google-open'],undefined);
assert.equal(structure.candidates,4);
assert.equal(googleLook.first.attrs['data-zw-google-card'],'1');
assert.equal(googleLook.second.attrs['data-zw-google-card'],'1');
assert.equal(googleLook.nested.attrs['data-zw-google-card'],undefined);
assert.equal(googleLook.nonResult.attrs['data-zw-google-card'],undefined);
assert.equal(googleLook.first.style.values['--zw-google-surface'],'rgb(32, 33, 36)');
assert.equal(googleLook.first.attrs['data-zw-google-shell'],'1');
assert.equal(googleLook.plainSurface.attrs['data-zw-google-panel'],'1');
assert.equal(googleLook.plainSurface.attrs['data-zw-google-surface'],'1');
assert.equal(googleLook.smallSurface.attrs['data-zw-google-panel'],undefined);
assert.equal(googleLook.interactiveSurface.attrs['data-zw-google-panel'],undefined);
assert.equal(googleLook.second.attrs['data-zw-google-shell'],undefined);
assert.equal(googleLook.smallSurface.attrs['data-zw-google-surface'],undefined);
assert.equal(googleLook.interactiveSurface.attrs['data-zw-google-surface'],undefined);
assert.ok(googleLook.nodes[0].textContent.includes('padding:0!important'));
assert.ok(googleLook.nodes[0].textContent.includes('background-color:transparent!important'));
assert.equal(googleLook.plainSurface.attrs['data-zw-google-edge'],'1');
assert.equal(googleLook.smallSurface.attrs['data-zw-google-edge'],undefined);
assert.equal(googleLook.interactiveSurface.attrs['data-zw-google-edge'],undefined);
assert.ok(googleLook.nodes[0].textContent.includes('overflow:hidden!important'));
assert.ok(googleLook.nodes[0].textContent.includes(':not([data-zw-google-open="1"])'));
assert.ok(googleLook.nodes[0].textContent.includes('[data-zw-google-open="1"]'));
assert.ok(googleLook.nodes[0].textContent.includes('border-color:transparent!important'));
assert.ok(googleLook.nodes[0].textContent.includes('[data-zw-google-card="1"][data-zw-google-shell="1"] {background-color:var(--zw-google-surface)!important;'));
assert.ok(googleLook.nodes[0].textContent.includes('[data-zw-google-panel="1"] {border-radius:0!important;border-color:transparent!important'));
assert.equal(structure.kind,'html');
assert.equal(structure.linked,1);
assert.equal(structure.parents.A,1);
assert.equal(structure.grandparents.DIV,1);
assert.equal(structure.rso,0);
assert.equal(structure.frames,0);
assert.ok(!JSON.stringify(structure).includes('href'));
assert.equal(googleAppearanceFixture('github.com').window.__ZWGoogleAppearanceV2,undefined);
assert.equal(googleAppearanceFixture('google.ru','/search',[],[],false,false).nodes.length,0);
assert.ok(googleLook.nodes[0].textContent.includes('[data-zw-google-card="1"]'));
assert.ok(googleLook.nodes[0].textContent.includes('border-radius:14px'));
assert.ok(!googleLook.nodes[0].textContent.includes('gradient'));
assert.ok(!googleLook.nodes[0].textContent.includes('display:none'));
assert.equal(googleAppearanceFixture('accounts.google.com').nodes.length,0);
assert.equal(googleAppearanceFixture('www.google.com','/').nodes.length,0);
assert.equal(googleAppearanceFixture('example.org').nodes.length,0);
assert.equal(googleAppearanceFixture('www.google.com','/search',['css']).nodes.length,0);
assert.equal(googleAppearanceFixture('www.google.com','/search',[],['www.google.com']).nodes.length,0);
const lateGoogle=googleAppearanceFixture('google.ru','/search',[],[],true);
assert.equal(lateGoogle.nodes.length,0);
lateGoogle.ready();lateGoogle.ready();
assert.equal(lateGoogle.nodes.length,1);
assert.ok(lateGoogle.window.__ZrazeWebFixLocalReportV1().patches.includes('Google.searchAppearance'));
assert.equal(googleAppearanceFixture('auth.openai.com','/login').window.__ZrazeWebFixStateV2,undefined);
assert.equal(googleAppearanceFixture('chatgpt.com','/auth/login').window.__ZrazeWebFixStateV2,undefined);
console.log('Google cosmetic and authentication exclusion fixtures passed.');


// Native-backed ChatGPT streams; no network or authentication fixtures.
function chatStreamsFixture(host='chatgpt.com',pathname='/',groups=[],chatStreams=true){
  class LegacyStream extends ReadableStream {}
  Object.defineProperty(LegacyStream.prototype,'values',{value:undefined,configurable:true});
  Object.defineProperty(LegacyStream.prototype,Symbol.asyncIterator,{value:undefined,configurable:true});
  const window={};
  const ctx=vm.createContext({URL:class extends URL {},console,window,ReadableStream:LegacyStream,
    TransformStream,TextDecoder,TextEncoder,location:{protocol:'https:',hostname:host,pathname},
    ZW_CONFIG:{enabled:true,blocked:[],disabledGroups:groups,diagnostics:false,chatStreams}});
  vm.runInContext(script,ctx);
  return {window,LegacyStream};
}
(async()=>{
  const {window,LegacyStream}=chatStreamsFixture();
  assert.equal(typeof window.TextDecoderStream,'function');
  assert.equal(typeof window.TextEncoderStream,'function');
  const bytes=new TextEncoder().encode('A😀Б');
  const input=new ReadableStream({start(c){c.enqueue(bytes.slice(0,3));c.enqueue(bytes.slice(3));c.close();}});
  const output=input.pipeThrough(new window.TextDecoderStream());
  let decoded='';for await(const chunk of output)decoded+=chunk;
  assert.equal(decoded,'A😀Б');
  const strings=new ReadableStream({start(c){c.enqueue('A\uD83D');c.enqueue('\uDE00Б');c.close();}});
  let encoded='';const decoder=new TextDecoder();
  for await(const chunk of strings.pipeThrough(new window.TextEncoderStream()))encoded+=decoder.decode(chunk,{stream:true});
  assert.equal(encoded+decoder.decode(),'A😀Б');
  const source=new LegacyStream({start(c){c.enqueue(1);c.enqueue(2);c.close();}});
  const values=[];for await(const value of source)values.push(value);
  assert.deepEqual(values,[1,2]);assert.equal(source.locked,false);
  let cancelled=false;
  const early=new LegacyStream({start(c){c.enqueue(1);},cancel(){cancelled=true;}});
  for await(const value of early){assert.equal(value,1);break;}
  assert.equal(cancelled,true);assert.equal(early.locked,false);
  assert.equal(chatStreamsFixture('auth.openai.com','/login').window.TextDecoderStream,undefined);
  assert.equal(chatStreamsFixture('chatgpt.com','/auth/login').window.TextDecoderStream,undefined);
  assert.equal(chatStreamsFixture('example.org').window.TextDecoderStream,undefined);
  assert.equal(chatStreamsFixture('chatgpt.com','/',[],false).window.TextDecoderStream,undefined);
  assert.equal(chatStreamsFixture('github.com','/',[],true).window.TextDecoderStream,undefined);
  assert.equal(chatStreamsFixture('chatgpt.com','/',['webapi']).window.TextDecoderStream,undefined);
  console.log('ChatGPT local stream compatibility fixtures passed.');
})().catch(error=>{console.error(error);process.exitCode=1;});
