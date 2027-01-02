#!/usr/bin/env python3
"""Drive synthetic input in Azahar on a dedicated X11 test display.
Use only a disposable display (e.g. xvfb-run); never a shared desktop.
"""
import argparse,os,time,subprocess,shutil,ctypes as C,json,tempfile,re
from azahar_test_config import seed_test_config
from cia_test_install import install_test_cia
from pathlib import Path
root=Path(__file__).resolve().parents[1]
parser=argparse.ArgumentParser(description=__doc__)
parser.add_argument("--azahar",type=Path,required=True)
parser.add_argument("--runtime",type=Path,required=True)
parser.add_argument("--out",type=Path,required=True)
parser.add_argument("--display",required=True,help="Dedicated X11 test display (not the desktop)")
parser.add_argument("--install-test-cia",action="store_true",help="Install the validated CI-only test CIA into its disposable profile")
parser.add_argument("--games-folder",action="store_true",help="Test a named game directory under rmxp3ds/games")
parser.add_argument("--v10",action="store_true",help="Load compatibility input adapters")
parser.add_argument("--short-taps",action="store_true",help="Require one direction event per short tap")
args=parser.parse_args()
if args.install_test_cia and args.runtime.suffix.lower()!=".cia":
    parser.error("--install-test-cia requires a CIA")
out=args.out.resolve(); out.mkdir(parents=True,exist_ok=True)
temp=tempfile.TemporaryDirectory(prefix="tls-input-")
home=Path(temp.name); seed_test_config(home); base=home/".local/share/azahar-emu/sdmc/rmxp3ds"
game=base/"games"/"Synthetic" if args.games_folder else base/"game"; test=base/"test"
game.mkdir(parents=True); test.mkdir()
if args.games_folder:(game/"Game.ini").write_text("[Game]\nTitle=Synthetic input probe\n")
config={"rgssVersion":3,"windowTitle":"RGSS3 input probe","customScript":"probe.rb","pathCache":False,"enableHires":False}
(game/"mkxp.json").write_text(json.dumps(config))
script=(root/"tests/rgss3/input_navigation.rb").read_text()
if args.v10:
    compat=root/"compat/v10"
    scripts=("3ds_win32_extras.rb","3ds_win32_input.rb","3ds_playability.rb")
    script="\n".join((compat/f).read_text() for f in scripts)+"\nThreeDSPlayability.install\n"+script
(game/"probe.rb").write_text(script)
env=os.environ.copy()
env.update(HOME=str(home),DISPLAY=args.display,XDG_DATA_HOME=str(home/".local/share"),XDG_CONFIG_HOME=str(home/".config"),XDG_CACHE_HOME=str(home/".cache"),XDG_STATE_HOME=str(home/".local/state"),QT_QPA_PLATFORM="xcb",LIBGL_ALWAYS_SOFTWARE="1",LANG="C.UTF-8")
xlib=C.CDLL('libX11.so.6'); xtst=C.CDLL('libXtst.so.6'); D=C.c_void_p; W=C.c_ulong
xlib.XOpenDisplay.argtypes=[C.c_char_p]; xlib.XOpenDisplay.restype=D
xlib.XDefaultRootWindow.argtypes=[D]; xlib.XDefaultRootWindow.restype=W
xlib.XQueryTree.argtypes=[D,W,C.POINTER(W),C.POINTER(W),C.POINTER(C.POINTER(W)),C.POINTER(C.c_uint)]
xlib.XFetchName.argtypes=[D,W,C.POINTER(C.c_char_p)]; xlib.XFree.argtypes=[D]
xlib.XSetInputFocus.argtypes=[D,W,C.c_int,C.c_ulong]; xlib.XRaiseWindow.argtypes=[D,W]
xlib.XStringToKeysym.argtypes=[C.c_char_p]; xlib.XStringToKeysym.restype=C.c_ulong
xlib.XKeysymToKeycode.argtypes=[D,C.c_ulong]; xlib.XKeysymToKeycode.restype=C.c_ubyte
xlib.XFlush.argtypes=[D]; xlib.XCloseDisplay.argtypes=[D]
xtst.XTestFakeKeyEvent.argtypes=[D,C.c_uint,C.c_int,C.c_ulong]
def frame():
 try:return int(next(line[2:] for line in reversed((test/'input-events.txt').read_text().splitlines()) if line.startswith('F ')))
 except (OSError,ValueError,StopIteration):return -1
def wait_frame(n,seconds=45):
 end=time.monotonic()+seconds
 while frame()<n and time.monotonic()<end and p.poll() is None:time.sleep(.04)
 if frame()<n:raise RuntimeError(f'frame {n} not reached, last={frame()}')
def focus():
 r=W(); par=W(); children=C.POINTER(W)(); n=C.c_uint()
 xlib.XQueryTree(d,xlib.XDefaultRootWindow(d),C.byref(r),C.byref(par),C.byref(children),C.byref(n))
 selected=None
 fallback=[]; modal=False
 for i in range(n.value):
  name=C.c_char_p()
  if xlib.XFetchName(d,children[i],C.byref(name)):
   title=(name.value or b'').decode(errors='replace'); print('window',title,flush=True)
   if 'update available' in title.lower():modal=True
   if any(name in title.lower() for name in ('mkxp-z-3ds','rgss3 runtime','rgss3test','rgss3dev')) and 'Secondary Window' not in title:
    selected=children[i]
   elif re.fullmatch(r"Azahar [0-9][0-9.]+",title):
    fallback.append(children[i])
   xlib.XFree(name)
 if children:xlib.XFree(children)
 if modal:raise RuntimeError('Azahar update dialog in isolated test profile')
 if not selected and len(fallback)==1:selected=fallback[0]
 if not selected:raise RuntimeError('Azahar game window not found')
 xlib.XRaiseWindow(d,selected);xlib.XSetInputFocus(d,selected,1,0);xlib.XFlush(d)
def key(k,on):
 code=xlib.XKeysymToKeycode(d,xlib.XStringToKeysym(k.encode()))
 if not code:raise RuntimeError(k)
 xtst.XTestFakeKeyEvent(d,code,int(on),0);xlib.XFlush(d)
 print('key',k,on,'frame',frame(),flush=True)
p=None;d=None
try:
 d=xlib.XOpenDisplay(env['DISPLAY'].encode())
 if not d:raise RuntimeError('display unavailable')
 # The test uses a dedicated X server. Disable X11 host auto-repeat so
 # the emulated game's own held-button repeat is the only repeat source.
 xlib.XAutoRepeatOff.argtypes=[D]
 xlib.XAutoRepeatOff(d)
 xlib.XFlush(d)
 runtime=args.runtime.resolve()
 if args.install_test_cia:
  runtime=install_test_cia(args.azahar,runtime,home,out,env)
 p=subprocess.Popen([str(args.azahar.resolve()),str(runtime)],env=env,stdout=(out/'emulator.stdout').open('w'),stderr=subprocess.STDOUT)
 wait_frame(4,90);focus()
 for k in ['g','t','f','h','Down','Up','Left','Right','a','s','q','w']:
  start=frame(); hold=6 if args.short_taps else (42 if k in ('g','Down') else 22)
  key(k,True);wait_frame(start+hold);key(k,False);wait_frame(start+hold+8)
 print('finished injections',frame(),flush=True)
 wait_frame(448)
 end=time.monotonic()+10
 while time.monotonic()<end and 'COMPLETE' not in (test/'input-events.txt').read_text():time.sleep(.05)
finally:
 if d:xlib.XCloseDisplay(d)
 if p and p.poll() is None:
  p.terminate()
  try:p.wait(timeout=5)
  except subprocess.TimeoutExpired:p.kill();p.wait()
 if (test/'input-events.txt').exists():shutil.copy(test/'input-events.txt',out/'input-events.txt')
 for path in (base/'mkxp-stderr.txt',home/'.local/share/azahar-emu/log/azahar_log.txt'):
  if path.exists():shutil.copy(path,out/path.name)
 temp.cleanup()
subprocess.run(['python3',str(root/'tools/check-input-probe.py'),str(out/'input-events.txt'),('--require-single-taps' if args.short_taps else '--require-down-repeat')],check=True)
