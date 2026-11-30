"""merge.py PRUNED ELMOS OUT: for each module in PRUNED, write OUT/<mod>: ELMOS's copy if it
has one, with the top-level declarations only PRUNED has appended, their names exposed,
and PRUNED's imports that ELMOS's copy lacks added. Otherwise PRUNED's copy."""
import os, re, sys
pruned, elmos, out = sys.argv[1:4]

IMPORT = re.compile(r'^import [A-Z][\w.]*( as [A-Z]\w*)?( exposing\b.*)?$')
DECL = re.compile(r'^(type alias ([A-Z]\w*)|type ([A-Z]\w*)|([a-z_]\w*)\s*:)')

def header_end(lines):
    # index of the first line after the imports block
    last = -1
    for i, l in enumerate(lines):
        if IMPORT.match(l):
            last = i
        elif last >= 0 and l and not l[0].isspace():
            break
    j = last + 1
    while j < len(lines) and lines[j].startswith(' '):
        j += 1
    return j

def decls(text):
    lines = text.split('\n')
    start = header_end(lines)
    out = {}
    order = []
    i = start
    pending_doc = None
    while i < len(lines):
        l = lines[i]
        if l.startswith('{-|'):
            j = i
            while '-}' not in lines[j]:
                j += 1
            pending_doc = (i, j + 1)
            i = j + 1
            continue
        m = DECL.match(l)
        if m:
            name = m.group(2) or m.group(3) or m.group(4)
            s = pending_doc[0] if pending_doc and all(not x.strip() for x in lines[pending_doc[1]:i]) else i
            j = i + 1
            while j < len(lines) and not (lines[j] and not lines[j][0].isspace() and not lines[j].startswith('-}')):
                j += 1
            # name = ... line right after annotation belongs to this decl
            if m.group(4) and j < len(lines) and lines[j].startswith(name + ' ') or (m.group(4) and j < len(lines) and lines[j].startswith(name + '\n')):
                j += 1
                while j < len(lines) and not (lines[j] and not lines[j][0].isspace()):
                    j += 1
            body = '\n'.join(lines[s:j]).rstrip()
            kind = 'value' if m.group(4) else 'type'
            out[name] = (kind, body)
            order.append(name)
            pending_doc = None
            i = j
            continue
        if l and not l[0].isspace() and not l.startswith('--'):
            pending_doc = None
        i += 1
    return out, order

def exposing_span(text):
    a = text.index('exposing', re.search(r'^(port |effect )?module ', text, re.M).start())
    i = text.index('(', a)
    depth = 0
    for k in range(i, len(text)):
        if text[k] == '(':
            depth += 1
        elif text[k] == ')':
            depth -= 1
            if depth == 0:
                return i, k + 1
    raise ValueError

def exposed(text):
    i, j = exposing_span(text)
    inner = text[i + 1:j - 1]
    inner = re.sub(r'\([^()]*\)', lambda m: m.group(0).replace(',', ';'), inner)
    return [x.strip().replace(';', ',') for x in inner.split(',') if x.strip()]

def imports(text):
    res = {}
    lines = text.split('\n')
    for k, l in enumerate(lines):
        if IMPORT.match(l):
            full = l
            j = k + 1
            while j < len(lines) and lines[j].startswith(' '):
                full += '\n' + lines[j]
                j += 1
            res[l.split()[1]] = full
    return res

count = 0
KEEP = {'Compiler/Parse/Shader.elm'}
for root, _, files in os.walk(pruned):
    for f in files:
        if not f.endswith('.elm'):
            continue
        rel = os.path.relpath(os.path.join(root, f), pruned)
        p = open(os.path.join(root, f)).read()
        dst = os.path.join(out, rel)
        os.makedirs(os.path.dirname(dst), exist_ok=True)
        e_path = os.path.join(elmos, rel)
        if not os.path.exists(e_path):
            open(dst, 'w').write(p)
            continue
        e = open(e_path).read()
        pd, porder = decls(p)
        ed, _ = decls(e)
        missing = [n for n in porder if n not in ed]
        pexp0 = {x.split('(')[0] for x in exposed(p)}
        ebase0 = {x.split('(')[0] for x in exposed(e)}
        if (not missing and pexp0 <= ebase0) or rel in KEEP:
            open(dst, 'w').write(e)
            continue
        count += 1
        pexp = exposed(p)
        eexp = exposed(e)
        ebase = {x.split('(')[0] for x in eexp}
        add = [x for x in pexp if x.split('(')[0] not in ebase]
        # a type Elm OS exposes without (..) that the pruned copy exposes with (..)
        upgraded = []
        for x in pexp:
            b = x.split('(')[0]
            if x.endswith('(..)') and b in ebase and b + '(..)' not in eexp:
                upgraded.append(b)
        newexp = [x + '(..)' if x in upgraded else x for x in eexp] + add
        i, j = exposing_span(e)
        e = e[:i] + '(' + ', '.join(newexp) + ')' + e[j:]
        pim = imports(p)
        eim = imports(e)
        newim = [pim[m] for m in pim if m not in eim]
        if newim:
            lines = e.split('\n')
            h = header_end(lines)
            # insert after last import
            k = max(i for i, l in enumerate(lines[:h]) if l.startswith('import ') or l.startswith('    ')) if eim else h
            k = h
            if eim:
                lines = lines[:h] + newim + lines[h:]
                e = '\n'.join(lines)
            else:
                _, k = exposing_span(e)
                rest = e[k:]
                m = re.match(r'\s*\{-\|', rest)
                if m:
                    k = k + rest.index('-}') + 2
                e = e[:k] + '\n\n' + '\n'.join(newim) + e[k:]
        e = e.rstrip() + '\n\n\n' + '\n\n\n'.join(pd[n][1] for n in missing) + '\n'
        open(dst, 'w').write(e)
        print('merged', rel, ':', ' '.join(missing))
print(count, 'merged')
