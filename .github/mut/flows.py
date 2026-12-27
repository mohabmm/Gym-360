# python3 flows.py record | plan <all.json> <rec.jsonl> <unit.json> <plan.json> | run <plan.json> <i> <n> <minutes>
import json,os,subprocess,sys,time,collections
W='gym-360-web'
def pw(env,out,extra=()):
    e=dict(os.environ,**env,MUT_OUT=os.path.abspath(out)); 
    try: return subprocess.run(['npx','playwright','test','-c','playwright.mut.config.ts',*extra],cwd=W,env=e,stdout=subprocess.DEVNULL,stderr=subprocess.DEVNULL,timeout=1500).returncode
    except subprocess.TimeoutExpired: return 99
def outcomes(f):
    r={}
    def suite(s):
        for x in s.get('suites',[]): suite(x)
        for sp in s.get('specs',[]):
            for t in sp['tests']: r[(t['projectName'],os.path.basename(sp['file']),sp['title'])]=t['results'][-1]['status'] if t['results'] else 'none'
    for s in json.load(open(f))['suites']: suite(s)
    return r
a=sys.argv
if a[1]=='record':
    if os.path.exists('rec.jsonl'): os.remove('rec.jsonl')
    pw({'MUT_RECORD':os.path.abspath('rec.jsonl')},'rec.json'); o=outcomes('rec.json'); print('tests',len(o),collections.Counter(o.values())); [print('NOT OK',k) for k,v in o.items() if v!='passed']
elif a[1]=='plan':
    allm=json.load(open(a[2])); unit=json.load(open(a[4])); cov={}; ms={}
    for l in open(a[3]):
        x=json.loads(l); title=x['t'].split(' ~ ')[-1]; p='staff' if x['p']=='staff' else 'admin'; ms[(p,title)]=(x['ms'],len(x['h']))
        for i in x['h']: cov.setdefault(i,[]).append((p,os.path.basename(x['f']),title))
    plan=[]
    for m in allm:
        if unit.get(str(m['id']))=='killed' or m['id'] not in cov: continue
        for p in('staff','admin'):
            t=sorted([c for c in cov[m['id']] if c[0]==p],key=lambda c:(ms[(p,c[2])][1],ms[(p,c[2])][0]))
            if t: plan.append({'m':m['id'],'p':p,'t':[{'f':c[1],'title':c[2]} for c in t]})
    json.dump(plan,open(a[5],'w')); st=collections.Counter('unit' if unit.get(str(m['id']))=='killed' else 'flow' if m['id'] in cov else 'unit-only-missed' if str(m['id']) in unit else 'nocov' for m in allm); print(st,'worst runs',sum(len(p['t']) for p in plan))
else:
    plan=json.load(open(a[2]))[int(a[3])::int(a[4])]; end=time.time()+float(a[5])*60; res={}; todo=[dict(p,at=0) for p in plan]; step=[1,2,3,6,12,40,99,99]
    base=[]
    for r in range(8):
        batch=[p for p in todo if p['at']<len(p['t']) and f"{p['m']}{p['p']}" not in res]
        if not batch: break
        for k in range(0,len(batch),40):
            if time.time()>end: break
            b=batch[k:k+40]; use=[]; 
            for p in b: p['now']=p['t'][p['at']:p['at']+step[r]]; use.append({'m':p['m'],'p':p['p'],'t':p['now']})
            json.dump(use,open('b.json','w')); 
            if os.path.exists('b.out.json'): os.remove('b.out.json')
            pw({'MUT_PLAN':os.path.abspath('b.json')},'b.out.json')
            if not os.path.exists('b.out.json'): print('NO ANSWER',r,k); continue
            o=outcomes('b.out.json'); red=collections.defaultdict(list); seen=collections.Counter()
            for (pr,f,t),v in o.items():
                seen[pr]+=1
                if v not in('passed','skipped'): red[pr].append((f,t))
            for p in b:
                key=f"{p['m']}{p['p']}"
                if red[str(p['m'])]: res[key]=['killed',red[str(p['m'])][0][1]]
                elif seen[str(p['m'])]>=len(p['now']): p['at']+=len(p['now'])
                else: print('MISSING',key,seen[str(p['m'])],len(p['now'])); p['at']+=len(p['now'])
            if red: # the same tests with nothing broken: whoever fails now is not steady
                ts=collections.defaultdict(set)
                for p in b:
                    for f,t in red.get(str(p['m']),[]): ts[p['p']].add((f,t))
                json.dump([{'m':0,'p':q,'t':[{'f':f,'title':t} for f,t in v]} for q,v in ts.items()],open('c.json','w')); pw({'MUT_PLAN':os.path.abspath('c.json')},'c.out.json'); c=outcomes('c.out.json'); un={(f,t) for (_,f,t),v in c.items() if v!='passed'}
                if un:
                    print('UNSTEADY',un)
                    for p in b:
                        L=red.get(str(p['m']),[])
                        if L and all(x in un for x in L): res[f"{p['m']}{p['p']}"][0]='unsure'
            json.dump({'res':res,'left':[f"{p['m']}{p['p']}" for p in todo if p['at']<len(p['t']) and f"{p['m']}{p['p']}" not in res]},open('flow-res.json','w')); print(time.strftime('%H:%M'),'round',r,k,'/',len(batch),'caught',len(res),flush=True)
