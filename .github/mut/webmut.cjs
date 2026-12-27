// node webmut.cjs list|apply <gym-360-web> <out.json>   breaks for every page, component, hook and helper of the two sites and their shared package
const fs=require('fs'),path=require('path');
const mode=process.argv[2],root=path.resolve(process.argv[3]);const ts=require(path.join(root,'node_modules/typescript'));
const SKIP=/(-text\.tsx?|mock-data\.ts|\.d\.ts|__tests__|\.next|lib\/theme\.ts$|next\.config|tailwind\.config|postcss|\/types\/|feature-flags\/keys\.ts)/;
function walk(d,o=[]){for(const e of fs.readdirSync(d,{withFileTypes:true})){if(e.name==='node_modules'||e.name==='.next')continue;const p=path.join(d,e.name);e.isDirectory()?walk(p,o):o.push(p)}return o}
const files=[...walk(path.join(root,'apps/gym-staff')),...walk(path.join(root,'apps/admin')),...walk(path.join(root,'packages/@gym360/ui/src'))].filter(p=>/\.tsx?$/.test(p)&&!SKIP.test(p)).sort();
const BIN={'===':'!==','!==':'===','==':'!=','!=':'==','<':'<=','<=':'<','>':'>=','>=':'>','&&':'||','||':'&&','+':'-','-':'+','*':'/','/':'*','%':'*'};
const LOOKS=/^(className|style|strokeWidth|size|width|height|rows|cols|fill|stroke|viewBox|d|x|y|cx|cy|r|dy|dx|radius|innerRadius|outerRadius|margin|domain|tick|fontSize|opacity|sizes|colSpan|maxHeight|minHeight|barSize|iconSize|icon|color|variant|dot|activeDot|strokeDasharray|paddingAngle|barCategoryGap|interval)$/;
let id=1;const all=[];
for(const file of files){const text=fs.readFileSync(file,'utf8'),sf=ts.createSourceFile(file,text,ts.ScriptTarget.Latest,true,file.endsWith('x')?ts.ScriptKind.TSX:ts.ScriptKind.TS),m=[];
 const T=n=>n.getText(sf);
 const looks=n=>{for(let p=n;p;p=p.parent){if(ts.isJsxAttribute(p)&&LOOKS.test(p.name.getText(sf)))return true;if(ts.isPropertyAssignment(p)&&/^(className|style|fontSize|color|background\w*|margin|padding|width|height|borderRadius)$/.test(p.name.getText(sf)))return true;if(ts.isVariableDeclaration(p)&&/(class|cls|style|color|tone|css|badge|icon)$/i.test(p.name.getText(sf)))return true;if(ts.isCallExpression(p)&&/^(cn|clsx|cva|twMerge)$/.test(p.expression.getText(sf)))return true}return false};
 const words=n=>{while(ts.isParenthesizedExpression(n))n=n.expression;return ts.isStringLiteralLike(n)||ts.isTemplateExpression(n)};
 const add=(n,k,r)=>{if(looks(n))return;m.push({k,s:n.getStart(sf),e:n.getEnd(),r,line:sf.getLineAndCharacterOfPosition(n.getStart(sf)).line+1,o:T(n).slice(0,90).replace(/\s+/g,' ')})};
 (function v(n){
  if(ts.isTypeNode(n)||ts.isInterfaceDeclaration(n)||ts.isTypeAliasDeclaration(n)||ts.isImportDeclaration(n)||ts.isExportDeclaration(n)||ts.isModuleDeclaration(n)||ts.isEnumDeclaration(n))return;
  if(ts.isBinaryExpression(n)){const o=n.operatorToken.getText(sf);if(BIN[o]&&!(o==='+'&&(words(n.left)||words(n.right))))add(n,'op '+o,`(${T(n.left)}) ${BIN[o]} (${T(n.right)})`);
   if(o==='??'){add(n,'??left',T(n.left));add(n,'??right',T(n.right))}}
  if(ts.isPrefixUnaryExpression(n)&&n.operator===ts.SyntaxKind.ExclamationToken&&!(ts.isPrefixUnaryExpression(n.parent)))add(n,'not',T(n.operand));
  if(ts.isNumericLiteral(n)&&!(ts.isPropertyAssignment(n.parent)&&n.parent.name===n)&&!ts.isElementAccessExpression(n.parent)&&!ts.isLiteralTypeNode(n.parent))add(n,'num',String(Number(n.text.replace(/_/g,''))+1));
  if(!ts.isLiteralTypeNode(n.parent??n)){if(n.kind===ts.SyntaxKind.TrueKeyword)add(n,'bool','false');if(n.kind===ts.SyntaxKind.FalseKeyword)add(n,'bool','true')}
  if(ts.isIfStatement(n)){add(n.expression,'if','true');add(n.expression,'if','false')}
  if(ts.isConditionalExpression(n)&&!(words(n.whenTrue)&&words(n.whenFalse))){add(n.condition,'cond','true');add(n.condition,'cond','false')}
  if(ts.isReturnStatement(n)&&n.expression&&T(n.expression)!=='null')add(n.expression,'return','null');
  if(ts.isArrowFunction(n)&&!ts.isBlock(n.body)&&!ts.isParenthesizedExpression(n.body))add(n.body,'return','null');
  if(ts.isExpressionStatement(n)&&(ts.isCallExpression(n.expression)||ts.isAwaitExpression(n.expression))&&!/^(super|console|use[A-Z])/.test(T(n.expression)))m.push({k:'drop',stmt:1,s:n.getStart(sf),e:n.getEnd(),r:'',line:sf.getLineAndCharacterOfPosition(n.getStart(sf)).line+1,o:T(n).slice(0,90).replace(/\s+/g,' ')});
  ts.forEachChild(n,v)})(sf);
 for(const x of m){x.id=id++;x.f=path.relative(root,file);all.push(x)}
 if(mode==='apply'&&m.length){
  const render=(s,e,ms)=>{let b='',at=s,i=0;ms=[...ms].sort((a,c)=>a.s-c.s||c.e-a.e||(c.stmt||0)-(a.stmt||0));while(i<ms.length){const h=ms[i],same=[],inner=[];let j=i;while(j<ms.length&&ms[j].s<h.e){const x=ms[j];(x.s===h.s&&x.e===h.e&&!x.stmt===!h.stmt?same:inner).push(x);j++}
   b+=text.slice(at,h.s);const body=render(h.s,h.e,inner);b+=h.stmt?`if(!__M(${h.id})){${body}}`:'('+same.map(x=>`__M(${x.id})?(${x.r}):`).join('')+`(${body}))`;at=h.e;i=j}return b+text.slice(at,e)};
  fs.writeFileSync(file,render(0,text.length,m)+`\nfunction __M(i:number):boolean{const g=globalThis as any;if(g.__mutHit)g.__mutHit(i);return g.__mut===i}\n`)}}
fs.writeFileSync(process.argv[4],JSON.stringify(all));const c={};for(const x of all){const k=x.f.split('/').slice(0,2).join('/');c[k]=(c[k]??0)+1}console.log(all.length,c);
