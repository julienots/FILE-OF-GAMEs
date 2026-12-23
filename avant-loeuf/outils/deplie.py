"""Déplie « entete: corps » quand la ligne suivante est plus indentée (interdit en GDScript)."""
import re, sys
def fin_entete(l):
    p = 0; s = None
    for i, c in enumerate(l):
        if s: s = None if c == s else s; continue
        if c in "\"'": s = c
        elif c in "([{": p += 1
        elif c in ")]}": p -= 1
        elif c == ":" and p == 0 and l[i+1:i+2] != "=": return i
    return -1
for f in sys.argv[1:]:
    L = open(f).read().split("\n"); o = []; n = 0
    for i, l in enumerate(L):
        t = len(l) - len(l.lstrip("\t")); suiv = next((x for x in L[i+1:] if x.strip()), ""); ts = len(suiv) - len(suiv.lstrip("\t"))
        if ts == t + 1 and re.match(r"\t*(if|elif|else|for|while|func|static func)\b", l):
            k = fin_entete(l)
            if k > 0 and l[k+1:].strip() and not l[k+1:].strip().startswith("#"): o += [l[:k+1], "\t" * (t + 1) + l[k+1:].strip()]; n += 1; continue
        o.append(l)
    if n: open(f, "w").write("\n".join(o)); print(f, n)
