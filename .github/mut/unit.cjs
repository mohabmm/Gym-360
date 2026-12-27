(()=>{
// node unit.cjs <gym-360-web (breaks applied)> <all.json> <out.json> : every logic break against the unit tests that reach it, in one process per test-file group
const fs=require('fs'),path=require('path'),Module=require('module'),{spawnSync}=require('child_process');
const root=path.resolve(process.argv[2]);const all=JSON.parse(fs.readFileSync(process.argv[3]));const out=process.argv[4];
if(!process.argv[5]){ // parent: a break that spins forever is killed after 20 s without progress, and counts as caught
 const st=out+'.st',now=st+'.now';if(!fs.existsSync(st))fs.writeFileSync(st,'{}');fs.writeFileSync(st+'.log','');
 const go=()=>{const c=require('child_process').spawn('node',['--no-warnings',__filename,root,process.argv[3],out,'child'],{stdio:'inherit',env:{...process.env,TZ:'Africa/Cairo'}});fs.writeFileSync(now,'0');
  const t=setInterval(()=>{if(Date.now()-fs.statSync(now).mtimeMs>20000&&fs.readFileSync(now,'utf8')!=='0')c.kill('SIGKILL')},2000);
  c.on('exit',code=>{clearInterval(t);if(code===0)process.exit(0);fs.appendFileSync(st+'.log',fs.readFileSync(now,'utf8')+' killed\n');go()})};go();return}
const ts=require(path.join(root,'node_modules/typescript'));const req=Module.createRequire(path.join(root,'x.js'));const cache=new Map();
Module._extensions['.ts']=Module._extensions['.tsx']=(m,f)=>{let js=cache.get(f);if(!js){js=ts.transpileModule(fs.readFileSync(f,'utf8'),{compilerOptions:{module:ts.ModuleKind.CommonJS,target:ts.ScriptTarget.ES2022,jsx:ts.JsxEmit.ReactJSX,esModuleInterop:true},fileName:f}).outputText;cache.set(f,js)}m._compile(js,f)};
const oR=Module._resolveFilename;Module._resolveFilename=function(r,p,...a){if(r.startsWith('@/')&&p){r=path.join(root,path.relative(root,p.filename).split('/').slice(0,2).join('/'),r.slice(2))}else if(r==='@gym360/ui')r=path.join(root,'packages/@gym360/ui/src/index.ts');else if(r.startsWith('@gym360/ui/'))r=path.join(root,'packages/@gym360/ui/src',r.slice(11));return oR.call(this,r,p,...a)};
const pw=req('@playwright/test');let reg=null;const test=(n,f)=>reg.tests.push(f);test.describe=(n,f)=>f();test.beforeEach=f=>reg.before.push(f);test.afterEach=f=>reg.after.push(f);test.beforeAll=f=>reg.first.push(f);test.afterAll=()=>{};test.skip=()=>{};test.use=()=>{};
const fake={...pw,test,expect:pw.expect};const oL=Module._load;Module._load=function(r,...a){return r==='@playwright/test'?fake:oL.call(this,r,...a)};
const ours=f=>f.startsWith(root)&&!/node_modules/.test(f);
function walk(d,o=[]){for(const e of fs.readdirSync(d,{withFileTypes:true})){if(/node_modules|\.next/.test(e.name))continue;const p=path.join(d,e.name);e.isDirectory()?walk(p,o):o.push(p)}return o}
const files=[...walk(path.join(root,'apps')),...walk(path.join(root,'packages'))].filter(p=>/__tests__\/.*\.test\.ts$/.test(p));
async function run(t){for(const k of Object.keys(require.cache))if(ours(k))delete require.cache[k];reg={tests:[],before:[],after:[],first:[]};try{require(t);for(const f of reg.first)await f()}catch(e){return e}
 for(const f of reg.tests){let bad=null;try{for(const b of reg.before)await b({}, {});await f({}, {annotations:[]})}catch(e){bad=e}try{for(const b of reg.after)await b({}, {})}catch{}if(bad)return bad}return null}
(async()=>{const log=console.log;const st=out+'.st';const s=JSON.parse(fs.readFileSync(st));console.log=console.error=console.warn=()=>{};
 if(!s.cov){const cov={};let ok=0;for(const t of files){const h=new Set();globalThis.__mutHit=i=>h.add(i);const e=await run(t);globalThis.__mutHit=undefined;if(e){log('FAILS WITHOUT A BREAK',path.relative(root,t),String(e).slice(0,300));continue}ok++;for(const i of h)(cov[i]??=[]).push(t)}s.cov=cov;log('unit files',files.length,'usable',ok,'breaks reached',Object.keys(cov).length);fs.writeFileSync(st,JSON.stringify(s))}
 for(const l of fs.readFileSync(st+'.log','utf8').split('\n')){const[a,b]=l.split(' ');if(b)s[a]=b}
 for(const i of Object.keys(s.cov)){if(s[i])continue;fs.writeFileSync(st+'.now',i);globalThis.__mut=+i;let r='survived';const guard=setTimeout(()=>{},0);clearTimeout(guard);
  const wd=require('child_process');for(const t of s.cov[i]){const e=await Promise.race([run(t),new Promise(r=>setTimeout(()=>r(new Error('late')),15000))]);if(e){r='killed';break}}globalThis.__mut=0;s[i]=r;fs.appendFileSync(st+'.log',i+' '+r+'\n')}
 fs.writeFileSync(st,JSON.stringify(s));const res={};for(const i of Object.keys(s.cov))res[i]=s[i];fs.writeFileSync(out,JSON.stringify(res));const v=Object.values(res);log('unit: reached',v.length,'caught',v.filter(x=>x==='killed').length);process.exit(0)})();
})();
