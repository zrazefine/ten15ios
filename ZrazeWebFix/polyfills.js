/* ZrazeWebFix: local, feature-detected compatibility helpers.
 * No network requests, credentials, cookies, or native bridge. */
(function () {
  'use strict';
  if (location.protocol !== 'https:' && location.protocol !== 'http:') return;
  var host = location.hostname.toLowerCase();
  if (typeof ZW_CONFIG!=='object' || !ZW_CONFIG || !ZW_CONFIG.enabled ||
      !Array.isArray(ZW_CONFIG.blocked) || ZW_CONFIG.blocked.indexOf(host)>=0) return;
  // Keep the official login flow untouched. Never alter geographic checks.
  if(host==='auth.openai.com'||host==='auth0.openai.com'||host==='accounts.google.com'||
     ((host==='chatgpt.com'||host==='chat.openai.com')&&/^\/auth(?:\/|$)/.test(location.pathname||'')))return;
  // Protect against repeated execution within one document, including a shared
  // content controller. No extra storage or persistent identifier.
  if(typeof window!=='undefined' && typeof Symbol==='function' && typeof Symbol.for==='function'){
    var guard=Symbol.for('org.zrazefine.webfix.installed.v1');
    try{
      if(window[guard])return;
      Object.defineProperty(window,guard,{value:true,enumerable:false,configurable:false,writable:false});
    }catch(_){return;}
  }
  var applied = [];
  var completed=false;
  // A read-only installation indicator, independent of optional error logging.
  if(typeof window!=='undefined'){
    try{Object.defineProperty(window,'__ZrazeWebFixStateV2',{
      configurable:false,enumerable:false,writable:false,
      value:function(){return {complete:completed,count:applied.length};}
    });}catch(_){}
  }
  var disabledGroups=Array.isArray(ZW_CONFIG.disabledGroups)?ZW_CONFIG.disabledGroups:[];
  var activeGroup='javascript';
  function groupEnabled(name){return disabledGroups.indexOf(name)<0;}
  var O = Object, A = Array, M = Math;
  function install(target, name, fn) {
    if (!groupEnabled(activeGroup) || typeof target[name] === 'function') return;
    try {
      O.defineProperty(target, name, {value:fn, writable:true, configurable:true, enumerable:false});
      applied.push(name);
    } catch (_) {}
  }
  function obj(x) {
    if (x == null) throw new TypeError('Null or undefined');
    return O(x);
  }
  function integer(v) {
    var n = +v;
    return n !== n || n === 0 ? 0 : (n < 0 ? -1 : 1) * M.floor(M.abs(n));
  }
  function length(x) { return M.min(M.max(integer(x),0),9007199254740991); }
  function index(v,n) {
    var i = integer(v);
    return i < 0 ? M.max(n+i,0) : M.min(i,n);
  }
  function at(i) {
    var a = obj(this), n = length(a.length), k = integer(i);
    if(k < 0) k += n;
    return k < 0 || k >= n ? undefined : a[k];
  }
  install(A.prototype,'at',at);
  install(String.prototype,'at',function(i) {
    if (this == null) throw new TypeError('Null receiver');
    var s = String(this), k = integer(i);
    if(k < 0) k += s.length;
    return k < 0 || k >= s.length ? undefined : s.charAt(k);
  });
  install(O,'hasOwn',function(o,k) {return O.prototype.hasOwnProperty.call(obj(o),k);});
  function findLast(p,that,returnIndex) {
    var a = obj(this), n = length(a.length);
    if(typeof p !== 'function') throw new TypeError('Expected function');
    for(var i=n-1;i>=0;i--) {
      var v=a[i];
      if(p.call(that,v,i,a)) return returnIndex ? i : v;
    }
    return returnIndex ? -1 : undefined;
  }
  install(A.prototype,'findLast',function(p,t){return findLast.call(this,p,t,false);});
  install(A.prototype,'findLastIndex',function(p,t){return findLast.call(this,p,t,true);});
  function put(a,i,v){O.defineProperty(a,i,{value:v,writable:true,enumerable:true,configurable:true});}
  function copy(a,n) {
    var result = new A(n);
    for(var i=0;i<n;i++) put(result,i,a[i]);
    return result;
  }
  install(A.prototype,'toReversed',function(){
    var a=obj(this),n=length(a.length),r=new A(n);
    for(var i=0;i<n;i++) put(r,i,a[n-i-1]);
    return r;
  });
  install(A.prototype,'toSorted',function(c){
    if(c!==undefined && typeof c!=='function') throw new TypeError('Expected function');
    var a=obj(this),r=copy(a,length(a.length));
    return A.prototype.sort.call(r,c);
  });
  install(A.prototype,'with',function(i,v){
    var a=obj(this),n=length(a.length),k=integer(i);
    if(k<0) k+=n;
    if(k<0||k>=n) throw new RangeError('Index out of range');
    var r=new A(n);
    for(var j=0;j<n;j++) put(r,j,j===k?v:a[j]);
    return r;
  });
  install(A.prototype,'toSpliced',function(start,deleteCount){
    var a=obj(this),n=length(a.length),k=index(start,n);
    var del=arguments.length===0?0:arguments.length===1?n-k:M.min(M.max(integer(deleteCount),0),n-k);
    var add=M.max(arguments.length-2,0),r=new A(n-del+add),i;
    for(i=0;i<k;i++) put(r,i,a[i]);
    for(i=0;i<add;i++) put(r,k+i,arguments[i+2]);
    for(i=k+del;i<n;i++) put(r,i-del+add,a[i]);
    return r;
  });
  install(Promise,'withResolvers',function(){
    var resolve,reject,promise=new this(function(a,b){
      if(resolve!==undefined||reject!==undefined) throw new TypeError('Duplicate executor');
      resolve=a;reject=b;
    });
    if(typeof resolve!=='function'||typeof reject!=='function') throw new TypeError('Invalid promise constructor');
    return {promise:promise,resolve:resolve,reject:reject};
  });
  install(URL,'canParse',function(input,base){
    if(arguments.length===0) throw new TypeError('Missing URL');
    if(typeof input==='symbol'||typeof base==='symbol') throw new TypeError('Invalid URL argument');
    var s=String(input), b=base===undefined?undefined:String(base);
    try { if(b===undefined) new URL(s); else new URL(s,b); return true; } catch (_) {return false;}
  });
  function well(s,replace) {
    var out='';
    for(var i=0;i<s.length;i++){
      var c=s.charCodeAt(i);
      if(c>=0xD800&&c<=0xDBFF){
        var next=s.charCodeAt(i+1);
        if(next>=0xDC00&&next<=0xDFFF){out+=s[i]+s[++i];continue;}
        if(!replace)return false;
        out+='\uFFFD';
      }else if(c>=0xDC00&&c<=0xDFFF){
        if(!replace)return false;
        out+='\uFFFD';
      }else out+=s[i];
    }
    return replace?out:true;
  }
  install(String.prototype,'isWellFormed',function(){if(this==null)throw new TypeError('Null receiver');return well(String(this),false);});
  install(String.prototype,'toWellFormed',function(){if(this==null)throw new TypeError('Null receiver');return well(String(this),true);});
  install(O,'groupBy',function(items,callback){
    if(typeof callback!=='function')throw new TypeError('Expected function');
    var result=O.create(null),i=0;
    for(var value of items){
      var key=Reflect.ownKeys({[callback(value,i++)]:0})[0];
      if(!O.prototype.hasOwnProperty.call(result,key))result[key]=[];
      result[key].push(value);
    }
    return result;
  });
  install(Map,'groupBy',function(items,callback){
    if(typeof callback!=='function')throw new TypeError('Expected function');
    var result=new Map(),i=0;
    for(var value of items){
      var key=callback(value,i++);
      if(!result.has(key))result.set(key,[]);
      result.get(key).push(value);
    }
    return result;
  });
  // Additional feature-detected ECMAScript helpers. Never replace native implementations.
  install(Promise,'try',function(callback){
    var args=A.prototype.slice.call(arguments,1);
    return new this(function(resolve){resolve(Reflect.apply(callback,undefined,args));});
  });
  install(URL,'parse',function(input,base){
    if(arguments.length===0) throw new TypeError('Missing URL');
    if(typeof input==='symbol'||typeof base==='symbol') throw new TypeError('Invalid URL argument');
    var s=String(input), b=base===undefined?undefined:String(base);
    try {return b===undefined?new URL(s):new URL(s,b);} catch (_) {return null;}
  });
  var typedArrayPrototype=O.getPrototypeOf(Uint8Array.prototype);
  function typedReceiver(value) {
    if(!ArrayBuffer.isView(value)||value instanceof DataView) throw new TypeError('Expected typed array');
    return value;
  }
  install(typedArrayPrototype,'at',function(i){return at.call(typedReceiver(this),i);});
  install(typedArrayPrototype,'findLast',function(p,t){return findLast.call(typedReceiver(this),p,t,false);});
  install(typedArrayPrototype,'findLastIndex',function(p,t){return findLast.call(typedReceiver(this),p,t,true);});
  // Set operations follow the set-like protocol, not the iterable protocol.
  var setHas=Set.prototype.has, setAdd=Set.prototype.add, setDelete=Set.prototype.delete;
  var setKeys=Set.prototype.keys, setSize=O.getOwnPropertyDescriptor(Set.prototype,'size').get;
  function setRecord(value){
    var o=obj(value),raw=+o.size;
    if(raw!==raw)throw new TypeError('Invalid set-like size');
    var n=integer(raw);
    if(n<0)throw new RangeError('Negative size');
    var h=o.has,k=o.keys;
    if(typeof h!=='function'||typeof k!=='function')throw new TypeError('Invalid set-like object');
    return {o:o,n:n,h:h,k:k};
  }
  function eachKey(record,callback){
    var it=record.k.call(record.o);
    if(it===null||typeof it!=='object'&&typeof it!=='function')throw new TypeError('Invalid iterator');
    var iterable={};
    iterable[Symbol.iterator]=function(){return it;};
    for(var key of iterable)if(callback(key)===false)return false;
    return true;
  }
  function cloneSet(value){var r=new Set();for(var v of setKeys.call(value))setAdd.call(r,v);return r;}
  install(Set.prototype,'union',function(other){
    setSize.call(this);var b=setRecord(other),r=cloneSet(this);
    eachKey(b,function(v){setAdd.call(r,v);});return r;
  });
  install(Set.prototype,'intersection',function(other){
    var size=setSize.call(this),b=setRecord(other),r=new Set(),a=this;
    if(size<=b.n){for(var v of setKeys.call(a))if(b.h.call(b.o,v))setAdd.call(r,v);}
    else eachKey(b,function(v){if(setHas.call(a,v))setAdd.call(r,v);});
    return r;
  });
  install(Set.prototype,'difference',function(other){
    var size=setSize.call(this),b=setRecord(other),r=cloneSet(this);
    if(size<=b.n){for(var v of setKeys.call(r))if(b.h.call(b.o,v))setDelete.call(r,v);}
    else eachKey(b,function(v){setDelete.call(r,v);});
    return r;
  });
  install(Set.prototype,'symmetricDifference',function(other){
    setSize.call(this);var a=this,b=setRecord(other),r=cloneSet(a);
    eachKey(b,function(v){if(setHas.call(a,v))setDelete.call(r,v);else setAdd.call(r,v);});return r;
  });
  install(Set.prototype,'isSubsetOf',function(other){
    var n=setSize.call(this),b=setRecord(other);
    if(n>b.n)return false;
    for(var v of setKeys.call(this))if(!b.h.call(b.o,v))return false;
    return true;
  });
  install(Set.prototype,'isSupersetOf',function(other){
    var a=this,n=setSize.call(a),b=setRecord(other);
    if(n<b.n)return false;
    return eachKey(b,function(v){return setHas.call(a,v);});
  });
  install(Set.prototype,'isDisjointFrom',function(other){
    var a=this,n=setSize.call(a),b=setRecord(other);
    if(n<=b.n){for(var v of setKeys.call(a))if(b.h.call(b.o,v))return false;return true;}
    return eachKey(b,function(v){return !setHas.call(a,v);});
  });
  // Async collection helpers: await each entry in order, close iterators on errors.
  install(A,'fromAsync',async function(items,mapFn,thisArg){
    if(items==null)throw new TypeError('Expected iterable or array-like');
    var mapping=mapFn!==undefined;
    if(mapping&&typeof mapFn!=='function')throw new TypeError('Expected mapper');
    var C=this,constructible=false;
    try{Reflect.construct(function(){},[],C);constructible=true;}catch(_){}
    var source=O(items),method=source[Symbol.asyncIterator];
    if(method==null)method=source[Symbol.iterator];
    var result,i=0;
    function put(value){O.defineProperty(result,i++,{value:value,writable:true,enumerable:true,configurable:true});}
    if(method!=null){
      if(typeof method!=='function')throw new TypeError('Invalid iterator');
      result=constructible?new C():[];
      var iteratorSource={};iteratorSource[Symbol.asyncIterator]=source[Symbol.asyncIterator]!=null?
        function(){return method.call(source);}:undefined;
      if(iteratorSource[Symbol.asyncIterator]===undefined)iteratorSource[Symbol.iterator]=function(){return method.call(source);};
      for await(var value of iteratorSource){
        if(i>=9007199254740991)throw new TypeError('Too many entries');
        put(mapping?await mapFn.call(thisArg,value,i):value);
      }
    }else{
      var n=length(source.length);
      result=constructible?new C(n):new A(n);
      for(;i<n;){var value=await source[i];put(mapping?await mapFn.call(thisArg,value,i):value);}
    }
    result.length=i;return result;
  });
  install(RegExp,'escape',function(value){
    if(typeof value!=='string')throw new TypeError('Expected string');
    var out='';
    function hex(n,width){return n.toString(16).padStart(width,'0');}
    for(var i=0;i<value.length;i++){
      var ch=value.charAt(i),n=value.charCodeAt(i);
      if(i===0&&/[A-Za-z0-9]/.test(ch)){out+='\\x'+hex(n,2);continue;}
      if('^$\\.*+?()[]{}|/'.indexOf(ch)>=0){out+='\\'+ch;continue;}
      if(ch==='\n'||ch==='\r'||ch==='\t'||ch==='\f'||ch==='\v'){out+='\\'+({'\n':'n','\r':'r','\t':'t','\f':'f','\v':'v'})[ch];continue;}
      if(ch===' '||",-=<>#&!%:;@~'\"".indexOf(ch)>=0||n===96){out+='\\x'+hex(n,2);continue;}
      if(/\s/.test(ch)){out+='\\u'+hex(n,4);continue;}
      if(n>=0xD800&&n<=0xDBFF&&i+1<value.length&&value.charCodeAt(i+1)>=0xDC00&&value.charCodeAt(i+1)<=0xDFFF){out+=ch+value.charAt(++i);continue;}
      if(n>=0xD800&&n<=0xDFFF){out+='\\u'+hex(n,4);continue;}
      out+=ch;
    }
    return out;
  });
  // Web APIs: delegate to existing native operations, preserving native security checks.
  activeGroup='webapi';
  function getter(target,name,fn) {
    if(!groupEnabled(activeGroup) || name in target)return;
    try {
      O.defineProperty(target,name,{get:fn,configurable:true,enumerable:true});
      applied.push(name);
    } catch (_) {}
  }
  function bodyBytes(ctor) {
    if(!ctor || !ctor.prototype || typeof ctor.prototype.arrayBuffer!=='function')return;
    var read=ctor.prototype.arrayBuffer;
    install(ctor.prototype,'bytes',function(){
      // No new fetch; use the existing body reader and its normal rejection rules.
      var self=this;
      try {return read.call(self).then(function(b){return new Uint8Array(b);});}
      catch(e){return Promise.reject(e);}
    });
  }
  if(typeof Blob!=='undefined')bodyBytes(Blob);
  if(typeof Request!=='undefined')bodyBytes(Request);
  if(typeof Response!=='undefined')bodyBytes(Response);
  if(typeof URLSearchParams!=='undefined' && typeof URLSearchParams.prototype.forEach==='function'){
    var paramsForEach=URLSearchParams.prototype.forEach;
    getter(URLSearchParams.prototype,'size',function(){
      var n=0;paramsForEach.call(this,function(){n++;});return n;
    });
  }
  if(typeof AbortSignal!=='undefined'){
    var abortedDescriptor=O.getOwnPropertyDescriptor(AbortSignal.prototype,'aborted');
    var reasonDescriptor=O.getOwnPropertyDescriptor(AbortSignal.prototype,'reason');
    // Without native abort reasons do not claim exact compatibility.
    if(abortedDescriptor && reasonDescriptor && abortedDescriptor.get && reasonDescriptor.get){
      var readAborted=abortedDescriptor.get,readReason=reasonDescriptor.get;
      if(typeof AbortController!=='undefined'&&typeof AbortController.prototype.abort==='function'){
        install(AbortSignal,'any',function(signals){
          var list=A.from(signals);
          // Validate actual native signals before registering any listeners.
          for(var j=0;j<list.length;j++)readAborted.call(list[j]);
          var controller=new AbortController(),registered=[];
          function cleanup(){for(var j=0;j<registered.length;j++)registered[j].signal.removeEventListener('abort',registered[j].fn);registered=[];}
          for(var j=0;j<list.length;j++){
            if(readAborted.call(list[j])){controller.abort(readReason.call(list[j]));return controller.signal;}
          }
          for(var j=0;j<list.length;j++){
            (function(signal){
              var fn=function(){cleanup();controller.abort(readReason.call(signal));};
              registered.push({signal:signal,fn:fn});signal.addEventListener('abort',fn,{once:true});
            })(list[j]);
          }
          return controller.signal;
        });
        if(typeof DOMException==='function'&&typeof setTimeout==='function'){
          install(AbortSignal,'timeout',function(milliseconds){
            var n=+milliseconds;
            if(!isFinite(n)||n<0||n>9007199254740991)throw new TypeError('Invalid timeout');
            n=M.floor(n);
            var controller=new AbortController(),remaining=n;
            function schedule(){
              var delay=M.min(remaining,2147483647);
              setTimeout(function(){remaining-=delay;if(remaining>0)schedule();else controller.abort(new DOMException('The operation timed out.','TimeoutError'));},delay);
            }
            schedule();return controller.signal;
          });
        }
      }
      install(AbortSignal.prototype,'throwIfAborted',function(){
        if(readAborted.call(this))throw readReason.call(this);
      });
    }
  }
  // Geometry-based fallback for old WebKit. It cannot observe native render
  // skipping, so content-visibility:auto is not claimed to be fully implemented.
  if(typeof Element!=='undefined'&&typeof getComputedStyle==='function'){
    install(Element.prototype,'checkVisibility',function(options){
      if(!(this instanceof Element))throw new TypeError('Expected Element');
      if(!this.isConnected||!this.getClientRects().length)return false;
      var opts=options==null?{}:O(options);
      var visibility=!!(opts.checkVisibilityCSS||opts.visibilityProperty);
      var opacity=!!(opts.checkOpacity||opts.opacityProperty);
      if(visibility&&getComputedStyle(this).visibility!=='visible')return false;
      var node=this;
      while(node){
        var style=getComputedStyle(node);
        if(style.display==='none'||style.contentVisibility==='hidden'||(opacity&&Number(style.opacity)===0))return false;
        node=node.parentElement||(node.getRootNode&&node.getRootNode().host)||null;
      }
      return true;
    });
  }
  activeGroup='css';
  if(groupEnabled('css') && typeof CSS!=='undefined' && CSS){
    install(CSS,'escape',function(value){
      if(arguments.length===0 || typeof value==='symbol')throw new TypeError('Expected CSS identifier');
      var s=String(value),out='',first=s.charCodeAt(0);
      for(var i=0;i<s.length;i++){
        var c=s.charCodeAt(i),digit=c>=48&&c<=57;
        if(c===0){out+='\uFFFD';continue;}
        if(c<=31||c===127||(i===0&&digit)||(i===1&&digit&&first===45)){
          out+='\\'+c.toString(16)+' ';continue;
        }
        if(i===0&&c===45&&s.length===1){out+='\\-';continue;}
        if(c>=128||c===45||c===95||digit||(c>=65&&c<=90)||(c>=97&&c<=122)){
          out+=s.charAt(i);continue;
        }
        out+='\\'+s.charAt(i);
      }
      return out;
    });
    // CSSOM aliases for dynamic styles: do not touch authored rules, selectors,
    // third-party stylesheets or styles on pages that support the standard property.
    if(typeof CSS.supports==='function' && typeof CSSStyleDeclaration!=='undefined' &&
       typeof document!=='undefined' && typeof document.createElement==='function'){
      var sample=document.createElement('span').style;
      var aliases=[
        ['backdropFilter','backdrop-filter','-webkit-backdrop-filter','blur(1px)'],
        ['userSelect','user-select','-webkit-user-select','none'],
        ['appearance','appearance','-webkit-appearance','none'],
        ['maskImage','mask-image','-webkit-mask-image','linear-gradient(black, transparent)'],
        ['maskSize','mask-size','-webkit-mask-size','cover'],
        ['maskRepeat','mask-repeat','-webkit-mask-repeat','no-repeat'],
        ['maskPosition','mask-position','-webkit-mask-position','center']
      ];
      aliases.forEach(function(a){
        var js=a[0],standard=a[1],prefixed=a[2],probe=a[3];
        try{
          if(!sample || js in sample || CSS.supports(standard,probe) || !CSS.supports(prefixed,probe))return;
          O.defineProperty(CSSStyleDeclaration.prototype,js,{
            configurable:true,enumerable:true,
            get:function(){return this.getPropertyValue(prefixed);},
            set:function(value){this.setProperty(prefixed,value==null?'':String(value));}
          });
          applied.push('CSSOM.'+js);
        }catch(_){}
      });
    }
  }
  // Domain profiles: explicitly bounded suffix matching, no account/identity hosts.
  // These are candidate compatibility workarounds, not verified fixes for live sites.
  var profiles=[
    ['Google',['google.com','google.ru','google.nl','google.co.uk','google.de','google.fr','google.jp','google.co.jp']],
    ['GitHub',['github.com']],
    ['ChatGPT',['chatgpt.com','chat.openai.com']],
    ['YouTube',['youtube.com','youtu.be']],
    ['Discord',['discord.com','discordapp.com']],
    ['Reddit',['reddit.com']]
  ];
  function hostMatches(domain){return host===domain||host.slice(-(domain.length+1))==='.'+domain;}
  var profile=null;
  var excludedHost=/^(accounts|account|auth|login|signin|sso|payments|pay|checkout)\./.test(host);
  if(!excludedHost){
    for(var pi=0;pi<profiles.length;pi++){
      if(profiles[pi][1].some(hostMatches)){profile=profiles[pi][0];break;}
    }
  }
  var disabledProfiles=Array.isArray(ZW_CONFIG.disabledProfiles)?ZW_CONFIG.disabledProfiles:[];
  if(groupEnabled('profiles') && profile && disabledProfiles.indexOf(host)<0 && typeof window!=='undefined'){
    // Approximation only: native idle scheduling is not implementable in JS.
    // Install both functions together, only if both are missing.
    if(typeof window.requestIdleCallback!=='function' && typeof window.cancelIdleCallback!=='function' &&
       typeof window.setTimeout==='function' && typeof window.clearTimeout==='function'){
      var now=window.performance&&typeof window.performance.now==='function'?
        function(){return window.performance.now();}:function(){return Date.now();};
      var jobs=new Map(),sequence=0;
      var request=function(callback,options){
        if(typeof callback!=='function')throw new TypeError('Expected callback');
        var timeout=options==null?undefined:options.timeout;
        timeout=timeout===undefined?Infinity:Number(timeout);
        timeout=timeout>=0&&isFinite(timeout)?Math.min(Math.floor(timeout),2147483647):Infinity;
        var started=now(),id;
        do {sequence=(sequence+1)%2147483647;id=sequence;}while(jobs.has(id));
        var timer=window.setTimeout(function(){
          jobs.delete(id);
          var invoked=now(),expired=invoked-started>=timeout;
          callback.call(undefined,{didTimeout:expired,timeRemaining:function(){
            return expired?0:Math.max(0,8-(now()-invoked));
          }});
        },Math.min(16,timeout));
        jobs.set(id,timer);return id;
      };
      var cancel=function(id){
        id=Number(id);if(!jobs.has(id))return;
        window.clearTimeout(jobs.get(id));jobs.delete(id);
      };
      var oldRequest=O.getOwnPropertyDescriptor(window,'requestIdleCallback');
      var oldCancel=O.getOwnPropertyDescriptor(window,'cancelIdleCallback');
      try{
        O.defineProperty(window,'requestIdleCallback',{value:request,writable:true,configurable:true});
        O.defineProperty(window,'cancelIdleCallback',{value:cancel,writable:true,configurable:true});
        applied.push('profile.idleCallbackApproximation');
      }catch(_){
        try{
          if(oldRequest)O.defineProperty(window,'requestIdleCallback',oldRequest);else delete window.requestIdleCallback;
          if(oldCancel)O.defineProperty(window,'cancelIdleCallback',oldCancel);else delete window.cancelIdleCallback;
        }catch(_){}
      }
    }
  }
  // Chat page only: local stream helpers built from native WebKit primitives.
  // Never intercept fetch, auth, cookies, headers, requests, or response contents.
  if(ZW_CONFIG.chatStreams===true&&profile==='ChatGPT'&&groupEnabled('profiles')&&groupEnabled('webapi')&&
     disabledProfiles.indexOf(host)<0&&location.protocol==='https:'&&
     (host==='chatgpt.com'||host==='chat.openai.com')&&typeof window!=='undefined'){
    activeGroup='webapi';
    if(typeof TransformStream==='function'&&typeof TextDecoder==='function'){
      install(window,'TextDecoderStream',function TextDecoderStream(label,options){
        if(!new.target)throw new TypeError('Expected constructor');
        var decoder=new TextDecoder(label,options);
        var stream=new TransformStream({
          transform:function(chunk,controller){
            var value=decoder.decode(chunk,{stream:true});
            if(value)controller.enqueue(value);
          },
          flush:function(controller){var value=decoder.decode();if(value)controller.enqueue(value);}
        });
        O.defineProperties(this,{
          readable:{value:stream.readable},writable:{value:stream.writable},
          encoding:{value:decoder.encoding},fatal:{value:decoder.fatal},ignoreBOM:{value:decoder.ignoreBOM}
        });
      });
    }
    if(typeof TransformStream==='function'&&typeof TextEncoder==='function'){
      install(window,'TextEncoderStream',function TextEncoderStream(){
        if(!new.target)throw new TypeError('Expected constructor');
        var encoder=new TextEncoder(),pending='';
        var stream=new TransformStream({
          transform:function(chunk,controller){
            if(typeof chunk==='symbol')throw new TypeError('Expected text');
            var text=pending+String(chunk);pending='';
            var last=text.charCodeAt(text.length-1);
            if(last>=0xD800&&last<=0xDBFF){pending=text.slice(-1);text=text.slice(0,-1);}
            if(text)controller.enqueue(encoder.encode(text));
          },
          flush:function(controller){if(pending)controller.enqueue(encoder.encode(pending));pending='';}
        });
        O.defineProperties(this,{readable:{value:stream.readable},writable:{value:stream.writable},encoding:{value:'utf-8'}});
      });
    }
    if(typeof ReadableStream==='function'&&typeof ReadableStream.prototype.getReader==='function'&&
       typeof Symbol==='function'&&Symbol.asyncIterator){
      var streamPrototype=ReadableStream.prototype;
      install(streamPrototype,'values',function(options){
        var preventCancel=!!(options&&options.preventCancel);
        var reader=this.getReader(),finished=false,queue=Promise.resolve();
        function release(){if(!finished){finished=true;reader.releaseLock();}}
        function enqueue(operation){
          var next=queue.then(operation);queue=next.then(function(){},function(){});return next;
        }
        var iterator={
          next:function(){return enqueue(function(){
            if(finished)return {value:undefined,done:true};
            return reader.read().then(function(result){if(result.done)release();return result;},function(error){release();throw error;});
          });},
          return:function(value){return enqueue(function(){
            if(finished)return {value:value,done:true};
            if(preventCancel){release();return {value:value,done:true};}
            return reader.cancel(value).then(function(){release();return {value:value,done:true};},function(error){release();throw error;});
          });}
        };
        iterator[Symbol.asyncIterator]=function(){return this;};return iterator;
      });
      if(typeof streamPrototype[Symbol.asyncIterator]!=='function'&&typeof streamPrototype.values==='function'){
        try{O.defineProperty(streamPrototype,Symbol.asyncIterator,{value:streamPrototype.values,configurable:true,writable:true});applied.push('ReadableStream.asyncIterator');}catch(_){}
      }
    }
  }
  // Independent cosmetic option, only for exact Google web search hosts.
  // Never hide, replace, reorder or retarget results, links, ads or controls.
  if(ZW_CONFIG.googleLook!==false&&profile==='Google'&&groupEnabled('profiles')&&groupEnabled('css')&&
     disabledProfiles.indexOf(host)<0&&location.protocol==='https:'&&
     location.pathname==='/search'&&typeof document!=='undefined'&&
     typeof document.createElement==='function'&&
     profiles[0][1].some(function(domain){return host===domain||host==='www.'+domain;})){
    var styleId='zw-google-search-style-v9';
    var selector='#rso .MjjYud, #rso .g, #main .MjjYud, #main .g, #search .MjjYud, #search .g, #main .Gx5Zad, #main .ZINbbc, #main .egMi0';
    var marker='data-zw-google-card',cardSelector='['+marker+'="1"]';
    var titleSelector='h2, h3, [role="heading"]';
    var moduleSelector='#rso > div, #rso > section, #rso > article, #search > div, #search > section, #search > article';
    var openMarker='data-zw-google-open',openSelector='['+openMarker+'="1"]';
    var surfaceMarker='data-zw-google-surface',surfaceSelector='['+surfaceMarker+'="1"]';
    var edgeMarker='data-zw-google-edge',edgeSelector='['+edgeMarker+'="1"]';
    var panelMarker='data-zw-google-panel',panelSelector='['+panelMarker+'="1"]';
    var shellMarker='data-zw-google-shell',shellSelector='['+shellMarker+'="1"]';
    var firstMarker='data-zw-google-first',firstSelector='['+firstMarker+'="1"]';
    function clearGoogleMarkers(marker,selector){
      var list=document.querySelectorAll(selector);
      for(var i=0;i<Math.min(1000,list.length);i++)if(list[i].removeAttribute)list[i].removeAttribute(marker);
    }
    // Only release clipping when an actual popup is open, rather than when a
    // hidden menu exists in the DOM. Ordinary expanded questions remain rounded.
    function updateGooglePopup(card){
      if(!card.querySelectorAll||!card.setAttribute||!card.removeAttribute)return;
      var open=false;
      try{
        var popups=card.querySelectorAll('[aria-haspopup][aria-expanded="true"],[role="menu"],[role="dialog"],[role="listbox"]');
        var bounds=card.getBoundingClientRect&&card.getBoundingClientRect();
        for(var i=0;i<Math.min(50,popups.length);i++){
          var n=popups[i];
          if(!n.getBoundingClientRect||typeof getComputedStyle!=='function')continue;
          if(n.closest&&n.closest('[hidden],[aria-hidden="true"]'))continue;
          var r=n.getBoundingClientRect(),s=getComputedStyle(n);
          if(r.width>0&&r.height>0&&s.display!=='none'&&s.visibility!=='hidden'&&s.opacity!=='0'){
            // An internal list or accordion is not a floating popup. Only
            // release clipping for an expanded popup trigger or an actual
            // floating/overflowing menu, not every visible listbox.
            var trigger=n.matches&&n.matches('[aria-haspopup][aria-expanded="true"]');
            var outside=bounds&&(r.left<bounds.left-2||r.right>bounds.right+2||r.top<bounds.top-2||r.bottom>bounds.bottom+2);
            if(trigger||outside||s.position==='absolute'||s.position==='fixed'){open=true;break;}
          }
        }
      }catch(_){}
      if(open)card.setAttribute(openMarker,'1');else card.removeAttribute(openMarker);
    }
    function refreshGooglePopups(){
      try{
        var cards=document.querySelectorAll(cardSelector);
        for(var i=0;i<Math.min(500,cards.length);i++)updateGooglePopup(cards[i]);
      }catch(_){}
    }
    // Paint exactly one card surface. Native descendants may contain shorter
    // panels (e.g. overview fade controls) and differently colored outer shells.
    // Sample existing opaque colors before adding any custom CSS.
    function unifyGoogleSurface(card){
      if(typeof getComputedStyle!=='function'||!card.getBoundingClientRect||
         !card.querySelectorAll||!card.style||!card.style.setProperty)return;
      var rect=card.getBoundingClientRect();
      if(rect.width<120||rect.height<40)return;
      function opaque(color){return /^rgb\(\s*\d+\s*,\s*\d+\s*,\s*\d+\s*\)$/.test(color||'');}
      // Google uses custom elements as well as ordinary div wrappers.
      var nodes=card.querySelectorAll('*'),surfaces=[],best=null;
      for(var i=0;i<Math.min(nodes.length,600);i++){
        var node=nodes[i],p=node,depth=0;
        while(p&&p!==card&&depth<=14){p=p.parentElement;depth++;}
        if(p!==card||depth>14||!node.getBoundingClientRect||!node.setAttribute)continue;
        if(/^(A|BUTTON|INPUT|TEXTAREA|SELECT|IMG|SVG|VIDEO|CANVAS|IFRAME|PICTURE|LABEL|SPAN|P|H[1-6])$/i.test(node.tagName||''))continue;
        if(node.hasAttribute&&(node.hasAttribute('contenteditable')||node.hasAttribute('tabindex')&&node.getAttribute&&node.getAttribute('tabindex')!=='-1'))continue;
        if(node.closest&&node.closest('button,a,[role="button"],[role="menu"],[role="dialog"],[role="listbox"]'))continue;
        var r=node.getBoundingClientRect(),s=getComputedStyle(node);
        if(r.width<rect.width*.86||r.height<Math.min(48,rect.height*.38)||
           r.left<rect.left-8||r.right>rect.right+8||r.top<rect.top-8||r.bottom>rect.bottom+8||
           s.position==='fixed'||s.position==='absolute'||s.backgroundImage!=='none')continue;
        if(r.height>=rect.height*.85&&r.width>=rect.width*.9)node.setAttribute(edgeMarker,'1');
        if(!opaque(s.backgroundColor))continue;
        var entry={node:node,color:s.backgroundColor,area:r.width*r.height,rect:r,depth:depth};
        surfaces.push(entry);
        // Prefer a broad content surface even if it ends a few pixels above the
        // bottom of the card. Do not select individual answer rows or controls.
        if(r.height>=rect.height*.62&&(!best||entry.area>best.area))best=entry;
      }
      var native=getComputedStyle(card).backgroundColor;
      // If the largest layer is an outer shell, prefer a nearly full-size
      // inner layer with a different color. This removes dark bottom strips.
      if(best){
        var outer=best;
        for(var k=0;k<surfaces.length;k++){
          var inner=surfaces[k];
          if(inner.node!==outer.node&&outer.node.contains&&outer.node.contains(inner.node)&&
             inner.color!==outer.color&&inner.area>=outer.area*.88&&
             inner.rect.width>=outer.rect.width*.94&&inner.rect.height>=outer.rect.height*.86&&
             inner.depth>best.depth)best=inner;
        }
      }
      // A near-full-width content surface can stop at an 8px native spacer.
      // Prefer it to the shell even when a nested custom element has a
      // slightly smaller width or height.
      if(best){
        var base=best;
        for(var k=0;k<surfaces.length;k++){
          var inner=surfaces[k];
          if(inner.color!==base.color&&inner.depth>base.depth&&base.node.contains&&base.node.contains(inner.node)&&
             inner.rect.width>=rect.width*.92&&inner.rect.height>=rect.height*.70&&
             inner.rect.top<=rect.top+16&&inner.rect.bottom>=rect.bottom-24){
            if(best===base||inner.area>best.area)best=inner;
          }
        }
      }
      var color=best?best.color:opaque(native)?native:null;
      // Fallback: use the native opaque color of nearby standard result cards.
      // No translucent second background when a result has no own surface.
      if(!color)return;
      card.style.setProperty('--zw-google-surface',color);
      card.setAttribute(shellMarker,'1');
      for(var k=0;k<surfaces.length;k++){
        var entry=surfaces[k];
        var broad=entry.rect.width>=rect.width*.90&&entry.rect.height>=rect.height*.62;
        // Flatten broad structural layers of either color. This also covers
        // a native background on the last question row or spacer when it
        // spans the card; leave smaller controls and gradient fades intact.
        if(entry.node===(best&&best.node)||entry.color===color||
           (broad&&entry.rect.top<=rect.top+18&&entry.rect.bottom>=rect.bottom-28)||
           (broad&&best&&entry.node.contains&&entry.node.contains(best.node))){
          entry.node.setAttribute(surfaceMarker,'1');
          if(broad)entry.node.setAttribute(panelMarker,'1');
        }
      }
    }
    function markGoogleCards(){
      try{
        if(!document.querySelectorAll)return;
        var candidates=document.querySelectorAll(selector),marked=document.querySelectorAll(cardSelector);
        for(var i=0;i<Math.min(500,marked.length);i++){
          if(marked[i].removeAttribute)marked[i].removeAttribute(marker);
          if(marked[i].style&&marked[i].style.removeProperty)marked[i].style.removeProperty('--zw-google-surface');
        }
        clearGoogleMarkers(surfaceMarker,surfaceSelector);
        clearGoogleMarkers(edgeMarker,edgeSelector);
        clearGoogleMarkers(panelMarker,panelSelector);
        clearGoogleMarkers(shellMarker,shellSelector);
        clearGoogleMarkers(openMarker,openSelector);
        clearGoogleMarkers(firstMarker,firstSelector);
        var selected=[];
        // Preserve DOM order, links, contents and labels.
        for(var j=0;j<Math.min(500,candidates.length);j++){
          var el=candidates[j];
          if(!el||!el.querySelector||!el.setAttribute||!el.querySelector(titleSelector)||(!el.querySelector('a[href]')&&!el.querySelector('button,[role="button"]')))continue;
          if(selected.some(function(p){return p.contains(el);}))continue;
          selected.push(el);
        }
        // Special modules may be direct children of the results root and lack
        // modern result classes. Only select a heading-bearing interactive module
        // that is not already covered by, and does not contain, a selected card.
        var modules=document.querySelectorAll(moduleSelector);
        for(var m=0;m<Math.min(100,modules.length);m++){
          var mod=modules[m];
          if(!mod||!mod.querySelector||!mod.setAttribute||!mod.getBoundingClientRect||
             !mod.querySelector(titleSelector)||!mod.querySelector('button,[role="button"],[aria-expanded]'))continue;
          if(selected.some(function(p){return p===mod||p.contains(mod)||mod.contains(p);}))continue;
          var mr=mod.getBoundingClientRect();
          if(mr.width<120||mr.height<50)continue;
          selected.push(mod);
        }
        // Measure the native layout before applying the outer card CSS.
        selected.forEach(function(el){try{unifyGoogleSurface(el);}catch(_){}});
        selected.forEach(function(el){el.setAttribute(marker,'1');updateGooglePopup(el);});
        // DOM order, not candidate grouping, determines the first visible card.
        var first=selected[0];
        for(var t=1;t<selected.length;t++){
          if(first&&first.compareDocumentPosition&&(first.compareDocumentPosition(selected[t])&2))first=selected[t];
        }
        if(first)first.setAttribute(firstMarker,'1');
      }catch(_){}
    }
    var googleStyle=function(){
      try{
        if(!document.head||!document.getElementById)return;
        if(!document.getElementById(styleId)){
          var style=document.createElement('style');style.id=styleId;
          style.textContent=[
            cardSelector+' {border-radius:14px!important;margin:0 10px 10px!important;width:auto!important;max-width:calc(100% - 20px);padding:0!important;border:0!important;box-shadow:none!important;box-sizing:border-box!important;background-clip:padding-box!important;}',
            cardSelector+firstSelector+' {margin-top:10px!important;}',
            cardSelector+shellSelector+' {background-color:var(--zw-google-surface)!important;background-image:none!important;}',
            cardSelector+' '+panelSelector+' {border-radius:0!important;border-color:transparent!important;box-shadow:none!important;background-clip:padding-box!important;}',
            cardSelector+':not('+openSelector+') {overflow:hidden!important;}',
            cardSelector+':not('+openSelector+') '+panelSelector+' {overflow:visible!important;}',
            cardSelector+openSelector+','+cardSelector+openSelector+' '+panelSelector+' {overflow:visible!important;}',
            cardSelector+' '+surfaceSelector+' {background-color:transparent!important;border-radius:0!important;}',
            cardSelector+openSelector+' '+surfaceSelector+','+cardSelector+openSelector+' '+edgeSelector+' {border-radius:14px!important;}',
            cardSelector+' '+edgeSelector+' {border-color:transparent!important;box-shadow:none!important;border-radius:0!important;background-clip:padding-box!important;}',
            cardSelector+' h3,'+cardSelector+' [role="heading"],#rso a h3,#rso a [role="heading"] {font-size:19px!important;line-height:1.35!important;font-weight:500!important;overflow-wrap:break-word;}',
            cardSelector+' .VwiC3b,'+cardSelector+' .BNeawe,'+cardSelector+' .IsZvec {line-height:1.5!important;overflow-wrap:break-word;}',
            cardSelector+' a:focus-visible,'+cardSelector+' button:focus-visible {outline:2px solid currentColor;outline-offset:-2px;}',
            '@media(min-width:768px){'+cardSelector+'{max-width:780px;margin-left:12px!important;margin-right:12px!important;}}',
            '@media(max-width:480px){'+cardSelector+'{margin:0 8px 10px!important;max-width:calc(100% - 16px);}}'
          ].join('\n');
          document.head.appendChild(style);applied.push('Google.searchAppearance');
        }
        markGoogleCards();
      }catch(_){}
    };
    googleStyle();
    if(document.readyState==='loading'&&typeof document.addEventListener==='function')
      document.addEventListener('DOMContentLoaded',googleStyle,{once:true});
    // Track dynamically loaded results; observe child changes only.
    // Attribute styling itself cannot trigger this observer.
    if(typeof MutationObserver==='function'&&typeof window.setTimeout==='function'){
      var timer=null;
      function watchGoogle(){
        try{
          var root=document.getElementById('main')||document.getElementById('rso')||document.body;
          if(!root)return;
          var observer=new MutationObserver(function(records){
            // Popup state is cheap to refresh on visibility/expansion changes.
            refreshGooglePopups();
            if(records&&records.length&&!records.some(function(record){return record.type==='childList';}))return;
            if(timer!==null)return;
            timer=window.setTimeout(function(){timer=null;googleStyle();},150);
          });
          observer.observe(root,{childList:true,subtree:true,attributes:true,attributeFilter:['aria-expanded','aria-hidden','hidden','class','style']});
          if(document.addEventListener)document.addEventListener('click',function(){refreshGooglePopups();window.setTimeout(refreshGooglePopups,80);},true);
        }catch(_){}
      }
      if(document.readyState==='loading'&&typeof document.addEventListener==='function')
        document.addEventListener('DOMContentLoaded',watchGoogle,{once:true});
      else watchGoogle();
      // Re-read native surface colors after system appearance changes.
      try{var scheme=window.matchMedia&&window.matchMedia('(prefers-color-scheme: dark)');if(scheme&&scheme.addEventListener)scheme.addEventListener('change',googleStyle);}catch(_){}
    }
    // On-demand structural diagnostics only. Fixed selectors, counts and
    // allowlisted tag categories; no text, hrefs, arbitrary attributes or HTML.
    function googleCount(css){
      try{return Math.min(999,document.querySelectorAll(css).length);}catch(_){return 0;}
    }
    function googleStructure(){
      var headings=[];
      try{headings=document.querySelectorAll('h2,h3,[role="heading"]');}catch(_){}
      var tags=['A','DIV','SPAN','SECTION','ARTICLE','LI','MAIN','TD'];
      var parentCounts={},grandCounts={},linked=0;
      function countTag(counts,node){
        if(!node)return;
        var tag=tags.indexOf(node.tagName)>=0?node.tagName:'OTHER';
        counts[tag]=(counts[tag]||0)+1;
      }
      for(var i=0;i<Math.min(200,headings.length);i++){
        var h=headings[i],p=h.parentElement;
        countTag(parentCounts,p);countTag(grandCounts,p&&p.parentElement);
        try{if((h.closest&&h.closest('a'))||(h.querySelector&&h.querySelector('a')))linked++;}catch(_){}
      }
      var kind='other';
      try{
        if(document.contentType==='text/html'||document.contentType==='application/xhtml+xml')kind='html';
        else if(document.contentType==='text/plain')kind='text';
      }catch(_){}
      return {
        installed:!!document.getElementById(styleId),matches:googleCount(cardSelector),candidates:googleCount(selector),
        kind:kind,ready:document.readyState==='complete'?'complete':document.readyState==='interactive'?'interactive':'loading',
        body:!!document.body,styleSheet:!!(document.getElementById(styleId)&&document.getElementById(styleId).sheet),
        rso:googleCount('#rso'),search:googleCount('#search'),main:googleCount('#main'),
        semanticMain:googleCount('main,[role="main"]'),h2:googleCount('h2'),h3:googleCount('h3'),
        roles:googleCount('[role="heading"]'),links:googleCount('a[href]'),
        classic:googleCount('.Gx5Zad,.ZINbbc,.egMi0'),modern:googleCount('.g,.MjjYud'),
        frames:googleCount('iframe'),linked:linked,parents:parentCounts,grandparents:grandCounts
      };
    }
    try{O.defineProperty(window,'__ZWGoogleAppearanceV2',{
      value:googleStructure,enumerable:false,configurable:false,writable:false
    });}catch(_){}
  }
  // Optional GitHub UI bundle is embedded at build time, never fetched by a page.
  if(profile==='GitHub'&&groupEnabled('profiles')&&disabledProfiles.indexOf(host)<0&&
     typeof HTMLElement!=='undefined'&&typeof HTMLElement.prototype.showPopover!=='function'&&
     typeof ZW_GITHUB_UI==='function'){
    try{ZW_GITHUB_UI();if(typeof HTMLElement.prototype.showPopover==='function')applied.push('GitHub.popover');}
    catch(_){}
  }
  completed=true;
  if(ZW_CONFIG.diagnostics && profile && typeof console!=='undefined' && typeof console.info==='function')console.info('[ZrazeWebFix] Profile: '+profile+(!groupEnabled('profiles')||disabledProfiles.indexOf(host)>=0?' (disabled)':''));
  // Opt-in diagnostics. No URLs, error messages, stack traces, DOM text,
  // user input, or network activity is recorded or transmitted.
  if(ZW_CONFIG.diagnostics && typeof window!=='undefined'){
    var counters={script:0,resource:0,rejection:0};
    var reportKey='__ZrazeWebFixLocalReportV1';
    if(!(reportKey in window)){
      
      var profileActive=!!profile && groupEnabled('profiles') && disabledProfiles.indexOf(host)<0;
      var increment=function(key){counters[key]=Math.min(9999,counters[key]+1);};
      try{
        O.defineProperty(window,reportKey,{
          configurable:false,enumerable:false,writable:false,
          value:function(){
            return {version:1,profile:profileActive?profile:null,patches:applied.slice(0,128),
              errors:{script:counters.script,resource:counters.resource,rejection:counters.rejection}};
          }
        });
        if(typeof window.addEventListener==='function'){
          window.addEventListener('error',function(event){
            // Distinguish resource and script failures without retaining event contents.
            increment(event.target===window?'script':'resource');
          },true);
          window.addEventListener('unhandledrejection',function(){increment('rejection');},false);
        }
      }catch(_){}
    }
    if(typeof console!=='undefined'&&typeof console.info==='function')
      console.info('[ZrazeWebFix] Applied '+applied.length+' compatibility helpers.');
  }
})();
