from base import *; from apercu import *; import sys
from corps_thor import corps_thor
b=corps_thor(); T,U=b.tris(); S="/tmp/claude-0/s/447737256512/scratchpad/voir/"
print({k:v.round(3).tolist() for k,v in b.H.items() if not k.endswith('_r')})
sk=(.72,.52,.42)
planche([(b.V[:b.nb],T,sk)],S+"corps.png",[(0,3,(0,1.05,0),2.2),(40,3,(0,1.05,0),2.2),(90,3,(0,1.05,0),2.2),(180,3,(0,1.05,0),2.2)],l=430,h=800)
planche([(b.V[:b.nb],T,sk)],S+"tete.png",[(0,0,(0,1.93,0),.42),(35,0,(0,1.93,0),.42),(90,0,(0,1.93,0),.42)],l=560,h=700)
