// SPDX-License-Identifier: Apache-2.0
// Actual Windows hosted render endpoint peak observations; no PCM capture.
using System;
using System.Runtime.InteropServices;
using System.Threading;
public sealed class OcfGuidedSilentMeter : IDisposable {
  [ComImport, Guid("BCDE0395-E52F-467C-8E3D-C4579291692E")] class EnumeratorCom {}
  [ComImport, InterfaceType(ComInterfaceType.InterfaceIsIUnknown), Guid("A95664D2-9614-4F35-A746-DE8DB63617E6")]
  interface Enumerator {
    void EnumAudioEndpoints(int flow,uint state,out Collection collection);
  }
  [ComImport, InterfaceType(ComInterfaceType.InterfaceIsIUnknown), Guid("0BD7A1BE-7A1A-44DB-8397-CC5392387B5E")]
  interface Collection { void GetCount(out uint count); void Item(uint i,out Device device); }
  [ComImport, InterfaceType(ComInterfaceType.InterfaceIsIUnknown), Guid("D666063F-1587-4E43-81F1-B948E807363F")]
  interface Device { void Activate(ref Guid iid,uint ctx,IntPtr activation,[MarshalAs(UnmanagedType.IUnknown)] out object value); }
  [ComImport, InterfaceType(ComInterfaceType.InterfaceIsIUnknown), Guid("C02216F6-8C67-4B5B-9D00-D008E73E0064")]
  interface Meter { void GetPeakValue(out float peak); }
  readonly Thread thread;
  readonly ManualResetEvent stop=new ManualResetEvent(false), ready=new ManualResetEvent(false);
  Exception failed; int count; float maximum;
  public OcfGuidedSilentMeter(){thread=new Thread(Run);thread.IsBackground=true;thread.SetApartmentState(ApartmentState.MTA);thread.Start();
    if(!ready.WaitOne(10000)||failed!=null){Dispose();throw new InvalidOperationException("Actual hosted render endpoint meter unavailable",failed);}}
  void Run(){
    try {
      // Re-enumerate active render endpoints on every sample; no cached
      // default endpoint, muted synthetic input or fabricated zero samples.
      do {
        var instance=(Enumerator)new EnumeratorCom();Collection endpoints=null;
        try {
          instance.EnumAudioEndpoints(0,1,out endpoints);uint n;endpoints.GetCount(out n);
          if(n==0||n>32)throw new InvalidOperationException("No bounded actual render endpoints: "+n);
          for(uint i=0;i<n;i++){
            Device device;endpoints.Item(i,out device);object value=null;
            try {Guid iid=typeof(Meter).GUID;device.Activate(ref iid,23,IntPtr.Zero,out value);float peak;((Meter)value).GetPeakValue(out peak);
              if(float.IsNaN(peak)||float.IsInfinity(peak)||peak<0||peak>1)throw new InvalidOperationException("Invalid audio peak");
              maximum=Math.Max(maximum,peak);
            } finally {if(value!=null)Marshal.ReleaseComObject(value);Marshal.ReleaseComObject(device);}
          }
          count++;ready.Set();
        } finally {if(endpoints!=null)Marshal.ReleaseComObject(endpoints);Marshal.ReleaseComObject(instance);}
      } while(!stop.WaitOne(40));
    } catch(Exception e){failed=e;ready.Set();}
  }
  public float StopAndVerify(){Dispose();if(failed!=null||count<50||maximum>0.001f)throw new InvalidOperationException("Hosted visual-only endpoint silence not verified",failed);return maximum;}
  public int Samples{get{return count;}}
  public void Dispose(){stop.Set();if(!thread.Join(10000))throw new InvalidOperationException("Endpoint meter did not terminate");}
}
