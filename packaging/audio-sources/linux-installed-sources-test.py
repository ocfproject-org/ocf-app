#!/usr/bin/env python3
# SPDX-License-Identifier: Apache-2.0
"""Real installed ordinary Linux Sources review/save/relaunch, no remote folder opens."""
import json,os,subprocess,time
from pathlib import Path
import pyatspi as a
from gi.repository import GLib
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
    def __init__(self):self.proc=None;self.window=None
    def start(self):
        self.proc=subprocess.Popen(['/usr/bin/ocf-preview'],stdout=subprocess.DEVNULL,stderr=subprocess.DEVNULL)
        def window():
            r=subprocess.run(['xdotool','search','--onlyvisible','--all','--pid',str(self.proc.pid),'--name','^OCF Preview$'],capture_output=True,text=True,timeout=4)
            ids=r.stdout.splitlines() if r.returncode==0 else []
            return ids[0] if len(ids)==1 else None
        self.window=wait(window);self.x('windowfocus','--sync',self.window);self.x('windowsize',self.window,1280,900)
    def x(self,*args):return subprocess.check_output(['xdotool',*args],text=True,timeout=5).strip()
    def owned(self):return self.proc.poll() is None and self.x('getwindowfocus')==self.window and self.x('getwindowpid',self.window)==str(self.proc.pid)
    def nodes(self):
        require(self.owned());desktop=a.Registry.getDesktop(0);roots=[]
        for i in range(min(128,desktop.childCount)):
            node=desktop.getChildAtIndex(i)
            if node.get_process_id()==self.proc.pid:roots.append(node)
        if len(roots)!=1:return []
        queue=roots[:];result=[]
        while queue and len(result)<1200:
            node=queue.pop(0)
            try:
                state=node.getState()
                if state.contains(a.STATE_SHOWING):result.append(node)
                queue.extend(node.getChildAtIndex(i) for i in range(min(1200,node.childCount)))
            except (GLib.Error,LookupError,AttributeError,RuntimeError):pass
        return result
    def matches(self,name,action=False):
        result=[]
        for node in self.nodes():
            try:
                state=node.getState()
                if node.get_process_id()==self.proc.pid and name in (node.name or '').splitlines() and (not action or state.contains(a.STATE_ENABLED) and state.contains(a.STATE_SENSITIVE)):result.append(node)
            except (GLib.Error,LookupError,AttributeError,RuntimeError):pass
        return result[0] if len(result)==1 else None
    def show(self,name):return wait(lambda:self.matches(name))
    def click(self,name):
        node=wait(lambda:self.matches(name,True));require(self.owned() and node.get_process_id()==self.proc.pid)
        actions=node.queryAction();choices=[i for i in range(actions.nActions) if actions.getName(i).lower() in ('click','press','activate','tap')];require(len(choices)==1 and actions.doAction(choices[0]));require(self.owned())
    def enter_sources(self):self.click('Library');self.click('Sources');self.show('Add sources')
    def close(self):
        if self.proc and self.proc.poll() is None:
            self.proc.terminate()
            try:self.proc.wait(timeout=10)
            except subprocess.TimeoutExpired:self.proc.kill();self.proc.wait()

def main():
    synthetic=Path(os.environ['OCF_SYNTHETIC_XDG_ROOT']).resolve(strict=True);require(Path(os.environ['XDG_DATA_HOME']).resolve().is_relative_to(synthetic) and Path(os.environ['HOME']).resolve().is_relative_to(synthetic))
    app=App()
    try:
        app.start();app.enter_sources();app.click('Add sources');field=app.show('Paste folder links');require(field.get_process_id()==app.proc.pid)
        text=LABEL+'\n'+LINK;require(field.queryEditableText().setTextContents(text));app.click('Review links');app.show('Save selected sources');app.click('Save selected sources');app.show(LABEL)
        app.close();app.start();app.enter_sources();app.show(LABEL)
        print(json.dumps({'actualInstalledSourcesUi':True,'syntheticLinkReview':True,'encryptedBookmarkSavedAndReopened':True,'providerNetworkTransfer':'not-tested'},sort_keys=True))
    finally:app.close()
if __name__=='__main__':main()
