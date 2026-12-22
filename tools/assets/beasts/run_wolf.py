import sys; sys.path.append('/tmp/claude-0/s/406207233336/scratchpad/betes/pylib'); sys.path.insert(0,'.')
from canid import *; import numpy as np
S=wolf(); v,f=mesh(S,.004); print(len(v),len(f),v.min(0),v.max(0)); np.savez('/tmp/claude-0/s/406207233336/scratchpad/betes/work/wolf.npz',v=v,f=f)
if len(sys.argv)>1:
    S=Sculpt(); body(S,J,True); neck(S,J,True); v,f=mesh(S,.003); np.savez('/tmp/claude-0/s/406207233336/scratchpad/betes/work/raw.npz',v=v,f=f)
