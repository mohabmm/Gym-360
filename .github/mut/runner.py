# python3 runner.py record|run <pkgkey> ; state in /home/claude/mut/state/<pkg>.*.json
import json,os,subprocess,sys,time,glob,random
M=os.environ.get('MUT_M','/home/claude/gym-mut/gymapp-mobile'); S=os.environ.get('MUT_STATE','/home/claude/mut/state'); os.makedirs(S,exist_ok=True)
P={'core':M+'/packages/gymapp_core','trainee':M+'/apps/gymapp_trainee','trainer':M+'/apps/gymapp_trainer','gym':M+'/apps/gymapp_gym'}
J=os.environ.get('J','4')
def tests(k): return sorted(p for p in glob.glob(P[k]+'/test/**/*_test.dart',recursive=True) if '/mutw/' not in p)
HEAD="// ignore_for_file: type=lint\nimport 'dart:io';import 'dart:convert';import 'package:flutter_test/flutter_test.dart';import 'package:gymapp_core/mut_switch.dart';\nimport '%s' as t;\n"
def clean(k):
    d=P[k]+'/test/mutw'; os.makedirs(d,exist_ok=True)
    for f in glob.glob(d+'/*'): os.remove(f)
    return d
def mem():
    try: return int(next(l for l in open('/proc/meminfo') if l.startswith('MemAvailable')).split()[1])//1024
    except Exception: return 9999
def flutter(k,timeout):
    """A few files at a time: the test tool keeps everything in memory and the whole list ends the machine."""
    fs=sorted(glob.glob(P[k]+'/test/mutw/*_test.dart')); B=int(os.environ.get('B','12')); out=[]; hung=False
    for b in range(0,len(fs),B):
        ev,h=flutter1(k,timeout,['test/mutw/'+os.path.basename(f) for f in fs[b:b+B]]); hung|=h; o=(b+1)*1000000
        for x in ev:
            if x.get('suite'): x['suite']['id']+=o
            if x.get('test'): x['test']['id']+=o; x['test']['suiteID']+=o
            if 'testID' in x: x['testID']+=o
        out+=ev
    return out,hung
def flutter1(k,timeout,files):
    p=subprocess.Popen(['flutter','test','--no-pub','--machine','-j',J,*files],cwd=P[k],stdout=subprocess.PIPE,stderr=subprocess.DEVNULL,text=True,start_new_session=True)
    import threading,signal
    ev=[]; last=[time.time()]
    def rd():
        for l in p.stdout:
            last[0]=time.time()
            try:
                x=json.loads(l)
                if isinstance(x,dict): ev.append(x)
            except ValueError: pass
    t=threading.Thread(target=rd); t.start(); hung=False
    while t.is_alive():
        t.join(2)
        if time.time()-last[0]>timeout or mem()<700: hung=True; os.killpg(p.pid,signal.SIGKILL); break
    t.join(5); return ev,hung
def record(k):
    d=clean(k); ts=tests(k)
    for i,f in enumerate(ts):
        open(f'{d}/r{i}_test.dart','w').write(HEAD%os.path.relpath(f,d)+f"void main(){{ setUpAll(()=>mutRecording=true); t.main(); tearDownAll((){{File('{S}/{k}.hit.{i}').writeAsStringSync(jsonEncode(mutHits.toList()));}}); }}\n")
    ev,h=flutter(k,240); bad=[e for e in ev if e.get('type')=='testDone' and e['result']!='success' and not e.get('hidden')]
    hits={}
    for i,f in enumerate(ts):
        q=f'{S}/{k}.hit.{i}'
        if os.path.exists(q): hits[f]=json.load(open(q)); os.remove(q)
        else: print('no hits',f)
    json.dump(hits,open(f'{S}/{k}.hits.json','w')); print(k,'files',len(ts),'recorded',len(hits),'failed',len(bad),'hung',h); clean(k)
def rounds(k,only=None,maxround=9):
    """Tests every mutant that this package's tests reach."""
    hits={M+'/'+f.split('/gymapp-mobile/')[-1]:v for f,v in json.load(open(f'{S}/{k}.hits.json')).items()}; rf=f'{S}/{k}.res.json'
    res=json.load(open(rf)) if os.path.exists(rf) else {}   # id -> [status, killer]
    done=res.get('_done',{}); res['_done']=done              # id -> files already tried
    cov={}
    for f,ids in hits.items():
        for m in ids: cov.setdefault(m,[]).append(f)
    size={f:len(i) for f,i in hits.items()}
    want=[m for m in cov if only is None or m in only]
    r=int(res.get('_round',0))
    while r<maxround:
        plan={}
        for m in want:
            if str(m) in res: continue
            left=[f for f in sorted(cov[m],key=lambda f:size[f]) if f not in done.get(str(m),[])]
            for f in left[:{0:1,1:2,2:4}.get(r,99)]: plan.setdefault(f,[]).append(m)
        if not plan: break
        d=clean(k); idx={}; n=0
        for f,ids in plan.items():
            for a in range(0,len(ids),25):
                part=ids[a:a+25]; idx[f'm{n}_test.dart']=(f,part)
                body=''.join(f"group('MUT{m}#',(){{setUpAll(()=>mutSet({m}));t.main();tearDownAll(()=>mutSet(0));}});\n" for m in part)
                open(f'{d}/m{n}_test.dart','w').write(HEAD%os.path.relpath(f,d)+"import 'package:gymapp_core/mut_watch.dart';\nvoid main(){setUpAll(mutWatch);group('MUT0#a',t.main);\n"+body+"group('MUT0#b',t.main);}\n"); n+=1
        t0=time.time(); ev,hung=flutter(k,150); suites={};nm={};started={};finished=set();killed={};ctl=set();okfile=set()
        for e in ev:
            if e['type']=='suite': suites[e['suite']['id']]=os.path.basename(e['suite']['path'])
            elif e['type']=='testStart': nm[e['test']['id']]=(suites.get(e['test']['suiteID']),e['test']['name'])
            elif e['type']=='testDone' and e['testID'] in nm:
                s,name=nm[e['testID']]
                if not name.startswith('MUT'):
                    if e['result']!='success' and not e.get('hidden'): ctl.add(s)
                    continue
                m=int(name[3:name.index('#')])
                finished.add((s,m)); okfile.add(s) if name.startswith('MUT0#b') else None
                if e['result']!='success' and '(setUpAll)' not in name and '(tearDownAll)' not in name:
                    if m==0: ctl.add(s)
                    else: killed.setdefault(s,{})[m]=name
        for q in glob.glob(S+'/hang.*'):
            h=int(q.split('.')[-1]); os.remove(q)
            if h: res[str(h)]=['timeout','','','']
        for s,(f,part) in idx.items():
            bad=s in ctl or s not in okfile
            for m in part:
                if m in killed.get(s,{}): res[str(m)]=['killed',os.path.relpath(f,M),killed[s][m][:160],'recheck' if bad else '']
                elif not bad: done.setdefault(str(m),[]).append(f)
                elif bad and (s,m) not in finished: pass
                elif bad: done.setdefault(str(m),[]).append(f)
            if bad: print('UNSURE',s,os.path.relpath(f,M),len(part))
        res['_round']=r; json.dump(res,open(rf,'w'))
        print(f'round {r}: files {n} runs {sum(map(len,plan.values()))} killed so far {sum(1 for x in res if x[0]!="_")} / {len(want)} {time.time()-t0:.0f}s hung={hung}',flush=True)
        r+=1
    clean(k)
if __name__=='__main__':
    if sys.argv[1]=='record': record(sys.argv[2])
    else:
        i,n=(int(x) for x in sys.argv[3].split('/')) if len(sys.argv)>3 else (0,1)
        only=None
        if os.path.exists(S+'/only.json'): only=set(json.load(open(S+'/only.json')))
        hs=json.load(open(f'{S}/{sys.argv[2]}.hits.json')); al=sorted({m for v in hs.values() for m in v if only is None or m in only})
        rounds(sys.argv[2],set(al[i::n]))
