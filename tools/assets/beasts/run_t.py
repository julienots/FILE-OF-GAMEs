import sys; from cervid import *; import canid
W='/tmp/claude-0/s/406207233336/scratchpad/betes/work/'
n=sys.argv[1]
if n=='cerf': S=deer(); antlers(S,S.H)
if n=='biche': S=deer(False)
if n=='wolf': S=canid.wolf()
if n=='echo': import echo; S=echo.bodies()
if n=='crane': import echo; S=Sculpt(); echo.skull(S); antlers(S,echo.H,1.24,.012,5,.0175,3)
if n=='sk': import echo; S=Sculpt(); echo.skull(S)
v,f=mesh(S,float(sys.argv[2]) if len(sys.argv)>2 else .006); print(len(v),v.min(0),v.max(0)); np.savez(W+n+'.npz',v=v,f=f)
