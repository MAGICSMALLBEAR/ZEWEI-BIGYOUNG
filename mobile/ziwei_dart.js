// 由 tools/build_engine_js.py 自動產生（dart compile js -O2），請勿手改；來源雜湊 sha256:622b72d9b7b6f0f19062d8a7398b471ae5be7a752a53c2cbaefa63194e3fdc8f（flutter_app/lib/ziwei.dart＋tool/engine_js/entry.dart）
(function dartProgram(){function copyProperties(a,b){var t=Object.keys(a)
for(var s=0;s<t.length;s++){var r=t[s]
b[r]=a[r]}}function mixinPropertiesHard(a,b){var t=Object.keys(a)
for(var s=0;s<t.length;s++){var r=t[s]
if(!b.hasOwnProperty(r)){b[r]=a[r]}}}function mixinPropertiesEasy(a,b){Object.assign(b,a)}var z=function(){var t=function(){}
t.prototype={p:{}}
var s=new t()
if(!(Object.getPrototypeOf(s)&&Object.getPrototypeOf(s).p===t.prototype.p))return false
try{if(typeof navigator!="undefined"&&typeof navigator.userAgent=="string"&&navigator.userAgent.indexOf("Chrome/")>=0)return true
if(typeof version=="function"&&version.length==0){var r=version()
if(/^\d+\.\d+\.\d+\.\d+$/.test(r))return true}}catch(q){}return false}()
function inherit(a,b){a.prototype.constructor=a
a.prototype["$i"+a.name]=a
if(b!=null){if(z){Object.setPrototypeOf(a.prototype,b.prototype)
return}var t=Object.create(b.prototype)
copyProperties(a.prototype,t)
a.prototype=t}}function inheritMany(a,b){for(var t=0;t<b.length;t++){inherit(b[t],a)}}function mixinEasy(a,b){mixinPropertiesEasy(b.prototype,a.prototype)
a.prototype.constructor=a}function mixinHard(a,b){mixinPropertiesHard(b.prototype,a.prototype)
a.prototype.constructor=a}function lazy(a,b,c,d){var t=a
a[b]=t
a[c]=function(){if(a[b]===t){a[b]=d()}a[c]=function(){return this[b]}
return a[b]}}function lazyFinal(a,b,c,d){var t=a
a[b]=t
a[c]=function(){if(a[b]===t){var s=d()
if(a[b]!==t){A.fS(b)}a[b]=s}var r=a[b]
a[c]=function(){return r}
return r}}function makeConstList(a,b){if(b!=null)A.l(a,b)
a.$flags=7
return a}function convertToFastObject(a){function t(){}t.prototype=a
new t()
return a}function convertAllToFastObject(a){for(var t=0;t<a.length;++t){convertToFastObject(a[t])}}var y=0
function instanceTearOffGetter(a,b){var t=null
return a?function(c){if(t===null)t=A.cC(b)
return new t(c,this)}:function(){if(t===null)t=A.cC(b)
return new t(this,null)}}function staticTearOffGetter(a){var t=null
return function(){if(t===null)t=A.cC(a).prototype
return t}}var x=0
function tearOffParameters(a,b,c,d,e,f,g,h,i,j){if(typeof h=="number"){h+=x}return{co:a,iS:b,iI:c,rC:d,dV:e,cs:f,fs:g,fT:h,aI:i||0,nDA:j}}function installStaticTearOff(a,b,c,d,e,f,g,h){var t=tearOffParameters(a,true,false,c,d,e,f,g,h,false)
var s=staticTearOffGetter(t)
a[b]=s}function installInstanceTearOff(a,b,c,d,e,f,g,h,i,j){c=!!c
var t=tearOffParameters(a,false,c,d,e,f,g,h,i,!!j)
var s=instanceTearOffGetter(c,t)
a[b]=s}function setOrUpdateInterceptorsByTag(a){var t=v.interceptorsByTag
if(!t){v.interceptorsByTag=a
return}copyProperties(a,t)}function setOrUpdateLeafTags(a){var t=v.leafTags
if(!t){v.leafTags=a
return}copyProperties(a,t)}function updateTypes(a){var t=v.types
var s=t.length
t.push.apply(t,a)
return s}function updateHolder(a,b){copyProperties(b,a)
return a}var hunkHelpers=function(){var t=function(a,b,c,d,e){return function(f,g,h,i){return installInstanceTearOff(f,g,a,b,c,d,[h],i,e,false)}},s=function(a,b,c,d){return function(e,f,g,h){return installStaticTearOff(e,f,a,b,c,[g],h,d)}}
return{inherit:inherit,inheritMany:inheritMany,mixin:mixinEasy,mixinHard:mixinHard,installStaticTearOff:installStaticTearOff,installInstanceTearOff:installInstanceTearOff,_instance_0u:t(0,0,null,["$0"],0),_instance_1u:t(0,1,null,["$1"],0),_instance_2u:t(0,2,null,["$2"],0),_instance_0i:t(1,0,null,["$0"],0),_instance_1i:t(1,1,null,["$1"],0),_instance_2i:t(1,2,null,["$2"],0),_static_0:s(0,null,["$0"],0),_static_1:s(1,null,["$1"],0),_static_2:s(2,null,["$2"],0),makeConstList:makeConstList,lazy:lazy,lazyFinal:lazyFinal,updateHolder:updateHolder,convertToFastObject:convertToFastObject,updateTypes:updateTypes,setOrUpdateInterceptorsByTag:setOrUpdateInterceptorsByTag,setOrUpdateLeafTags:setOrUpdateLeafTags}}()
function initializeDeferredHunk(a){x=v.types.length
a(hunkHelpers,v,w,$)}var J={
e8(a,b){if(a>4294967295)throw A.f(A.bu(a,0,4294967295,"length",null))
return J.ea(new Array(a),b)},
e9(a,b){return A.l(new Array(a),b.h("m<0>"))},
cU(a,b){if(a<0)throw A.f(A.Y("Length must be a non-negative integer: "+a))
return A.l(new Array(a),b.h("m<0>"))},
ea(a,b){var t=A.l(a,b.h("m<0>"))
t.$flags=1
return t},
cV(a,b){var t=u.U
return J.dU(t.a(a),t.a(b))},
cW(a){if(a<256)switch(a){case 9:case 10:case 11:case 12:case 13:case 32:case 133:case 160:return!0
default:return!1}switch(a){case 5760:case 8192:case 8193:case 8194:case 8195:case 8196:case 8197:case 8198:case 8199:case 8200:case 8201:case 8202:case 8232:case 8233:case 8239:case 8287:case 12288:case 65279:return!0
default:return!1}},
eb(a,b){var t,s
for(t=a.length;b<t;){s=a.charCodeAt(b)
if(s!==32&&s!==13&&!J.cW(s))break;++b}return b},
ec(a,b){var t,s,r
for(t=a.length;b>0;b=s){s=b-1
if(!(s<t))return A.e(a,s)
r=a.charCodeAt(s)
if(r!==32&&r!==13&&!J.cW(r))break}return b},
X(a){if(typeof a=="number"){if(Math.floor(a)==a)return J.aF.prototype
return J.bm.prototype}if(typeof a=="string")return J.ac.prototype
if(a==null)return J.aG.prototype
if(typeof a=="boolean")return J.bk.prototype
if(Array.isArray(a))return J.m.prototype
if(typeof a=="function")return J.aH.prototype
if(typeof a=="object"){if(a instanceof A.j){return a}else{return J.ap.prototype}}if(!(a instanceof A.j))return J.a3.prototype
return a},
dA(a){if(a==null)return a
if(Array.isArray(a))return J.m.prototype
if(!(a instanceof A.j))return J.a3.prototype
return a},
dB(a){if(typeof a=="string")return J.ac.prototype
if(a==null)return a
if(Array.isArray(a))return J.m.prototype
if(!(a instanceof A.j))return J.a3.prototype
return a},
fE(a){if(typeof a=="number")return J.an.prototype
if(typeof a=="string")return J.ac.prototype
if(a==null)return a
if(!(a instanceof A.j))return J.a3.prototype
return a},
Q(a,b){if(a==null)return b==null
if(typeof a!="object")return b!=null&&a===b
return J.X(a).F(a,b)},
bH(a,b){if(typeof b==="number")if(Array.isArray(a)||typeof a=="string")if(b>>>0===b&&b<a.length)return a[b]
return J.dB(a).k(a,b)},
dU(a,b){return J.fE(a).M(a,b)},
dV(a,b){return J.dA(a).G(a,b)},
a(a){return J.X(a).gt(a)},
cI(a){return J.dA(a).gC(a)},
cJ(a){return J.dB(a).gm(a)},
dW(a){return J.X(a).gJ(a)},
dX(a,b){return J.X(a).ag(a,b)},
b8(a){return J.X(a).j(a)},
bi:function bi(){},
bk:function bk(){},
aG:function aG(){},
ap:function ap(){},
a1:function a1(){},
bU:function bU(){},
a3:function a3(){},
aH:function aH(){},
m:function m(a){this.$ti=a},
bj:function bj(){},
bM:function bM(a){this.$ti=a},
a7:function a7(a,b,c){var _=this
_.a=a
_.b=b
_.c=0
_.d=null
_.$ti=c},
an:function an(){},
aF:function aF(){},
bm:function bm(){},
ac:function ac(){}},A={cp:function cp(){},
et(a){var t,s=a.a
if(!B.e.ao(s,"_"))return s
t=B.e.N(s,"@")
if(t===-1)return s
return B.e.K(s,0,t)},
e0(a,b,c){if(u.O.b(a))return new A.aV(a,b.h("@<0>").D(c).h("aV<1,2>"))
return new A.a8(a,b.h("@<0>").D(c).h("a8<1,2>"))},
b(a,b){a=a+b&536870911
a=a+((a&524287)<<10)&536870911
return a^a>>>6},
A(a){a=a+((a&67108863)<<3)&536870911
a^=a>>>11
return a+((a&16383)<<15)&536870911},
cD(a){var t,s
for(t=$.G.length,s=0;s<t;++s)if(a===$.G[s])return!0
return!1},
aw:function aw(){},
aD:function aD(a,b){this.a=a
this.$ti=b},
a8:function a8(a,b){this.a=a
this.$ti=b},
aV:function aV(a,b){this.a=a
this.$ti=b},
a9:function a9(a,b){this.a=a
this.$ti=b},
bI:function bI(a,b){this.a=a
this.b=b},
bp:function bp(a){this.a=a},
c_:function c_(){},
u:function u(){},
M:function M(){},
aK:function aK(a,b,c){var _=this
_.a=a
_.b=b
_.c=0
_.d=null
_.$ti=c},
ad:function ad(a,b,c){this.a=a
this.b=b
this.$ti=c},
T:function T(a){this.a=a},
dH(a){var t=A.dG(a)
if(t!=null)return t
return"minified:"+a},
o(a){var t
if(typeof a=="string")return a
if(typeof a=="number"){if(a!==0)return""+a}else if(!0===a)return"true"
else if(!1===a)return"false"
else if(a==null)return"null"
t=J.b8(a)
return t},
aO(a){var t,s=$.d2
if(s==null)s=$.d2=Symbol("identityHashCode")
t=a[s]
if(t==null){t=Math.random()*0x3fffffff|0
a[s]=t}return t},
bt(a){var t,s,r,q
if(a instanceof A.j)return A.F(A.bG(a),null)
t=J.X(a)
if(t===B.E||t===B.F||u.E.b(a)){s=B.D(a)
if(s!=="Object"&&s!=="")return s
r=a.constructor
if(typeof r=="function"){q=r.name
if(typeof q=="string"&&q!=="Object"&&q!=="")return q}}return A.F(A.bG(a),null)},
d3(a){var t,s,r
if(a==null||typeof a=="number"||A.cA(a))return J.b8(a)
if(typeof a=="string")return JSON.stringify(a)
if(a instanceof A.Z)return a.j(0)
if(a instanceof A.a4)return a.ad(!0)
t=$.dT()
for(s=0;s<1;++s){r=t[s].aR(a)
if(r!=null)return r}return"Instance of '"+A.bt(a)+"'"},
x(a){var t
if(a<=65535)return String.fromCharCode(a)
if(a<=1114111){t=a-65536
return String.fromCharCode((B.a.ab(t,10)|55296)>>>0,t&1023|56320)}throw A.f(A.bu(a,0,1114111,null,null))},
en(a,b,c,d,e,f,g,h,i){var t,s,r,q=b-1
if(0<=a&&a<100){a+=400
q-=4800}t=B.a.i(h,1000)
s=Date.UTC(a,q,c,d,e,f,g+B.a.L(h-t,1000))
r=!0
if(!isNaN(s))if(!(s<-864e13))if(!(s>864e13))r=s===864e13&&t!==0
if(r)return null
return s},
at(a){if(a.date===void 0)a.date=new Date(a.a)
return a.date},
bY(a){var t=A.at(a).getUTCFullYear()+0
return t},
bX(a){var t=A.at(a).getUTCMonth()+1
return t},
bW(a){var t=A.at(a).getUTCDate()+0
return t},
ej(a){var t=A.at(a).getUTCHours()+0
return t},
el(a){var t=A.at(a).getUTCMinutes()+0
return t},
em(a){var t=A.at(a).getUTCSeconds()+0
return t},
ek(a){var t=A.at(a).getUTCMilliseconds()+0
return t},
a2(a,b,c){var t,s,r={}
r.a=0
t=[]
s=[]
r.a=b.length
B.c.ae(t,b)
r.b=""
if(c!=null&&c.a!==0)c.A(0,new A.bV(r,s,t))
return J.dX(a,new A.bl(B.bJ,0,t,s,0))},
ei(a,b,c){var t,s,r=c==null||c.a===0
if(r){t=b.length
if(t===0){if(!!a.$0)return a.$0()}else if(t===1){if(!!a.$1)return a.$1(b[0])}else if(t===2){if(!!a.$2)return a.$2(b[0],b[1])}else if(t===3){if(!!a.$3)return a.$3(b[0],b[1],b[2])}else if(t===4){if(!!a.$4)return a.$4(b[0],b[1],b[2],b[3])}else if(t===5)if(!!a.$5)return a.$5(b[0],b[1],b[2],b[3],b[4])
s=a[""+"$"+t]
if(s!=null)return s.apply(a,b)}return A.eh(a,b,c)},
eh(a,b,c){var t,s,r,q,p,o,n,m,l,k,j,i,h,g=b.length,f=a.$R
if(g<f)return A.a2(a,b,c)
t=a.$D
s=t==null
r=!s?t():null
q=J.X(a)
p=q.$C
if(typeof p=="string")p=q[p]
if(s){if(c!=null&&c.a!==0)return A.a2(a,b,c)
if(g===f)return p.apply(a,b)
return A.a2(a,b,c)}if(Array.isArray(r)){if(c!=null&&c.a!==0)return A.a2(a,b,c)
o=f+r.length
if(g>o)return A.a2(a,b,null)
if(g<o){n=r.slice(g-f)
m=A.aL(b,u.z)
B.c.ae(m,n)}else m=b
return p.apply(a,m)}else{if(g>f)return A.a2(a,b,c)
m=A.aL(b,u.z)
l=Object.keys(r)
if(c==null)for(s=l.length,k=0;k<l.length;l.length===s||(0,A.aB)(l),++k){j=r[A.B(l[k])]
if(B.l===j)return A.a2(a,m,c)
B.c.p(m,j)}else{for(s=l.length,i=0,k=0;k<l.length;l.length===s||(0,A.aB)(l),++k){h=A.B(l[k])
if(c.H(h)){++i
B.c.p(m,c.k(0,h))}else{j=r[h]
if(B.l===j)return A.a2(a,m,c)
B.c.p(m,j)}}if(i!==c.a)return A.a2(a,m,c)}return p.apply(a,m)}},
e(a,b){if(a==null)J.cJ(a)
throw A.f(A.dy(a,b))},
dy(a,b){var t,s="index"
if(!A.dr(b))return new A.R(!0,b,s,null)
t=J.cJ(a)
if(b<0||b>=t)return A.cR(b,t,a,s)
return new A.aP(null,null,!0,b,s,"Value not in range")},
f(a){return A.y(a,new Error())},
y(a,b){var t
if(a==null)a=new A.aT()
b.dartException=a
t=A.fU
if("defineProperty" in Object){Object.defineProperty(b,"message",{get:t})
b.name=""}else b.toString=t
return b},
fU(){return J.b8(this.dartException)},
aC(a,b){throw A.y(a,b==null?new Error():b)},
cm(a,b,c){var t
if(b==null)b=0
if(c==null)c=0
t=Error()
A.aC(A.eZ(a,b,c),t)},
eZ(a,b,c){var t,s,r,q,p,o,n,m,l
if(typeof b=="string")t=b
else{s="[]=;add;removeWhere;retainWhere;removeRange;setRange;setInt8;setInt16;setInt32;setUint8;setUint16;setUint32;setFloat32;setFloat64".split(";")
r=s.length
q=b
if(q>r){c=q/r|0
q%=r}t=s[q]}p=typeof c=="string"?c:"modify;remove from;add to".split(";")[c]
o=u.j.b(a)?"list":"ByteData"
n=a.$flags|0
m="a "
if((n&4)!==0)l="constant "
else if((n&2)!==0){l="unmodifiable "
m="an "}else l=(n&1)!==0?"fixed-length ":""
return new A.aU("'"+t+"': Cannot "+p+" "+m+l+o)},
aB(a){throw A.f(A.a_(a))},
V(a){var t,s,r,q,p,o
a=A.fP(a.replace(String({}),"$receiver$"))
t=a.match(/\\\$[a-zA-Z]+\\\$/g)
if(t==null)t=A.l([],u.s)
s=t.indexOf("\\$arguments\\$")
r=t.indexOf("\\$argumentsExpr\\$")
q=t.indexOf("\\$expr\\$")
p=t.indexOf("\\$method\\$")
o=t.indexOf("\\$receiver\\$")
return new A.c0(a.replace(new RegExp("\\\\\\$arguments\\\\\\$","g"),"((?:x|[^x])*)").replace(new RegExp("\\\\\\$argumentsExpr\\\\\\$","g"),"((?:x|[^x])*)").replace(new RegExp("\\\\\\$expr\\\\\\$","g"),"((?:x|[^x])*)").replace(new RegExp("\\\\\\$method\\\\\\$","g"),"((?:x|[^x])*)").replace(new RegExp("\\\\\\$receiver\\\\\\$","g"),"((?:x|[^x])*)"),s,r,q,p,o)},
c1(a){return function($expr$){var $argumentsExpr$="$arguments$"
try{$expr$.$method$($argumentsExpr$)}catch(t){return t.message}}(a)},
d8(a){return function($expr$){try{$expr$.$method$}catch(t){return t.message}}(a)},
cq(a,b){var t=b==null,s=t?null:b.method
return new A.bn(a,s,t?null:b.receiver)},
cG(a){if(a==null)return new A.bT(a)
if(typeof a!=="object")return a
if("dartException" in a)return A.ak(a,a.dartException)
return A.fr(a)},
ak(a,b){if(u.V.b(b))if(b.$thrownJsError==null)b.$thrownJsError=a
return b},
fr(a){var t,s,r,q,p,o,n,m,l,k,j,i,h
if(!("message" in a))return a
t=a.message
if("number" in a&&typeof a.number=="number"){s=a.number
r=s&65535
if((B.a.ab(s,16)&8191)===10)switch(r){case 438:return A.ak(a,A.cq(A.o(t)+" (Error "+r+")",null))
case 445:case 5007:A.o(t)
return A.ak(a,new A.aN())}}if(a instanceof TypeError){q=$.dJ()
p=$.dK()
o=$.dL()
n=$.dM()
m=$.dP()
l=$.dQ()
k=$.dO()
$.dN()
j=$.dS()
i=$.dR()
h=q.E(t)
if(h!=null)return A.ak(a,A.cq(A.B(t),h))
else{h=p.E(t)
if(h!=null){h.method="call"
return A.ak(a,A.cq(A.B(t),h))}else if(o.E(t)!=null||n.E(t)!=null||m.E(t)!=null||l.E(t)!=null||k.E(t)!=null||n.E(t)!=null||j.E(t)!=null||i.E(t)!=null){A.B(t)
return A.ak(a,new A.aN())}}return A.ak(a,new A.bz(typeof t=="string"?t:""))}if(a instanceof RangeError){if(typeof t=="string"&&t.indexOf("call stack")!==-1)return new A.aS()
t=function(b){try{return String(b)}catch(g){}return null}(a)
return A.ak(a,new A.R(!1,null,null,typeof t=="string"?t.replace(/^RangeError:\s*/,""):t))}if(typeof InternalError=="function"&&a instanceof InternalError)if(typeof t=="string"&&t==="too much recursion")return new A.aS()
return a},
cE(a){if(a==null)return J.a(a)
if(typeof a=="object")return A.aO(a)
return J.a(a)},
fu(a){if(typeof a=="number")return B.d.gt(a)
if(a instanceof A.bF)return A.aO(a)
if(a instanceof A.a4)return a.gt(a)
if(a instanceof A.T)return a.gt(0)
return A.cE(a)},
dz(a,b){var t,s,r,q=a.length
for(t=0;t<q;t=r){s=t+1
r=s+1
b.l(0,a[t],a[s])}return b},
f7(a,b,c,d,e,f){u.Z.a(a)
switch(A.W(b)){case 0:return a.$0()
case 1:return a.$1(c)
case 2:return a.$2(c,d)
case 3:return a.$3(c,d,e)
case 4:return a.$4(c,d,e,f)}throw A.f(new A.c3("Unsupported number of arguments for wrapped closure"))},
fv(a,b){var t=a.$identity
if(!!t)return t
t=A.fw(a,b)
a.$identity=t
return t},
fw(a,b){var t
switch(b){case 0:t=a.$0
break
case 1:t=a.$1
break
case 2:t=a.$2
break
case 3:t=a.$3
break
case 4:t=a.$4
break
default:t=null}if(t!=null)return t.bind(a)
return function(c,d,e){return function(f,g,h,i){return e(c,d,f,g,h,i)}}(a,b,A.f7)},
e5(a1){var t,s,r,q,p,o,n,m,l,k,j=a1.co,i=a1.iS,h=a1.iI,g=a1.nDA,f=a1.aI,e=a1.fs,d=a1.cs,c=e[0],b=d[0],a=j[c],a0=a1.fT
a0.toString
t=i?Object.create(new A.bx().constructor.prototype):Object.create(new A.al(null,null).constructor.prototype)
t.$initialize=t.constructor
s=i?function static_tear_off(){this.$initialize()}:function tear_off(a2,a3){this.$initialize(a2,a3)}
t.constructor=s
s.prototype=t
t.$_name=c
t.$_target=a
r=!i
if(r)q=A.cO(c,a,h,g)
else{t.$static_name=c
q=a}t.$S=A.e1(a0,i,h)
t[b]=q
for(p=q,o=1;o<e.length;++o){n=e[o]
if(typeof n=="string"){m=j[n]
l=n
n=m}else l=""
k=d[o]
if(k!=null){if(r)n=A.cO(l,n,h,g)
t[k]=n}if(o===f)p=n}t.$C=p
t.$R=a1.rC
t.$D=a1.dV
return s},
e1(a,b,c){if(typeof a=="number")return a
if(typeof a=="string"){if(b)throw A.f("Cannot compute signature for static tearoff.")
return function(d,e){return function(){return e(this,d)}}(a,A.dZ)}throw A.f("Error in functionType of tearoff")},
e2(a,b,c,d){var t=A.cN
switch(b?-1:a){case 0:return function(e,f){return function(){return f(this)[e]()}}(c,t)
case 1:return function(e,f){return function(g){return f(this)[e](g)}}(c,t)
case 2:return function(e,f){return function(g,h){return f(this)[e](g,h)}}(c,t)
case 3:return function(e,f){return function(g,h,i){return f(this)[e](g,h,i)}}(c,t)
case 4:return function(e,f){return function(g,h,i,j){return f(this)[e](g,h,i,j)}}(c,t)
case 5:return function(e,f){return function(g,h,i,j,k){return f(this)[e](g,h,i,j,k)}}(c,t)
default:return function(e,f){return function(){return e.apply(f(this),arguments)}}(d,t)}},
cO(a,b,c,d){if(c)return A.e4(a,b,d)
return A.e2(b.length,d,a,b)},
e3(a,b,c,d){var t=A.cN,s=A.e_
switch(b?-1:a){case 0:throw A.f(new A.bv("Intercepted function with no arguments."))
case 1:return function(e,f,g){return function(){return f(this)[e](g(this))}}(c,s,t)
case 2:return function(e,f,g){return function(h){return f(this)[e](g(this),h)}}(c,s,t)
case 3:return function(e,f,g){return function(h,i){return f(this)[e](g(this),h,i)}}(c,s,t)
case 4:return function(e,f,g){return function(h,i,j){return f(this)[e](g(this),h,i,j)}}(c,s,t)
case 5:return function(e,f,g){return function(h,i,j,k){return f(this)[e](g(this),h,i,j,k)}}(c,s,t)
case 6:return function(e,f,g){return function(h,i,j,k,l){return f(this)[e](g(this),h,i,j,k,l)}}(c,s,t)
default:return function(e,f,g){return function(){var r=[g(this)]
Array.prototype.push.apply(r,arguments)
return e.apply(f(this),r)}}(d,s,t)}},
e4(a,b,c){var t,s
if($.cL==null)$.cL=A.cK("interceptor")
if($.cM==null)$.cM=A.cK("receiver")
t=b.length
s=A.e3(t,c,a,b)
return s},
cC(a){return A.e5(a)},
dZ(a,b){return A.b4(v.typeUniverse,A.bG(a.a),b)},
cN(a){return a.a},
e_(a){return a.b},
cK(a){var t,s,r,q=new A.al("receiver","interceptor"),p=Object.getOwnPropertyNames(q)
p.$flags=1
t=p
for(p=t.length,s=0;s<p;++s){r=t[s]
if(q[r]===a)return r}throw A.f(A.Y("Field name "+a+" not found."))},
dC(a){return v.getIsolateTag(a)},
fy(a,b){var t=b.length,s=v.rttc[""+t+";"+a]
if(s==null)return null
if(t===0)return s
if(t===s.length)return s.apply(null,b)
return s(b)},
fP(a){if(/[[\]{}()*+?.\\^$|]/.test(a))return a.replace(/[[\]{}()*+?.\\^$|]/g,"\\$&")
return a},
c:function c(a,b,c){this.a=a
this.b=b
this.c=c},
aE:function aE(a,b){this.a=a
this.$ti=b},
am:function am(){},
k:function k(a,b,c){this.a=a
this.b=b
this.$ti=c},
aW:function aW(a,b){this.a=a
this.$ti=b},
aX:function aX(a,b,c){var _=this
_.a=a
_.b=b
_.c=0
_.d=null
_.$ti=c},
C:function C(a,b){this.a=a
this.$ti=b},
bl:function bl(a,b,c,d,e){var _=this
_.a=a
_.c=b
_.d=c
_.e=d
_.f=e},
bV:function bV(a,b,c){this.a=a
this.b=b
this.c=c},
aQ:function aQ(){},
c0:function c0(a,b,c,d,e,f){var _=this
_.a=a
_.b=b
_.c=c
_.d=d
_.e=e
_.f=f},
aN:function aN(){},
bn:function bn(a,b,c){this.a=a
this.b=b
this.c=c},
bz:function bz(a){this.a=a},
bT:function bT(a){this.a=a},
Z:function Z(){},
bb:function bb(){},
bc:function bc(){},
by:function by(){},
bx:function bx(){},
al:function al(a,b){this.a=a
this.b=b},
bv:function bv(a){this.a=a},
c8:function c8(){},
K:function K(a){var _=this
_.a=0
_.f=_.e=_.d=_.c=_.b=null
_.r=0
_.$ti=a},
bQ:function bQ(a,b){this.a=a
this.b=b
this.c=null},
L:function L(a,b){this.a=a
this.$ti=b},
S:function S(a,b,c,d){var _=this
_.a=a
_.b=b
_.c=c
_.d=null
_.$ti=d},
aI:function aI(a){var _=this
_.a=0
_.f=_.e=_.d=_.c=_.b=null
_.r=0
_.$ti=a},
a4:function a4(){},
ax:function ax(){},
cu(a,b){var t=b.c
return t==null?b.c=A.b2(a,"cQ",[b.x]):t},
d4(a){var t=a.w
if(t===6||t===7)return A.d4(a.x)
return t===11||t===12},
eq(a){return a.as},
a6(a){return A.c9(v.typeUniverse,a,!1)},
ah(a0,a1,a2,a3){var t,s,r,q,p,o,n,m,l,k,j,i,h,g,f,e,d,c,b,a=a1.w
switch(a){case 5:case 1:case 2:case 3:case 4:return a1
case 6:t=a1.x
s=A.ah(a0,t,a2,a3)
if(s===t)return a1
return A.df(a0,s,!0)
case 7:t=a1.x
s=A.ah(a0,t,a2,a3)
if(s===t)return a1
return A.de(a0,s,!0)
case 8:r=a1.y
q=A.az(a0,r,a2,a3)
if(q===r)return a1
return A.b2(a0,a1.x,q)
case 9:p=a1.x
o=A.ah(a0,p,a2,a3)
n=a1.y
m=A.az(a0,n,a2,a3)
if(o===p&&m===n)return a1
return A.cw(a0,o,m)
case 10:l=a1.x
k=a1.y
j=A.az(a0,k,a2,a3)
if(j===k)return a1
return A.dg(a0,l,j)
case 11:i=a1.x
h=A.ah(a0,i,a2,a3)
g=a1.y
f=A.fo(a0,g,a2,a3)
if(h===i&&f===g)return a1
return A.dd(a0,h,f)
case 12:e=a1.y
a3+=e.length
d=A.az(a0,e,a2,a3)
p=a1.x
o=A.ah(a0,p,a2,a3)
if(d===e&&o===p)return a1
return A.cx(a0,o,d,!0)
case 13:c=a1.x
if(c<a3)return a1
b=a2[c-a3]
if(b==null)return a1
return b
default:throw A.f(A.ba("Attempted to substitute unexpected RTI kind "+a))}},
az(a,b,c,d){var t,s,r,q,p=b.length,o=A.ca(p)
for(t=!1,s=0;s<p;++s){r=b[s]
q=A.ah(a,r,c,d)
if(q!==r)t=!0
o[s]=q}return t?o:b},
fp(a,b,c,d){var t,s,r,q,p,o,n=b.length,m=A.ca(n)
for(t=!1,s=0;s<n;s+=3){r=b[s]
q=b[s+1]
p=b[s+2]
o=A.ah(a,p,c,d)
if(o!==p)t=!0
m.splice(s,3,r,q,o)}return t?m:b},
fo(a,b,c,d){var t,s=b.a,r=A.az(a,s,c,d),q=b.b,p=A.az(a,q,c,d),o=b.c,n=A.fp(a,o,c,d)
if(r===s&&p===q&&n===o)return b
t=new A.bB()
t.a=r
t.b=p
t.c=n
return t},
l(a,b){a[v.arrayRti]=b
return a},
dx(a){var t=a.$S
if(t!=null){if(typeof t=="number")return A.fG(t)
return a.$S()}return null},
fI(a,b){var t
if(A.d4(b))if(a instanceof A.Z){t=A.dx(a)
if(t!=null)return t}return A.bG(a)},
bG(a){if(a instanceof A.j)return A.q(a)
if(Array.isArray(a))return A.O(a)
return A.cz(J.X(a))},
O(a){var t=a[v.arrayRti],s=u.b
if(t==null)return s
if(t.constructor!==s.constructor)return s
return t},
q(a){var t=a.$ti
return t!=null?t:A.cz(a)},
cz(a){var t=a.constructor,s=t.$ccache
if(s!=null)return s
return A.f5(a,t)},
f5(a,b){var t=a instanceof A.Z?Object.getPrototypeOf(Object.getPrototypeOf(a)).constructor:b,s=A.eL(v.typeUniverse,t.name)
b.$ccache=s
return s},
fG(a){var t,s=v.types,r=s[a]
if(typeof r=="string"){t=A.c9(v.typeUniverse,r,!1)
s[a]=t
return t}return r},
fF(a){return A.ai(A.q(a))},
cB(a){var t
if(a instanceof A.a4)return A.fD(a.$r,a.a8())
t=a instanceof A.Z?A.dx(a):null
if(t!=null)return t
if(u.R.b(a))return J.dW(a).a
if(Array.isArray(a))return A.O(a)
return A.bG(a)},
ai(a){var t=a.r
return t==null?a.r=new A.bF(a):t},
fD(a,b){var t,s,r=b,q=r.length
if(q===0)return u.F
if(0>=q)return A.e(r,0)
t=A.b4(v.typeUniverse,A.cB(r[0]),"@<0>")
for(s=1;s<q;++s){if(!(s<r.length))return A.e(r,s)
t=A.di(v.typeUniverse,t,A.cB(r[s]))}return A.b4(v.typeUniverse,t,a)},
fV(a){return A.ai(A.c9(v.typeUniverse,a,!1))},
f4(a){var t=this
t.b=A.fn(t)
return t.b(a)},
fn(a){var t,s,r,q,p
if(a===u.K)return A.fd
if(A.aj(a))return A.fh
t=a.w
if(t===6)return A.f2
if(t===1)return A.dt
if(t===7)return A.f8
s=A.fm(a)
if(s!=null)return s
if(t===8){r=a.x
if(a.y.every(A.aj)){a.f="$i"+r
if(r==="v")return A.fb
if(a===u.m)return A.fa
return A.fg}}else if(t===10){q=A.fy(a.x,a.y)
p=q==null?A.dt:q
return p==null?A.dm(p):p}return A.f0},
fm(a){if(a.w===8){if(a===u.S)return A.dr
if(a===u.i||a===u.H)return A.fc
if(a===u.N)return A.ff
if(a===u.y)return A.cA}return null},
f3(a){var t=this,s=A.f_
if(A.aj(t))s=A.eU
else if(t===u.K)s=A.dm
else if(A.aA(t)){s=A.f1
if(t===u.a3)s=A.eQ
else if(t===u.aD)s=A.eT
else if(t===u.u)s=A.eO
else if(t===u.ae)s=A.cy
else if(t===u.I)s=A.eP
else if(t===u.aQ)s=A.eS}else if(t===u.S)s=A.W
else if(t===u.N)s=A.B
else if(t===u.y)s=A.eN
else if(t===u.H)s=A.b6
else if(t===u.i)s=A.dl
else if(t===u.m)s=A.eR
t.a=s
return t.a(a)},
f0(a){var t=this
if(a==null)return A.aA(t)
return A.fJ(v.typeUniverse,A.fI(a,t),t)},
f2(a){if(a==null)return!0
return this.x.b(a)},
fg(a){var t,s=this
if(a==null)return A.aA(s)
t=s.f
if(a instanceof A.j)return!!a[t]
return!!J.X(a)[t]},
fb(a){var t,s=this
if(a==null)return A.aA(s)
if(typeof a!="object")return!1
if(Array.isArray(a))return!0
t=s.f
if(a instanceof A.j)return!!a[t]
return!!J.X(a)[t]},
fa(a){var t=this
if(a==null)return!1
if(typeof a=="object"){if(a instanceof A.j)return!!a[t.f]
return!0}if(typeof a=="function")return!0
return!1},
ds(a){if(typeof a=="object"){if(a instanceof A.j)return u.m.b(a)
return!0}if(typeof a=="function")return!0
return!1},
f_(a){var t=this
if(a==null){if(A.aA(t))return a}else if(t.b(a))return a
throw A.y(A.dn(a,t),new Error())},
f1(a){var t=this
if(a==null||t.b(a))return a
throw A.y(A.dn(a,t),new Error())},
dn(a,b){return new A.b0("TypeError: "+A.d9(a,A.F(b,null)))},
d9(a,b){return A.aa(a)+": type '"+A.F(A.cB(a),null)+"' is not a subtype of type '"+b+"'"},
I(a,b){return new A.b0("TypeError: "+A.d9(a,b))},
f8(a){var t=this
return t.x.b(a)||A.cu(v.typeUniverse,t).b(a)},
fd(a){return a!=null},
dm(a){if(a!=null)return a
throw A.y(A.I(a,"Object"),new Error())},
fh(a){return!0},
eU(a){return a},
dt(a){return!1},
cA(a){return!0===a||!1===a},
eN(a){if(!0===a)return!0
if(!1===a)return!1
throw A.y(A.I(a,"bool"),new Error())},
eO(a){if(!0===a)return!0
if(!1===a)return!1
if(a==null)return a
throw A.y(A.I(a,"bool?"),new Error())},
dl(a){if(typeof a=="number")return a
throw A.y(A.I(a,"double"),new Error())},
eP(a){if(typeof a=="number")return a
if(a==null)return a
throw A.y(A.I(a,"double?"),new Error())},
dr(a){return typeof a=="number"&&Math.floor(a)===a},
W(a){if(typeof a=="number"&&Math.floor(a)===a)return a
throw A.y(A.I(a,"int"),new Error())},
eQ(a){if(typeof a=="number"&&Math.floor(a)===a)return a
if(a==null)return a
throw A.y(A.I(a,"int?"),new Error())},
fc(a){return typeof a=="number"},
b6(a){if(typeof a=="number")return a
throw A.y(A.I(a,"num"),new Error())},
cy(a){if(typeof a=="number")return a
if(a==null)return a
throw A.y(A.I(a,"num?"),new Error())},
ff(a){return typeof a=="string"},
B(a){if(typeof a=="string")return a
throw A.y(A.I(a,"String"),new Error())},
eT(a){if(typeof a=="string")return a
if(a==null)return a
throw A.y(A.I(a,"String?"),new Error())},
eR(a){if(A.ds(a))return a
throw A.y(A.I(a,"JSObject"),new Error())},
eS(a){if(a==null)return a
if(A.ds(a))return a
throw A.y(A.I(a,"JSObject?"),new Error())},
du(a,b){var t,s,r
for(t="",s="",r=0;r<a.length;++r,s=", ")t+=s+A.F(a[r],b)
return t},
fl(a,b){var t,s,r,q,p,o,n=a.x,m=a.y
if(""===n)return"("+A.du(m,b)+")"
t=m.length
s=n.split(",")
r=s.length-t
for(q="(",p="",o=0;o<t;++o,p=", "){q+=p
if(r===0)q+="{"
q+=A.F(m[o],b)
if(r>=0)q+=" "+s[r];++r}return q+"})"},
dp(a2,a3,a4){var t,s,r,q,p,o,n,m,l,k,j,i,h,g,f,e,d,c,b,a,a0=", ",a1=null
if(a4!=null){t=a4.length
if(a3==null)a3=A.l([],u.s)
else a1=a3.length
s=a3.length
for(r=t;r>0;--r)B.c.p(a3,"T"+(s+r))
for(q=u.X,p="<",o="",r=0;r<t;++r,o=a0){n=a3.length
m=n-1-r
if(!(m>=0))return A.e(a3,m)
p=p+o+a3[m]
l=a4[r]
k=l.w
if(!(k===2||k===3||k===4||k===5||l===q))p+=" extends "+A.F(l,a3)}p+=">"}else p=""
q=a2.x
j=a2.y
i=j.a
h=i.length
g=j.b
f=g.length
e=j.c
d=e.length
c=A.F(q,a3)
for(b="",a="",r=0;r<h;++r,a=a0)b+=a+A.F(i[r],a3)
if(f>0){b+=a+"["
for(a="",r=0;r<f;++r,a=a0)b+=a+A.F(g[r],a3)
b+="]"}if(d>0){b+=a+"{"
for(a="",r=0;r<d;r+=3,a=a0){b+=a
if(e[r+1])b+="required "
b+=A.F(e[r+2],a3)+" "+e[r]}b+="}"}if(a1!=null){a3.toString
a3.length=a1}return p+"("+b+") => "+c},
F(a,b){var t,s,r,q,p,o,n,m=a.w
if(m===5)return"erased"
if(m===2)return"dynamic"
if(m===3)return"void"
if(m===1)return"Never"
if(m===4)return"any"
if(m===6){t=a.x
s=A.F(t,b)
r=t.w
return(r===11||r===12?"("+s+")":s)+"?"}if(m===7)return"FutureOr<"+A.F(a.x,b)+">"
if(m===8){q=A.fq(a.x)
p=a.y
return p.length>0?q+("<"+A.du(p,b)+">"):q}if(m===10)return A.fl(a,b)
if(m===11)return A.dp(a,b,null)
if(m===12)return A.dp(a.x,b,a.y)
if(m===13){o=a.x
n=b.length
o=n-1-o
if(!(o>=0&&o<n))return A.e(b,o)
return b[o]}return"?"},
fq(a){var t=A.dG(a)
if(t!=null)return t
return"minified:"+a},
eM(a,b){var t=a.tR[b]
while(typeof t=="string")t=a.tR[t]
return t},
eL(a,b){var t,s,r,q,p,o=a.eT,n=o[b]
if(n==null)return A.c9(a,b,!1)
else if(typeof n=="number"){t=n
s=A.b3(a,5,"#")
r=A.ca(t)
for(q=0;q<t;++q)r[q]=s
p=A.b2(a,b,r)
o[b]=p
return p}else return n},
eK(a,b){return A.dj(a.tR,b)},
eJ(a,b){return A.dj(a.eT,b)},
c9(a,b,c){var t,s=a.eC,r=s.get(b)
if(r!=null)return r
t=A.dh(a,null,b,!1)
s.set(b,t)
return t},
b4(a,b,c){var t,s,r=b.z
if(r==null)r=b.z=new Map()
t=r.get(c)
if(t!=null)return t
s=A.dh(a,b,c,!0)
r.set(c,s)
return s},
di(a,b,c){var t,s,r,q=b.Q
if(q==null)q=b.Q=new Map()
t=c.as
s=q.get(t)
if(s!=null)return s
r=A.cw(a,b,c.w===9?c.y:[c])
q.set(t,r)
return r},
dh(a,b,c,d){return A.eC(A.ew(a,b,c,d))},
a5(a,b){b.a=A.f3
b.b=A.f4
return b},
b3(a,b,c){var t,s,r=a.eC.get(c)
if(r!=null)return r
t=new A.N(null,null)
t.w=b
t.as=c
s=A.a5(a,t)
a.eC.set(c,s)
return s},
df(a,b,c){var t,s=b.as+"?",r=a.eC.get(s)
if(r!=null)return r
t=A.eH(a,b,s,c)
a.eC.set(s,t)
return t},
eH(a,b,c,d){var t,s,r
if(d){t=b.w
s=!0
if(!A.aj(b))if(!(b===u.P||b===u.T))if(t!==6)s=t===7&&A.aA(b.x)
if(s)return b
else if(t===1)return u.P}r=new A.N(null,null)
r.w=6
r.x=b
r.as=c
return A.a5(a,r)},
de(a,b,c){var t,s=b.as+"/",r=a.eC.get(s)
if(r!=null)return r
t=A.eF(a,b,s,c)
a.eC.set(s,t)
return t},
eF(a,b,c,d){var t,s
if(d){t=b.w
if(A.aj(b)||b===u.K)return b
else if(t===1)return A.b2(a,"cQ",[b])
else if(b===u.P||b===u.T)return u.bc}s=new A.N(null,null)
s.w=7
s.x=b
s.as=c
return A.a5(a,s)},
eI(a,b){var t,s,r=""+b+"^",q=a.eC.get(r)
if(q!=null)return q
t=new A.N(null,null)
t.w=13
t.x=b
t.as=r
s=A.a5(a,t)
a.eC.set(r,s)
return s},
b1(a){var t,s,r,q=a.length
for(t="",s="",r=0;r<q;++r,s=",")t+=s+a[r].as
return t},
eE(a){var t,s,r,q,p,o=a.length
for(t="",s="",r=0;r<o;r+=3,s=","){q=a[r]
p=a[r+1]?"!":":"
t+=s+q+p+a[r+2].as}return t},
b2(a,b,c){var t,s,r,q=b
if(c.length>0)q+="<"+A.b1(c)+">"
t=a.eC.get(q)
if(t!=null)return t
s=new A.N(null,null)
s.w=8
s.x=b
s.y=c
if(c.length>0)s.c=c[0]
s.as=q
r=A.a5(a,s)
a.eC.set(q,r)
return r},
cw(a,b,c){var t,s,r,q,p,o
if(b.w===9){t=b.x
s=b.y.concat(c)}else{s=c
t=b}r=t.as+(";<"+A.b1(s)+">")
q=a.eC.get(r)
if(q!=null)return q
p=new A.N(null,null)
p.w=9
p.x=t
p.y=s
p.as=r
o=A.a5(a,p)
a.eC.set(r,o)
return o},
dg(a,b,c){var t,s,r="+"+(b+"("+A.b1(c)+")"),q=a.eC.get(r)
if(q!=null)return q
t=new A.N(null,null)
t.w=10
t.x=b
t.y=c
t.as=r
s=A.a5(a,t)
a.eC.set(r,s)
return s},
dd(a,b,c){var t,s,r,q,p,o=b.as,n=c.a,m=n.length,l=c.b,k=l.length,j=c.c,i=j.length,h="("+A.b1(n)
if(k>0){t=m>0?",":""
h+=t+"["+A.b1(l)+"]"}if(i>0){t=m>0?",":""
h+=t+"{"+A.eE(j)+"}"}s=o+(h+")")
r=a.eC.get(s)
if(r!=null)return r
q=new A.N(null,null)
q.w=11
q.x=b
q.y=c
q.as=s
p=A.a5(a,q)
a.eC.set(s,p)
return p},
cx(a,b,c,d){var t,s=b.as+("<"+A.b1(c)+">"),r=a.eC.get(s)
if(r!=null)return r
t=A.eG(a,b,c,s,d)
a.eC.set(s,t)
return t},
eG(a,b,c,d,e){var t,s,r,q,p,o,n,m
if(e){t=c.length
s=A.ca(t)
for(r=0,q=0;q<t;++q){p=c[q]
if(p.w===1){s[q]=p;++r}}if(r>0){o=A.ah(a,b,s,0)
n=A.az(a,c,s,0)
return A.cx(a,o,n,c!==n)}}m=new A.N(null,null)
m.w=12
m.x=b
m.y=c
m.as=d
return A.a5(a,m)},
ew(a,b,c,d){return{u:a,e:b,r:c,s:[],p:0,n:d}},
eC(a){var t,s,r,q,p,o,n,m=a.r,l=a.s
for(t=m.length,s=0;s<t;){r=m.charCodeAt(s)
if(r>=48&&r<=57)s=A.ey(s+1,r,m,l)
else if((((r|32)>>>0)-97&65535)<26||r===95||r===36||r===124)s=A.db(a,s,m,l,!1)
else if(r===46)s=A.db(a,s,m,l,!0)
else{++s
switch(r){case 44:break
case 58:l.push(!1)
break
case 33:l.push(!0)
break
case 59:l.push(A.ag(a.u,a.e,l.pop()))
break
case 94:l.push(A.eI(a.u,l.pop()))
break
case 35:l.push(A.b3(a.u,5,"#"))
break
case 64:l.push(A.b3(a.u,2,"@"))
break
case 126:l.push(A.b3(a.u,3,"~"))
break
case 60:l.push(a.p)
a.p=l.length
break
case 62:A.eA(a,l)
break
case 38:A.ez(a,l)
break
case 63:q=a.u
l.push(A.df(q,A.ag(q,a.e,l.pop()),a.n))
break
case 47:q=a.u
l.push(A.de(q,A.ag(q,a.e,l.pop()),a.n))
break
case 40:l.push(-3)
l.push(a.p)
a.p=l.length
break
case 41:A.ex(a,l)
break
case 91:l.push(a.p)
a.p=l.length
break
case 93:p=l.splice(a.p)
A.dc(a.u,a.e,p)
a.p=l.pop()
l.push(p)
l.push(-1)
break
case 123:l.push(a.p)
a.p=l.length
break
case 125:p=l.splice(a.p)
A.eD(a.u,a.e,p)
a.p=l.pop()
l.push(p)
l.push(-2)
break
case 43:o=m.indexOf("(",s)
l.push(m.substring(s,o))
l.push(-4)
l.push(a.p)
a.p=l.length
s=o+1
break
default:throw"Bad character "+r}}}n=l.pop()
return A.ag(a.u,a.e,n)},
ey(a,b,c,d){var t,s,r=b-48
for(t=c.length;a<t;++a){s=c.charCodeAt(a)
if(!(s>=48&&s<=57))break
r=r*10+(s-48)}d.push(r)
return a},
db(a,b,c,d,e){var t,s,r,q,p,o,n=b+1
for(t=c.length;n<t;++n){s=c.charCodeAt(n)
if(s===46){if(e)break
e=!0}else{if(!((((s|32)>>>0)-97&65535)<26||s===95||s===36||s===124))r=s>=48&&s<=57
else r=!0
if(!r)break}}q=c.substring(b,n)
if(e){t=a.u
p=a.e
if(p.w===9)p=p.x
o=A.eM(t,p.x)[q]
if(o==null)A.aC('No "'+q+'" in "'+A.eq(p)+'"')
d.push(A.b4(t,p,o))}else d.push(q)
return n},
eA(a,b){var t,s=a.u,r=A.da(a,b),q=b.pop()
if(typeof q=="string")b.push(A.b2(s,q,r))
else{t=A.ag(s,a.e,q)
switch(t.w){case 11:b.push(A.cx(s,t,r,a.n))
break
default:b.push(A.cw(s,t,r))
break}}},
ex(a,b){var t,s,r,q=a.u,p=b.pop(),o=null,n=null
if(typeof p=="number")switch(p){case-1:o=b.pop()
break
case-2:n=b.pop()
break
default:b.push(p)
break}else b.push(p)
t=A.da(a,b)
p=b.pop()
switch(p){case-3:p=b.pop()
if(o==null)o=q.sEA
if(n==null)n=q.sEA
s=A.ag(q,a.e,p)
r=new A.bB()
r.a=t
r.b=o
r.c=n
b.push(A.dd(q,s,r))
return
case-4:b.push(A.dg(q,b.pop(),t))
return
default:throw A.f(A.ba("Unexpected state under `()`: "+A.o(p)))}},
ez(a,b){var t=b.pop()
if(0===t){b.push(A.b3(a.u,1,"0&"))
return}if(1===t){b.push(A.b3(a.u,4,"1&"))
return}throw A.f(A.ba("Unexpected extended operation "+A.o(t)))},
da(a,b){var t=b.splice(a.p)
A.dc(a.u,a.e,t)
a.p=b.pop()
return t},
ag(a,b,c){if(typeof c=="string")return A.b2(a,c,a.sEA)
else if(typeof c=="number"){b.toString
return A.eB(a,b,c)}else return c},
dc(a,b,c){var t,s=c.length
for(t=0;t<s;++t)c[t]=A.ag(a,b,c[t])},
eD(a,b,c){var t,s=c.length
for(t=2;t<s;t+=3)c[t]=A.ag(a,b,c[t])},
eB(a,b,c){var t,s,r=b.w
if(r===9){if(c===0)return b.x
t=b.y
s=t.length
if(c<=s)return t[c-1]
c-=s
b=b.x
r=b.w}else if(c===0)return b
if(r!==8)throw A.f(A.ba("Indexed base must be an interface type"))
t=b.y
if(c<=t.length)return t[c-1]
throw A.f(A.ba("Bad index "+c+" for "+b.j(0)))},
fJ(a,b,c){var t,s=b.d
if(s==null)s=b.d=new Map()
t=s.get(c)
if(t==null){t=A.t(a,b,null,c,null)
s.set(c,t)}return t},
t(a,b,c,d,e){var t,s,r,q,p,o,n,m,l,k,j
if(b===d)return!0
if(A.aj(d))return!0
t=b.w
if(t===4)return!0
if(A.aj(b))return!1
if(b.w===1)return!0
s=t===13
if(s)if(A.t(a,c[b.x],c,d,e))return!0
r=d.w
q=u.P
if(b===q||b===u.T){if(r===7)return A.t(a,b,c,d.x,e)
return d===q||d===u.T||r===6}if(d===u.K){if(t===7)return A.t(a,b.x,c,d,e)
return t!==6}if(t===7){if(!A.t(a,b.x,c,d,e))return!1
return A.t(a,A.cu(a,b),c,d,e)}if(t===6)return A.t(a,q,c,d,e)&&A.t(a,b.x,c,d,e)
if(r===7){if(A.t(a,b,c,d.x,e))return!0
return A.t(a,b,c,A.cu(a,d),e)}if(r===6)return A.t(a,b,c,q,e)||A.t(a,b,c,d.x,e)
if(s)return!1
q=t!==11
if((!q||t===12)&&d===u.Z)return!0
p=t===10
if(p&&d===u.L)return!0
if(r===12){if(b===u.g)return!0
if(t!==12)return!1
o=b.y
n=d.y
m=o.length
if(m!==n.length)return!1
c=c==null?o:o.concat(c)
e=e==null?n:n.concat(e)
for(l=0;l<m;++l){k=o[l]
j=n[l]
if(!A.t(a,k,c,j,e)||!A.t(a,j,e,k,c))return!1}return A.dq(a,b.x,c,d.x,e)}if(r===11){if(b===u.g)return!0
if(q)return!1
return A.dq(a,b,c,d,e)}if(t===8){if(r!==8)return!1
return A.f9(a,b,c,d,e)}if(p&&r===10)return A.fe(a,b,c,d,e)
return!1},
dq(a2,a3,a4,a5,a6){var t,s,r,q,p,o,n,m,l,k,j,i,h,g,f,e,d,c,b,a,a0,a1
if(!A.t(a2,a3.x,a4,a5.x,a6))return!1
t=a3.y
s=a5.y
r=t.a
q=s.a
p=r.length
o=q.length
if(p>o)return!1
n=o-p
m=t.b
l=s.b
k=m.length
j=l.length
if(p+k<o+j)return!1
for(i=0;i<p;++i){h=r[i]
if(!A.t(a2,q[i],a6,h,a4))return!1}for(i=0;i<n;++i){h=m[i]
if(!A.t(a2,q[p+i],a6,h,a4))return!1}for(i=0;i<j;++i){h=m[n+i]
if(!A.t(a2,l[i],a6,h,a4))return!1}g=t.c
f=s.c
e=g.length
d=f.length
for(c=0,b=0;b<d;b+=3){a=f[b]
for(;;){if(c>=e)return!1
a0=g[c]
c+=3
if(a<a0)return!1
a1=g[c-2]
if(a0<a){if(a1)return!1
continue}h=f[b+1]
if(a1&&!h)return!1
h=g[c-1]
if(!A.t(a2,f[b+2],a6,h,a4))return!1
break}}while(c<e){if(g[c+1])return!1
c+=3}return!0},
f9(a,b,c,d,e){var t,s,r,q,p,o=b.x,n=d.x
while(o!==n){t=a.tR[o]
if(t==null)return!1
if(typeof t=="string"){o=t
continue}s=t[n]
if(s==null)return!1
r=s.length
q=r>0?new Array(r):v.typeUniverse.sEA
for(p=0;p<r;++p)q[p]=A.b4(a,b,s[p])
return A.dk(a,q,null,c,d.y,e)}return A.dk(a,b.y,null,c,d.y,e)},
dk(a,b,c,d,e,f){var t,s=b.length
for(t=0;t<s;++t)if(!A.t(a,b[t],d,e[t],f))return!1
return!0},
fe(a,b,c,d,e){var t,s=b.y,r=d.y,q=s.length
if(q!==r.length)return!1
if(b.x!==d.x)return!1
for(t=0;t<q;++t)if(!A.t(a,s[t],c,r[t],e))return!1
return!0},
aA(a){var t=a.w,s=!0
if(!(a===u.P||a===u.T))if(!A.aj(a))if(t!==6)s=t===7&&A.aA(a.x)
return s},
aj(a){var t=a.w
return t===2||t===3||t===4||t===5||a===u.X},
dj(a,b){var t,s,r=Object.keys(b),q=r.length
for(t=0;t<q;++t){s=r[t]
a[s]=b[s]}},
ca(a){return a>0?new Array(a):v.typeUniverse.sEA},
N:function N(a,b){var _=this
_.a=a
_.b=b
_.r=_.f=_.d=_.c=null
_.w=0
_.as=_.Q=_.z=_.y=_.x=null},
bB:function bB(){this.c=this.b=this.a=null},
bF:function bF(a){this.a=a},
bA:function bA(){},
b0:function b0(a){this.a=a},
E(a,b,c){return b.h("@<0>").D(c).h("cr<1,2>").a(A.dz(a,new A.K(b.h("@<0>").D(c).h("K<1,2>"))))},
aq(a,b){return new A.K(a.h("@<0>").D(b).h("K<1,2>"))},
ed(a){return new A.aY(a.h("aY<0>"))},
cv(){var t=Object.create(null)
t["<non-identifier-key>"]=t
delete t["<non-identifier-key>"]
return t},
ee(a,b){var t,s,r=A.ed(b)
for(t=a.length,s=0;s<a.length;a.length===t||(0,A.aB)(a),++s)r.p(0,b.a(a[s]))
return r},
cs(a){var t,s
if(A.cD(a))return"{...}"
t=new A.ae("")
try{s={}
B.c.p($.G,a)
t.a+="{"
s.a=!0
a.A(0,new A.bR(s,t))
t.a+="}"}finally{if(0>=$.G.length)return A.e($.G,-1)
$.G.pop()}s=t.a
return s.charCodeAt(0)==0?s:s},
aY:function aY(a){var _=this
_.a=0
_.f=_.e=_.d=_.c=_.b=null
_.r=0
_.$ti=a},
bE:function bE(a){this.a=a
this.b=null},
aZ:function aZ(a,b,c){var _=this
_.a=a
_.b=b
_.d=_.c=null
_.$ti=c},
r:function r(){},
bR:function bR(a,b){this.a=a
this.b=b},
b5:function b5(){},
ar:function ar(){},
af:function af(a,b){this.a=a
this.$ti=b},
au:function au(){},
b_:function b_(){},
ay:function ay(){},
fk(a,b){var t,s,r,q=null
try{q=JSON.parse(a)}catch(s){t=A.cG(s)
r=String(t)
throw A.f(new A.bL(r))}r=A.cb(q)
return r},
cb(a){var t
if(a==null)return null
if(typeof a!="object")return a
if(!Array.isArray(a))return new A.bC(a,Object.create(null))
for(t=0;t<a.length;++t)a[t]=A.cb(a[t])
return a},
cX(a,b,c){return new A.aJ(a,b)},
eY(a){return a.ai()},
eu(a,b){return new A.c4(a,[],A.fx())},
ev(a,b,c){var t,s=new A.ae(""),r=A.eu(s,b)
r.V(a)
t=s.a
return t.charCodeAt(0)==0?t:t},
bC:function bC(a,b){this.a=a
this.b=b
this.c=null},
bD:function bD(a){this.a=a},
bd:function bd(){},
bf:function bf(){},
aJ:function aJ(a,b){this.a=a
this.b=b},
bo:function bo(a,b){this.a=a
this.b=b},
bN:function bN(){},
bP:function bP(a){this.b=a},
bO:function bO(a){this.a=a},
c5:function c5(){},
c6:function c6(a,b){this.a=a
this.b=b},
c4:function c4(a,b,c){this.c=a
this.a=b
this.b=c},
cY(a,b,c){var t,s=J.e8(a,c)
if(a!==0&&b!=null)for(t=0;t<a;++t)s[t]=b
return s},
cZ(a,b,c){var t,s,r=A.l([],c.h("m<0>"))
for(t=a.length,s=0;s<a.length;a.length===t||(0,A.aB)(a),++s)B.c.p(r,c.a(a[s]))
r.$flags=1
return r},
aL(a,b){var t,s
if(Array.isArray(a))return A.l(a.slice(0),b.h("m<0>"))
t=A.l([],b.h("m<0>"))
for(s=J.cI(a);s.q();)B.c.p(t,s.gu())
return t},
ef(a,b,c){var t,s=J.e9(a,c)
for(t=0;t<a;++t)B.c.l(s,t,b.$1(t))
return s},
eg(a,b){var t=A.cZ(a,!1,b)
t.$flags=3
return t},
d7(a,b,c){var t=J.cI(b)
if(!t.q())return a
if(c.length===0){do a+=A.o(t.gu())
while(t.q())}else{a+=A.o(t.gu())
while(t.q())a=a+c+A.o(t.gu())}return a},
d0(a,b){return new A.bs(a,b.gaN(),b.gaP(),b.gaO())},
co(a,b,c,d,e){var t=A.en(a,b,c,d,e,0,0,0,!0)
return new A.a0(t==null?new A.bK(a,b,c,d,e,0,0,0).$0():t,0,!0)},
e6(a){var t=Math.abs(a),s=a<0?"-":""
if(t>=1000)return""+a
if(t>=100)return s+"0"+t
if(t>=10)return s+"00"+t
return s+"000"+t},
cP(a){if(a>=100)return""+a
if(a>=10)return"0"+a
return"00"+a},
bg(a){if(a>=10)return""+a
return"0"+a},
aa(a){if(typeof a=="number"||A.cA(a)||a==null)return J.b8(a)
if(typeof a=="string")return JSON.stringify(a)
return A.d3(a)},
ba(a){return new A.b9(a)},
Y(a){return new A.R(!1,null,null,a)},
dY(a,b,c){return new A.R(!0,a,b,c)},
bu(a,b,c,d,e){return new A.aP(b,c,!0,a,d,"Invalid value")},
ep(a,b,c){if(0>a||a>c)throw A.f(A.bu(a,0,c,"start",null))
if(b!=null){if(a>b||b>c)throw A.f(A.bu(b,a,c,"end",null))
return b}return c},
eo(a,b){return a},
cR(a,b,c,d){return new A.bh(b,!0,a,d,"Index out of range")},
c2(a){return new A.aU(a)},
d6(a){return new A.bw(a)},
a_(a){return new A.be(a)},
e7(a,b,c){var t,s
if(A.cD(a)){if(b==="("&&c===")")return"(...)"
return b+"..."+c}t=A.l([],u.s)
B.c.p($.G,a)
try{A.fi(a,t)}finally{if(0>=$.G.length)return A.e($.G,-1)
$.G.pop()}s=A.d7(b,u.c.a(t),", ")+c
return s.charCodeAt(0)==0?s:s},
cT(a,b,c){var t,s
if(A.cD(a))return b+"..."+c
t=new A.ae(b)
B.c.p($.G,a)
try{s=t
s.a=A.d7(s.a,a,", ")}finally{if(0>=$.G.length)return A.e($.G,-1)
$.G.pop()}t.a+=c
s=t.a
return s.charCodeAt(0)==0?s:s},
fi(a,b){var t,s,r,q,p,o,n,m=a.gC(a),l=0,k=0
for(;;){if(!(l<80||k<3))break
if(!m.q())return
t=A.o(m.gu())
B.c.p(b,t)
l+=t.length+2;++k}if(!m.q()){if(k<=5)return
if(0>=b.length)return A.e(b,-1)
s=b.pop()
if(0>=b.length)return A.e(b,-1)
r=b.pop()}else{q=m.gu();++k
if(!m.q()){if(k<=4){B.c.p(b,A.o(q))
return}s=A.o(q)
if(0>=b.length)return A.e(b,-1)
r=b.pop()
l+=s.length+2}else{p=m.gu();++k
for(;m.q();q=p,p=o){o=m.gu();++k
if(k>100){for(;;){if(!(l>75&&k>3))break
if(0>=b.length)return A.e(b,-1)
l-=b.pop().length+2;--k}B.c.p(b,"...")
return}}r=A.o(q)
s=A.o(p)
l+=s.length+r.length+4}}if(k>b.length+2){l+=5
n="..."}else n=null
for(;;){if(!(l>80&&b.length>3))break
if(0>=b.length)return A.e(b,-1)
l-=b.pop().length+2
if(n==null){l+=5
n="..."}}if(n!=null)B.c.p(b,n)
B.c.p(b,r)
B.c.p(b,s)},
d_(a,b,c,d,e){return new A.a9(a,b.h("@<0>").D(c).D(d).D(e).h("a9<1,2,3,4>"))},
ct(a,b,c,d,e,f,g,h,i,j,k,l,m,n,o,p,q,r){var t
if(B.b===c){t=J.a(a)
b=J.a(b)
return A.A(A.b(A.b($.z(),t),b))}if(B.b===d){t=J.a(a)
b=J.a(b)
c=J.a(c)
return A.A(A.b(A.b(A.b($.z(),t),b),c))}if(B.b===e){t=J.a(a)
b=J.a(b)
c=J.a(c)
d=J.a(d)
return A.A(A.b(A.b(A.b(A.b($.z(),t),b),c),d))}if(B.b===f){t=J.a(a)
b=J.a(b)
c=J.a(c)
d=J.a(d)
e=J.a(e)
return A.A(A.b(A.b(A.b(A.b(A.b($.z(),t),b),c),d),e))}if(B.b===g){t=J.a(a)
b=J.a(b)
c=J.a(c)
d=J.a(d)
e=J.a(e)
f=J.a(f)
return A.A(A.b(A.b(A.b(A.b(A.b(A.b($.z(),t),b),c),d),e),f))}if(B.b===h){t=J.a(a)
b=J.a(b)
c=J.a(c)
d=J.a(d)
e=J.a(e)
f=J.a(f)
g=J.a(g)
return A.A(A.b(A.b(A.b(A.b(A.b(A.b(A.b($.z(),t),b),c),d),e),f),g))}if(B.b===i){t=J.a(a)
b=J.a(b)
c=J.a(c)
d=J.a(d)
e=J.a(e)
f=J.a(f)
g=J.a(g)
h=J.a(h)
return A.A(A.b(A.b(A.b(A.b(A.b(A.b(A.b(A.b($.z(),t),b),c),d),e),f),g),h))}if(B.b===j){t=J.a(a)
b=J.a(b)
c=J.a(c)
d=J.a(d)
e=J.a(e)
f=J.a(f)
g=J.a(g)
h=J.a(h)
i=J.a(i)
return A.A(A.b(A.b(A.b(A.b(A.b(A.b(A.b(A.b(A.b($.z(),t),b),c),d),e),f),g),h),i))}if(B.b===k){t=J.a(a)
b=J.a(b)
c=J.a(c)
d=J.a(d)
e=J.a(e)
f=J.a(f)
g=J.a(g)
h=J.a(h)
i=J.a(i)
j=J.a(j)
return A.A(A.b(A.b(A.b(A.b(A.b(A.b(A.b(A.b(A.b(A.b($.z(),t),b),c),d),e),f),g),h),i),j))}if(B.b===l){t=J.a(a)
b=J.a(b)
c=J.a(c)
d=J.a(d)
e=J.a(e)
f=J.a(f)
g=J.a(g)
h=J.a(h)
i=J.a(i)
j=J.a(j)
k=J.a(k)
return A.A(A.b(A.b(A.b(A.b(A.b(A.b(A.b(A.b(A.b(A.b(A.b($.z(),t),b),c),d),e),f),g),h),i),j),k))}if(B.b===m){t=J.a(a)
b=J.a(b)
c=J.a(c)
d=J.a(d)
e=J.a(e)
f=J.a(f)
g=J.a(g)
h=J.a(h)
i=J.a(i)
j=J.a(j)
k=J.a(k)
l=J.a(l)
return A.A(A.b(A.b(A.b(A.b(A.b(A.b(A.b(A.b(A.b(A.b(A.b(A.b($.z(),t),b),c),d),e),f),g),h),i),j),k),l))}if(B.b===n){t=J.a(a)
b=J.a(b)
c=J.a(c)
d=J.a(d)
e=J.a(e)
f=J.a(f)
g=J.a(g)
h=J.a(h)
i=J.a(i)
j=J.a(j)
k=J.a(k)
l=J.a(l)
m=J.a(m)
return A.A(A.b(A.b(A.b(A.b(A.b(A.b(A.b(A.b(A.b(A.b(A.b(A.b(A.b($.z(),t),b),c),d),e),f),g),h),i),j),k),l),m))}if(B.b===o){t=J.a(a)
b=J.a(b)
c=J.a(c)
d=J.a(d)
e=J.a(e)
f=J.a(f)
g=J.a(g)
h=J.a(h)
i=J.a(i)
j=J.a(j)
k=J.a(k)
l=J.a(l)
m=J.a(m)
n=J.a(n)
return A.A(A.b(A.b(A.b(A.b(A.b(A.b(A.b(A.b(A.b(A.b(A.b(A.b(A.b(A.b($.z(),t),b),c),d),e),f),g),h),i),j),k),l),m),n))}if(B.b===p){t=J.a(a)
b=J.a(b)
c=J.a(c)
d=J.a(d)
e=J.a(e)
f=J.a(f)
g=J.a(g)
h=J.a(h)
i=J.a(i)
j=J.a(j)
k=J.a(k)
l=J.a(l)
m=J.a(m)
n=J.a(n)
o=J.a(o)
return A.A(A.b(A.b(A.b(A.b(A.b(A.b(A.b(A.b(A.b(A.b(A.b(A.b(A.b(A.b(A.b($.z(),t),b),c),d),e),f),g),h),i),j),k),l),m),n),o))}if(B.b===q){t=J.a(a)
b=J.a(b)
c=J.a(c)
d=J.a(d)
e=J.a(e)
f=J.a(f)
g=J.a(g)
h=J.a(h)
i=J.a(i)
j=J.a(j)
k=J.a(k)
l=J.a(l)
m=J.a(m)
n=J.a(n)
o=J.a(o)
p=J.a(p)
return A.A(A.b(A.b(A.b(A.b(A.b(A.b(A.b(A.b(A.b(A.b(A.b(A.b(A.b(A.b(A.b(A.b($.z(),t),b),c),d),e),f),g),h),i),j),k),l),m),n),o),p))}if(B.b===r){t=J.a(a)
b=J.a(b)
c=J.a(c)
d=J.a(d)
e=J.a(e)
f=J.a(f)
g=J.a(g)
h=J.a(h)
i=J.a(i)
j=J.a(j)
k=J.a(k)
l=J.a(l)
m=J.a(m)
n=J.a(n)
o=J.a(o)
p=J.a(p)
q=J.a(q)
return A.A(A.b(A.b(A.b(A.b(A.b(A.b(A.b(A.b(A.b(A.b(A.b(A.b(A.b(A.b(A.b(A.b(A.b($.z(),t),b),c),d),e),f),g),h),i),j),k),l),m),n),o),p),q))}t=J.a(a)
b=J.a(b)
c=J.a(c)
d=J.a(d)
e=J.a(e)
f=J.a(f)
g=J.a(g)
h=J.a(h)
i=J.a(i)
j=J.a(j)
k=J.a(k)
l=J.a(l)
m=J.a(m)
n=J.a(n)
o=J.a(o)
p=J.a(p)
q=J.a(q)
r=J.a(r)
r=A.A(A.b(A.b(A.b(A.b(A.b(A.b(A.b(A.b(A.b(A.b(A.b(A.b(A.b(A.b(A.b(A.b(A.b(A.b($.z(),t),b),c),d),e),f),g),h),i),j),k),l),m),n),o),p),q),r))
return r},
bS:function bS(a,b){this.a=a
this.b=b},
bK:function bK(a,b,c,d,e,f,g,h){var _=this
_.a=a
_.b=b
_.c=c
_.d=d
_.e=e
_.f=f
_.r=g
_.w=h},
a0:function a0(a,b,c){this.a=a
this.b=b
this.c=c},
n:function n(){},
b9:function b9(a){this.a=a},
aT:function aT(){},
R:function R(a,b,c,d){var _=this
_.a=a
_.b=b
_.c=c
_.d=d},
aP:function aP(a,b,c,d,e,f){var _=this
_.e=a
_.f=b
_.a=c
_.b=d
_.c=e
_.d=f},
bh:function bh(a,b,c,d,e){var _=this
_.f=a
_.a=b
_.b=c
_.c=d
_.d=e},
bs:function bs(a,b,c,d){var _=this
_.a=a
_.b=b
_.c=c
_.d=d},
aU:function aU(a){this.a=a},
bw:function bw(a){this.a=a},
be:function be(a){this.a=a},
aS:function aS(){},
c3:function c3(a){this.a=a},
bL:function bL(a){this.a=a},
h:function h(){},
aM:function aM(){},
j:function j(){},
ae:function ae(a){this.a=a},
fs(a,b,c,d,e,f){var t,s,r,q,p,o,n,m,l,k=A.dw(a,b,c,d,e,f,B.bI,1),j=k.z
j=A.l([j.a,j.b,j.c,j.d],u.G)
t=k.Q
if(!(t>=0&&t<10))return A.e("\u7532\u4e59\u4e19\u4e01\u620a\u5df1\u5e9a\u8f9b\u58ec\u7678",t)
t="\u7532\u4e59\u4e19\u4e01\u620a\u5df1\u5e9a\u8f9b\u58ec\u7678"[t]
s=k.as
if(!(s>=0&&s<12))return A.e("\u5b50\u4e11\u5bc5\u536f\u8fb0\u5df3\u5348\u672a\u7533\u9149\u620c\u4ea5",s)
s="\u5b50\u4e11\u5bc5\u536f\u8fb0\u5df3\u5348\u672a\u7533\u9149\u620c\u4ea5"[s]
r=A.l([],u.d)
for(q=k.cx,p=u.N,o=u.X,n=0;n<12;++n){m=q[n]
l=A.aL(m.e,p)
B.c.a4(l)
r.push(A.E(["name",m.d,"gan",m.c,"stars",l,"sihua",m.f,"decade",m.r,"brightness",m.w],p,o))}return B.f.T(A.E(["lunar",j,"yearGz",t+s,"ming",k.ax,"shen",k.ay,"bureau",k.ch,"ziwei",k.CW,"palaces",r],p,u.K),null)},
ft(a){var t,s,r,q,p,o=a.z,n=u.N
o=A.E(["year",o.a,"month",o.b,"day",o.c,"isLeap",o.d],n,u.K)
t=A.l([],u.d)
for(s=a.cx,r=u.X,q=0;q<12;++q){p=s[q]
t.push(A.E(["index",p.a,"zhi",p.b,"gan",p.c,"name",p.d,"stars",p.e,"sihua",p.f,"brightness",p.w,"decade",p.r],n,r))}return A.E(["lunar",o,"gender",a.y,"yearGan",a.Q,"yearZhi",a.as,"hourZhi",a.at,"mingIndex",a.ax,"origMingIndex",a.c,"shenIndex",a.ay,"bureau",a.ch,"ziweiIndex",a.CW,"palaces",t,"dayunDirection",a.cy,"geng",a.db,"school",a.a.ai(),"twinOrder",a.d,"month",a.b],n,r)},
fC(a){var t,s,r,q,p,o,n,m,l,k,j,i,h=null
try{t=u.l.a(B.f.aH(a,h))
s=new A.cd(t)
k=u.Y.a(J.bH(t,"school"))
k=k==null?h:k.I(0,u.N,u.z)
r=A.er(k==null?B.ac:k)
k=A.cy(J.bH(t,"twinOrder"))
j=k==null?h:B.d.O(k)
q=j==null?1:j
p=A.B(J.bH(t,"gender"))
o=u.h.a(J.bH(t,"lunar"))
n=o==null?A.dw(s.$1("y"),s.$1("m"),s.$1("d"),s.$1("h"),s.$1("mi"),p,r,q):A.dv(s.$1("y"),s.$1("m"),s.$1("d"),s.$1("h"),s.$1("mi"),p,new A.bq(B.d.O(A.b6(o.k(0,"year"))),B.d.O(A.b6(o.k(0,"month"))),B.d.O(A.b6(o.k(0,"day"))),J.Q(o.k(0,"isLeap"),!0)),h,r,q)
k=B.f.T(A.E(["chart",A.ft(n)],u.N,u.v),h)
return k}catch(i){k=A.cG(i)
if(k instanceof A.R){m=k
k=u.N
return B.f.T(A.E(["error",A.o(m.d)],k,k),h)}else{l=k
k=u.N
k=B.f.T(A.E(["error",A.o(l)],k,k),h)
return k}}},
fN(){var t,s,r="Attempting to rewrap a JS function.",q=v.G,p=new A.ci()
if(typeof p=="function")A.aC(A.Y(r))
t=function(a,b,c){return function(){return a(b,Array.prototype.slice.call(arguments,0,Math.min(arguments.length,c)))}}(A.eW,p,6)
s=$.cH()
t[s]=p
q.ziweiDartChart=t
p=new A.cj()
if(typeof p=="function")A.aC(A.Y(r))
t=function(a,b){return function(c){return a(b,c,arguments.length)}}(A.eV,p)
t[s]=p
q.ziweiDartEngine=t},
cd:function cd(a){this.a=a},
ci:function ci(){},
cj:function cj(){},
dD(a){var t,s,r,q,p,o,n=A.aq(u.S,u.a),m=a.split(";"),l=m.length,k=u.s,j=u.A,i=u.e,h=i.h("M.E"),g=B.c.gaF(B.Q),f=0
for(;f<l;++f){t=m[f].split(":")
s=t.length
if(s!==2)continue
if(0>=s)return A.e(t,0)
r=B.e.aj(t[0])
q=r.length===1?B.e.N("\u7532\u4e59\u4e19\u4e01\u620a\u5df1\u5e9a\u8f9b\u58ec\u7678",r):-1
if(1>=s)return A.e(t,1)
p=A.aL(new A.ad(A.l(t[1].split(","),k),j.a(new A.ck()),i),h)
if(q<0||p.length!==4||A.ee(p,A.O(p).c).a!==4||!B.c.aK(p,g))continue
n.l(0,q,p)}m=n.$ti.h("L<1>")
o=A.aL(new A.L(n,m),m.h("h.E"))
B.c.a4(o)
m=A.l([],k)
for(l=o.length,f=0;f<o.length;o.length===l||(0,A.aB)(o),++f){r=o[f]
if(!(r>=0&&r<10))return A.e("\u7532\u4e59\u4e19\u4e01\u620a\u5df1\u5e9a\u8f9b\u58ec\u7678",r)
k="\u7532\u4e59\u4e19\u4e01\u620a\u5df1\u5e9a\u8f9b\u58ec\u7678"[r]
j=n.k(0,r)
j.toString
m.push(k+":"+B.c.af(j,","))}return B.c.af(m,";")},
fO(a){return $.eX.ah(a,new A.cl(a))},
fQ(a,b,c){var t,s=c.b
if(s.length!==0){t=A.fO(s).k(0,a)
if(t!=null)return t}if(a===6){s=c.a
s=B.B.k(0,s)
s.toString
return s}if(a===4){s=B.v.k(0,c.c)
s.toString
return s}if(a===8){s=B.y.k(0,c.d)
s.toString
return s}if(a===9){s=B.w.k(0,c.e)
s.toString
return s}s=B.a1.k(0,a)
s.toString
return s},
ce(a,b,c,d){var t,s,r,q
if(b<=2){t=a-1
s=b+12}else{s=b
t=a}r=B.d.v(t/100)
q=B.d.v(r/4)
return B.d.v(365.25*(t+4716))+B.d.v(30.6001*(s+1))+c+d/24+(2-r+q)-1524.5},
fz(a){var t,s,r
if(a<1700){t=a-1600
return 120-0.9808*t-0.01532*t*t+Math.pow(t,3)/7129}if(a<1800){t=a-1700
return 8.83+0.1603*t-0.0059285*t*t+0.00013336*Math.pow(t,3)-Math.pow(t,4)/1174e3}if(a<1860){t=a-1800
return 13.72-0.332447*t+0.0068612*t*t+0.0041116*Math.pow(t,3)-0.00037436*Math.pow(t,4)+0.0000121272*Math.pow(t,5)-1699e-10*Math.pow(t,6)+875e-12*Math.pow(t,7)}if(a<1900){t=a-1860
return 7.62+0.5737*t-0.251754*t*t+0.01680668*Math.pow(t,3)-0.0004473624*Math.pow(t,4)+Math.pow(t,5)/233174}if(a<1920){t=a-1900
return-2.79+1.494119*t-0.0598939*t*t+0.0061966*Math.pow(t,3)-0.000197*Math.pow(t,4)}if(a<1941){t=a-1920
return 21.2+0.84493*t-0.0761*t*t+0.0020936*Math.pow(t,3)}if(a<1961){t=a-1950
return 29.07+0.407*t-t*t/233+Math.pow(t,3)/2547}if(a<1986){t=a-1975
return 45.45+1.067*t-t*t/260-Math.pow(t,3)/718}if(a<2005){t=a-2000
return 63.86+0.3345*t-0.060374*t*t+0.0017275*Math.pow(t,3)+0.000651814*Math.pow(t,4)+0.00002373599*Math.pow(t,5)}if(a<2050){t=a-2000
return 62.92+0.32217*t+0.005589*t*t}s=(a-1820)/100
r=a<2150?0.5628*(2150-a):0
return-20+32*s*s-r},
b7(a,b){var t,s,r,q
for(t=a.length,s=0,r=0;r<t;++r){q=a[r]
s+=q.a*Math.cos(q.b+q.c*b)}return s},
dF(a){var t=a+0.5,s=B.d.v(t),r=B.d.v((s-1867216.25)/36524.25),q=s+1+r-B.d.v(r/4)+1524,p=B.d.v((q-122.1)/365.25),o=q-B.d.v(365.25*p),n=B.d.v(o/30.6001),m=o-B.d.v(30.6001*n)+(t-s),l=n<14?n-1:n-13,k=l>2?p-4716:p-4715,j=B.d.v(m),i=A.E(["y",k,"m",l,"d",j,"hours",(m-j)*24],u.N,u.H)
t=i.k(0,"y")
t.toString
o=i.k(0,"m")
o.toString
return a-A.fz(t+(o-0.5)/12)/86400+0.3333333333333333},
cF(a,b){var t,s,r,q,p,o,n,m,l,k
for(t=a,s=0;s<12;++s){r=(t-2451545)/365250
q=r*r
p=q*r
o=p*r
n=r*10
m=125.04452-1934.136261*n+0.0020708*n*n
l=0.016708634-0.000042037*n
k=B.d.i(B.d.i(b-B.d.i(B.d.i((A.b7(B.S,r)+A.b7(B.X,r)*r+A.b7(B.a0,r)*q+A.b7(B.Y,r)*p+A.b7(B.U,r)*o+A.b7(B.R,r)*(o*r))/1e8*180/3.141592653589793+180-0.000025091666666666666+(-17.2*Math.sin(m*3.141592653589793/180)-1.32*Math.sin(2*(280.4665+36000.7698*n)*3.141592653589793/180)-0.23*Math.sin(2*(218.3165+481267.8813*n)*3.141592653589793/180)+0.21*Math.sin(2*m*3.141592653589793/180))/3600+-20.4898/(3600*(1.000001018*(1-l*l)/(1+l*Math.cos((357.52911+35999.05029*n)*3.141592653589793/180)))),360)+360,360)+180,360)+360,360)-180
t+=k/0.98564736
if(Math.abs(k)<0.000001)break}return A.dF(t)},
cn(a){return B.d.v(A.cF(A.ce(a,12,21,12),270)-0.5)+0.5},
fR(a5){var t,s,r,q,p,o,n,m,l,k,j,i,h,g,f,e,d,c,b,a=A.cn(a5-1),a0=A.cn(a5),a1=B.d.v((a-2451550.09766)/29.530588861),a2=u.n,a3=A.l([],a2),a4=a1-2
for(t=a-40,s=a0+40;;){r=a4/1236.85
q=Math.pow(r,3)
p=Math.pow(r,4)
o=1-0.002516*r-0.0000074*r*r
n=2.5534+29.1053567*a4-0.0000014*r*r-11e-8*Math.pow(r,3)
m=201.5643+385.81693528*a4+0.0107582*r*r+0.00001238*Math.pow(r,3)-58e-9*Math.pow(r,4)
l=Math.pow(r,3)
k=Math.pow(r,4)
j=Math.pow(r,3)
i=2*m
k=2*(160.7108+390.67050284*a4-0.0016118*r*r-0.00000227*l+11e-9*k)
l=m-n
h=m+n
g=2*n
f=3*m
e=B.d.v(A.dF(2451550.09766+29.530588861*a4+0.00015437*r*r-15e-8*q+73e-11*p+(-0.4072*Math.sin(m*3.141592653589793/180)+0.17241*o*Math.sin(n*3.141592653589793/180)+0.01608*Math.sin(i*3.141592653589793/180)+0.01039*Math.sin(k*3.141592653589793/180)+0.00739*o*Math.sin(l*3.141592653589793/180)-0.00514*o*Math.sin(h*3.141592653589793/180)+0.00208*o*o*Math.sin(g*3.141592653589793/180)-0.00111*Math.sin((m-k)*3.141592653589793/180)-0.00057*Math.sin((m+k)*3.141592653589793/180)+0.00056*o*Math.sin((i+n)*3.141592653589793/180)-0.00042*Math.sin(f*3.141592653589793/180)+0.00042*o*Math.sin((n+k)*3.141592653589793/180)+0.00038*o*Math.sin((n-k)*3.141592653589793/180)-0.00024*o*Math.sin((i-n)*3.141592653589793/180)-0.00017*Math.sin((124.7746-1.56375588*a4+0.0020672*r*r+0.00000215*j)*3.141592653589793/180)-0.00007*Math.sin((m+g)*3.141592653589793/180)+0.00004*Math.sin((i-k)*3.141592653589793/180)+0.00004*Math.sin(3*n*3.141592653589793/180)+0.00003*Math.sin((h-k)*3.141592653589793/180)+0.00003*Math.sin((i+k)*3.141592653589793/180)-0.00003*Math.sin((h+k)*3.141592653589793/180)+0.00003*Math.sin((l+k)*3.141592653589793/180)-0.00002*Math.sin((l-k)*3.141592653589793/180)-0.00002*Math.sin((f+n)*3.141592653589793/180)+0.00002*Math.sin(4*m*3.141592653589793/180)))-0.5)+0.5
if(e>s)break
if(e>t)B.c.p(a3,e);++a4}t=a3.length-1
c=0
for(;;){if(!(c<t)){d=-1
break}if(a3[c]<=a&&a<a3[c+1]){d=c
break}++c}b=A.l([],u.p)
if(d>=0){c=d
for(;;){t=a3.length
if(!(c<t-1&&a3[c+1]<=a0))break
if(!(c<t))return A.e(a3,c)
s=a3[c];++c
if(!(c<t))return A.e(a3,c)
B.c.p(b,A.l([s,a3[c]],a2))}}return b},
fW(a){var t,s,r,q=A.cn(a-1),p=A.cn(a),o=A.l([],u.n)
for(t=q,s=270;t<p;t=r){r=B.d.v(A.cF(t+15,B.a.i(s,360))-0.5)+0.5
B.c.p(o,r)
s+=30}return o},
fL(a){var t,s,r,q,p,o,n,m,l,k=A.fR(a)
if(k.length===0)return A.l([],u.f)
t=A.O(k)
s=t.h("ad<1,H>")
r=A.aL(new A.ad(k,t.h("H(1)").a(new A.cg(A.fW(a))),s),s.h("M.E"))
t=k.length
q=null
if(t===13)for(s=r.length,p=1;p<t;++p){if(!(p<s))return A.e(r,p)
if(!r[p]){q=p
break}}o=A.l([],u.f)
n=a-1
for(m=11,p=0;p<k.length;++p){if(p>0&&p!==q){++m
if(m===13){n=a
m=1}}t=k[p]
s=t.length
if(0>=s)return A.e(t,0)
l=t[0]
if(1>=s)return A.e(t,1)
B.c.p(o,new A.br(l,t[1],m,p===q,n))}return o},
fK(a,b,c,d,e){var t
if(a<e||a>d||b<1||b>12||c<1||c>31)return!1
t=A.co(a,b,c,0,0)
return A.bY(t)===a&&A.bX(t)===b&&A.bW(t)===c},
fT(a,b,c){var t,s,r,q,p,o,n,m,l
if(!A.fK(a,b,c,2601,1599))throw A.f(A.Y("\u7121\u6548\u65e5\u671f\u6216\u8d85\u51fa\u7bc4\u570d\uff1a"+a+"-"+b+"-"+c))
t=A.ce(a,b,c,12)-0.5
for(s=[a,a+1,a-1],r=s.length,q=0;q<r;++q)for(p=A.fL(s[q]),o=p.length,n=0;n<o;++n){m=p[n]
l=m.a
if(l<=t&&t<m.b)return new A.bq(m.e,m.c,B.d.aQ(t-l)+1,m.d)}throw A.f(A.d6("\u7121\u6cd5\u8f49\u63db\u65e5\u671f "+a+"-"+b+"-"+c))},
dE(a,b){var t
for(t=0;t<60;++t)if(B.a.i(t,10)===a&&B.a.i(t,12)===b)return t
throw A.f(A.d6("\u5e72\u652f\u4e0d\u5339\u914d"))},
fH(a){if(a<0||a>23)throw A.f(A.Y("\u5c0f\u6642\u9808\u5728 0\u201323\uff1a"+a))
if(a===23||a===0)return 0
return B.a.i(B.a.L(a+1,2),12)},
d5(a,b,c,d,e,f,g,h,i,j,k,l,m,n,o,p,q,r){return new A.aR(f,d,p,m,g,j,k,h,i,o,q,n,r,e,a,c,l,b)},
er(a){var t="customSihua",s=new A.bZ(a),r=s.$3("geng",B.B.gn(),"\u967d\u6b66\u540c\u76f8"),q=s.$3("wu",B.v.gn(),"\u8caa\u9670\u53f3\u6a5f"),p=s.$3("ren",B.y.gn(),"\u6881\u7d2b\u5de6\u6b66"),o=s.$3("gui",B.w.gn(),"\u7834\u5de8\u9670\u8caa"),n=s.$3("lateZi",B.a2.gn(),"\u9694\u65e5"),m=s.$3("leap",B.ab.gn(),"\u6708\u4e2d"),l=s.$3("huoLing",B.a8.gn(),"\u5168\u66f8\u9806\u884c"),k=s.$3("kuiyue",B.al.gn(),"\u901a\u884c\u5348\u5bc5"),j=s.$3("tianma",B.a3.gn(),"\u5e74\u99ac"),i=s.$3("xiaoxian",B.a9.gn(),"\u7537\u9806\u5973\u9006"),h=s.$3("shenshaRule",B.a5.gn(),"\u901a\u884c\u9806\u6578"),g=s.$3("yearSwitch",B.a4.gn(),"\u6b63\u6708\u521d\u4e00"),f=s.$3("flowStarLevel",B.aj.gn(),"\u7cbe\u7c21\u797f\u7f8a\u9640"),e=s.$3("brightnessSchool",B.a6.gn(),"\u5168\u66f8"),d=s.$3("chartMode",B.ad.gn(),"\u5929\u76e4"),c=s.$3("childhood",B.ak.gn(),"\u5168\u66f8\u7ae5\u9650")
s=s.$3("multipleBirthPalace",B.j,"\u547d\u5bae")
return A.d5(e,d,c,A.dD(typeof a.k(0,t)=="string"?A.B(a.k(0,t)):""),f,r,o,l,k,n,m,s,p,h,j,q,i,g)},
fA(a,b,c,d){var t,s
if(!b)return a
t=B.a.i(a,12)+1
switch(d){case"\u4e0b\u6708":s=t
break
case"\u6708\u4e2d":s=c>=16?t:a
break
default:s=a
break}return s},
dw(a,b,c,d,e,f,g,h){var t,s,r,q,p,o,n,m,l=A.co(a,b,c,d,e)
if(a<1600||a>2600||A.bY(l)!==a||A.bX(l)!==b||A.bW(l)!==c||d<0||d>23||e<0||e>59)throw A.f(A.Y("\u751f\u65e5\u9700\u70ba 1600\u20132600 \u5e74\u5167\u6709\u6548\u65e5\u671f\u8207\u6642\u9593"))
if(d===23&&g.f==="\u9694\u65e5"){t=A.co(a,b,c,0,0)
s=t.b
r=B.a.i(s,1000)
q=t.a+B.a.L(s-r,1000)+864e5
if(q<-864e13||q>864e13)A.aC(A.bu(q,-864e13,864e13,"millisecondsSinceEpoch",null))
if(q===864e13&&r!==0)A.aC(A.dY(r,"microsecond","Time including microseconds is outside valid range"))
p=new A.a0(q,r,!0)
o=A.bY(p)
n=A.bX(p)
m=A.bW(p)}else{m=c
n=b
o=a}return A.dv(a,b,c,d,e,f,A.fT(o,n,m),g.a,g,h)},
fM(a){return $.fj.ah(a,new A.ch(a))},
fB(a,b,c,d,e,f,g){if(g!=="\u7acb\u6625")return f
return A.ce(a,b,c,d+e/60)<A.fM(a)?a-1:a},
dv(b4,b5,b6,b7,b8,b9,c0,c1,c2,c3){var t,s,r,q,p,o,n,m,l,k,j,i,h,g,f,e,d,c,b,a,a0,a1,a2,a3,a4,a5,a6,a7,a8=c1==null?c2.a:c1,a9=A.fH(b7),b0=c2.as,b1=A.fB(b4,b5,b6,b7,b8,c0.a,b0)-4,b2=B.a.i(B.a.i(b1,10)+10,10),b3=B.a.i(B.a.i(b1,12)+12,12)
b1=c0.c
t=c2.r
s=A.fA(c0.b,c0.d,b1,t)
r=s-1
q=2+r
p=B.a.i(q-a9,12)
o=B.a.i(q+a9,12)
q=B.aa.k(0,b2)
q.toString
n=u.S
m=J.cU(12,n)
for(l=0;l<12;++l)m[l]=B.a.i(q+B.a.i(l-2,12),10)
q=B.a.L(A.dE(m[p],p),2)
if(!(q<30))return A.e(B.h,q)
k=B.h[q]
q=u.N
j=A.E(["\u6c34","\u6c34\u4e8c\u5c40","\u6728","\u6728\u4e09\u5c40","\u91d1","\u91d1\u56db\u5c40","\u571f","\u571f\u4e94\u5c40","\u706b","\u706b\u516d\u5c40"],q,q).k(0,k)
j.toString
j=B.x.k(0,j)
j.toString
i=B.a.aq(b1+j-1,j)
h=i*j-b1
b1=2+(i-1)
g=B.a.i(h,2)===0?B.a.i(b1+h,12):B.a.i(b1-h,12)
f=B.a.i(4-g,12)
e=A.E(["\u7d2b\u5fae",g,"\u5929\u6a5f",B.a.i(g-1,12),"\u592a\u967d",B.a.i(g-3,12),"\u6b66\u66f2",B.a.i(g-4,12),"\u5929\u540c",B.a.i(g-5,12),"\u5ec9\u8c9e",B.a.i(g-8,12),"\u5929\u5e9c",f,"\u592a\u9670",B.a.i(f+1,12),"\u8caa\u72fc",B.a.i(f+2,12),"\u5de8\u9580",B.a.i(f+3,12),"\u5929\u76f8",B.a.i(f+4,12),"\u5929\u6881",B.a.i(f+5,12),"\u4e03\u6bba",B.a.i(f+6,12),"\u7834\u8ecd",B.a.i(f+10,12)],q,n)
if(c3<1||c3>12)throw A.f(A.Y("\u80ce\u6b21\u9700\u70ba 1\u201312"))
if(c3===2)d=6
else d=c3>=3?-B.c.N(B.j,c2.ch):0
c=B.a.i(p+d,12)
b1=c2.CW
switch(b1){case"\u5730\u76e4":n=o
break
case"\u4eba\u76e4":n=B.a.i(c+2,12)
break
default:n=c
break}j=B.a.L(A.dE(m[n],n),2)
if(!(j<30))return A.e(B.h,j)
b=B.h[j]
j=A.E(["\u6c34","\u6c34\u4e8c\u5c40","\u6728","\u6728\u4e09\u5c40","\u91d1","\u91d1\u56db\u5c40","\u571f","\u571f\u4e94\u5c40","\u706b","\u706b\u516d\u5c40"],q,q).k(0,b)
j.toString
a=B.x.k(0,j)
a.toString
a0=A.d5(c2.ax,b1,c2.ay,c2.b,c2.at,a8,c2.e,c2.w,c2.x,c2.f,t,c2.ch,c2.d,c2.Q,c2.y,c2.c,c2.z,b0)
if(b2===7&&a0.x==="\u6587\u58a8\u5bc5\u5348")a1=B.I
else{b0=B.ai.k(0,b2)
b0.toString
a1=b0}e.l(0,"\u5de6\u8f14",B.a.i(4+r,12))
e.l(0,"\u53f3\u5f3c",B.a.i(10-r,12))
e.l(0,"\u6587\u660c",B.a.i(10-a9,12))
e.l(0,"\u6587\u66f2",B.a.i(4+a9,12))
b0=a1.length
if(0>=b0)return A.e(a1,0)
e.l(0,"\u5929\u9b41",a1[0])
if(1>=b0)return A.e(a1,1)
e.l(0,"\u5929\u925e",a1[1])
b0=B.k.k(0,b2)
b0.toString
e.l(0,"\u797f\u5b58",b0)
b0=B.k.k(0,b2)
b0.toString
e.l(0,"\u64ce\u7f8a",(b0+1)%12)
b0=B.k.k(0,b2)
b0.toString
e.l(0,"\u9640\u7f85",B.a.i(b0-1,12))
a2=B.c.G(B.a_,b2)===(b9==="\u7537")?1:-1
b0=a0.w
a3=b0==="\u9670\u7537\u967d\u5973\u9006"?a2:1
switch(b0){case"\u706b\u9806\u9234\u9006":b0=-1
break
case"\u9670\u7537\u967d\u5973\u9006":b0=a2
break
default:b0=1
break}b1=B.af.k(0,b3)
b1.toString
e.l(0,"\u706b\u661f",B.a.i(b1+a3*a9,12))
b1=B.ah.k(0,b3)
b1.toString
e.l(0,"\u9234\u661f",B.a.i(b1+b0*a9,12))
if(a0.y==="\u6708\u99ac"){b0=B.A.k(0,B.a.i(2+s-1,12))
b0.toString}else{b0=B.A.k(0,b3)
b0.toString}e.l(0,"\u5929\u99ac",b0)
e.l(0,"\u7d05\u9e1e",B.a.i(3-b3,12))
b0=e.k(0,"\u7d05\u9e1e")
b0.toString
e.l(0,"\u5929\u559c",B.a.i(b0+6,12))
e.l(0,"\u5730\u7a7a",B.a.i(11-a9,12))
e.l(0,"\u5730\u52ab",B.a.i(11+a9,12))
e.l(0,"\u5929\u5211",B.a.i(9+r,12))
e.l(0,"\u5929\u59da",B.a.i(1+r,12))
r=B.ag.k(0,b3)
r.toString
e.l(0,"\u54b8\u6c60",r)
a4=A.fQ(b2,a8,a0)
r=a4.length
if(0>=r)return A.e(a4,0)
b0=a4[0]
if(1>=r)return A.e(a4,1)
b1=a4[1]
if(2>=r)return A.e(a4,2)
t=a4[2]
if(3>=r)return A.e(a4,3)
a5=A.ef(12,new A.cc(m,n,e,A.E(["\u797f",b0,"\u6b0a",b1,"\u79d1",t,"\u5fcc",a4[3]],q,q),a0),u.x)
for(b0=u.t,a6=0;a6<12;++a6){a7=a+10*a6
a5[B.a.i(n+a2*a6,12)].saG(A.l([a7,a7+9],b0))}return new A.bJ(a0,s,c,c3,b9,c0,b2,b3,a9,n,o,j,g,a5,a2,a8)},
ck:function ck(){},
cl:function cl(a){this.a=a},
br:function br(a,b,c,d,e){var _=this
_.a=a
_.b=b
_.c=c
_.d=d
_.e=e},
cg:function cg(a){this.a=a},
cf:function cf(a){this.a=a},
bq:function bq(a,b,c,d){var _=this
_.a=a
_.b=b
_.c=c
_.d=d},
as:function as(a,b,c,d,e,f,g){var _=this
_.a=a
_.b=b
_.c=c
_.d=d
_.e=e
_.f=f
_.r=null
_.w=g},
aR:function aR(a,b,c,d,e,f,g,h,i,j,k,l,m,n,o,p,q,r){var _=this
_.a=a
_.b=b
_.c=c
_.d=d
_.e=e
_.f=f
_.r=g
_.w=h
_.x=i
_.y=j
_.z=k
_.Q=l
_.as=m
_.at=n
_.ax=o
_.ay=p
_.ch=q
_.CW=r},
bZ:function bZ(a){this.a=a},
bJ:function bJ(a,b,c,d,e,f,g,h,i,j,k,l,m,n,o,p){var _=this
_.a=a
_.b=b
_.c=c
_.d=d
_.y=e
_.z=f
_.Q=g
_.as=h
_.at=i
_.ax=j
_.ay=k
_.ch=l
_.CW=m
_.cx=n
_.cy=o
_.db=p},
ch:function ch(a){this.a=a},
cc:function cc(a,b,c,d,e){var _=this
_.a=a
_.b=b
_.c=c
_.d=d
_.e=e},
dG(a){return v.mangledGlobalNames[a]},
fS(a){throw A.y(new A.bp("Field '"+a+"' has been assigned during initialization."),new Error())},
eV(a,b,c){u.Z.a(a)
if(A.W(c)>=1)return a.$1(b)
return a.$0()},
eW(a,b){u.Z.a(a)
u.j.a(b)
return A.ei(a,b,null)}},B={}
var w=[A,J,B]
var $={}
A.cp.prototype={}
J.bi.prototype={
F(a,b){return a===b},
gt(a){return A.aO(a)},
j(a){return"Instance of '"+A.bt(a)+"'"},
ag(a,b){throw A.f(A.d0(a,u.o.a(b)))},
gJ(a){return A.ai(A.cz(this))}}
J.bk.prototype={
j(a){return String(a)},
gt(a){return a?519018:218159},
gJ(a){return A.ai(u.y)},
$iU:1,
$iH:1}
J.aG.prototype={
F(a,b){return null==b},
j(a){return"null"},
gt(a){return 0},
$iU:1}
J.ap.prototype={$iao:1}
J.a1.prototype={
gt(a){return 0},
j(a){return String(a)}}
J.bU.prototype={}
J.a3.prototype={}
J.aH.prototype={
j(a){var t=a[$.dI()]
if(t==null)t=a[$.cH()]
if(t==null)return this.ap(a)
return"JavaScript function for "+J.b8(t)},
$iab:1}
J.m.prototype={
p(a,b){A.O(a).c.a(b)
a.$flags&1&&A.cm(a,29)
a.push(b)},
ae(a,b){A.O(a).h("h<1>").a(b)
a.$flags&1&&A.cm(a,"addAll",2)
this.au(a,b)
return},
au(a,b){var t,s
u.b.a(b)
t=b.length
if(t===0)return
if(a===b)throw A.f(A.a_(a))
for(s=0;s<t;++s)a.push(b[s])},
af(a,b){var t,s=A.cY(a.length,"",u.N)
for(t=0;t<a.length;++t)this.l(s,t,A.o(a[t]))
return s.join(b)},
aE(a,b){var t,s
A.O(a).h("H(1)").a(b)
t=a.length
for(s=0;s<t;++s){if(b.$1(a[s]))return!0
if(a.length!==t)throw A.f(A.a_(a))}return!1},
aK(a,b){var t,s
A.O(a).h("H(1)").a(b)
t=a.length
for(s=0;s<t;++s){if(!b.$1(a[s]))return!1
if(a.length!==t)throw A.f(A.a_(a))}return!0},
a4(a){var t,s,r,q,p,o
a.$flags&2&&A.cm(a,"sort")
t=a.length
if(t<2)return
if(t===2){s=a[0]
r=a[1]
q=J.cV(s,r)
if(typeof q!=="number")return q.aV()
if(q>0){a[0]=r
a[1]=s}return}p=0
if(A.O(a).c.b(null))for(o=0;o<a.length;++o)if(a[o]===void 0){a[o]=null;++p}a.sort(A.fv(J.f6(),2))
if(p>0)this.aC(a,p)},
aC(a,b){var t,s=a.length
for(;t=s-1,s>0;s=t)if(a[t]===null){a[t]=void 0;--b
if(b===0)break}},
N(a,b){var t,s=a.length
if(0>=s)return-1
for(t=0;t<s;++t){if(!(t<a.length))return A.e(a,t)
if(J.Q(a[t],b))return t}return-1},
G(a,b){var t
for(t=0;t<a.length;++t)if(J.Q(a[t],b))return!0
return!1},
j(a){return A.cT(a,"[","]")},
gC(a){return new J.a7(a,a.length,A.O(a).h("a7<1>"))},
gt(a){return A.aO(a)},
gm(a){return a.length},
l(a,b,c){A.O(a).c.a(c)
a.$flags&2&&A.cm(a)
if(!(b>=0&&b<a.length))throw A.f(A.dy(a,b))
a[b]=c},
$iu:1,
$ih:1,
$iv:1}
J.bj.prototype={
aR(a){var t,s,r
if(!Array.isArray(a))return null
t=a.$flags|0
if((t&4)!==0)s="const, "
else if((t&2)!==0)s="unmodifiable, "
else s=(t&1)!==0?"fixed, ":""
r="Instance of '"+A.bt(a)+"'"
if(s==="")return r
return r+" ("+s+"length: "+a.length+")"}}
J.bM.prototype={}
J.a7.prototype={
gu(){var t=this.d
return t==null?this.$ti.c.a(t):t},
q(){var t,s=this,r=s.a,q=r.length
if(s.b!==q){r=A.aB(r)
throw A.f(r)}t=s.c
if(t>=q){s.d=null
return!1}s.d=r[t]
s.c=t+1
return!0},
$iP:1}
J.an.prototype={
M(a,b){var t
A.b6(b)
if(a<b)return-1
else if(a>b)return 1
else if(a===b){if(a===0){t=this.ga3(b)
if(this.ga3(a)===t)return 0
if(this.ga3(a))return-1
return 1}return 0}else if(isNaN(a)){if(isNaN(b))return 0
return 1}else return-1},
ga3(a){return a===0?1/a<0:a<0},
O(a){var t
if(a>=-2147483648&&a<=2147483647)return a|0
if(isFinite(a)){t=a<0?Math.ceil(a):Math.floor(a)
return t+0}throw A.f(A.c2(""+a+".toInt()"))},
v(a){var t,s
if(a>=0){if(a<=2147483647)return a|0}else if(a>=-2147483648){t=a|0
return a===t?t:t-1}s=Math.floor(a)
if(isFinite(s))return s
throw A.f(A.c2(""+a+".floor()"))},
aQ(a){if(a>0){if(a!==1/0)return Math.round(a)}else if(a>-1/0)return 0-Math.round(0-a)
throw A.f(A.c2(""+a+".round()"))},
j(a){if(a===0&&1/a<0)return"-0.0"
else return""+a},
gt(a){var t,s,r,q,p=a|0
if(a===p)return p&536870911
t=Math.abs(a)
s=Math.log(t)/0.6931471805599453|0
r=Math.pow(2,s)
q=t<1?t/r:r/t
return((q*9007199254740992|0)+(q*3542243181176521|0))*599197+s*1259&536870911},
i(a,b){var t=a%b
if(t===0)return 0
if(t>0)return t
return t+b},
aq(a,b){if((a|0)===a)if(b>=1)return a/b|0
return this.ac(a,b)},
L(a,b){return(a|0)===a?a/b|0:this.ac(a,b)},
ac(a,b){var t=a/b
if(t>=-2147483648&&t<=2147483647)return t|0
if(t>0){if(t!==1/0)return Math.floor(t)}else if(t>-1/0)return Math.ceil(t)
throw A.f(A.c2("Result of truncating division is "+A.o(t)+": "+A.o(a)+" ~/ "+b))},
ab(a,b){var t
if(a>0)t=this.aD(a,b)
else{t=b>31?31:b
t=a>>t>>>0}return t},
aD(a,b){return b>31?0:a>>>b},
gJ(a){return A.ai(u.H)},
$iJ:1,
$iw:1,
$iD:1}
J.aF.prototype={
gJ(a){return A.ai(u.S)},
$iU:1,
$ii:1}
J.bm.prototype={
gJ(a){return A.ai(u.i)},
$iU:1}
J.ac.prototype={
ao(a,b){var t=b.length
if(t>a.length)return!1
return b===a.substring(0,t)},
K(a,b,c){return a.substring(b,A.ep(b,c,a.length))},
aj(a){var t,s,r,q=a.trim(),p=q.length
if(p===0)return q
if(0>=p)return A.e(q,0)
if(q.charCodeAt(0)===133){t=J.eb(q,1)
if(t===p)return""}else t=0
s=p-1
if(!(s>=0))return A.e(q,s)
r=q.charCodeAt(s)===133?J.ec(q,s):p
if(t===0&&r===p)return q
return q.substring(t,r)},
N(a,b){var t=a.indexOf(b,0)
return t},
M(a,b){var t
A.B(b)
if(a===b)t=0
else t=a<b?-1:1
return t},
j(a){return a},
gt(a){var t,s,r
for(t=a.length,s=0,r=0;r<t;++r){s=s+a.charCodeAt(r)&536870911
s=s+((s&524287)<<10)&536870911
s^=s>>6}s=s+((s&67108863)<<3)&536870911
s^=s>>11
return s+((s&16383)<<15)&536870911},
gJ(a){return A.ai(u.N)},
gm(a){return a.length},
$iU:1,
$iJ:1,
$id1:1,
$id:1}
A.aw.prototype={
gC(a){var t=this.a
return new A.aD(t.gC(t),A.q(this).h("aD<1,2>"))},
gm(a){var t=this.a
return t.gm(t)},
gB(a){var t=this.a
return t.gB(t)},
G(a,b){return this.a.G(0,b)},
j(a){return this.a.j(0)}}
A.aD.prototype={
q(){return this.a.q()},
gu(){return this.$ti.y[1].a(this.a.gu())},
$iP:1}
A.a8.prototype={}
A.aV.prototype={$iu:1}
A.a9.prototype={
I(a,b,c){return new A.a9(this.a,this.$ti.h("@<1,2>").D(b).D(c).h("a9<1,2,3,4>"))},
k(a,b){return this.$ti.h("4?").a(this.a.k(0,b))},
A(a,b){this.a.A(0,new A.bI(this,this.$ti.h("~(3,4)").a(b)))},
gn(){var t=this.$ti
return A.e0(this.a.gn(),t.c,t.y[2])},
gm(a){var t=this.a
return t.gm(t)},
gB(a){var t=this.a
return t.gB(t)}}
A.bI.prototype={
$2(a,b){var t=this.a.$ti
t.c.a(a)
t.y[1].a(b)
this.b.$2(t.y[2].a(a),t.y[3].a(b))},
$S(){return this.a.$ti.h("~(1,2)")}}
A.bp.prototype={
j(a){return"LateInitializationError: "+this.a}}
A.c_.prototype={}
A.u.prototype={}
A.M.prototype={
gC(a){var t=this
return new A.aK(t,t.gm(t),A.q(t).h("aK<M.E>"))},
gB(a){return this.gm(this)===0}}
A.aK.prototype={
gu(){var t=this.d
return t==null?this.$ti.c.a(t):t},
q(){var t,s=this,r=s.a,q=r.gm(r)
if(s.b!==q)throw A.f(A.a_(r))
t=s.c
if(t>=q){s.d=null
return!1}s.d=r.S(0,t);++s.c
return!0},
$iP:1}
A.ad.prototype={
gm(a){return this.a.length},
S(a,b){var t=this.a
if(!(b<t.length))return A.e(t,b)
return this.b.$1(t[b])}}
A.T.prototype={
gt(a){var t=this._hashCode
if(t!=null)return t
t=664597*B.e.gt(this.a)&536870911
this._hashCode=t
return t},
j(a){return'Symbol("'+A.et(this)+'")'},
F(a,b){if(b==null)return!1
return b instanceof A.T&&this.a===b.a},
$iav:1}
A.c.prototype={$r:"+(1,2,3)",$s:1}
A.aE.prototype={}
A.am.prototype={
I(a,b,c){var t=A.q(this)
return A.d_(this,t.c,t.y[1],b,c)},
gB(a){return this.gm(this)===0},
j(a){return A.cs(this)},
$ip:1}
A.k.prototype={
gm(a){return this.b.length},
ga9(){var t=this.$keys
if(t==null){t=Object.keys(this.a)
this.$keys=t}return t},
H(a){if(typeof a!="string")return!1
if("__proto__"===a)return!1
return this.a.hasOwnProperty(a)},
k(a,b){if(!this.H(b))return null
return this.b[this.a[b]]},
A(a,b){var t,s,r,q
this.$ti.h("~(1,2)").a(b)
t=this.ga9()
s=this.b
for(r=t.length,q=0;q<r;++q)b.$2(t[q],s[q])},
gn(){return new A.aW(this.ga9(),this.$ti.h("aW<1>"))}}
A.aW.prototype={
gm(a){return this.a.length},
gB(a){return 0===this.a.length},
gC(a){var t=this.a
return new A.aX(t,t.length,this.$ti.h("aX<1>"))}}
A.aX.prototype={
gu(){var t=this.d
return t==null?this.$ti.c.a(t):t},
q(){var t=this,s=t.c
if(s>=t.b){t.d=null
return!1}t.d=t.a[s]
t.c=s+1
return!0},
$iP:1}
A.C.prototype={
R(){var t=this,s=t.$map
if(s==null){s=new A.aI(t.$ti.h("aI<1,2>"))
A.dz(t.a,s)
t.$map=s}return s},
k(a,b){return this.R().k(0,b)},
A(a,b){this.$ti.h("~(1,2)").a(b)
this.R().A(0,b)},
gn(){var t=this.R()
return new A.L(t,A.q(t).h("L<1>"))},
gm(a){return this.R().a}}
A.bl.prototype={
gaN(){var t=this.a
if(t instanceof A.T)return t
return this.a=new A.T(A.B(t))},
gaP(){var t,s,r,q,p=this
if(p.c===1)return B.t
t=p.d
s=t.length-p.e.length-p.f
if(s===0)return B.t
r=[]
for(q=0;q<s;++q){if(!(q<t.length))return A.e(t,q)
r.push(t[q])}r.$flags=3
return r},
gaO(){var t,s,r,q,p,o,n,m,l=this
if(l.c!==0)return B.z
t=l.e
s=t.length
r=l.d
q=r.length-s-l.f
if(s===0)return B.z
p=new A.K(u.B)
for(o=0;o<s;++o){if(!(o<t.length))return A.e(t,o)
n=A.B(t[o])
m=q+o
if(!(m>=0&&m<r.length))return A.e(r,m)
p.l(0,new A.T(n),r[m])}return new A.aE(p,u._)},
$icS:1}
A.bV.prototype={
$2(a,b){var t
A.B(a)
t=this.a
t.b=t.b+"$"+a
B.c.p(this.b,a)
B.c.p(this.c,b);++t.a},
$S:3}
A.aQ.prototype={}
A.c0.prototype={
E(a){var t,s,r=this,q=new RegExp(r.a).exec(a)
if(q==null)return null
t=Object.create(null)
s=r.b
if(s!==-1)t.arguments=q[s+1]
s=r.c
if(s!==-1)t.argumentsExpr=q[s+1]
s=r.d
if(s!==-1)t.expr=q[s+1]
s=r.e
if(s!==-1)t.method=q[s+1]
s=r.f
if(s!==-1)t.receiver=q[s+1]
return t}}
A.aN.prototype={
j(a){return"Null check operator used on a null value"}}
A.bn.prototype={
j(a){var t,s=this,r="NoSuchMethodError: method not found: '",q=s.b
if(q==null)return"NoSuchMethodError: "+s.a
t=s.c
if(t==null)return r+q+"' ("+s.a+")"
return r+q+"' on '"+t+"' ("+s.a+")"}}
A.bz.prototype={
j(a){var t=this.a
return t.length===0?"Error":"Error: "+t}}
A.bT.prototype={
j(a){return"Throw of null ('"+(this.a===null?"null":"undefined")+"' from JavaScript)"}}
A.Z.prototype={
j(a){var t=this.constructor,s=t==null?null:t.name
return"Closure '"+A.dH(s==null?"unknown":s)+"'"},
$iab:1,
gaU(){return this},
$C:"$1",
$R:1,
$D:null}
A.bb.prototype={$C:"$0",$R:0}
A.bc.prototype={$C:"$2",$R:2}
A.by.prototype={}
A.bx.prototype={
j(a){var t=this.$static_name
if(t==null)return"Closure of unknown static method"
return"Closure '"+A.dH(t)+"'"}}
A.al.prototype={
F(a,b){if(b==null)return!1
if(this===b)return!0
if(!(b instanceof A.al))return!1
return this.$_target===b.$_target&&this.a===b.a},
gt(a){return(A.cE(this.a)^A.aO(this.$_target))>>>0},
j(a){return"Closure '"+this.$_name+"' of "+("Instance of '"+A.bt(this.a)+"'")}}
A.bv.prototype={
j(a){return"RuntimeError: "+this.a}}
A.c8.prototype={}
A.K.prototype={
gm(a){return this.a},
gB(a){return this.a===0},
gn(){return new A.L(this,A.q(this).h("L<1>"))},
H(a){var t,s
if(typeof a=="string"){t=this.b
if(t==null)return!1
return t[a]!=null}else if(typeof a=="number"&&(a&0x3fffffff)===a){s=this.c
if(s==null)return!1
return s[a]!=null}else return this.aL(a)},
aL(a){var t=this.d
if(t==null)return!1
return this.U(this.a7(t,a),a)>=0},
k(a,b){var t,s,r,q,p=null
if(typeof b=="string"){t=this.b
if(t==null)return p
s=t[b]
r=s==null?p:s.b
return r}else if(typeof b=="number"&&(b&0x3fffffff)===b){q=this.c
if(q==null)return p
s=q[b]
r=s==null?p:s.b
return r}else return this.aM(b)},
aM(a){var t,s,r=this.d
if(r==null)return null
t=this.a7(r,a)
s=this.U(t,a)
if(s<0)return null
return t[s].b},
l(a,b,c){var t,s,r,q,p,o,n=this,m=A.q(n)
m.c.a(b)
m.y[1].a(c)
if(typeof b=="string"){t=n.b
n.a5(t==null?n.b=n.a_():t,b,c)}else if(typeof b=="number"&&(b&0x3fffffff)===b){s=n.c
n.a5(s==null?n.c=n.a_():s,b,c)}else{r=n.d
if(r==null)r=n.d=n.a_()
q=n.a1(b)
p=r[q]
if(p==null)r[q]=[n.a0(b,c)]
else{o=n.U(p,b)
if(o>=0)p[o].b=c
else p.push(n.a0(b,c))}}},
ah(a,b){var t,s,r=this,q=A.q(r)
q.c.a(a)
q.h("2()").a(b)
if(r.H(a)){t=r.k(0,a)
return t==null?q.y[1].a(t):t}s=b.$0()
r.l(0,a,s)
return s},
A(a,b){var t,s,r=this
A.q(r).h("~(1,2)").a(b)
t=r.e
s=r.r
while(t!=null){b.$2(t.a,t.b)
if(s!==r.r)throw A.f(A.a_(r))
t=t.c}},
a5(a,b,c){var t,s=A.q(this)
s.c.a(b)
s.y[1].a(c)
t=a[b]
if(t==null)a[b]=this.a0(b,c)
else t.b=c},
a0(a,b){var t=this,s=A.q(t),r=new A.bQ(s.c.a(a),s.y[1].a(b))
if(t.e==null)t.e=t.f=r
else t.f=t.f.c=r;++t.a
t.r=t.r+1&1073741823
return r},
a1(a){return J.a(a)&1073741823},
a7(a,b){return a[this.a1(b)]},
U(a,b){var t,s
if(a==null)return-1
t=a.length
for(s=0;s<t;++s)if(J.Q(a[s].a,b))return s
return-1},
j(a){return A.cs(this)},
a_(){var t=Object.create(null)
t["<non-identifier-key>"]=t
delete t["<non-identifier-key>"]
return t},
$icr:1}
A.bQ.prototype={}
A.L.prototype={
gm(a){return this.a.a},
gB(a){return this.a.a===0},
gC(a){var t=this.a
return new A.S(t,t.r,t.e,this.$ti.h("S<1>"))},
G(a,b){return this.a.H(b)}}
A.S.prototype={
gu(){return this.d},
q(){var t,s=this,r=s.a
if(s.b!==r.r)throw A.f(A.a_(r))
t=s.c
if(t==null){s.d=null
return!1}else{s.d=t.a
s.c=t.c
return!0}},
$iP:1}
A.aI.prototype={
a1(a){return A.fu(a)&1073741823},
U(a,b){var t,s
if(a==null)return-1
t=a.length
for(s=0;s<t;++s)if(J.Q(a[s].a,b))return s
return-1}}
A.a4.prototype={
j(a){return this.ad(!1)},
ad(a){var t,s,r,q,p,o=this.az(),n=this.a8(),m=(a?"Record ":"")+"("
for(t=o.length,s="",r=0;r<t;++r,s=", "){m+=s
q=o[r]
if(typeof q=="string")m=m+q+": "
if(!(r<n.length))return A.e(n,r)
p=n[r]
m=a?m+A.d3(p):m+A.o(p)}m+=")"
return m.charCodeAt(0)==0?m:m},
az(){var t,s=this.$s
while($.c7.length<=s)B.c.p($.c7,null)
t=$.c7[s]
if(t==null){t=this.av()
B.c.l($.c7,s,t)}return t},
av(){var t,s,r,q=this.$r,p=q.indexOf("("),o=q.substring(1,p),n=q.substring(p),m=n==="()"?0:n.replace(/[^,]/g,"").length+1,l=u.K,k=J.cU(m,l)
for(t=0;t<m;++t)k[t]=t
if(o!==""){s=o.split(",")
t=s.length
for(r=m;t>0;){--r;--t
B.c.l(k,r,s[t])}}return A.eg(k,l)}}
A.ax.prototype={
a8(){return[this.a,this.b,this.c]},
F(a,b){var t=this
if(b==null)return!1
return b instanceof A.ax&&t.$s===b.$s&&J.Q(t.a,b.a)&&J.Q(t.b,b.b)&&J.Q(t.c,b.c)},
gt(a){var t=this
return A.ct(t.$s,t.a,t.b,t.c,B.b,B.b,B.b,B.b,B.b,B.b,B.b,B.b,B.b,B.b,B.b,B.b,B.b,B.b)}}
A.N.prototype={
h(a){return A.b4(v.typeUniverse,this,a)},
D(a){return A.di(v.typeUniverse,this,a)}}
A.bB.prototype={}
A.bF.prototype={
j(a){return A.F(this.a,null)}}
A.bA.prototype={
j(a){return this.a}}
A.b0.prototype={}
A.aY.prototype={
gC(a){var t=this,s=new A.aZ(t,t.r,A.q(t).h("aZ<1>"))
s.c=t.e
return s},
gm(a){return this.a},
p(a,b){var t,s,r=this
A.q(r).c.a(b)
if(typeof b=="string"&&b!=="__proto__"){t=r.b
return r.a6(t==null?r.b=A.cv():t,b)}else if(typeof b=="number"&&(b&1073741823)===b){s=r.c
return r.a6(s==null?r.c=A.cv():s,b)}else return r.ar(b)},
ar(a){var t,s,r,q=this
A.q(q).c.a(a)
t=q.d
if(t==null)t=q.d=A.cv()
s=q.aw(a)
r=t[s]
if(r==null)t[s]=[q.X(a)]
else{if(q.aA(r,a)>=0)return!1
r.push(q.X(a))}return!0},
a6(a,b){A.q(this).c.a(b)
if(u.c8.a(a[b])!=null)return!1
a[b]=this.X(b)
return!0},
X(a){var t=this,s=new A.bE(A.q(t).c.a(a))
if(t.e==null)t.e=t.f=s
else t.f=t.f.b=s;++t.a
t.r=t.r+1&1073741823
return s},
aw(a){return J.a(a)&1073741823},
aA(a,b){var t,s
if(a==null)return-1
t=a.length
for(s=0;s<t;++s)if(J.Q(a[s].a,b))return s
return-1}}
A.bE.prototype={}
A.aZ.prototype={
gu(){var t=this.d
return t==null?this.$ti.c.a(t):t},
q(){var t=this,s=t.c,r=t.a
if(t.b!==r.r)throw A.f(A.a_(r))
else if(s==null){t.d=null
return!1}else{t.d=t.$ti.h("1?").a(s.a)
t.c=s.b
return!0}},
$iP:1}
A.r.prototype={
I(a,b,c){var t=A.q(this)
return A.d_(this,t.h("r.K"),t.h("r.V"),b,c)},
A(a,b){var t,s,r,q=A.q(this)
q.h("~(r.K,r.V)").a(b)
for(t=this.gn(),t=t.gC(t),q=q.h("r.V");t.q();){s=t.gu()
r=this.k(0,s)
b.$2(s,r==null?q.a(r):r)}},
gm(a){var t=this.gn()
return t.gm(t)},
gB(a){var t=this.gn()
return t.gB(t)},
j(a){return A.cs(this)},
$ip:1}
A.bR.prototype={
$2(a,b){var t,s=this.a
if(!s.a)this.b.a+=", "
s.a=!1
s=this.b
t=A.o(a)
s.a=(s.a+=t)+": "
t=A.o(b)
s.a+=t},
$S:0}
A.b5.prototype={}
A.ar.prototype={
I(a,b,c){return this.a.I(0,b,c)},
k(a,b){return this.a.k(0,b)},
A(a,b){this.a.A(0,A.q(this).h("~(1,2)").a(b))},
gB(a){var t=this.a
return t.gB(t)},
gm(a){var t=this.a
return t.gm(t)},
gn(){return this.a.gn()},
j(a){return this.a.j(0)},
$ip:1}
A.af.prototype={
I(a,b,c){return new A.af(this.a.I(0,b,c),b.h("@<0>").D(c).h("af<1,2>"))}}
A.au.prototype={
j(a){return A.cT(this,"{","}")},
$iu:1,
$ih:1}
A.b_.prototype={}
A.ay.prototype={}
A.bC.prototype={
k(a,b){var t,s=this.b
if(s==null)return this.c.k(0,b)
else if(typeof b!="string")return null
else{t=s[b]
return typeof t=="undefined"?this.aB(b):t}},
gm(a){return this.b==null?this.c.a:this.P().length},
gB(a){return this.gm(0)===0},
gn(){if(this.b==null){var t=this.c
return new A.L(t,A.q(t).h("L<1>"))}return new A.bD(this)},
H(a){if(this.b==null)return this.c.H(a)
return Object.prototype.hasOwnProperty.call(this.a,a)},
A(a,b){var t,s,r,q,p=this
u.cQ.a(b)
if(p.b==null)return p.c.A(0,b)
t=p.P()
for(s=0;s<t.length;++s){r=t[s]
q=p.b[r]
if(typeof q=="undefined"){q=A.cb(p.a[r])
p.b[r]=q}b.$2(r,q)
if(t!==p.c)throw A.f(A.a_(p))}},
P(){var t=u.aL.a(this.c)
if(t==null)t=this.c=A.l(Object.keys(this.a),u.s)
return t},
aB(a){var t
if(!Object.prototype.hasOwnProperty.call(this.a,a))return null
t=A.cb(this.a[a])
return this.b[a]=t}}
A.bD.prototype={
gm(a){return this.a.gm(0)},
S(a,b){var t=this.a
if(t.b==null)t=t.gn().S(0,b)
else{t=t.P()
if(!(b<t.length))return A.e(t,b)
t=t[b]}return t},
gC(a){var t=this.a
if(t.b==null){t=t.gn()
t=t.gC(t)}else{t=t.P()
t=new J.a7(t,t.length,A.O(t).h("a7<1>"))}return t},
G(a,b){return this.a.H(b)}}
A.bd.prototype={}
A.bf.prototype={}
A.aJ.prototype={
j(a){var t=A.aa(this.a)
return(this.b!=null?"Converting object to an encodable object failed:":"Converting object did not return an encodable object:")+" "+t}}
A.bo.prototype={
j(a){return"Cyclic error in JSON stringify"}}
A.bN.prototype={
aH(a,b){var t=A.fk(a,this.gaI().a)
return t},
T(a,b){var t=A.ev(a,this.gaJ().b,null)
return t},
gaJ(){return B.H},
gaI(){return B.G}}
A.bP.prototype={}
A.bO.prototype={}
A.c5.prototype={
al(a){var t,s,r,q,p,o,n=a.length
for(t=this.c,s=0,r=0;r<n;++r){q=a.charCodeAt(r)
if(q>92){if(q>=55296){p=q&64512
if(p===55296){o=r+1
o=!(o<n&&(a.charCodeAt(o)&64512)===56320)}else o=!1
if(!o)if(p===56320){p=r-1
p=!(p>=0&&(a.charCodeAt(p)&64512)===55296)}else p=!1
else p=!0
if(p){if(r>s)t.a+=B.e.K(a,s,r)
s=r+1
p=A.x(92)
t.a+=p
p=A.x(117)
t.a+=p
p=A.x(100)
t.a+=p
p=q>>>8&15
p=A.x(p<10?48+p:87+p)
t.a+=p
p=q>>>4&15
p=A.x(p<10?48+p:87+p)
t.a+=p
p=q&15
p=A.x(p<10?48+p:87+p)
t.a+=p}}continue}if(q<32){if(r>s)t.a+=B.e.K(a,s,r)
s=r+1
p=A.x(92)
t.a+=p
switch(q){case 8:p=A.x(98)
t.a+=p
break
case 9:p=A.x(116)
t.a+=p
break
case 10:p=A.x(110)
t.a+=p
break
case 12:p=A.x(102)
t.a+=p
break
case 13:p=A.x(114)
t.a+=p
break
default:p=A.x(117)
t.a+=p
p=A.x(48)
t.a=(t.a+=p)+p
p=q>>>4&15
p=A.x(p<10?48+p:87+p)
t.a+=p
p=q&15
p=A.x(p<10?48+p:87+p)
t.a+=p
break}}else if(q===34||q===92){if(r>s)t.a+=B.e.K(a,s,r)
s=r+1
p=A.x(92)
t.a+=p
p=A.x(q)
t.a+=p}}if(s===0)t.a+=a
else if(s<n)t.a+=B.e.K(a,s,n)},
W(a){var t,s,r,q
for(t=this.a,s=t.length,r=0;r<s;++r){q=t[r]
if(a==null?q==null:a===q)throw A.f(new A.bo(a,null))}B.c.p(t,a)},
V(a){var t,s,r,q,p=this
if(p.ak(a))return
p.W(a)
try{t=p.b.$1(a)
if(!p.ak(t)){r=A.cX(a,null,p.gaa())
throw A.f(r)}r=p.a
if(0>=r.length)return A.e(r,-1)
r.pop()}catch(q){s=A.cG(q)
r=A.cX(a,s,p.gaa())
throw A.f(r)}},
ak(a){var t,s,r=this
if(typeof a=="number"){if(!isFinite(a))return!1
r.c.a+=B.d.j(a)
return!0}else if(a===!0){r.c.a+="true"
return!0}else if(a===!1){r.c.a+="false"
return!0}else if(a==null){r.c.a+="null"
return!0}else if(typeof a=="string"){t=r.c
t.a+='"'
r.al(a)
t.a+='"'
return!0}else if(u.j.b(a)){r.W(a)
r.aS(a)
t=r.a
if(0>=t.length)return A.e(t,-1)
t.pop()
return!0}else if(u.r.b(a)){r.W(a)
s=r.aT(a)
t=r.a
if(0>=t.length)return A.e(t,-1)
t.pop()
return s}else return!1},
aS(a){var t,s,r=this.c
r.a+="["
t=a.length
if(t!==0){if(0>=t)return A.e(a,0)
this.V(a[0])
for(s=1;s<a.length;++s){r.a+=","
this.V(a[s])}}r.a+="]"},
aT(a){var t,s,r,q,p,o,n=this,m={}
if(a.gB(a)){n.c.a+="{}"
return!0}t=a.gm(a)*2
s=A.cY(t,null,u.X)
r=m.a=0
m.b=!0
a.A(0,new A.c6(m,s))
if(!m.b)return!1
q=n.c
q.a+="{"
for(p='"';r<t;r+=2,p=',"'){q.a+=p
n.al(A.B(s[r]))
q.a+='":'
o=r+1
if(!(o<t))return A.e(s,o)
n.V(s[o])}q.a+="}"
return!0}}
A.c6.prototype={
$2(a,b){var t,s
if(typeof a!="string")this.a.b=!1
t=this.b
s=this.a
B.c.l(t,s.a++,a)
B.c.l(t,s.a++,b)},
$S:0}
A.c4.prototype={
gaa(){var t=this.c.a
return t.charCodeAt(0)==0?t:t}}
A.bS.prototype={
$2(a,b){var t,s,r
u.Q.a(a)
t=this.b
s=this.a
r=(t.a+=s.a)+a.a
t.a=r
t.a=r+": "
r=A.aa(b)
t.a+=r
s.a=", "},
$S:4}
A.bK.prototype={
$0(){var t=this
return A.aC(A.Y("("+t.a+", "+t.b+", "+t.c+", "+t.d+", "+t.e+", "+t.f+", "+t.r+", "+t.w+")"))},
$S:5}
A.a0.prototype={
F(a,b){var t
if(b==null)return!1
t=!1
if(b instanceof A.a0)if(this.a===b.a)t=this.b===b.b
return t},
gt(a){return A.ct(this.a,this.b,B.b,B.b,B.b,B.b,B.b,B.b,B.b,B.b,B.b,B.b,B.b,B.b,B.b,B.b,B.b,B.b)},
M(a,b){var t
u.k.a(b)
t=B.a.M(this.a,b.a)
if(t!==0)return t
return B.a.M(this.b,b.b)},
j(a){var t=this,s=A.e6(A.bY(t)),r=A.bg(A.bX(t)),q=A.bg(A.bW(t)),p=A.bg(A.ej(t)),o=A.bg(A.el(t)),n=A.bg(A.em(t)),m=A.cP(A.ek(t)),l=t.b,k=l===0?"":A.cP(l)
return s+"-"+r+"-"+q+" "+p+":"+o+":"+n+"."+m+k+"Z"},
$iJ:1}
A.n.prototype={}
A.b9.prototype={
j(a){var t=this.a
if(t!=null)return"Assertion failed: "+A.aa(t)
return"Assertion failed"}}
A.aT.prototype={}
A.R.prototype={
gZ(){return"Invalid argument"+(!this.a?"(s)":"")},
gY(){return""},
j(a){var t=this,s=t.c,r=s==null?"":" ("+s+")",q=t.d,p=q==null?"":": "+q,o=t.gZ()+r+p
if(!t.a)return o
return o+t.gY()+": "+A.aa(t.ga2())},
ga2(){return this.b}}
A.aP.prototype={
ga2(){return A.cy(this.b)},
gZ(){return"RangeError"},
gY(){var t,s=this.e,r=this.f
if(s==null)t=r!=null?": Not less than or equal to "+A.o(r):""
else if(r==null)t=": Not greater than or equal to "+A.o(s)
else if(r>s)t=": Not in inclusive range "+A.o(s)+".."+A.o(r)
else t=r<s?": Valid value range is empty":": Only valid value is "+A.o(s)
return t}}
A.bh.prototype={
ga2(){return A.W(this.b)},
gZ(){return"RangeError"},
gY(){if(A.W(this.b)<0)return": index must not be negative"
var t=this.f
if(t===0)return": no indices are valid"
return": index should be less than "+t},
gm(a){return this.f}}
A.bs.prototype={
j(a){var t,s,r,q,p,o,n,m,l=this,k={},j=new A.ae("")
k.a=""
t=l.c
for(s=t.length,r=0,q="",p="";r<s;++r,p=", "){o=t[r]
j.a=q+p
q=A.aa(o)
q=j.a+=q
k.a=", "}l.d.A(0,new A.bS(k,j))
n=A.aa(l.a)
m=j.j(0)
return"NoSuchMethodError: method not found: '"+l.b.a+"'\nReceiver: "+n+"\nArguments: ["+m+"]"}}
A.aU.prototype={
j(a){return"Unsupported operation: "+this.a}}
A.bw.prototype={
j(a){return"Bad state: "+this.a}}
A.be.prototype={
j(a){var t=this.a
if(t==null)return"Concurrent modification during iteration."
return"Concurrent modification during iteration: "+A.aa(t)+"."}}
A.aS.prototype={
j(a){return"Stack Overflow"},
$in:1}
A.c3.prototype={
j(a){return"Exception: "+this.a}}
A.bL.prototype={
j(a){var t=this.a,s=""!==t?"FormatException: "+t:"FormatException"
return s}}
A.h.prototype={
G(a,b){var t
for(t=this.gC(this);t.q();)if(J.Q(t.gu(),b))return!0
return!1},
gm(a){var t,s=this.gC(this)
for(t=0;s.q();)++t
return t},
S(a,b){var t,s
A.eo(b,"index")
t=this.gC(this)
for(s=b;t.q();){if(s===0)return t.gu();--s}throw A.f(A.cR(b,b-s,this,"index"))},
j(a){return A.e7(this,"(",")")}}
A.aM.prototype={
gt(a){return A.j.prototype.gt.call(this,0)},
j(a){return"null"}}
A.j.prototype={$ij:1,
F(a,b){return this===b},
gt(a){return A.aO(this)},
j(a){return"Instance of '"+A.bt(this)+"'"},
ag(a,b){throw A.f(A.d0(this,u.o.a(b)))},
gJ(a){return A.fF(this)},
toString(){return this.j(this)}}
A.ae.prototype={
gm(a){return this.a.length},
j(a){var t=this.a
return t.charCodeAt(0)==0?t:t},
$ies:1}
A.cd.prototype={
$1(a){return B.d.O(A.b6(this.a.k(0,a)))},
$S:6}
A.ci.prototype={
$6(a,b,c,d,e,f){return A.fs(A.W(a),A.W(b),A.W(c),A.W(d),A.W(e),A.B(f))},
$C:"$6",
$R:6,
$S:7}
A.cj.prototype={
$1(a){return A.fC(A.B(a))},
$S:1}
A.ck.prototype={
$1(a){return B.e.aj(A.B(a))},
$S:1}
A.cl.prototype={
$0(){var t,s,r,q,p,o,n,m,l,k=A.aq(u.S,u.a),j=A.dD(this.a)
if(j.length===0)return k
for(t=j.split(";"),s=t.length,r=u.s,q=u.N,p=0;p<s;++p){o=t[p].split(":")
n=o.length
if(0>=n)return A.e(o,0)
m=B.e.N("\u7532\u4e59\u4e19\u4e01\u620a\u5df1\u5e9a\u8f9b\u58ec\u7678",o[0])
if(1>=n)return A.e(o,1)
l=A.cZ(A.l(o[1].split(","),r),!1,q)
l.$flags=3
k.l(0,m,l)}return k},
$S:8}
A.br.prototype={}
A.cg.prototype={
$1(a){return B.c.aE(this.a,new A.cf(u.q.a(a)))},
$S:9}
A.cf.prototype={
$1(a){var t,s
A.dl(a)
t=this.a
s=t.length
if(0>=s)return A.e(t,0)
if(t[0]<=a){if(1>=s)return A.e(t,1)
t=a<t[1]}else t=!1
return t},
$S:10}
A.bq.prototype={
j(a){var t=this,s=t.d?"\u958f":""
return""+t.a+"\u5e74"+s+t.b+"\u6708"+t.c+"\u65e5"}}
A.as.prototype={
san(a){this.e=u.a.a(a)},
sam(a){this.f=u.J.a(a)},
saG(a){this.r=u.cl.a(a)}}
A.aR.prototype={
ai(){var t=this,s=u.N
return A.E(["geng",t.a,"wu",t.c,"ren",t.d,"gui",t.e,"lateZi",t.f,"leap",t.r,"huoLing",t.w,"kuiyue",t.x,"tianma",t.y,"xiaoxian",t.z,"shenshaRule",t.Q,"yearSwitch",t.as,"flowStarLevel",t.at,"brightnessSchool",t.ax,"chartMode",t.CW,"childhood",t.ay,"multipleBirthPalace",t.ch,"customSihua",t.b],s,s)},
F(a,b){var t,s=this
if(b==null)return!1
if(s!==b)t=b instanceof A.aR&&s.a===b.a&&s.c===b.c&&s.d===b.d&&s.e===b.e&&s.f===b.f&&s.r===b.r&&s.w===b.w&&s.x===b.x&&s.y===b.y&&s.z===b.z&&s.Q===b.Q&&s.as===b.as&&s.at===b.at&&s.ax===b.ax&&s.CW===b.CW&&s.ay===b.ay&&s.ch===b.ch&&s.b===b.b
else t=!0
return t},
gt(a){var t=this
return A.ct(t.a,t.c,t.d,t.e,t.f,t.r,t.w,t.x,t.y,t.z,t.Q,t.as,t.at,t.ax,t.CW,t.ay,t.ch,t.b)}}
A.bZ.prototype={
$3(a,b,c){var t
u.W.a(b)
t=this.a.k(0,a)
return typeof t=="string"&&J.dV(b,t)?t:c},
$S:11}
A.bJ.prototype={}
A.ch.prototype={
$0(){return A.cF(A.ce(this.a-1,3,20,12)+319.586925,315)},
$S:12}
A.cc.prototype={
$1(a){var t,s,r,q,p,o,n,m,l,k,j,i,h=this
if(!(a<12))return A.e("\u5b50\u4e11\u5bc5\u536f\u8fb0\u5df3\u5348\u672a\u7533\u9149\u620c\u4ea5",a)
t="\u5b50\u4e11\u5bc5\u536f\u8fb0\u5df3\u5348\u672a\u7533\u9149\u620c\u4ea5"[a]
s=h.a[a]
if(!(s>=0&&s<10))return A.e("\u7532\u4e59\u4e19\u4e01\u620a\u5df1\u5e9a\u8f9b\u58ec\u7678",s)
r=u.s
q=u.N
p=A.aq(q,q)
o=new A.as(a,t,"\u7532\u4e59\u4e19\u4e01\u620a\u5df1\u5e9a\u8f9b\u58ec\u7678"[s],B.j[B.a.i(h.b-a,12)],A.l([],r),A.aq(q,q),p)
r=A.l([],r)
for(t=h.c,s=new A.S(t,t.r,t.e,A.q(t).h("S<1>"));s.q();){n=s.d
if(t.k(0,n)===a)r.push(n)}o.san(r)
s=A.aq(q,q)
for(r=h.d,q=new A.S(r,r.r,r.e,A.q(r).h("S<1>"));q.q();){n=q.d
if(t.k(0,r.k(0,n))===a){m=r.k(0,n)
m.toString
s.l(0,m,n)}}o.sam(s)
l=h.e.ax==="\u4e2d\u5dde"?B.a7:B.ae
for(t=o.e,s=t.length,k=0;k<t.length;t.length===s||(0,A.aB)(t),++k){j=t[k]
i=l.k(0,j)
if(i!=null){if(!(a<i.length))return A.e(i,a)
r=i[a]!=="-"}else r=!1
if(r){if(!(a<i.length))return A.e(i,a)
p.l(0,j,i[a])}}return o},
$S:13};(function aliases(){var t=J.a1.prototype
t.ap=t.j})();(function installTearOffs(){var t=hunkHelpers._static_2,s=hunkHelpers._instance_1i,r=hunkHelpers._static_1
t(J,"f6","cV",14)
s(J.m.prototype,"gaF","G",2)
r(A,"fx","eY",15)})();(function inheritance(){var t=hunkHelpers.mixin,s=hunkHelpers.inherit,r=hunkHelpers.inheritMany
s(A.j,null)
r(A.j,[A.cp,J.bi,A.aQ,J.a7,A.h,A.aD,A.r,A.Z,A.n,A.c_,A.aK,A.T,A.a4,A.ar,A.am,A.aX,A.bl,A.c0,A.bT,A.c8,A.bQ,A.S,A.N,A.bB,A.bF,A.au,A.bE,A.aZ,A.b5,A.bd,A.bf,A.c5,A.a0,A.aS,A.c3,A.bL,A.aM,A.ae,A.br,A.bq,A.as,A.aR,A.bJ])
r(J.bi,[J.bk,J.aG,J.ap,J.an,J.ac])
r(J.ap,[J.a1,J.m])
r(J.a1,[J.bU,J.a3,J.aH])
s(J.bj,A.aQ)
s(J.bM,J.m)
r(J.an,[J.aF,J.bm])
r(A.h,[A.aw,A.u,A.aW])
s(A.a8,A.aw)
s(A.aV,A.a8)
r(A.r,[A.a9,A.K,A.bC])
r(A.Z,[A.bc,A.bb,A.by,A.cd,A.ci,A.cj,A.ck,A.cg,A.cf,A.bZ,A.cc])
r(A.bc,[A.bI,A.bV,A.bR,A.c6,A.bS])
r(A.n,[A.bp,A.aT,A.bn,A.bz,A.bv,A.bA,A.aJ,A.b9,A.R,A.bs,A.aU,A.bw,A.be])
r(A.u,[A.M,A.L])
r(A.M,[A.ad,A.bD])
s(A.ax,A.a4)
s(A.c,A.ax)
s(A.ay,A.ar)
s(A.af,A.ay)
s(A.aE,A.af)
r(A.am,[A.k,A.C])
s(A.aN,A.aT)
r(A.by,[A.bx,A.al])
s(A.aI,A.K)
s(A.b0,A.bA)
s(A.b_,A.au)
s(A.aY,A.b_)
s(A.bo,A.aJ)
s(A.bN,A.bd)
r(A.bf,[A.bP,A.bO])
s(A.c4,A.c5)
r(A.bb,[A.bK,A.cl,A.ch])
r(A.R,[A.aP,A.bh])
t(A.ay,A.b5)})()
var v={G:typeof self!="undefined"?self:globalThis,typeUniverse:{eC:new Map(),tR:{},eT:{},tPV:{},sEA:[]},mangledGlobalNames:{i:"int",w:"double",D:"num",d:"String",H:"bool",aM:"Null",v:"List",j:"Object",p:"Map",ao:"JSObject"},mangledNames:{},types:["~(j?,j?)","d(d)","H(j?)","~(d,@)","~(av,@)","0&()","i(d)","d(i,i,i,i,i,d)","p<i,v<d>>()","H(v<w>)","H(w)","d(d,h<d>,d)","w()","as(i)","i(@,@)","@(@)"],arrayRti:Symbol("$ti"),rttc:{"3;":(a,b,c)=>d=>d instanceof A.c&&a.b(d.a)&&b.b(d.b)&&c.b(d.c)}}
A.eK(v.typeUniverse,JSON.parse('{"aH":"a1","bU":"a1","a3":"a1","bk":{"H":[],"U":[]},"aG":{"U":[]},"ap":{"ao":[]},"a1":{"ao":[]},"m":{"v":["1"],"u":["1"],"ao":[],"h":["1"]},"bj":{"aQ":[]},"bM":{"m":["1"],"v":["1"],"u":["1"],"ao":[],"h":["1"]},"a7":{"P":["1"]},"an":{"w":[],"D":[],"J":["D"]},"aF":{"w":[],"i":[],"D":[],"J":["D"],"U":[]},"bm":{"w":[],"D":[],"J":["D"],"U":[]},"ac":{"d":[],"J":["d"],"d1":[],"U":[]},"aw":{"h":["2"]},"aD":{"P":["2"]},"a8":{"aw":["1","2"],"h":["2"],"h.E":"2"},"aV":{"a8":["1","2"],"aw":["1","2"],"u":["2"],"h":["2"],"h.E":"2"},"a9":{"r":["3","4"],"p":["3","4"],"r.K":"3","r.V":"4"},"bp":{"n":[]},"u":{"h":["1"]},"M":{"u":["1"],"h":["1"]},"aK":{"P":["1"]},"ad":{"M":["2"],"u":["2"],"h":["2"],"M.E":"2","h.E":"2"},"T":{"av":[]},"c":{"ax":[],"a4":[]},"aE":{"af":["1","2"],"ay":["1","2"],"ar":["1","2"],"b5":["1","2"],"p":["1","2"]},"am":{"p":["1","2"]},"k":{"am":["1","2"],"p":["1","2"]},"aW":{"h":["1"],"h.E":"1"},"aX":{"P":["1"]},"C":{"am":["1","2"],"p":["1","2"]},"bl":{"cS":[]},"aN":{"n":[]},"bn":{"n":[]},"bz":{"n":[]},"Z":{"ab":[]},"bb":{"ab":[]},"bc":{"ab":[]},"by":{"ab":[]},"bx":{"ab":[]},"al":{"ab":[]},"bv":{"n":[]},"K":{"r":["1","2"],"cr":["1","2"],"p":["1","2"],"r.K":"1","r.V":"2"},"L":{"u":["1"],"h":["1"],"h.E":"1"},"S":{"P":["1"]},"aI":{"K":["1","2"],"r":["1","2"],"cr":["1","2"],"p":["1","2"],"r.K":"1","r.V":"2"},"ax":{"a4":[]},"bA":{"n":[]},"b0":{"n":[]},"aY":{"au":["1"],"u":["1"],"h":["1"]},"aZ":{"P":["1"]},"r":{"p":["1","2"]},"ar":{"p":["1","2"]},"af":{"ay":["1","2"],"ar":["1","2"],"b5":["1","2"],"p":["1","2"]},"au":{"u":["1"],"h":["1"]},"b_":{"au":["1"],"u":["1"],"h":["1"]},"bC":{"r":["d","@"],"p":["d","@"],"r.K":"d","r.V":"@"},"bD":{"M":["d"],"u":["d"],"h":["d"],"M.E":"d","h.E":"d"},"aJ":{"n":[]},"bo":{"n":[]},"a0":{"J":["a0"]},"w":{"D":[],"J":["D"]},"i":{"D":[],"J":["D"]},"v":{"u":["1"],"h":["1"]},"D":{"J":["D"]},"d":{"J":["d"],"d1":[]},"b9":{"n":[]},"aT":{"n":[]},"R":{"n":[]},"aP":{"n":[]},"bh":{"n":[]},"bs":{"n":[]},"aU":{"n":[]},"bw":{"n":[]},"be":{"n":[]},"aS":{"n":[]},"ae":{"es":[]}}'))
A.eJ(v.typeUniverse,JSON.parse('{"b_":1,"bd":2,"bf":2}'))
var u=(function rtii(){var t=A.a6
return{U:t("J<@>"),_:t("aE<av,@>"),w:t("k<d,d>"),M:t("k<d,v<d>>"),k:t("a0"),O:t("u<@>"),V:t("n"),Z:t("ab"),D:t("C<i,i>"),o:t("cS"),W:t("h<d>"),c:t("h<@>"),p:t("m<v<w>>"),f:t("m<br>"),d:t("m<p<d,j?>>"),G:t("m<j>"),C:t("m<+(w,w,w)>"),s:t("m<d>"),n:t("m<w>"),b:t("m<@>"),t:t("m<i>"),T:t("aG"),m:t("ao"),g:t("aH"),B:t("K<av,@>"),a:t("v<d>"),q:t("v<w>"),j:t("v<@>"),J:t("p<d,d>"),l:t("p<d,@>"),r:t("p<@,@>"),v:t("p<d,j?>"),e:t("ad<d,d>"),P:t("aM"),K:t("j"),x:t("as"),L:t("fZ"),F:t("+()"),N:t("d"),A:t("d(d)"),Q:t("av"),R:t("U"),E:t("a3"),y:t("H"),i:t("w"),z:t("@"),S:t("i"),bc:t("cQ<aM>?"),aQ:t("ao?"),aL:t("v<@>?"),cl:t("v<i>?"),h:t("p<d,@>?"),Y:t("p<@,@>?"),X:t("j?"),aD:t("d?"),c8:t("bE?"),u:t("H?"),I:t("w?"),a3:t("i?"),ae:t("D?"),H:t("D"),cQ:t("~(d,@)")}})();(function constants(){var t=hunkHelpers.makeConstList
B.E=J.bi.prototype
B.c=J.m.prototype
B.a=J.aF.prototype
B.d=J.an.prototype
B.e=J.ac.prototype
B.F=J.ap.prototype
B.D=function getTagFallback(o) {
  var s = Object.prototype.toString.call(o);
  return s.substring(8, s.length - 1);
}
B.f=new A.bN()
B.b=new A.c_()
B.l=new A.c8()
B.G=new A.bO(null)
B.H=new A.bP(null)
B.I=t([2,6],u.t)
B.h=t(["\u91d1","\u706b","\u6728","\u571f","\u91d1","\u706b","\u6c34","\u571f","\u91d1","\u6728","\u6c34","\u571f","\u706b","\u6728","\u6c34","\u91d1","\u706b","\u6728","\u571f","\u91d1","\u706b","\u6c34","\u571f","\u91d1","\u6728","\u6c34","\u571f","\u706b","\u6728","\u6c34"],u.s)
B.j=t(["\u547d\u5bae","\u5144\u5f1f","\u592b\u59bb","\u5b50\u5973","\u8ca1\u5e1b","\u75be\u5384","\u9077\u79fb","\u4ea4\u53cb","\u5b98\u797f","\u7530\u5b85","\u798f\u5fb7","\u7236\u6bcd"],u.s)
B.Q=t(["\u7d2b\u5fae","\u5929\u6a5f","\u592a\u967d","\u6b66\u66f2","\u5929\u540c","\u5ec9\u8c9e","\u5929\u5e9c","\u592a\u9670","\u8caa\u72fc","\u5de8\u9580","\u5929\u76f8","\u5929\u6881","\u4e03\u6bba","\u7834\u8ecd","\u5de6\u8f14","\u53f3\u5f3c","\u6587\u660c","\u6587\u66f2"],u.s)
B.aZ=new A.c(1,3.14,0)
B.R=t([B.aZ],u.C)
B.t=t([],u.b)
B.aG=new A.c(175347046,0,0)
B.b0=new A.c(3341656,4.6692568,6283.07585)
B.b1=new A.c(34894,4.6261,12566.1517)
B.bG=new A.c(3497,2.7441,5753.3849)
B.bl=new A.c(3418,2.8289,3.5231)
B.bn=new A.c(3136,3.6277,77713.7715)
B.b3=new A.c(2676,4.4181,7860.4194)
B.bz=new A.c(2343,6.1352,3930.2097)
B.bo=new A.c(1324,0.7425,11506.7698)
B.bC=new A.c(1273,2.0371,529.691)
B.ba=new A.c(1199,1.1096,1577.3435)
B.bj=new A.c(990,5.233,5884.927)
B.b_=new A.c(902,2.045,26.298)
B.bf=new A.c(857,3.508,398.149)
B.b6=new A.c(780,1.179,5223.694)
B.bF=new A.c(753,2.533,5507.553)
B.b8=new A.c(505,4.583,18849.228)
B.aH=new A.c(492,4.205,775.523)
B.bA=new A.c(357,2.92,0.067)
B.aK=new A.c(317,5.849,11790.629)
B.bv=new A.c(284,1.899,796.298)
B.aL=new A.c(271,0.315,10977.079)
B.bE=new A.c(243,0.345,5486.778)
B.by=new A.c(206,4.806,2544.314)
B.aM=new A.c(205,1.869,5573.143)
B.b2=new A.c(202,2.458,6069.777)
B.bb=new A.c(156,0.833,213.299)
B.b7=new A.c(132,3.411,2942.463)
B.bh=new A.c(126,1.083,20.775)
B.bw=new A.c(115,0.645,0.98)
B.bH=new A.c(103,0.636,4694.003)
B.bp=new A.c(102,0.976,15720.839)
B.bB=new A.c(102,4.267,7.114)
B.aR=new A.c(99,6.21,2146.17)
B.b5=new A.c(98,0.68,155.42)
B.aY=new A.c(86,5.98,161000.69)
B.aF=new A.c(85,1.3,6275.96)
B.b9=new A.c(85,3.67,71430.7)
B.be=new A.c(80,1.81,17260.15)
B.aX=new A.c(79,3.04,12036.46)
B.S=t([B.aG,B.b0,B.b1,B.bG,B.bl,B.bn,B.b3,B.bz,B.bo,B.bC,B.ba,B.bj,B.b_,B.bf,B.b6,B.bF,B.b8,B.aH,B.bA,B.aK,B.bv,B.aL,B.bE,B.by,B.aM,B.b2,B.bb,B.b7,B.bh,B.bw,B.bH,B.bp,B.bB,B.aR,B.b5,B.aY,B.aF,B.b9,B.be,B.aX],u.C)
B.aI=new A.c(114,3.142,0)
B.bg=new A.c(8,4.13,6283.08)
B.U=t([B.aI,B.bg],u.C)
B.aO=new A.c(628331966747,0,0)
B.bx=new A.c(206059,2.678235,6283.07585)
B.bd=new A.c(4303,2.6351,12566.1517)
B.aS=new A.c(425,1.59,3.523)
B.b4=new A.c(119,5.796,26.298)
B.aQ=new A.c(109,2.966,1577.344)
B.aW=new A.c(93,2.59,18849.23)
B.bc=new A.c(72,1.14,529.69)
B.bi=new A.c(68,1.87,398.15)
B.bt=new A.c(67,4.41,5507.55)
B.bk=new A.c(59,2.89,5223.69)
B.aV=new A.c(56,2.17,155.42)
B.bu=new A.c(45,0.4,796.3)
B.aT=new A.c(36,0.47,775.52)
B.X=t([B.aO,B.bx,B.bd,B.aS,B.b4,B.aQ,B.aW,B.bc,B.bi,B.bt,B.bk,B.aV,B.bu,B.aT],u.C)
B.aU=new A.c(289,5.844,6283.076)
B.aJ=new A.c(35,0,0)
B.bm=new A.c(17,5.49,12566.15)
B.Y=t([B.aU,B.aJ,B.bm],u.C)
B.a_=t([0,2,4,6,8],u.t)
B.aN=new A.c(52919,0,0)
B.bD=new A.c(8720,1.0721,6283.0758)
B.bq=new A.c(309,0.867,12566.152)
B.bs=new A.c(27,0.05,3.52)
B.aP=new A.c(16,5.19,26.3)
B.br=new A.c(16,3.68,155.42)
B.a0=t([B.aN,B.bD,B.bq,B.bs,B.aP,B.br],u.C)
B.k=new A.C([0,2,1,3,2,5,4,5,3,6,5,6,6,8,7,9,8,11,9,0],u.D)
B.ao={"\u8caa\u9670\u53f3\u6a5f":0,"\u8caa\u9670\u967d\u6a5f":1}
B.u=t(["\u8caa\u72fc","\u592a\u9670","\u53f3\u5f3c","\u5929\u6a5f"],u.s)
B.N=t(["\u8caa\u72fc","\u592a\u9670","\u592a\u967d","\u5929\u6a5f"],u.s)
B.v=new A.k(B.ao,[B.u,B.N],u.M)
B.P=t(["\u5ec9\u8c9e","\u7834\u8ecd","\u6b66\u66f2","\u592a\u967d"],u.s)
B.W=t(["\u5929\u6a5f","\u5929\u6881","\u7d2b\u5fae","\u592a\u9670"],u.s)
B.T=t(["\u5929\u540c","\u5929\u6a5f","\u6587\u660c","\u5ec9\u8c9e"],u.s)
B.V=t(["\u592a\u9670","\u5929\u540c","\u5929\u6a5f","\u5de8\u9580"],u.s)
B.L=t(["\u6b66\u66f2","\u8caa\u72fc","\u5929\u6881","\u6587\u66f2"],u.s)
B.q=t(["\u592a\u967d","\u6b66\u66f2","\u5929\u540c","\u5929\u76f8"],u.s)
B.Z=t(["\u5de8\u9580","\u592a\u967d","\u6587\u66f2","\u6587\u660c"],u.s)
B.p=t(["\u5929\u6881","\u7d2b\u5fae","\u5de6\u8f14","\u6b66\u66f2"],u.s)
B.r=t(["\u7834\u8ecd","\u5de8\u9580","\u592a\u9670","\u8caa\u72fc"],u.s)
B.a1=new A.C([0,B.P,1,B.W,2,B.T,3,B.V,4,B.u,5,B.L,6,B.q,7,B.Z,8,B.p,9,B.r],A.a6("C<i,v<d>>"))
B.az={"\u9694\u65e5":0,"\u7576\u65e5":1}
B.a2=new A.k(B.az,["\u665a\u5b50\u6642\uff0823:00 \u5f8c\uff09\u65e5\u671f\u7b97\u9694\u5929\uff08\u5927\u8015\u8b1b\u7fa9\uff09","\u665a\u5b50\u6642\u4ecd\u7528\u7576\u5929\u65e5\u671f\uff0c\u6642\u8fb0\u540c\u70ba\u5b50\u6642"],u.w)
B.ax={"\u5e74\u99ac":0,"\u6708\u99ac":1}
B.a3=new A.k(B.ax,["\u4f9d\u751f\u5e74\u5730\u652f\u4e09\u5408\u8d77\u5929\u99ac\uff08\u901a\u884c\uff09","\u4f9d\u751f\u6708\u5730\u652f\u4e09\u5408\u8d77\u5929\u99ac\uff08\u5bc5\u6708\u7533\u3001\u536f\u6708\u5df3\u2026\uff09"],u.w)
B.as={"\u7834\u5de8\u9670\u8caa":0,"\u7834\u5de8\u967d\u8caa":1}
B.O=t(["\u7834\u8ecd","\u5de8\u9580","\u592a\u967d","\u8caa\u72fc"],u.s)
B.w=new A.k(B.as,[B.r,B.O],u.M)
B.aA={"\u6c34\u4e8c\u5c40":0,"\u6728\u4e09\u5c40":1,"\u91d1\u56db\u5c40":2,"\u571f\u4e94\u5c40":3,"\u706b\u516d\u5c40":4}
B.x=new A.k(B.aA,[2,3,4,5,6],A.a6("k<d,i>"))
B.at={"\u6b63\u6708\u521d\u4e00":0,"\u7acb\u6625":1}
B.a4=new A.k(B.at,["\u5e74\u5e72\u652f\u8207\u5b89\u661f\u4ee5\u8fb2\u66c6\u6b63\u6708\u521d\u4e00\u70ba\u754c\uff08\u50b3\u7d71\u7d2b\u5fae\u901a\u884c\uff09","\u4f9d\u592a\u967d\u5230\u9054\u9ec3\u7d93 315\xb0 \u7acb\u6625\u6642\u523b\u63db\u5e74\u5e72\u652f\uff08\u90e8\u5206\u6d3e\u5225\uff0f\u8207\u516b\u5b57\u540c\u6b65\uff09"],u.w)
B.au={"\u6881\u7d2b\u5de6\u6b66":0,"\u6881\u7d2b\u5e9c\u6b66":1}
B.M=t(["\u5929\u6881","\u7d2b\u5fae","\u5929\u5e9c","\u6b66\u66f2"],u.s)
B.y=new A.k(B.au,[B.p,B.M],u.M)
B.aq={"\u901a\u884c\u9806\u6578":0,"\u9670\u967d\u9806\u9006":1}
B.a5=new A.k(B.aq,["\u5929\u624d\u5929\u58fd\u9806\u6578\u5e74\u652f\uff1b\u4e09\u53f0\u9806\u6578\u3001\u516b\u5ea7\u9006\u6578\u751f\u65e5\uff08\u5168\u66f8\uff0f\u4e2d\u5dde\uff09","\u5929\u624d\u5929\u58fd\u53ca\u4e09\u53f0\u516b\u5ea7\u7686\u4f9d\u967d\u7537\u9670\u5973\u9806\u3001\u9670\u7537\u967d\u5973\u9006"],u.w)
B.am={"\u5168\u66f8":0,"\u4e2d\u5dde":1}
B.a6=new A.k(B.am,["\u4f9d\u300a\u7d2b\u5fae\u6597\u6578\u5168\u66f8\u300b\u50b3\u7d71\u5edf\u65fa\u5229\u9677\u8868\uff08\u542b 14 \u4e3b\u661f\uff0b\u6838\u5fc3\u8f14\u715e\uff0b\u91cd\u8981\u96dc\u66dc\u5171 60 \u661f\uff0c\u9810\u8a2d\uff09","\u4f9d\u4e2d\u5dde\u6d3e\u4e94\u6a94\u5236\uff08\u5edf\u65fa\u5e73\u9592\u9677\uff09\u8abf\u6574\u5f8c\u4eae\u5ea6\u8868\uff08\u542b 14 \u4e3b\u661f\uff0b\u516d\u5409\u516d\u715e\uff0b\u797f\u99ac\uff09"],u.w)
B.av={"\u7d2b\u5fae":0,"\u5929\u6a5f":1,"\u592a\u967d":2,"\u6b66\u66f2":3,"\u5929\u540c":4,"\u5ec9\u8c9e":5,"\u5929\u5e9c":6,"\u592a\u9670":7,"\u8caa\u72fc":8,"\u5de8\u9580":9,"\u5929\u76f8":10,"\u5929\u6881":11,"\u4e03\u6bba":12,"\u7834\u8ecd":13,"\u5de6\u8f14":14,"\u53f3\u5f3c":15,"\u6587\u660c":16,"\u6587\u66f2":17,"\u5929\u9b41":18,"\u5929\u925e":19,"\u797f\u5b58":20,"\u5929\u99ac":21,"\u706b\u661f":22,"\u9234\u661f":23,"\u64ce\u7f8a":24,"\u9640\u7f85":25,"\u5730\u7a7a":26,"\u5730\u52ab":27}
B.a7=new A.k(B.av,["\u5e73\u5edf\u5edf\u65fa\u9677\u65fa\u5edf\u5edf\u65fa\u5e73\u9592\u65fa","\u5edf\u9677\u65fa\u65fa\u5edf\u5e73\u5edf\u9677\u5e73\u65fa\u5edf\u5e73","\u9677\u9677\u65fa\u5edf\u65fa\u65fa\u5edf\u5e73\u9592\u9592\u9677\u9677","\u65fa\u5edf\u9592\u9677\u5edf\u5e73\u65fa\u5edf\u5e73\u65fa\u5edf\u5e73","\u65fa\u9677\u9592\u5edf\u5e73\u5edf\u9677\u9677\u65fa\u5e73\u5e73\u5edf","\u5e73\u65fa\u5edf\u9592\u65fa\u9677\u5e73\u5edf\u5edf\u5e73\u65fa\u9677","\u5edf\u5edf\u5edf\u5e73\u5edf\u5e73\u65fa\u5edf\u5e73\u9677\u5edf\u65fa","\u5edf\u5edf\u9592\u9677\u9592\u9677\u9677\u5e73\u5e73\u65fa\u65fa\u5edf","\u65fa\u5edf\u5e73\u9592\u5edf\u9677\u65fa\u5edf\u5e73\u5e73\u5edf\u9677","\u65fa\u65fa\u5edf\u5edf\u5e73\u5e73\u65fa\u9677\u5edf\u5edf\u65fa\u65fa","\u5edf\u5edf\u5edf\u9677\u65fa\u5e73\u65fa\u9592\u5edf\u9677\u9592\u5e73","\u5edf\u65fa\u5edf\u5edf\u65fa\u9677\u5edf\u65fa\u9677\u9592\u65fa\u9677","\u65fa\u5edf\u5edf\u9677\u65fa\u5e73\u65fa\u65fa\u5edf\u9592\u5edf\u5e73","\u5edf\u65fa\u9677\u65fa\u65fa\u9592\u5edf\u5edf\u9677\u9677\u65fa\u5e73","\u65fa\u5edf\u5edf\u9677\u5edf\u5e73\u65fa\u5edf\u5e73\u9677\u5edf\u9592","\u5edf\u5edf\u65fa\u9677\u5edf\u5e73\u65fa\u5edf\u9592\u9677\u5edf\u5e73","\u65fa\u5edf\u9677\u5e73\u65fa\u5edf\u9677\u5e73\u65fa\u5edf\u9677\u65fa","\u5edf\u5edf\u5e73\u65fa\u5edf\u5edf\u9677\u65fa\u5e73\u5edf\u9677\u65fa","\u65fa\u65fa-\u5edf--\u5edf----\u65fa","--\u65fa--\u65fa-\u65fa\u5edf\u5edf--","\u65fa-\u5edf\u65fa-\u5edf\u65fa-\u5edf\u65fa-\u5edf","--\u65fa--\u5e73--\u65fa--\u5e73","\u5e73\u65fa\u5edf\u5e73\u9592\u65fa\u5edf\u9592\u9677\u9677\u5edf\u5e73","\u9677\u9677\u5edf\u5edf\u65fa\u65fa\u5edf\u65fa\u65fa\u9677\u5edf\u5edf","\u9677\u5edf-\u9677\u5edf-\u5e73\u5edf-\u9677\u5edf-","-\u5edf\u9677-\u5edf\u9677-\u5edf\u9677-\u5edf\u9677","\u5e73\u9677\u9677\u5e73\u9677\u5edf\u5edf\u5e73\u5edf\u5edf\u9677\u9677","\u9677\u9677\u5e73\u5e73\u9677\u9592\u5edf\u5e73\u5edf\u5e73\u5e73\u65fa"],u.w)
B.aE={"\u5168\u66f8\u9806\u884c":0,"\u706b\u9806\u9234\u9006":1,"\u9670\u7537\u967d\u5973\u9006":2}
B.a8=new A.k(B.aE,["\u706b\u661f\u3001\u9234\u661f\u7686\u81ea\u8d77\u9ede\u5bae\u9806\u6578\u81f3\u751f\u6642\uff08\u5927\u8015\uff0f\u5168\u66f8\u901a\u884c\uff09","\u706b\u661f\u9806\u6578\u81f3\u751f\u6642\uff0c\u9234\u661f\u9006\u6578\u81f3\u751f\u6642","\u967d\u7537\u9670\u5973\u706b\u9234\u9806\u6578\uff0c\u9670\u7537\u967d\u5973\u706b\u9234\u7686\u9006\u6578\uff08\u90e8\u5206\u53e4\u6cd5\uff09"],u.w)
B.aB={"\u7537\u9806\u5973\u9006":0,"\u7686\u9806":1}
B.a9=new A.k(B.aB,["\u7537\u547d\u9806\u884c\u3001\u5973\u547d\u9006\u884c\uff08\u901a\u884c\uff09","\u7537\u5973\u5c0f\u9650\u7686\u9806\u884c"],u.w)
B.aa=new A.C([0,2,5,2,1,4,6,4,2,6,7,6,3,8,8,8,4,0,9,0],u.D)
B.ay={"\u672c\u6708":0,"\u4e0b\u6708":1,"\u6708\u4e2d":2}
B.ab=new A.k(B.ay,["\u958f\u6708\u8996\u540c\u672c\u6708\uff08\u4f8b\uff1a\u958f\u56db\u6708\uff1d\u56db\u6708\uff09","\u958f\u6708\u6574\u500b\u6708\u8996\u70ba\u4e0b\u500b\u6708","\u958f\u6708 1\u201315 \u65e5\u7b97\u672c\u6708\uff0c16 \u65e5\u8d77\u7b97\u4e0b\u500b\u6708"],u.w)
B.C={}
B.ac=new A.k(B.C,[],A.a6("k<d,@>"))
B.z=new A.k(B.C,[],A.a6("k<av,@>"))
B.aD={"\u5929\u76e4":0,"\u5730\u76e4":1,"\u4eba\u76e4":2}
B.ad=new A.k(B.aD,["\u4ee5\u672c\u547d\u547d\u5bae\u7acb\u6975\u6392\u5341\u4e8c\u5bae\uff08\u6a19\u6e96\u672c\u547d\u76e4\uff09","\u4e2d\u5dde\u5730\u76e4\uff08\u5f8c\u5929\u76e4\uff09\uff1a\u4ee5\u8eab\u5bae\u4f5c\u547d\u5bae\u7acb\u6975\u91cd\u6392\u5341\u4e8c\u5bae\u8077\u7a31","\u4e2d\u5dde\u4eba\u76e4\uff08\u7cbe\u795e\u76e4\uff09\uff1a\u4ee5\u539f\u547d\u798f\u5fb7\u5bae\u4f5c\u547d\u5bae\u7acb\u6975\u91cd\u6392\u5341\u4e8c\u5bae\u8077\u7a31"],u.w)
B.aC={"\u7d2b\u5fae":0,"\u5929\u6a5f":1,"\u592a\u967d":2,"\u6b66\u66f2":3,"\u5929\u540c":4,"\u5ec9\u8c9e":5,"\u5929\u5e9c":6,"\u592a\u9670":7,"\u8caa\u72fc":8,"\u5de8\u9580":9,"\u5929\u76f8":10,"\u5929\u6881":11,"\u4e03\u6bba":12,"\u7834\u8ecd":13,"\u6587\u660c":14,"\u6587\u66f2":15,"\u706b\u661f":16,"\u9234\u661f":17,"\u64ce\u7f8a":18,"\u9640\u7f85":19,"\u5de6\u8f14":20,"\u53f3\u5f3c":21,"\u5929\u9b41":22,"\u5929\u925e":23,"\u797f\u5b58":24,"\u5929\u99ac":25,"\u5730\u7a7a":26,"\u5730\u52ab":27,"\u7d05\u9e1e":28,"\u5929\u559c":29,"\u5929\u5211":30,"\u5929\u59da":31,"\u54b8\u6c60":32,"\u5927\u8017":33,"\u89e3\u795e":34,"\u622a\u7a7a":35,"\u526f\u622a\u7a7a":36,"\u65ec\u7a7a":37,"\u526f\u65ec\u7a7a":38,"\u5929\u5b98":39,"\u5929\u798f":40,"\u4e09\u53f0":41,"\u516b\u5ea7":42,"\u6069\u5149":43,"\u5929\u8cb4":44,"\u5929\u624d":45,"\u5929\u58fd":46,"\u9f8d\u6c60":47,"\u9cf3\u95a3":48,"\u5929\u7a7a":49,"\u5929\u54ed":50,"\u5929\u865b":51,"\u5b64\u8fb0":52,"\u5be1\u5bbf":53,"\u7834\u788e":54,"\u83ef\u84cb":55,"\u5929\u5fb7":56,"\u5e74\u89e3":57,"\u5929\u50b7":58,"\u5929\u4f7f":59}
B.ae=new A.k(B.aC,["\u5e73\u5edf\u65fa\u65fa\u5f97\u65fa\u5edf\u5edf\u65fa\u65fa\u5f97\u65fa","\u5edf\u9677\u5f97\u65fa\u5229\u5e73\u5edf\u9677\u5f97\u65fa\u5229\u5e73","\u9677\u4e0d\u65fa\u5edf\u65fa\u65fa\u65fa\u5f97\u5f97\u5e73\u4e0d\u9677","\u65fa\u5edf\u5f97\u5229\u5edf\u5e73\u65fa\u5edf\u5f97\u5229\u5edf\u5e73","\u65fa\u4e0d\u5229\u5e73\u5e73\u5edf\u9677\u4e0d\u65fa\u5e73\u5e73\u5edf","\u5e73\u5229\u5edf\u5e73\u5229\u9677\u5e73\u5229\u5edf\u5e73\u5229\u9677","\u5edf\u5edf\u5edf\u5f97\u5edf\u5f97\u65fa\u5edf\u5f97\u65fa\u5edf\u5f97","\u5edf\u5edf\u65fa\u9677\u9677\u9677\u4e0d\u4e0d\u5229\u65fa\u65fa\u5edf","\u65fa\u5edf\u5e73\u5229\u5edf\u9677\u65fa\u5edf\u5e73\u5229\u5edf\u9677","\u65fa\u4e0d\u5edf\u5edf\u9677\u65fa\u65fa\u4e0d\u5edf\u5edf\u9677\u65fa","\u5edf\u5edf\u5edf\u9677\u5f97\u5f97\u5edf\u5f97\u5edf\u9677\u5f97\u5f97","\u5edf\u65fa\u5edf\u5edf\u5edf\u9677\u5edf\u65fa\u9677\u5f97\u5edf\u9677","\u65fa\u5edf\u5edf\u65fa\u5edf\u5e73\u65fa\u5edf\u5edf\u65fa\u5edf\u5e73","\u5edf\u65fa\u5f97\u9677\u65fa\u5e73\u5edf\u65fa\u5f97\u9677\u65fa\u5e73","\u5f97\u5edf\u9677\u5229\u5f97\u5edf\u9677\u5229\u5f97\u5edf\u9677\u5229","\u5f97\u5edf\u5e73\u65fa\u5f97\u5edf\u9677\u65fa\u5f97\u5edf\u9677\u65fa","\u9677\u5f97\u5edf\u5229\u9677\u5f97\u5edf\u5229\u9677\u5f97\u5edf\u5229","\u9677\u5f97\u5edf\u5229\u9677\u5f97\u5edf\u5229\u9677\u5f97\u5edf\u5229","\u9677\u5edf-\u9677\u5edf-\u9677\u5edf-\u9677\u5edf-","-\u5edf\u9677-\u5edf\u9677-\u5edf\u9677-\u5edf\u9677","\u65fa\u5edf\u5edf\u9677\u5edf\u5e73\u65fa\u5edf\u5e73\u9677\u5edf\u4e0d","\u5edf\u5edf\u65fa\u9677\u5edf\u5e73\u65fa\u5edf\u4e0d\u9677\u5edf\u5e73","\u65fa\u65fa-\u5edf--\u5edf----\u65fa","--\u65fa--\u65fa-\u65fa\u5edf\u5edf--","\u5edf-\u5edf\u5edf-\u5edf\u5edf-\u5edf\u5edf-\u5edf","--\u65fa--\u5e73--\u65fa--\u5e73","\u5e73\u9677\u9677\u5e73\u9677\u5edf\u5edf\u5e73\u5edf\u5edf\u9677\u9677","\u9677\u9677\u5e73\u5e73\u9677\u4e0d\u5edf\u5e73\u5edf\u5e73\u5e73\u9677","\u5edf\u9677\u65fa\u5edf\u5edf\u65fa\u65fa\u9677\u5edf\u65fa\u9677\u5edf","\u65fa\u9677\u5edf\u65fa\u9677\u5edf\u5edf\u9677\u65fa\u5edf\u9677\u65fa","\u5e73\u9677\u5edf\u5edf\u5e73\u9677\u5e73\u9677\u9677\u5edf\u5edf\u9677","\u9677\u5e73\u65fa\u5edf\u9677\u5e73\u5e73\u65fa\u9677\u5edf\u5edf\u9677","\u9677--\u5e73--\u9677--\u5e73--","\u65fa\u5e73\u9677\u4e0d\u5e73\u9677\u65fa\u5e73\u9677\u4e0d\u5e73\u9677","\u5edf\u5e73\u5edf\u5edf\u5edf\u65fa\u5edf\u5e73\u4e0d\u65fa\u5edf\u5e73","\u9677\u4e0d\u9677\u5e73\u9677\u5edf\u5edf\u5edf\u5edf\u5edf--","\u9677\u4e0d\u9677\u5e73\u9677\u5edf\u5edf\u5edf\u5edf\u5edf--","\u9677\u5e73\u9677\u5e73\u9677\u5edf\u5edf\u9677\u5edf\u5edf\u9677\u5e73","\u9677\u5e73\u9677\u5e73\u9677\u5edf\u5edf\u9677\u5edf\u5edf\u9677\u5e73","--\u5e73\u65fa\u65fa\u65fa\u5edf\u5edf-\u5e73\u5e73\u65fa","\u5e73-\u65fa\u5e73-\u65fa\u5e73-\u5edf\u5edf-\u5edf","\u5e73\u5edf\u5e73\u9677\u5edf\u5e73\u65fa\u5edf\u65fa\u5edf\u65fa\u5e73","\u9677\u5edf\u5edf\u5e73\u65fa\u5edf\u65fa\u5e73\u5edf\u5edf\u5e73\u5edf","\u5e73\u5edf\u5e73\u5edf\u5edf\u5e73\u5edf\u65fa\u5e73\u9677\u5edf\u4e0d","\u5edf\u65fa\u5e73\u65fa\u65fa\u5e73\u5edf\u65fa\u9677\u5edf\u65fa\u5e73","\u65fa\u5e73\u5edf\u65fa\u9677\u5edf\u65fa\u5e73\u5edf\u65fa\u9677\u5edf","\u5e73\u5edf\u65fa\u9677\u5edf\u5e73\u5e73\u65fa\u65fa\u5e73\u5edf\u65fa","\u65fa\u5e73\u5e73\u5edf\u5edf\u9677\u4e0d\u5edf\u5e73\u5edf\u9677\u65fa","\u5edf\u5e73\u5edf\u65fa\u9677\u5edf\u5e73\u9677\u4e0d\u5edf\u5edf\u65fa","\u9677\u5e73\u9677\u5e73\u5edf\u5edf\u5edf\u9677\u65fa\u65fa\u9677\u5e73","\u5e73\u5edf\u5e73\u5edf\u5e73\u4e0d\u9677\u5e73\u5edf\u4e0d\u5e73\u5e73","\u9677\u5edf\u65fa\u5edf\u9677\u65fa\u5e73\u9677\u5edf\u65fa\u9677\u5e73","--\u5e73--\u9677--\u5e73--\u9677","-\u5e73--\u9677--\u4e0d--\u9677-","-\u9677---\u9677---\u5e73--","-\u9677--\u5edf--\u9677--\u5e73-","\u5edf\u5edf\u5e73\u5e73\u5edf\u65fa\u65fa\u5edf\u5e73\u4e0d\u5edf\u5e73","\u5edf\u5f97\u5edf\u5edf\u5edf\u65fa\u5edf\u5f97\u5229\u65fa\u5edf\u5f97","\u9677\u5e73\u5e73\u9677\u5e73\u5e73\u9677\u9677\u5e73\u5e73\u5e73\u65fa","\u9677\u9677\u5e73\u5e73\u9677\u5e73\u5e73\u5e73\u5e73\u9677\u9677\u65fa"],u.w)
B.af=new A.C([2,1,6,1,10,1,8,2,0,2,4,2,5,3,9,3,1,3,11,9,3,9,7,9],u.D)
B.ag=new A.C([2,3,6,3,10,3,8,9,0,9,4,9,5,6,9,6,1,6,11,0,3,0,7,0],u.D)
B.A=new A.C([2,8,6,8,10,8,8,2,0,2,4,2,5,11,9,11,1,11,11,5,3,5,7,5],u.D)
B.ah=new A.C([2,3,6,3,10,3,8,10,0,10,4,10,5,10,9,10,1,10,11,10,3,10,7,10],u.D)
B.i=t([1,7],u.t)
B.m=t([0,8],u.t)
B.n=t([11,9],u.t)
B.J=t([6,2],u.t)
B.o=t([3,5],u.t)
B.ai=new A.C([0,B.i,4,B.i,6,B.i,1,B.m,5,B.m,2,B.n,3,B.n,7,B.J,8,B.o,9,B.o],A.a6("C<i,v<i>>"))
B.ap={"\u7cbe\u7c21\u797f\u7f8a\u9640":0,"\u5b8c\u6574\u5341\u6d41\u66dc":1}
B.aj=new A.k(B.ap,["\u6d41\u6708\uff0f\u6d41\u65e5\uff0f\u6d41\u6642\u53ea\u6392\u797f\u5b58\u3001\u64ce\u7f8a\u3001\u9640\u7f85\uff08\u5927\u8015\u5165\u9580\u73ed\uff0f\u9810\u8a2d\uff09","\u6d41\u6708\uff0f\u6d41\u65e5\uff0f\u6d41\u6642\u6392\u9f4a\u797f\u7f8a\u9640\u9b41\u925e\u660c\u66f2\u99ac\u9e1e\u559c\u5341\u6d41\u66dc"],u.w)
B.aw={"\u5168\u66f8\u7ae5\u9650":0,"\u5c0f\u9650":1}
B.ak=new A.k(B.aw,["\u8d77\u904b\u524d\u4f9d\u300a\u5168\u66f8\u300b\u5b89\u7ae5\u9650\u8a23","\u8d77\u904b\u524d\u770b\u5c0f\u9650\uff0c\u6cbf\u7528\u5c0f\u9650\u9806\u9006\uff0c\u4e0d\u53e6\u8d77\u5927\u9650\u56db\u5316\u8207\u6d41\u66dc"],u.w)
B.ar={"\u967d\u6b66\u540c\u76f8":0,"\u967d\u6b66\u9670\u540c":1}
B.K=t(["\u592a\u967d","\u6b66\u66f2","\u592a\u9670","\u5929\u540c"],u.s)
B.B=new A.k(B.ar,[B.q,B.K],u.M)
B.an={"\u901a\u884c\u5348\u5bc5":0,"\u6587\u58a8\u5bc5\u5348":1}
B.al=new A.k(B.an,["\u8f9b\u5e74\u5929\u9b41\u5728\u5348\u3001\u5929\u925e\u5728\u5bc5\uff08\u5927\u8015\uff0fiztro\uff0f\u5168\u66f8\u901a\u884c\uff1b\u9810\u8a2d\uff09","\u8f9b\u5e74\u5929\u9b41\u5728\u5bc5\u3001\u5929\u925e\u5728\u5348\uff08\u6587\u58a8\u5929\u6a5f\uff0f\u7c21\u5c11\u5e74\u8b1b\u7fa9\uff09"],u.w)
B.bI=new A.aR("\u967d\u6b66\u540c\u76f8","","\u8caa\u9670\u53f3\u6a5f","\u6881\u7d2b\u5de6\u6b66","\u7834\u5de8\u9670\u8caa","\u9694\u65e5","\u6708\u4e2d","\u5168\u66f8\u9806\u884c","\u901a\u884c\u5348\u5bc5","\u5e74\u99ac","\u7537\u9806\u5973\u9006","\u901a\u884c\u9806\u6578","\u6b63\u6708\u521d\u4e00","\u7cbe\u7c21\u797f\u7f8a\u9640","\u5168\u66f8","\u5168\u66f8\u7ae5\u9650","\u547d\u5bae","\u5929\u76e4")
B.bJ=new A.T("call")
B.bK=A.fV("j")})();(function staticFields(){$.G=A.l([],u.G)
$.d2=null
$.cM=null
$.cL=null
$.c7=A.l([],A.a6("m<v<j>?>"))
$.eX=A.aq(u.N,A.a6("p<i,v<d>>"))
$.fj=A.aq(u.S,u.i)})();(function lazyInitializers(){var t=hunkHelpers.lazyFinal
t($,"fY","dI",()=>A.dC("_$dart_dartClosure"))
t($,"fX","cH",()=>A.dC("_$dart_dartClosure_dartJSInterop"))
t($,"ha","dT",()=>A.l([new J.bj()],A.a6("m<aQ>")))
t($,"h_","dJ",()=>A.V(A.c1({
toString:function(){return"$receiver$"}})))
t($,"h0","dK",()=>A.V(A.c1({$method$:null,
toString:function(){return"$receiver$"}})))
t($,"h1","dL",()=>A.V(A.c1(null)))
t($,"h2","dM",()=>A.V(function(){var $argumentsExpr$="$arguments$"
try{null.$method$($argumentsExpr$)}catch(s){return s.message}}()))
t($,"h5","dP",()=>A.V(A.c1(void 0)))
t($,"h6","dQ",()=>A.V(function(){var $argumentsExpr$="$arguments$"
try{(void 0).$method$($argumentsExpr$)}catch(s){return s.message}}()))
t($,"h4","dO",()=>A.V(A.d8(null)))
t($,"h3","dN",()=>A.V(function(){try{null.$method$}catch(s){return s.message}}()))
t($,"h8","dS",()=>A.V(A.d8(void 0)))
t($,"h7","dR",()=>A.V(function(){try{(void 0).$method$}catch(s){return s.message}}()))
t($,"h9","z",()=>A.cE(B.bK))})();(function nativeSupport(){!function(){var t=function(a){var n={}
n[a]=1
return Object.keys(hunkHelpers.convertToFastObject(n))[0]}
v.getIsolateTag=function(a){return t("___dart_"+a+v.isolateTag)}
var s="___dart_isolate_tags_"
var r=Object[s]||(Object[s]=Object.create(null))
var q="_ZxYxX"
for(var p=0;;p++){var o=t(q+"_"+p+"_")
if(!(o in r)){r[o]=1
v.isolateTag=o
break}}}()
hunkHelpers.setOrUpdateInterceptorsByTag({})
hunkHelpers.setOrUpdateLeafTags({})})()
Function.prototype.$0=function(){return this()}
Function.prototype.$1=function(a){return this(a)}
Function.prototype.$2$0=function(){return this()}
Function.prototype.$2=function(a,b){return this(a,b)}
Function.prototype.$3=function(a,b,c){return this(a,b,c)}
Function.prototype.$4=function(a,b,c,d){return this(a,b,c,d)}
convertAllToFastObject(w)
convertToFastObject($);(function(a){if(typeof document==="undefined"){a(null)
return}if(typeof document.currentScript!="undefined"){a(document.currentScript)
return}var t=document.scripts
function onLoad(b){for(var r=0;r<t.length;++r){t[r].removeEventListener("load",onLoad,false)}a(b.target)}for(var s=0;s<t.length;++s){t[s].addEventListener("load",onLoad,false)}})(function(a){v.currentScript=a
var t=A.fN
if(typeof dartMainRunner==="function"){dartMainRunner(t,[])}else{t([])}})})()