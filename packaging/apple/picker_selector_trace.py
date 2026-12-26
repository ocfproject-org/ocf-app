# SPDX-License-Identifier: Apache-2.0
# Read-only breakpoint marker callbacks on the disposable normal Simulator
# binary. Never inspect frame args, memory, file paths, or user data.
import os
import lldb


def marker(value):
    with open(os.environ['OCF_TRACE_MARKER_PATH'],'a',encoding='ascii') as handle:
        handle.write('OCF_TRACE_'+value+'\n')
        handle.flush()


def pick(frame,bp_loc,internal_dict):
    marker('PICK_AUDIO'); return False


def cancel(frame,bp_loc,internal_dict):
    marker('CANCEL_DELEGATE'); return False


def select(frame,bp_loc,internal_dict):
    marker('SELECT_DELEGATE'); return False


def stage(frame,bp_loc,internal_dict):
    marker('STAGE_AUDIO'); return False


def _install(debugger):
    target=debugger.GetSelectedTarget()
    process=target.GetProcess()
    if (not target.IsValid() or not process.IsValid() or
        target.GetExecutable().GetFilename()!='Runner' or
        process.GetProcessID()!=int(os.environ['OCF_TRACE_PID'])):
        marker('TARGET_MISMATCH'); return
    marker('ATTACH_VALID')
    modules=lldb.SBFileSpecList(); modules.Append(lldb.SBFileSpec('Runner'))
    sources=lldb.SBFileSpecList()
    # Selector bindings are independently observed; a zero resolution must
    # never be interpreted as absence of an actual callback.
    stages=[('PICK',target.BreakpointCreateByRegex(r'AppDelegate\.pickAudio\(',modules,sources),'pick'),
            ('CANCEL_SELECTOR',target.BreakpointCreateByName('documentPickerWasCancelled:',lldb.eFunctionNameTypeSelector,modules,sources),'cancel'),
            ('SELECT_SELECTOR',target.BreakpointCreateByName('documentPicker:didPickDocumentsAtURLs:',lldb.eFunctionNameTypeSelector,modules,sources),'select'),
            ('STAGE',target.BreakpointCreateByRegex(r'AppDelegate\.stageSelectedAudio\(',modules,sources),'stage')]
    # Swift's implementation symbol independently witnesses the actual body
    # when the ObjC selector thunk is optimized/absent. Distinct resolution
    # markers preserve the evidence, not assume absence from an unresolved bp.
    if stages[1][1].GetNumLocations()==0:
        stages.append(('CANCEL_SWIFT',target.BreakpointCreateByRegex(r'AppDelegate\.documentPickerWasCancelled\(',modules,sources),'cancel'))
    if stages[2][1].GetNumLocations()==0:
        stages.append(('SELECT_SWIFT',target.BreakpointCreateByRegex(r'AppDelegate\.documentPicker\(.*didPickDocumentsAt:',modules,sources),'select'))
    for name,bp,callback in stages:
        marker(f'RESOLVED_{name}_{bp.GetNumLocations()}')
        if not bp.IsValid() or bp.GetNumLocations()==0:
            continue
        bp.SetAutoContinue(True)
        error=bp.SetScriptCallbackFunction(__name__+'.'+callback)
        if error is not None and hasattr(error,'Fail') and error.Fail():
            bp.SetEnabled(False);marker('CALLBACK_SETUP_FAILED_'+name); continue
        bp.SetAutoContinue(True)
        marker('ARMED_'+name)


def install(debugger):
    try:
        _install(debugger)
    except Exception:
        # Remove only this disposable debugger session's markers on setup
        # failure, then the command script continues normally.
        debugger.GetSelectedTarget().DeleteAllBreakpoints()
        marker('SETUP_EXCEPTION')
