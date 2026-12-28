# python3 slow.py <gymapp-mobile of the untouched code> <slow.json> <i> <n> <workers> <minutes> : one break at a time in the source itself
import json,os,subprocess,sys,time,threading,shutil,signal
M,plan,i,n,W,mins=sys.argv[1],sys.argv[2],int(sys.argv[3]),int(sys.argv[4]),int(sys.argv[5]),float(sys.argv[6]); end=time.time()+mins*60
L=json.load(open(plan))[i::n]; res={}; lock=threading.Lock(); bad=set()
def run(d,k,fs,lim=240):
    p=subprocess.Popen(['flutter','test','--no-pub','-j','1',*fs],cwd=d+'/'+k,stdout=subprocess.PIPE,stderr=subprocess.STDOUT,text=True,start_new_session=True)
    try: out=p.communicate(timeout=lim)[0]; return p.returncode,out
    except subprocess.TimeoutExpired: os.killpg(p.pid,signal.SIGKILL); p.communicate(); return 99,'timeout'
def work(w):
    d=M+'' if w==0 else f'{M}.{w}'
    while True:
        with lock:
            if not L or time.time()>end: return
            m=L.pop(0)
        f=d+'/'+m['file']; src=open(f,encoding='utf-8',newline='').read(); u=src.encode('utf-16-le'); cut=lambda a,b=None:u[2*a:None if b is None else 2*b].decode('utf-16-le')  # Dart counts UTF-16 units
        if cut(m['s'],m['e'])!=m['orig']:
            with lock: res[m['id']]=['misplaced','']
            continue
        open(f,'w',encoding='utf-8',newline='').write(cut(0,m['s'])+(';' if m['stmt'] else m['repl'])+cut(m['e']))
        st='survived'; by=''
        try:
            for pk,fs in m['t']:
                c,out=run(d,pk,fs)
                if c==0: continue
                if 'Compilation failed' in out or 'Error: ' in out and 'Failed to load' in out: st='invalid'
                elif c==99: st='timeout'
                else: st='killed'; by=next((x.strip()[:200] for x in out.split('\n') if '[E]' in x),'')
                break
        finally: open(f,'w',encoding='utf-8',newline='').write(src)
        with lock:
            res[m['id']]=[st,by]; json.dump(res,open('slow-res.json','w'))
            if len(res)%20==0: print(time.strftime('%H:%M'),len(res),'left',len(L),flush=True)
T=[threading.Thread(target=work,args=(w,)) for w in range(W)]; [t.start() for t in T]; [t.join() for t in T]; print('left',len(L))
