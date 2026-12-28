# python3 plan.py <dir with st/, covI.json, covF.json> <repo root>
import json,collections,sys
D=sys.argv[1]+'/'; R=sys.argv[2].rstrip('/')+'/'; ST='st'
rep=json.load(open(D+ST+'/reports/mutation-report.json')); SK={'String mutation','Interpolated string mutation'}
ms={}
for f,v in rep['files'].items():
    L=v['mutants']; rel=f.replace(R,''); asm=rel.split('/')
    a=[p for p in asm if p.startswith('GymApp.')][-1] if [p for p in asm if p.startswith('GymApp.') and not p.endswith('.cs')] else ''
    a=[p for p in asm[:-1] if p.startswith('GymApp.')][-1]
    pos=lambda m:((m['location']['start']['line'],m['location']['start']['column']),(m['location']['end']['line'],m['location']['end']['column']))
    good=[m for m in L if m['status']=='Ignored' and m['mutatorName'] not in SK]
    P=[pos(m) for m in good]
    for m,(s,e) in zip(good,P):
        if m['mutatorName']=='Block removal mutation' and any((s<=x and y<=e and (x,y)!=(s,e)) for x,y in P): continue
        src=v['source'].split('\n')[s[0]-1]
        ms[a+':'+m['id']]=dict(f=rel,l=s[0],op=m['mutatorName'],r=m.get('replacement','')[:120],src=src.strip()[:160],e=e[0])
cov={}; start=set(); static=set(); sec={}
for fn in('covI','covF','covH'):
    c=json.load(open(D+fn+'.json')); start|=set(c['startup'])
    for t,v in c['tests'].items():
        if v.get('fail'): print('left out, fails with nothing broken:',t); continue
        sec[t]=v['sec']
        for m in v['n']: cov.setdefault(m,[]).append(t)
        static|=set(v['s'])
plan={'I':[],'F':[],'H':[]}; fresh=[]; cnt=collections.Counter(); tot=0
reach=collections.Counter(t for L in cov.values() for t in L)
for m,x in ms.items():
    ts=cov.get(m,[]); x['cov']=len(ts)
    if m in start or m in static: x['start']=1
    if not ts: cnt['startonly' if x.get('start') else 'nocov']+=1; continue
    u=[t for t in ts if t[0] in'DA']; i=[t for t in ts if t.startswith('Integration')]; fu=[t for t in ts if t.startswith('Functional')]; hd=[t for t in ts if t.startswith('Hard')]
    # cheapest first, unit tests always before the server ones
    k=lambda t:sec[t]; o=[{'id':t,'s':round(sec[t],2)} for t in sorted(u,key=k)+sorted(i,key=k)]
    if o: plan['I'].append({'m':m,'t':o})
    if hd: plan['H'].append({'m':m,'t':[{'id':t,'s':round(sec[t],2)} for t in sorted(hd,key=lambda t:reach[t])][:8]})
    if fu: plan['F'].append({'m':m,'t':[{'id':t,'s':round(sec[t],2)} for t in sorted(fu,key=k)]})
    cnt['covered']+=1; tot+=sum(sec[t] for t in ts)
smoke={}
for t in sorted((t for t in sec if t.startswith('Integration')),key=lambda t:sec[t]): smoke.setdefault(t.rsplit('.',1)[0],t)
smoke=sorted(smoke.values(),key=lambda t:sec[t])
plan['fresh']=[]
byfile={}
for m,x in ms.items():
    for t in cov.get(m,[]): byfile.setdefault(x['f'],{}).setdefault(t,0); byfile[x['f']][t]+=1
def own(f): # tests that reach the rest of this file, database/API tests only, most of the file first
    d=byfile.get(f,{}); return sorted((t for t in d if t.startswith('Integration')),key=lambda t:(-d[t],sec[t]))[:12]
for m,x in ms.items():
    if not x.get('start'): continue
    mod=m.split(':')[0].split('.'); mod=mod[2] if mod[1]=='Modules' else None
    unit=[t for t in sec if t[0] in'DA' and mod and '.%s.'%mod in t]
    near=[t for t in smoke if mod and '.%s.'%mod in t]
    tables=[t for t in sec if '.Tables.' in t] if 'Configuration' in x['f'] or 'DbContext' in x['f'] else []
    plan['fresh'].append({'m':m,'t':tables+(unit if m.split(':')[0].endswith(('Domain','Application')) else [])+list(dict.fromkeys(own(x['f'])+near[:15]+smoke[:15]))})
json.dump(ms,open(D+'ms.json','w'))
print(len(ms),cnt,'start/static',sum(1 for x in ms.values() if x.get('start')),'worst hours',tot/3600)
w=[len(p['t']) for p in plan['I']+plan['F']+plan['H']]; print('test runs if none caught',sum(w))
json.dump(plan,open(D+'plan.json','w'))
