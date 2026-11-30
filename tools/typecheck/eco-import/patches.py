"""Edits to the merged copy so eco's checker fits Elm OS's edited parser."""
import os, sys
root = sys.argv[1]
def suball(rel, old, new):
    p = os.path.join(root, rel); s = open(p).read()
    if old not in s: sys.exit(f'patches: {rel}: not found: {old[:70]!r}')
    open(p, 'w').write(s.replace(old, new))
def sub(rel, old, new, count=1):
    p = os.path.join(root, rel); s = open(p).read()
    if old not in s: sys.exit(f"patches: {rel}: not found: {old[:70]!r}")
    open(p, 'w').write(s.replace(old, new, count))

sub('Compiler/Reporting/Render/Type.elm', 'srcFieldToDocs : Src.C2 ( Src.C1', 'srcFieldToDocs : Src.C2Eol ( Src.C1')
sub('Compiler/Nitpick/PatternMatches.elm', 'List.splitAt arity patterns', '( List.take arity patterns, List.drop arity patterns )')
# list-extra's andMap is map2 (<|)
sub('Compiler/Nitpick/PatternMatches.elm', '|> List.andMap (isExhaustive (List.filterMap specializeRowByAnything matrix) (n - 1))', '|> (\\fs -> List.map2 (\\f x -> f x) fs (isExhaustive (List.filterMap specializeRowByAnything matrix) (n - 1)))')
suball('Compiler/Canonicalize/Type.elm', 'Src.C2 ( Src.C1', 'Src.C2Eol ( Src.C1')
suball('Compiler/Canonicalize/Expression.elm', 'Src.Case expr branches ->', 'Src.Case _ expr branches ->')
# the checker's reports quote the lines a region is on, so its tree uses the text's rows
sub('Compiler/Parse/Module.elm', 'case P.fromByteString (chompModule projectType) E.ModuleBadEnd source of', 'case P.fromByteStringWithRows (chompModule projectType) E.ModuleBadEnd source of')
