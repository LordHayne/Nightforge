#!/usr/bin/python3
# Splits a frame trace of a VR round (BASALT_FRAME_TRACE, written by vr-test.sh game) into where each
# frame spent its time: the game drawing, the waits in xrWaitFrame, the stretch after xrEndFrame.
#   python3 -I engine/vr/trace-split.py ~/Library/Caches/nightforge-vr/logs/game-<appid>-trace-<stamp>.csv
import csv, sys, statistics as st
rows=[]; gpu={}; cons={}
with open(sys.argv[1]) as f:
    for line in f:
        if line.startswith('type,'): cols=line.strip().split(','); break
    ix={c:i for i,c in enumerate(cols)}
    for r in csv.reader(f):
        if not r or r[0] not in ('frame','late'): continue
        g=lambda k: int(r[ix[k]]) if r[ix[k]] not in ('','-1') else None
        if r[0]=='late':
            cf=g('control_frame')
            if cf is not None:
                if g('gpu_fence_wait') is not None: gpu[cf]=g('gpu_fence_wait')
                if g('consume_wait') is not None: cons[cf]=g('consume_wait')
        else:
            rows.append(dict(we=g('wait_enter'),bw=g('budget_wait'),wx=g('wait_exit'),b=g('begin'),ee=g('end_enter'),ex=g('end_exit'),cf=g('control_frame'),layers=g('projection_layers')))
def pc(v,p): v=sorted(v); return v[min(len(v)-1,int(len(v)*p))]/1000 if v else float('nan')
ok=[r for r in rows if None not in (r['we'],r['bw'],r['wx'],r['b'],r['ee'],r['ex'])]
loop=[b['we']-a['we'] for a,b in zip(ok,ok[1:])]
def show(name,v): print(f"{name:34s} p10 {pc(v,.1):5.1f}  p50 {pc(v,.5):5.1f}  p90 {pc(v,.9):5.1f}  p99 {pc(v,.99):5.1f} ms")
print(len(ok),'frames')
show('loop (xrWaitFrame to xrWaitFrame)',loop)
show('  in xrWaitFrame, total',[r['wx']-r['we'] for r in ok])
show('    of that: blocked by budget',[r['bw'] for r in ok])
show('    of that: pacing sleep',[r['wx']-r['we']-r['bw'] for r in ok])
show('  wait_exit -> xrBeginFrame',[r['b']-r['wx'] for r in ok])
show('  begin -> xrEndFrame (render)',[r['ee']-r['b'] for r in ok])
show('  xrEndFrame -> next xrWaitFrame',[b['we']-a['ex'] for a,b in zip(ok,ok[1:])])
g=[gpu[r['cf']] for r in ok if r['cf'] in gpu]; c=[cons[r['cf']] for r in ok if r['cf'] in cons]
show('fence wait after xrEndFrame',g); show('consume after fence',c)
n=len(ok); blocked=sum(1 for r in ok if r['bw']>1000)
print(f"frames blocked >1 ms by the budget: {blocked} of {n} = {100*blocked/n:.0f} %")
# by loop class
for lo,hi,label in ((0,14300,'on time (<=14.3 ms)'),(14300,20000,'14.3-20 ms'),(20000,10**9,'>20 ms')):
    sel=[(a,l) for a,l in zip(ok,loop) if lo<l<=hi]
    if not sel: continue
    bw=[a['bw'] for a,_ in sel]; rd=[a['ee']-a['b'] for a,_ in sel]; gg=[gpu[a['cf']] for a,_ in sel if a['cf'] in gpu]
    print(f"{label:22s} {len(sel):6d} frames | budget p50 {pc(bw,.5):5.1f} | render p50 {pc(rd,.5):5.1f} | fence p50 {pc(gg,.5):5.1f} p90 {pc(gg,.9):5.1f}")
