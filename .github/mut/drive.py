# python3 drive.py <plan.json> <shard> <shards> <workers> <minutes> ; writes out/*.jsonl
import json,os,subprocess,sys,time,threading,zlib,glob
plan,i,n,W,mins=sys.argv[1],int(sys.argv[2]),int(sys.argv[3]),int(sys.argv[4]),float(sys.argv[5]); B=os.path.abspath('tests/MutRun/bin/Debug/net8.0'); O=os.path.abspath('out'); os.makedirs(O,exist_ok=True)
P=json.load(open(plan)); end=time.time()+mins*60; lock=threading.Lock()
def sh(*a): return subprocess.run(a,capture_output=True,text=True).stdout.strip()
def servers(w):
    sh('docker','rm','-f',f'sql{w}',f'red{w}'); sh('docker','run','-d','--name',f'sql{w}','-e','ACCEPT_EULA=Y','-e','MSSQL_SA_PASSWORD=Test_P@ss2024!','-e','MSSQL_MEMORY_LIMIT_MB=1800','-p',f'{14330+w}:1433','mcr.microsoft.com/mssql/server:2022-latest'); sh('docker','run','-d','--name',f'red{w}','-p',f'{16379+w}:6379','redis:7-alpine')
    for _ in range(60):
        if subprocess.run(['docker','exec',f'sql{w}','/opt/mssql-tools18/bin/sqlcmd','-S','localhost','-U','sa','-P','Test_P@ss2024!','-Q','SELECT 1','-C'],capture_output=True).returncode==0: return
        time.sleep(2)
def env(w): return dict(os.environ,MUT_SQL=f'Server=localhost,{14330+w};User Id=sa;Password=Test_P@ss2024!;TrustServerCertificate=True',MUT_REDIS=f'localhost:{16379+w}',TESTCONTAINERS_RYUK_DISABLED='true')
jobs=[]
_c=[0,set()]
def caught():
    if time.time()-_c[0]>60:
        _c[1]={l.split('\t')[0] for f in glob.glob(O+'/[IFH]*.jsonl') for l in open(f) if l.split('\t')[1:2] not in(['survived'],['survived-cut'])}; _c[0]=time.time()
    return _c[1]
for part in('I','F','H'):
    L=[x for x in P[part] if (part!='H' or True) and zlib.crc32(x['m'].encode())%n==i]
    for k in range(0,len(L),40): jobs.append((part,k,L[k:k+40]))
for k,m in enumerate(x for x in P.get('fresh',[]) if zlib.crc32(x['m'].encode())%n==i): jobs.append(('S',k,m))
def work(w):
    servers(w); used=0
    while True:
        with lock:
            if not jobs or time.time()>end: return
            part,k,x=jobs.pop(0)
        used+=1
        if used%40==0: servers(w)
        if part=='S':
            if x['m'] in caught(): continue
            t=f'{O}/t{w}.txt'; open(t,'w').write('\n'.join(x['t'])); now=time.time()
            try: r=subprocess.run(['dotnet','MutRun.dll','fresh',x['m'],t,f'{O}/S{i}-{w}.jsonl'],cwd=B,env=env(w),stdout=subprocess.DEVNULL,stderr=subprocess.DEVNULL,timeout=600).returncode
            except subprocess.TimeoutExpired: r=99
            if r: open(f'{O}/S{i}-{w}.jsonl','a').write(f"{x['m']}\tkilled\tcrash\texit {r}\t0\n")
            continue
        pf=f'{O}/p{w}.json'; rf=f'{O}/{part}{i}-{k}.jsonl'; x=[y for y in x if part=='I' or y['m'] not in caught()]; json.dump(x,open(pf,'w'))
        for _ in range(60):
            try: r=subprocess.run(['dotnet','MutRun.dll','run',pf,rf],cwd=B,env=env(w),stdout=subprocess.DEVNULL,stderr=open(f'{O}/err{w}.txt','a'),timeout=1500).returncode
            except subprocess.TimeoutExpired: r=99
            if r==0: break
            if r not in(75,76,77):
                m=open(rf+'.now').read()
                if m not in [l.split('\t')[0] for l in open(rf)]: open(rf,'a').write(f'{m}\tcrashed\t\texit {r}\t0\n')
        print(time.strftime('%H:%M'),part,k,'left',len(jobs),flush=True)
T=[threading.Thread(target=work,args=(w,)) for w in range(W)]; [t.start() for t in T]; [t.join() for t in T]
print('left',len(jobs)); json.dump([ (p,k) for p,k,_ in jobs],open(f'{O}/left{i}.json','w'))
