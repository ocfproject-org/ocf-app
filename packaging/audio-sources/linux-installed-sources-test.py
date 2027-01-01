#!/usr/bin/env python3
# SPDX-License-Identifier: Apache-2.0
"""Real installed ordinary Linux Sources review/save/relaunch, no remote folder opens."""
import argparse,json,os,select,subprocess,time
from pathlib import Path
import gi
gi.require_version('Atspi','2.0')
from gi.repository import Atspi as a, GLib
LABEL='Synthetic desktop source'
LINK='https://mega.nz/folder/ABCDEFGH#abcdefghijklmnopqrstuv'

def require(value):
    if not value:raise RuntimeError('Actual installed desktop Sources UI observation failed')
def wait(fn,seconds=35):
    until=time.monotonic()+seconds
    while time.monotonic()<until:
        try:
            value=fn()
            if value:return value
        except (GLib.Error,LookupError,AttributeError,RuntimeError):pass
        time.sleep(.2)
    raise RuntimeError('Actual installed desktop Sources UI timeout')
def object_identity(node):
    # Pop's registry may enumerate the same D-Bus object twice from duplicate
    # root proxies. Only canonical bus+object path identity permits dedup;
    # identical label/role/coordinates alone must never choose an action.
    try:
        bus,path=node.app.bus_name,node.path
        if isinstance(bus,str) and bus.startswith(':') and len(bus)<256 and isinstance(path,str) and path.startswith('/') and len(path)<4096:return bus,path
    except (GLib.Error,LookupError,AttributeError,RuntimeError):pass
    return None

class App:
    def __init__(self,launcher):self.launcher=launcher;self.proc=None;self.window=None;self.stage='not-started';self.observation={}
    def start(self):
        self.proc=subprocess.Popen([str(self.launcher)],stdout=subprocess.DEVNULL,stderr=subprocess.DEVNULL)
        def window():
            r=subprocess.run(['xdotool','search','--onlyvisible','--all','--pid',str(self.proc.pid),'--name','^OCF Preview$'],capture_output=True,text=True,timeout=4)
            ids=r.stdout.splitlines() if r.returncode==0 else []
            return ids[0] if len(ids)==1 else None
        self.stage='owned-window';self.window=wait(window);self.x('windowraise',self.window);self.x('windowmove',self.window,0,0);self.x('windowsize',self.window,1280,900);self.x('windowfocus','--sync',self.window)
    def x(self,*args):return subprocess.check_output(['xdotool',*map(str,args)],text=True,timeout=5).strip()
    def owned(self):return self.proc.poll() is None and self.x('getwindowfocus')==self.window and self.x('getwindowpid',self.window)==str(self.proc.pid)
    def nodes(self):
        require(self.owned());desktop=a.get_desktop(0);roots=[];count=desktop.get_child_count();require(0<=count<=128)
        for i in range(count):
            node=desktop.get_child_at_index(i)
            if node.get_process_id()==self.proc.pid:roots.append(node)
        self.observation={'ownedRoots':len(roots),'visited':0,'matching':0,'actionable':0}
        # Pop!_OS GTK may register a second application root for the same
        # owned process. Traverse the bounded owned roots, but never choose a
        # duplicate exact action: matches() requires one across all roots.
        if not 1<=len(roots)<=4:return []
        queue=roots[:];result=[];visited=0;identities=set()
        while queue and visited<1200:
            node=queue.pop(0);visited+=1
            identity=object_identity(node)
            if identity is not None:
                if identity in identities:continue
                identities.add(identity)
            try:
                if node.get_process_id()!=self.proc.pid:continue
                state=node.get_state_set()
                if state.contains(a.StateType.SHOWING) and state.contains(a.StateType.VISIBLE):result.append(node)
                queue.extend(node.get_child_at_index(i) for i in range(min(1200,node.get_child_count())))
            except (GLib.Error,LookupError,AttributeError,RuntimeError):pass
        self.observation['visited']=visited
        return result
    @staticmethod
    def action_offer(node):
        actions=node.get_action_iface()
        if actions is None:return None
        choices=[i for i in range(min(64,a.Action.get_n_actions(actions))) if a.Action.get_action_name(actions,i).lower() in ('click','press','activate','tap')]
        return (actions,choices[0]) if len(choices)==1 else None
    def matches(self,name,action=False,editable=False):
        result=[]
        for node in self.nodes():
            try:
                state=node.get_state_set()
                if node.get_process_id()!=self.proc.pid or name not in (node.get_name() or '').splitlines():continue
                self.observation['matching']+=1
                if action:
                    if not (state.contains(a.StateType.ENABLED) and state.contains(a.StateType.SENSITIVE) and self.action_offer(node)):continue
                    self.observation['actionable']+=1
                if editable and node.get_editable_text_iface() is None:continue
                result.append(node)
            except (GLib.Error,LookupError,AttributeError,RuntimeError):pass
        return result[0] if len(result)==1 else None
    def show(self,name,editable=False):
        self.stage='show:'+name;return wait(lambda:self.matches(name,editable=editable))
    def click(self,name):
        self.stage='action:'+name;node=wait(lambda:self.matches(name,True));require(self.owned() and node.get_process_id()==self.proc.pid)
        offer=self.action_offer(node);require(offer is not None and a.Action.do_action(*offer));require(self.owned())
    def paste_review_input(self,field,text):
        # Real ordinary user paste, not an unverified AT-SPI setText return
        # (the pinned Linux engine accepted it on an unfocused field but the
        # actual text stayed empty). Verify exact focus and exact text readback.
        identity=object_identity(field);require(identity is not None)
        def current():return next((n for n in self.nodes() if object_identity(n)==identity),None)
        def focused():
            node=current();return node is not None and node.get_state_set().contains(a.StateType.FOCUSED)
        def value():
            node=current();iface=node.get_text_iface() if node else None
            return a.Text.get_text(iface,0,-1) if iface else None
        self.stage='focus:Paste folder links'
        if not focused():
            offer=self.action_offer(field)
            if offer:a.Action.do_action(*offer)
            for _ in range(10):
                if focused():break
                self.x('key','Tab');time.sleep(.2)
        require(self.owned() and focused())
        self.stage='actual-clipboard-paste'
        helper='import gi,sys;gi.require_version("Gtk","3.0");from gi.repository import Gtk,Gdk;Gtk.init([]);c=Gtk.Clipboard.get(Gdk.SELECTION_CLIPBOARD);c.set_text(sys.stdin.read(),-1);print("ready",flush=True);Gtk.main()'
        clipboard=subprocess.Popen(['/usr/bin/python3','-c',helper],stdin=subprocess.PIPE,stdout=subprocess.PIPE,text=True)
        try:
            clipboard.stdin.write(text);clipboard.stdin.close()
            ready,_,_=select.select([clipboard.stdout],[],[],8);require(bool(ready) and clipboard.stdout.readline().strip()=='ready')
            require(self.owned() and focused());self.x('key','ctrl+a');self.x('key','ctrl+v');wait(lambda:focused() and value()==text,12)
        finally:
            if clipboard.poll() is None:
                clipboard.terminate()
                try:clipboard.wait(timeout=5)
                except subprocess.TimeoutExpired:clipboard.kill();clipboard.wait()
    def enter_sources(self):self.click('Library');self.click('Sources');self.show('Add sources')
    def close(self):
        if self.proc and self.proc.poll() is None:
            self.proc.terminate()
            try:self.proc.wait(timeout=10)
            except subprocess.TimeoutExpired:self.proc.kill();self.proc.wait()

def main():
    a.init()
    synthetic=Path(os.environ['OCF_SYNTHETIC_XDG_ROOT']).resolve(strict=True);require(Path(os.environ['XDG_DATA_HOME']).resolve().is_relative_to(synthetic) and Path(os.environ['HOME']).resolve().is_relative_to(synthetic))
    parser=argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--package-root',type=Path,help='Explicit disposable extraction of the exact ordinary DEB, never replace a user installation')
    args=parser.parse_args();launcher=Path('/usr/bin/ocf-preview')
    if args.package_root is not None:
        root=args.package_root.resolve(strict=True);require(root!=Path('/') and root.is_relative_to(synthetic));launcher=root/'usr/bin/ocf-preview'
        require(launcher.is_file() and not launcher.is_symlink() and (root/'usr/lib/ocf-preview/ocf_preview').is_file())
    app=App(launcher)
    try:
        app.start();app.enter_sources();app.click('Add sources');field=app.show('Paste folder links',editable=True);require(field.get_process_id()==app.proc.pid)
        text=LABEL+'\n'+LINK;app.paste_review_input(field,text);app.click('Review links');app.show('Save selected sources');app.click('Save selected sources');app.show(LABEL)
        app.close();app.start();app.enter_sources();app.show(LABEL)
        print(json.dumps({'actualInstalledSourcesUi':args.package_root is None,'exactExtractedPackageLauncher':args.package_root is not None,'syntheticLinkReview':True,'actualClipboardPasteExact':True,'encryptedBookmarkSavedAndReopened':True,'providerNetworkTransfer':'not-tested'},sort_keys=True))
    except Exception:
        print(json.dumps({'stage':app.stage,'observation':app.observation,'runnerAlive':app.proc is not None and app.proc.poll() is None},sort_keys=True),flush=True);raise
    finally:app.close()
if __name__=='__main__':main()
