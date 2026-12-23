"""Copy at-chat modules into Elm OS, keeping only the declarations reachable from roots.
usage: prune.py ATCHAT_ROOT OUT_SRC ROOT... (roots as Module.name; Module.* for all of a module)
"""
import re,os,sys,json
root=sys.argv[1]; out=sys.argv[2]; roots=sys.argv[3:]
ej=json.load(open(root+'/elm.json'))
dirs=[root+'/'+d for d in ej['source-directories'] if d.startswith('src') or d.startswith('vendored')]+[d for d in os.environ.get('EXTRA_DIRS','').split(':') if d]
RENAME={'Types':'AtChat.Protocol'}
# at-chat modules Elm OS has a module of its own for (SHARED="AtChatModule=ElmOsModule ..."):
# not copied, and imports of them name Elm OS's instead.
SHARED=dict(pair.split('=') for pair in os.environ.get('SHARED','').split())
def newname(m): return RENAME.get(m,'AtChat.'+m)
def find(m):
    for d in dirs:
        p=os.path.join(d,*m.split('.'))+'.elm'
        if os.path.exists(p): return p
def strip(text):
    # remove comments and string/char literals (keep length roughly irrelevant)
    text=re.sub(r'\{-.*?-\}','',text,flags=re.S)
    text=re.sub(r'"""(?:.|\n)*?"""','""',text)
    text=re.sub(r'"(?:\\.|[^"\\\n])*"','""',text)
    text=re.sub(r"'(?:\\.|[^'\\\n])+'","' '",text)
    text=re.sub(r'--[^\n]*','',text)
    return text
mods={}
def parse(m):
    if m in mods: return mods[m]
    if m in SHARED: mods[m]=None; return None
    p=find(m)
    if not p: mods[m]=None; return None
    src=open(p).read()
    lines=src.split('\n')
    # header end: first import or first decl
    imports=[]  # (line_text, module, alias, exposing list or '..')
    decls=[]    # dict(name, kind, text, ctors)
    i=0; n=len(lines)
    header_end=None
    pending_doc=[]
    def block(i):
        b=[lines[i]]; i+=1
        while i<n and (lines[i].startswith(' ') or lines[i].strip()=='' ):
            b.append(lines[i]); i+=1
        while b and b[-1].strip()=='': b.pop(); 
        return b,i
    while i<n:
        l=lines[i]
        if l.startswith('module ') or l.startswith('port module ') or l.startswith('effect module '):
            b,i=block(i); continue
        if l.startswith('import '):
            b,i=block(i); t=' '.join(x.strip() for x in b)
            mm=re.match(r'import\s+([\w.]+)(?:\s+as\s+(\w+))?(?:\s+exposing\s*\((.*)\))?\s*$',t)
            mod,alias,exp=mm.groups()
            if exp is None: el=[]
            elif exp.strip()=='..': el='..'
            else:
                el=[]; depth=0; cur=''
                for ch in exp:
                    if ch=='(' : depth+=1
                    if ch==')' : depth-=1
                    if ch==',' and depth==0: el.append(cur.strip()); cur=''
                    else: cur+=ch
                if cur.strip(): el.append(cur.strip())
            imports.append((mod,alias,el)); continue
        if l.startswith('{-|'):
            doc=[l]
            if '-}' not in l:
                i+=1
                while i<n and '-}' not in lines[i]: doc.append(lines[i]); i+=1
                doc.append(lines[i])
            i+=1; pending_doc=doc; continue
        if l.startswith('{-'):
            while i<n and '-}' not in lines[i]: i+=1
            i+=1; continue
        if l.startswith('--') or l.strip()=='':
            i+=1; continue
        if l.strip() in ('type','type alias') and i+1<n:
            l2=l.strip()+' '+lines[i+1].strip()
        else:
            l2=l
        mm=re.match(r'^type\s+alias\s+(\w+)',l2) or re.match(r'^type\s+(\w+)',l2)
        if mm:
            b,i=block(i); text='\n'.join(b); name=mm.group(1)
            ctors=[]
            if not l2.startswith('type alias'):
                body=strip(text).partition('=')[2]
                ctors=re.findall(r'(?:^|\|)\s*([A-Z]\w*)', body)
            decls.append(dict(name=name,kind='type',text='\n'.join(pending_doc+b),ctors=ctors,alias=l2.startswith('type alias')))
            pending_doc=[]; continue
        mm=re.match(r'^port\s+(\w+)',l)
        if mm:
            b,i=block(i); pending_doc=[]; continue  # drop ports
        mm=re.match(r'^(\w+)\s*:',l)
        if mm:
            name=mm.group(1); b,i=block(i)
            # definition follows
            if i<n and re.match(r'^'+re.escape(name)+r'\b',lines[i]):
                b2,i=block(i); b=b+b2
            decls.append(dict(name=name,kind='val',text='\n'.join(pending_doc+b),ctors=[])); pending_doc=[]; continue
        mm=re.match(r'^(\w+)\b',l)
        if mm:
            b,i=block(i)
            decls.append(dict(name=mm.group(1),kind='val',text='\n'.join(pending_doc+b),ctors=[])); pending_doc=[]; continue
        mm=re.match(r'^\(\S+\)',l)
        b,i=block(i); pending_doc=[]
    byname={}
    ctor_of={}
    for d in decls:
        byname[d['name']]=d
        for c in d['ctors']: ctor_of[c]=d['name']
    mods[m]=dict(path=p,imports=imports,decls=decls,byname=byname,ctor_of=ctor_of)
    return mods[m]
def resolve_scope(m):
    info=parse(m)
    alias={}; exposed={}; star=[]
    for mod,al,el in info['imports']:
        alias[al or mod]=mod; alias.setdefault(mod,mod)
        if el=='..': star.append(mod)
        else:
            for e in el:
                nm=e.split('(')[0].strip()
                exposed[nm]=mod
                if '(..)' in e.replace(' ',''):
                    exposed[nm+'(..)']=mod
    return alias,exposed,star
keep={}   # module -> set(names)
todo=[]
for r in roots:
    m,_,nm=r.rpartition('.')
    todo.append((m,nm))
def add(m,nm):
    info=parse(m)
    if not info: return False
    if nm=='*':
        for d in info['decls']: todo.append((m,d['name']))
        return True
    if nm in info['byname']: todo.append((m,nm)); return True
    if nm in info['ctor_of']: todo.append((m,info['ctor_of'][nm])); return True
    return False
external=set()
while todo:
    m,nm=todo.pop()
    info=parse(m)
    if info is None: external.add(m); continue
    if nm=='*':
        for d in info['decls']: todo.append((m,d['name']))
        continue
    if nm in info['ctor_of']:
        parent=info['ctor_of'][nm]
        if nm in info['byname'] and parent!=nm: todo.append((m,parent))
        else: nm=parent
    if nm not in info['byname']: continue
    if nm in keep.setdefault(m,set()): continue
    keep[m].add(nm)
    d=info['byname'][nm]
    alias,exposed,star=resolve_scope(m)
    body=strip(d['text'])
    body=re.sub(r'^\S+\s*:','',body,count=0) if False else body
    for q,name in re.findall(r'\b((?:[A-Z]\w*\.)+)(\w+)',body):
        mod=alias.get(q[:-1])
        if mod is None: continue
        if parse(mod): todo.append((mod,name))
        else: external.add(mod)
    for name in set(re.findall(r'(?<![\w.])([A-Za-z_]\w*)\b(?!\.)',body)):
        if name in info['byname'] or name in info['ctor_of']:
            if name!=nm: todo.append((m,name))
            continue
        if name in exposed:
            mod=exposed[name]
            if parse(mod): todo.append((mod,name))
            else: external.add(mod)
            continue
        hit=False
        for mod in star:
            mi=parse(mod)
            if mi and (name in mi['byname'] or name in mi['ctor_of']): todo.append((mod,name)); hit=True; break
        # ctor exposed via T(..)
        if not hit:
            for k,mod in exposed.items():
                if k.endswith('(..)'):
                    mi=parse(mod)
                    if mi and mi['ctor_of'].get(name)==k[:-4]: todo.append((mod,name)); break
# write
total=0
report=[]
for m in sorted(keep):
    info=parse(m)
    kept=[d for d in info['decls'] if d['name'] in keep[m]]
    text='\n\n\n'.join(d['text'] for d in kept)
    stext=strip(text)
    alias,exposed,star=resolve_scope(m)
    imps=[]; renames=[]
    for mod,al,el in info['imports']:
        q=al or mod
        used_q=re.search(r'(?<![\w.])'+re.escape(q)+r'\.[A-Za-z]',stext) is not None
        new_el=[]
        if el=='..':
            new_el='..'; used_e=True
        else:
            for e in el:
                nm=e.split('(')[0].strip()
                if nm=='':
                    if e.strip('() ') in stext: new_el.append(e)
                    continue
                ctors=[]
                mi=parse(mod)
                if mi and '(..)' in e.replace(' ','') and nm in mi['byname']: ctors=mi['byname'][nm]['ctors']
                if mi and nm not in keep.get(mod,set()): continue
                if re.search(r'(?<![\w.])'+re.escape(nm)+r'\b(?!\.)',stext) or any(re.search(r'(?<![\w.])'+c+r'\b(?!\.)',stext) for c in ctors):
                    new_el.append(e)
            used_e=bool(new_el)
        if not (used_q or used_e): continue
        if mod in keep: mod2=newname(mod)
        elif parse(mod): continue  # internal module but nothing kept?? skip
        else: mod2=SHARED.get(mod,mod)
        line='import '+mod2
        if al: line+=' as '+al
        elif mod2!=mod and '.' not in mod: line+=' as '+mod
        elif mod2!=mod: renames.append((mod,mod2))
        if new_el=='..': line+=' exposing (..)'
        elif new_el: line+=' exposing ('+', '.join(new_el)+')'
        imps.append(line)
    # rename qualified refs that use the full module name without alias: handled by 'as mod'
    exp=[]
    for d in kept:
        if d['kind']=='type' and not d['alias'] and d['ctors']: exp.append(d['name']+'(..)')
        else: exp.append(d['name'])
    hdr='module '+newname(m)+' exposing\n    ( '+'\n    , '.join(exp)+'\n    )\n\n'
    for a,b in renames: text=re.sub(r'(?<![\w.])'+re.escape(a)+r'\.(?=[A-Za-z])',b+'.',text)
    out_text=hdr+'\n'.join(imps)+'\n\n\n'+text+'\n'
    path=os.path.join(out,*newname(m).split('.'))+'.elm'
    os.makedirs(os.path.dirname(path),exist_ok=True)
    open(path,'w').write(out_text)
    total+=out_text.count('\n'); report.append((out_text.count('\n'),m,len(kept),len(info['decls'])))
for r in sorted(report): print(f'{r[0]:6} {r[1]} {r[2]}/{r[3]}')
print('total',total,'modules',len(keep))
print('external',sorted(external))
