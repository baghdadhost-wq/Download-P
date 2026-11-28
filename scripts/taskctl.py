import argparse,json,pathlib,collections,os
R=pathlib.Path(__file__).resolve().parents[1]
idx=json.loads((R/'TASK_INDEX.json').read_text()); p=R/'task-state.json'; state=json.loads(p.read_text())
statuses=['NOT_STARTED','IN_PROGRESS','IMPLEMENTED','TESTED','VERIFIED','BLOCKED','PLATFORM_LIMITED']
a=argparse.ArgumentParser(); a.add_argument('command',choices=['next','progress','audit','set']); a.add_argument('id',nargs='?'); a.add_argument('status',nargs='?',choices=statuses); a.add_argument('--evidence',default=''); args=a.parse_args()
if args.command=='next':
 for r in sorted(idx,key=lambda r: state[r['id']]['status']!='IN_PROGRESS'):
  if state[r['id']]['status'] in statuses[:4]: print(r['id'],r['path'],r['objective']); break
 else: print('No pending tasks; review blocked and platform-limited tasks and final audit.')
elif args.command=='progress':
 c=collections.Counter(x['status'] for x in state.values()); print(json.dumps(dict(c),indent=2)); print(f"Verified: {c['VERIFIED']}/{len(idx)} ({100*c['VERIFIED']/len(idx):.1f}%)")
elif args.command=='audit':
 ids=[r['id'] for r in idx]; errors=[]
 if len(ids)!=len(set(ids)) or set(ids)!=set(state): errors.append('ID mismatch')
 for r in idx:
  if not (R/r['path']).is_file(): errors.append('Missing '+r['path'])
  s=state[r['id']]
  if s['status'] not in statuses or (s['status'] in statuses[4:] and not s['evidence'].strip()): errors.append('Invalid state/evidence '+r['id'])
 print('Structural audit:',errors or 'PASS (not a functional verification)'); raise SystemExit(bool(errors))
else:
 if args.id not in state or not args.status: a.error('valid task ID and status required')
 if args.status in statuses[4:] and not args.evidence.strip(): a.error('evidence required')
 state[args.id]={'status':args.status,'evidence':args.evidence}; tmp=p.with_suffix('.tmp'); tmp.write_text(json.dumps(state,indent=2)); os.replace(tmp,p)
