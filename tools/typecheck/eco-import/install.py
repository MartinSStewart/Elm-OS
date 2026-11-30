"""Copy proj/src into Elm OS's elm/src with eco's helper modules renamed under Extra."""
import os, re, shutil, sys
W = '/tmp/claude-0/-home-user/857cfb0d-5c54-5a36-90f6-b2200a26f041/scratchpad/import'
src = W + '/proj/src'; dst = '/home/user/Elm-OS/elm/src'
RENAME = {
    'Checker': 'Compiler.Checker',
    'Utils.Main': 'Extra.Utils',
    'Utils.Bytes.Decode': 'Extra.Bytes.Decode',
    'Utils.Bytes.Encode': 'Extra.Bytes.Encode',
    'Prelude': 'Extra.Prelude',
    'Text.PrettyPrint.ANSI.Leijen': 'Extra.Leijen',
    'Pretty': 'Extra.Pretty',
    'Pretty.Renderer': 'Extra.Pretty.Renderer',
    'Pretty.Internals': 'Extra.Pretty.Internals',
    'Levenshtein': 'Extra.Levenshtein',
}
SKIP = {'CheckerCli.elm'}
for root, _, files in os.walk(src):
    for f in files:
        if not f.endswith('.elm'): continue
        rel = os.path.relpath(os.path.join(root, f), src)
        if rel in SKIP: continue
        mod = rel[:-4].replace('/', '.')
        new = RENAME.get(mod, mod)
        text = open(os.path.join(root, f)).read()
        text = re.sub(r'^module ' + re.escape(mod) + r'\b', 'module ' + new, text, count=1, flags=re.M)
        def imp(m):
            name, rest = m.group(1), m.group(2)
            if name not in RENAME: return m.group(0)
            if ' as ' in rest or '.' in name:
                return 'import ' + RENAME[name] + rest
            return 'import ' + RENAME[name] + ' as ' + name + rest
        text = re.sub(r'^import ([A-Z][\w.]*)(.*)$', imp, text, flags=re.M)
        out = os.path.join(dst, new.replace('.', '/') + '.elm')
        os.makedirs(os.path.dirname(out), exist_ok=True)
        open(out, 'w').write(text)
print('ok')
