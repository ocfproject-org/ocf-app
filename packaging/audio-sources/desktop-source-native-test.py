#!/usr/bin/env python3
# SPDX-License-Identifier: Apache-2.0
"""Actual linked SDK/OS-keystore FFI smoke, only on a disposable synthetic profile."""
import ctypes,json,os,platform,sys
from pathlib import Path

def require(value):
    if not value:raise SystemExit('Desktop Sources native synthetic proof failed')

def main():
    root=Path(sys.argv[1]).resolve(strict=True);which=platform.system();windows=which=='Windows'
    if windows:require(os.environ.get('GITHUB_ACTIONS')=='true' and os.environ.get('RUNNER_ENVIRONMENT')=='github-hosted')
    else:
        synthetic=Path(os.environ['OCF_SYNTHETIC_XDG_ROOT']).resolve(strict=True)
        require(Path(os.environ['XDG_DATA_HOME']).resolve().is_relative_to(synthetic) and Path(os.environ['HOME']).resolve().is_relative_to(synthetic) and bool(os.environ.get('DBUS_SESSION_BUS_ADDRESS')))
    library=ctypes.CDLL(str(root/('ocf_desktop_audio_sources.dll' if windows else 'libocf_desktop_audio_sources.so')))
    call=library.ocf_sources_invoke;call.argtypes=[ctypes.c_char_p]*5+[ctypes.c_void_p,ctypes.c_size_t];call.restype=ctypes.c_void_p
    free=library.ocf_sources_free_response;free.argtypes=[ctypes.c_void_p];free.restype=None
    def invoke(method,*args,data=None):
        params=[x.encode('utf-8') if x is not None else None for x in args];params.extend([None]*(4-len(params)))
        buffer=ctypes.create_string_buffer(data) if data else None
        ptr=call(method.encode('utf-8'),*params,buffer,len(data) if data else 0);require(ptr is not None)
        try:return json.loads(ctypes.string_at(ptr))
        finally:free(ptr)
    require(invoke('capabilities')=={'value':{'available':True,'protocol':1,'provider':'mega'}})
    require(invoke('read')=={'value':None})
    synthetic=b'{"version":1,"rows":[]}'
    require(invoke('replace',data=synthetic)=={'value':None})
    require(bytes.fromhex(invoke('read')['value'])==synthetic)
    password='synthetic-passphrase-🔑';envelope=bytes.fromhex(invoke('sealBackup',password,data=synthetic)['value'])
    require(envelope.startswith(b'OCFSRC01') and bytes.fromhex(invoke('openBackup',password,data=envelope)['value'])==synthetic)
    require(invoke('openBackup','wrong-synthetic-password',data=envelope)=={'error':'INVALID_INPUT'})
    # Actual dedicated pinned SDK object initializes for an invalid synthetic
    # folder link but rejects it before login; no remote audio or account.
    require(invoke('open','https://mega.nz/file/invalid')=={'error':'INVALID_INPUT'})
    require(invoke('list','not-a-real-session')=={'error':'CLOSED'})
    print(json.dumps({'actualNativeLibrary':True,'secureStore':True,'encryptedBackupRoundtrip':True,'invalidFolderRejectedBeforeLogin':True,'providerNetworkTransfer':'not-tested','syntheticProfile':True},sort_keys=True))
if __name__=='__main__':main()
