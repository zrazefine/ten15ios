/* ZrazeWebFix: local, feature-detected compatibility helpers.
 * No network requests, credentials, cookies, or native bridge. */
(function () {
  'use strict';
  if (location.protocol !== 'https:' && location.protocol !== 'http:') return;
  var host = location.hostname.toLowerCase();
  if (!ZW_CONFIG.enabled || ZW_CONFIG.blocked.indexOf(host) >= 0) return;
  var applied = [];
  var O = Object, A = Array, M = Math;
  function install(target, name, fn) {
    if (typeof target[name] === 'function') return;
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
      var key=callback(value,i++);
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
  // Non-sensitive local diagnostics, no messages or data sent to the host app.
  if(ZW_CONFIG.diagnostics) console.info('[ZrazeWebFix] Applied '+applied.length+' compatibility helpers.');
})();
