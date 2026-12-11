import pathlib as pl, subprocess as sp, hashlib, json, tarfile, io, concurrent.futures
P=pl.Path
def get(url):
 return sp.check_output(['curl','--max-time','45','-fsSL',url])
def run(d,*args):return sp.check_output(['git','-C',d,*args],text=True).strip()
def check(p):
 d=P('source',p)
 data=json.loads(P('hex',p+'.json').read_bytes())
 tags=dict((ref.removeprefix('refs/tags/'),sha) for sha,ref in (x.split() for x in run(d,'ls-remote','--tags','origin').splitlines()))
 base=dict(head=run(d,'rev-parse','HEAD'),branch=run(d,'branch','--show-current'), date=run(d,'log','-1','--format=%cs'),tagged={k:v for k,v in tags.items() if '-' not in k and not k.endswith('^{}')},releases={})
 for v in dict.fromkeys([data.get('latest_stable_version'),data.get('latest_version')]):
  if not v: continue
  r=json.loads(get(f'https://hex.pm/api/packages/{p}/releases/{v}'))
  name=p+'-'+v
  tar=get(f'https://repo.hex.pm/tarballs/{name}.tar')
  assert hashlib.sha256(tar).hexdigest()==r['checksum']
  t=tarfile.open(fileobj=io.BytesIO(tar))
  src=tarfile.open(fileobj=io.BytesIO(t.extractfile('contents.tar.gz').read()))
  out=P('hex',name);src.extractall(out,filter='data')
  diff=[str(x.relative_to(out)) for x in (out/'lib').rglob('*') if x.is_file() and (not (d/x.relative_to(out)).is_file() or (d/x.relative_to(out)).read_bytes()!=x.read_bytes())]
  base['releases'][v]=dict(tag=tags.get('v'+v+'^{}',tags.get('v'+v)),published=r['inserted_at'],sha256=r['checksum'],licences=data['meta']['licenses'],elixir=r['meta'].get('elixir'),requirements=r['requirements'],retirement=r.get('retirement'),advisories=r.get('security_advisories','field absent'),changed_lib=diff,notice=[x for x in src.getnames() if x.lower().split('/')[-1] in ['notice','notice.txt','notice.md']])
 print(p,[(v,len(x['changed_lib']),x['tag']) for v,x in base['releases'].items()],flush=True)
 return p,base
with concurrent.futures.ThreadPoolExecutor(4) as e:P('proof/releases.json').write_text(json.dumps(dict(e.map(check,P('packages').read_text().split())),indent=2)+'\n')
