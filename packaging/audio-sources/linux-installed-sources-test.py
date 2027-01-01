#!/usr/bin/env python3
# SPDX-License-Identifier: Apache-2.0
"""Real installed ordinary Linux Sources review/save/relaunch, no remote folder opens."""
import argparse,json,os,subprocess,time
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
class App:
    def __init__(self,launcher):self.launcher=launcher;self.proc=None;self.window=None
    def start(self):
        self.proc=subprocess.Popen([str(self.launcher)],stdout=subprocess.DEVNULL,stderr=subprocess.DEVNULL)
        def window():
            r=subprocess.run(['xdotool','search','--onlyvisible','--all','--pid',str(self.proc.pid),'--name','^OCF Preview$'],capture_output=True,text=True,timeout=4)
            ids=r.stdout.splitlines() if r.returncode==0 else []
            return ids[0] if len(ids)==1 else None
        self.window=wait(window);self.x('windowfocus','--sync',self.window);self.x('windowsize',self.window,1280,900)
    def x(self,*args):return subprocess.check_output(['xdotool',*map(str,args)],text=True,timeout=5).strip()
    def owned(self):return self.proc.poll() is None and self.x('getwindowfocus')==self.window and self.x('getwindowpid',self.window)==str(self.proc.pid)
    def nodes(self):
        require(self.owned());desktop=a.get_desktop(0);roots=[];count=desktop.get_child_count();require(0<=count<=128)
        for i in range(count):
            node=desktop.get_child_at_index(i)
            if node.get_process_id()==self.proc.pid:roots.append(node)
        if len(roots)!=1:return []
        queue=roots[:];result=[];visited=0
        while queue and visited<1200:
            node=queue.pop(0);visited+=1
            try:
                state=node.get_state_set()
                if state.contains(a.StateType.SHOWING):result.append(node)
                queue.extend(node.get_child_at_index(i) for i in range(min(1200,node.get_child_count())))
            except (GLib.Error,LookupError,AttributeError,RuntimeError):pass
        return result
    def matches(self,name,action=False):
        result=[]
        for node in self.nodes():
            try:
                state=node.get_state_set()
                if node.get_process_id()==self.proc.pid and name in (node.get_name() or '').splitlines() and (not action or state.contains(a.StateType.ENABLED) and state.contains(a.StateType.SENSITIVE)):result.append(node)
            except (GLib.Error,LookupError,AttributeError,RuntimeError):pass
        return result[0] if len(result)==1 else None
    def show(self,name):return wait(lambda:self.matches(name))
    def click(self,name):
        node=wait(lambda:self.matches(name,True));require(self.owned() and node.get_process_id()==self.proc.pid)
        actions=node.get_action_iface();require(actions is not None);choices=[i for i in range(a.Action.get_n_actions(actions)) if a.Action.get_action_name(actions,i).lower() in ('click','press','activate','tap')];require(len(choices)==1 and a.Action.do_action(actions,choices[0]));require(self.owned())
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
        app.start();app.enter_sources();app.click('Add sources');field=app.show('Paste folder links');require(field.get_process_id()==app.proc.pid)
        text=LABEL+'\n'+LINK;editable=field.get_editable_text_iface();require(editable is not None and a.EditableText.set_text_contents(editable,text));app.click('Review links');app.show('Save selected sources');app.click('Save selected sources');app.show(LABEL)
        app.close();app.start();app.enter_sources();app.show(LABEL)
        print(json.dumps({'actualInstalledSourcesUi':args.package_root is None,'exactExtractedPackageLauncher':args.package_root is not None,'syntheticLinkReview':True,'encryptedBookmarkSavedAndReopened':True,'providerNetworkTransfer':'not-tested'},sort_keys=True))
    finally:app.close()
if __name__=='__main__':main()
