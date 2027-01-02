// SPDX-License-Identifier: Apache-2.0
// Test-only client for the default Flutter Windows MSAA provider.
// No desktop root enumeration; all discovery and actions are bound to the
// foreground runner process launched by the held-proof harness.
using System;
using System.Collections.Generic;
using System.Runtime.InteropServices;
using System.Text;
using Accessibility;

public static class OcfOwnedMsaa {
    private const int Limit = 1200;
    private const int Unavailable = 0x1, Invisible = 0x8000, Offscreen = 0x10000;
    private delegate bool ChildCallback(IntPtr hwnd, IntPtr data);
    [DllImport("user32.dll")] private static extern bool EnumChildWindows(IntPtr hwnd, ChildCallback callback, IntPtr data);
    [DllImport("user32.dll")] private static extern bool IsWindowVisible(IntPtr hwnd);
    [DllImport("user32.dll", CharSet=CharSet.Unicode)] private static extern int GetClassName(IntPtr hwnd, StringBuilder name, int max);
    [DllImport("user32.dll")] private static extern IntPtr GetForegroundWindow();
    [DllImport("user32.dll")] private static extern IntPtr GetAncestor(IntPtr hwnd, uint flags);
    [DllImport("user32.dll")] private static extern uint GetWindowThreadProcessId(IntPtr hwnd, out uint pid);
    [StructLayout(LayoutKind.Sequential)] private struct Point {
        public int X, Y;
        public Point(int x, int y) { X = x; Y = y; }
    }
    [StructLayout(LayoutKind.Sequential)] private struct MouseInput {
        public int X, Y;
        public uint Data, Flags, Time;
        public UIntPtr ExtraInfo;
    }
    [StructLayout(LayoutKind.Sequential)] private struct Input {
        public uint Type;
        public MouseInput Mouse;
    }
    [DllImport("user32.dll")] private static extern IntPtr WindowFromPoint(Point point);
    [DllImport("user32.dll")] private static extern bool SetCursorPos(int x, int y);
    [DllImport("user32.dll")] private static extern bool GetCursorPos(out Point point);
    [DllImport("user32.dll")] private static extern uint SendInput(uint count, [In] Input[] input, int size);
    // Separate native keyboard packet uses the complete Win32 INPUT union,
    // including MOUSEINPUT for correct pointer-sized alignment on x64.
    [StructLayout(LayoutKind.Sequential)] private struct KeyboardInput {
        public ushort VirtualKey, Scan;
        public uint Flags, Time;
        public UIntPtr ExtraInfo;
    }
    [StructLayout(LayoutKind.Explicit)] private struct KeyboardUnion {
        [FieldOffset(0)] public MouseInput Mouse;
        [FieldOffset(0)] public KeyboardInput Keyboard;
    }
    [StructLayout(LayoutKind.Sequential)] private struct KeyboardPacket {
        public uint Type;
        public KeyboardUnion Value;
    }
    [StructLayout(LayoutKind.Sequential)] private struct NativeRect { public int L,T,R,B; }
    [StructLayout(LayoutKind.Sequential)] private struct GuiThreadInfo {
        public uint Size,Flags;
        public IntPtr Active,Focus,Capture,MenuOwner,MoveSize,Caret;
        public NativeRect CaretRect;
    }
    [DllImport("user32.dll",EntryPoint="SendInput",SetLastError=true)] private static extern uint SendKeyboardInput(uint count,[In] KeyboardPacket[] input,int size);
    [DllImport("user32.dll",SetLastError=true)] private static extern bool GetGUIThreadInfo(uint thread,ref GuiThreadInfo info);
    [DllImport("user32.dll")] private static extern uint MapVirtualKey(uint code,uint mapType);
    [DllImport("user32.dll")] private static extern short GetAsyncKeyState(int key);

    public static bool KeyboardAbiVerified() {
        // Current Windows x64 package: INPUT=40, KEYBDINPUT=24,
        // MOUSEINPUT=32, GUITHREADINFO=72. Fail closed on other ABI.
        return IntPtr.Size==8 && Marshal.SizeOf(typeof(KeyboardPacket))==40 &&
               Marshal.SizeOf(typeof(KeyboardInput))==24 && Marshal.SizeOf(typeof(MouseInput))==32 &&
               Marshal.SizeOf(typeof(GuiThreadInfo))==72;
    }
    public static bool NativeKeyboardFocused(IntPtr root,int pid) {
        AssertOwned(root,pid);
        GuiThreadInfo info=new GuiThreadInfo { Size=(uint)Marshal.SizeOf(typeof(GuiThreadInfo)) };
        return GetGUIThreadInfo(0,ref info) && Owned(info.Active,root,pid) && Owned(info.Focus,root,pid);
    }
    public sealed class KeyboardDelivery {
        public int Expected {get;internal set;}
        public int Accepted {get;internal set;}
        public int Error {get;internal set;}
        public bool NativeFocusBefore {get;internal set;}
        public bool NativeFocusAfter {get;internal set;}
    }
    private static KeyboardPacket Key(ushort virtualKey,uint flags) {
        uint scan=MapVirtualKey(virtualKey,0);
        if(scan==0||scan>UInt16.MaxValue)throw new InvalidOperationException("Native shortcut scan mapping unavailable");
        // Home and End are dedicated extended navigation keys.
        if(virtualKey==0x24||virtualKey==0x23)flags|=1;
        return new KeyboardPacket {Type=1,Value=new KeyboardUnion {Keyboard=new KeyboardInput {VirtualKey=virtualKey,Scan=(ushort)scan,Flags=flags}}};
    }
    // Closed set of ordinary clipboard shortcuts only. Held synthetic UI
    // uses this on the owned actual Flutter field; a standalone hosted
    // transport preflight uses an isolated, own-process WinForms text box.
    public static KeyboardDelivery SendOwnedShortcut(IntPtr root,int pid,string action) {
        AssertOwned(root,pid);
        if(!KeyboardAbiVerified())throw new InvalidOperationException("Native keyboard ABI unavailable");
        ushort letter;bool shift=false;
        switch(action) {case "select-all":letter=0x41;break;case "paste":letter=0x56;break;case "copy":letter=0x43;break;
            case "start-of-text":letter=0x24;break;case "select-to-end":letter=0x23;shift=true;break;
            default:throw new ArgumentException("Unsupported synthetic clipboard shortcut");}
        KeyboardPacket[] keys=shift?new[]{Key(0x11,0),Key(0x10,0),Key(letter,0),Key(letter,2),Key(0x10,2),Key(0x11,2)}:
            new[]{Key(0x11,0),Key(letter,0),Key(letter,2),Key(0x11,2)};
        var result=new KeyboardDelivery {Expected=keys.Length,NativeFocusBefore=NativeKeyboardFocused(root,pid)};
        if(!result.NativeFocusBefore)return result;
        foreach(int modifier in new int[]{0x11,0x10,0x12,0x5b,0x5c})
            if((GetAsyncKeyState(modifier)&0x8000)!=0)throw new InvalidOperationException("Native shortcut modifier already held");
        uint sent=SendKeyboardInput((uint)keys.Length,keys,Marshal.SizeOf(typeof(KeyboardPacket)));
        result.Accepted=(int)sent;result.Error=sent==keys.Length?0:Marshal.GetLastWin32Error();
        // Partial delivery is never retried. Release only our synthetic
        // keys still held by that incomplete batch, if focus remains owned.
        if(sent>0&&sent<keys.Length&&NativeKeyboardFocused(root,pid)) {
            var release=new List<KeyboardPacket>();
            if(sent==(shift?3u:2u))release.Add(Key(letter,2));
            if(shift&&sent>=2&&sent<=4)release.Add(Key(0x10,2));
            release.Add(Key(0x11,2));
            SendKeyboardInput((uint)release.Count,release.ToArray(),Marshal.SizeOf(typeof(KeyboardPacket)));
        }
        result.NativeFocusAfter=NativeKeyboardFocused(root,pid);
        AssertOwned(root,pid);
        return result;
    }

    [DllImport("oleacc.dll")] private static extern int AccessibleObjectFromWindow(IntPtr hwnd, uint id, ref Guid iid, [MarshalAs(UnmanagedType.Interface)] out object value);
    [DllImport("oleacc.dll")] private static extern int AccessibleChildren(IAccessible parent, int start, int count,
        [Out, MarshalAs(UnmanagedType.LPArray, ArraySubType=UnmanagedType.Struct, SizeParamIndex=2)] object[] children,
        out int obtained);

    // Flutter's pinned AXPlatformNodeWin::get_accName appends the tooltip
    // with ". " even if it repeats the icon's explicit semantics label.
    // Match the whole expected caption or that exact duplicated form only.
    public static bool MatchesCaption(string name, string caption) {
        if (String.IsNullOrEmpty(name) || String.IsNullOrEmpty(caption)) return false;
        foreach (string line in name.Split('\n')) {
            string value = line.TrimEnd('\r');
            if (String.Equals(value, caption, StringComparison.Ordinal) ||
                String.Equals(value, caption + ". " + caption, StringComparison.Ordinal))
                return true;
        }
        return false;
    }

    public struct SamplePoint {
        public readonly int X, Y;
        public SamplePoint(int x, int y) { X = x; Y = y; }
    }
    // Avoid PowerShell comma/arithmetic precedence in the five owned-point
    // checks. All points must be inside the exact sampled rectangle.
    public static SamplePoint[] SamplePoints(int x, int y, int width, int height) {
        if (width <= 0 || height <= 0) throw new ArgumentOutOfRangeException("viewport");
        checked {
            int right = x + width - 1, bottom = y + height - 1;
            return new SamplePoint[] {
                new SamplePoint(x, y), new SamplePoint(right, y),
                new SamplePoint(x, bottom), new SamplePoint(right, bottom),
                new SamplePoint(x + width/2, y + height/2)
            };
        }
    }

    private static bool Owned(IntPtr hwnd, IntPtr root, int pid) {
        uint actual;
        return hwnd != IntPtr.Zero && GetWindowThreadProcessId(hwnd, out actual) != 0 &&
            actual == (uint)pid && GetAncestor(hwnd, 2) == root;
    }
    private static void AssertOwned(IntPtr root, int pid) {
        if (!Owned(root, root, pid) || GetForegroundWindow() != root)
            throw new InvalidOperationException("Owned foreground window lost");
    }

    public sealed class Node {
        private readonly IAccessible accessible;
        private readonly object child;
        private readonly IntPtr origin, root;
        private readonly int pid;
        public string Name { get; private set; }
        public bool IsOffscreen { get; private set; }
        public bool IsEnabled { get; private set; }
        public bool InvalidNodeRead { get; private set; }
        public int Left { get; private set; }
        public int Top { get; private set; }
        public int Width { get; private set; }
        public int Height { get; private set; }
        public int Right { get { return Left + Width; } }
        public int Bottom { get { return Top + Height; } }
        internal Node(IAccessible acc, object id, IntPtr hwnd, IntPtr owner, int processId) {
            accessible = acc; child = id; origin = hwnd; root = owner; pid = processId;
            // Providers may have structural elements without names or bounds.
            Name = ""; IsOffscreen = true; IsEnabled = false;
            try {
                Name = acc.get_accName(id) ?? "";
                int state = Convert.ToInt32(acc.get_accState(id));
                IsEnabled = (state & Unavailable) == 0;
                int x, y, width, height;
                acc.accLocation(out x, out y, out width, out height, id);
                Left = x; Top = y; Width = width; Height = height;
                IsOffscreen = (state & (Invisible | Offscreen)) != 0 || width <= 0 || height <= 0;
            } catch (COMException) { IsOffscreen = true; IsEnabled = false; }
            catch (ArgumentException err) {
                // E_INVALIDARG is mapped to ArgumentException by COM interop.
                // Treat this exact unreadable node just like the existing
                // COM-error node: it cannot be a visible or actionable target.
                // Still enumerate the actual subtree; no partial tree is used
                // if its child enumeration itself fails.
                if (err.HResult != unchecked((int)0x80070057)) throw;
                InvalidNodeRead = true; IsOffscreen = true; IsEnabled = false;
            }
            catch (InvalidCastException) { IsOffscreen = true; IsEnabled = false; }
            catch (FormatException) { IsOffscreen = true; IsEnabled = false; }
            catch (OverflowException) { IsOffscreen = true; IsEnabled = false; }
        }
        // The semantic default-action bridge can report S_OK even when a
        // text child has no Flutter tap callback. For specific menu route
        // entries use actual mouse input at the fresh exact visible control's
        // center, never a hard-coded position or an unrelated desktop window.
        // This is used only in the isolated hosted app proof.
        // Bounded native hit classification. No names, coordinates, raw COM
        // exceptions or unrelated windows are returned; this does not tap.
        public string MenuHitKind() {
            AssertOwned(root, pid);
            if (!Owned(origin, root, pid) || !IsEnabled || IsOffscreen) return "unowned";
            Point at = new Point(Left + Width / 2, Top + Height / 2);
            if (!Owned(WindowFromPoint(at), root, pid)) return "unowned";
            try {
                object hit = accessible.accHitTest(at.X, at.Y);
                int role = Convert.ToInt32(accessible.get_accRole(child));
                if (role < 0 || role > 255) return "invalid-role";
                string kind = "none";
                if (hit is int) {
                    kind = Equals(hit, child) ? "exact-child" :
                        ((accessible.get_accName(hit) ?? "") == Name ? "exact-name" : "other-child");
                } else if (hit is IAccessible) {
                    kind = ((((IAccessible)hit).get_accName(0) ?? "") == Name) ? "exact-name" : "other-object";
                }
                return role.ToString(System.Globalization.CultureInfo.InvariantCulture) + ":" + kind;
            } catch (COMException) { return "lookup-error"; }
            catch (InvalidCastException) { return "lookup-error"; }
            catch (FormatException) { return "lookup-error"; }
            catch (OverflowException) { return "lookup-error"; }
        }
        public bool ActivateMenuPointer() {
            AssertOwned(root, pid);
            if (!Owned(origin, root, pid) || !IsEnabled || IsOffscreen) return false;
            int state = Convert.ToInt32(accessible.get_accState(child));
            if ((state & (Unavailable | Invisible | Offscreen)) != 0) return false;
            int x, y, width, height;
            accessible.accLocation(out x, out y, out width, out height, child);
            if (x != Left || y != Top || width != Width || height != Height || width <= 0 || height <= 0) return false;
            Point at = new Point(x + width / 2, y + height / 2);
            if (!Owned(WindowFromPoint(at), root, pid)) return false;
            if (!SetCursorPos(at.X, at.Y)) return false;
            AssertOwned(root, pid);
            Point actual;
            if (!GetCursorPos(out actual) || actual.X != at.X || actual.Y != at.Y ||
                !Owned(WindowFromPoint(at), root, pid)) return false;
            // A single down/up batch; never repeatedly click a failed route.
            Input[] inputs = new Input[] {
                new Input { Type = 0, Mouse = new MouseInput { Flags = 0x0002 } },
                new Input { Type = 0, Mouse = new MouseInput { Flags = 0x0004 } }
            };
            uint sent = SendInput(2, inputs, Marshal.SizeOf(typeof(Input)));
            AssertOwned(root, pid);
            return sent == 2;
        }
        // Fresh exact focused field value witnesses for synthetic private
        // Sources input. The caller never logs the value or desktop text.
        public bool IsFocused() {
            AssertOwned(root, pid);
            if (!Owned(origin, root, pid) || !IsEnabled || IsOffscreen) return false;
            return (Convert.ToInt32(accessible.get_accState(child)) & 0x4) != 0;
        }
        public bool NativeFlutterKeyboardFocused() {
            AssertOwned(root,pid);
            GuiThreadInfo info=new GuiThreadInfo { Size=(uint)Marshal.SizeOf(typeof(GuiThreadInfo)) };
            return GetGUIThreadInfo(0,ref info) && Owned(info.Active,root,pid) && info.Focus==origin && Owned(origin,root,pid);
        }
        public KeyboardDelivery SendFocusedShortcut(string action) {
            if(!IsFocused()||!NativeFlutterKeyboardFocused())throw new InvalidOperationException("Exact owned Flutter field lacks native or semantic focus");
            KeyboardDelivery result=SendOwnedShortcut(root,pid,action);
            if(!IsFocused()||!NativeFlutterKeyboardFocused())throw new InvalidOperationException("Exact owned Flutter field lost native or semantic focus");
            return result;
        }
        public string FocusedValue() {
            if (!IsFocused()) throw new InvalidOperationException("Exact owned field is not focused");
            string value = accessible.get_accValue(child) ?? "";
            if (value.Length > 32768 || !IsFocused()) throw new InvalidOperationException("Invalid focused value");
            return value;
        }
        public bool Activate() {
            AssertOwned(root, pid);
            if (!Owned(origin, root, pid)) return false;
            int state = Convert.ToInt32(accessible.get_accState(child));
            if ((state & (Unavailable | Invisible | Offscreen)) != 0 || !IsEnabled || IsOffscreen) return false;
            // The pinned Flutter default MSAA bridge sets kDoDefault for
            // taps but does not populate kDefaultActionVerb. Its
            // accDoDefaultAction dispatches the actual Flutter tap even when
            // get_accDefaultAction returns S_FALSE. The surrounding owned
            // exact-caption/point gates and observed UI transitions remain
            // mandatory. Never substitute a synthetic success or blind click.
            try {
                accessible.accDoDefaultAction(child);
            } catch (COMException) { return false; }
            AssertOwned(root, pid);
            return true;
        }
    }

    private sealed class Pending {
        public IAccessible Acc; public object Child;
        public Pending(IAccessible a, object c) { Acc = a; Child = c; }
    }
    private static List<Node> ReadTree(IntPtr hwnd, IntPtr root, int pid, bool directChildren=false) {
        AssertOwned(root, pid);
        if (!Owned(hwnd, root, pid)) throw new InvalidOperationException("Owned foreground window lost");
        Guid iid = typeof(IAccessible).GUID;
        object value;
        List<Node> nodes = new List<Node>();
        // OBJID_CLIENT, not desktop-wide OBJID_WINDOW.
        int hr = AccessibleObjectFromWindow(hwnd, 0xfffffffcU, ref iid, out value);
        IAccessible acc = value as IAccessible;
        if (hr < 0 || acc == null) return nodes;
        Queue<Pending> pending = new Queue<Pending>();
        pending.Enqueue(new Pending(acc, 0));
        while (pending.Count != 0) {
            if (nodes.Count + pending.Count > Limit) throw new InvalidOperationException("Bounded owned tree exceeded");
            Pending p = pending.Dequeue();
            nodes.Add(new Node(p.Acc, p.Child, hwnd, root, pid));
            if (!(p.Child is int) || (int)p.Child != 0) continue;
            int count = p.Acc.accChildCount;
            if (count < 0 || count > Limit - nodes.Count - pending.Count) throw new InvalidOperationException("Bounded owned tree exceeded");
            if (count == 0) continue;
            if (directChildren) {
                // Pinned Flutter AXPlatformNodeWin::GetTargetFromChildID
                // defines positive IDs as the 1-based immediate child index.
                // Enumerate the *entire* fresh subtree by that actual MSAA
                // method when AccessibleChildren repeatedly returns invalid
                // arguments. Reject missing or changing children, never use
                // a partial read or replay a user action.
                for (int index = 1; index <= count; index++) {
                    IAccessible child = p.Acc.get_accChild(index) as IAccessible;
                    if (child == null) Marshal.ThrowExceptionForHR(unchecked((int)0x80070057));
                    pending.Enqueue(new Pending(child, 0));
                }
                if (p.Acc.accChildCount != count) Marshal.ThrowExceptionForHR(unchecked((int)0x80070057));
                continue;
            }
            object[] children = new object[count];
            int obtained;
            int result = AccessibleChildren(p.Acc, 0, count, children, out obtained);
            if (result < 0 || obtained < 0 || obtained > count) Marshal.ThrowExceptionForHR(result < 0 ? result : unchecked((int)0x80004005));
            for (int i = 0; i < obtained; i++) {
                IAccessible child = children[i] as IAccessible;
                if (child != null) pending.Enqueue(new Pending(child, 0));
                else if (children[i] is int && (int)children[i] > 0) pending.Enqueue(new Pending(p.Acc, children[i]));
            }
        }
        AssertOwned(root, pid);
        return nodes;
    }

    public sealed class Snapshot {
        public Node[] Nodes { get; internal set; }
        public int OwnedWindows { get; internal set; }
        public int ReadHresult { get; internal set; }
        public bool DirectChildRead { get; internal set; }
        public int InvalidNodeReads { get; internal set; }
    }
    public static Snapshot Observe(IntPtr root, int pid) {
        AssertOwned(root, pid);
        List<IntPtr> windows = new List<IntPtr>();
        bool overflow = false;
        EnumChildWindows(root, delegate(IntPtr hwnd, IntPtr data) {
            if (Owned(hwnd, root, pid) && IsWindowVisible(hwnd)) {
                if (windows.Count >= 32) { overflow = true; return false; }
                windows.Add(hwnd);
            }
            return true;
        }, IntPtr.Zero);
        if (overflow) throw new InvalidOperationException("Bounded owned tree exceeded");
        // The pinned Flutter SDK initializes its native child with the exact
        // FLUTTERVIEW window class (flutter_window.cc, InitializeChild).
        // Do not inspect any other child provider, including WebView hosts.
        List<IntPtr> views = windows.FindAll(hwnd => {
            StringBuilder name = new StringBuilder(64);
            return GetClassName(hwnd, name, name.Capacity) > 0 && name.ToString() == "FLUTTERVIEW";
        });
        if (views.Count > 1) throw new InvalidOperationException("Ambiguous exact control");
        List<Node> best = new List<Node>();
        int readHresult = 0;
        bool directChildRead = false;
        if (views.Count == 1) {
            // A route change can invalidate a COM accessible object between
            // child-count and traversal. Discard the entire read, never use
            // partial nodes, and allow the caller's existing bounded deadline
            // to collect a fresh snapshot without repeating any action.
            try { best = ReadTree(views[0], root, pid); }
            catch (COMException err) { readHresult = err.ErrorCode; }
            // The real Trip route transitioned correctly, but MSAA returned
            // E_INVALIDARG during a concurrent tree read. Discard that
            // whole read exactly as for a transient COM failure. Never
            // retain partial nodes, retry an input, or hide other exceptions.
            catch (ArgumentException err) {
                if (err.HResult != unchecked((int)0x80070057)) throw;
                readHresult = err.HResult;
            }
            if (readHresult == unchecked((int)0x80070057)) {
                // The first tree was discarded. The alternate method obtains
                // fresh root identity and every child from the actual same
                // owned provider, not the invalid prior tree.
                try { best = ReadTree(views[0], root, pid, true); directChildRead = true; }
                catch (COMException err) { readHresult = err.ErrorCode; }
                catch (ArgumentException err) {
                    if (err.HResult != unchecked((int)0x80070057)) throw;
                    readHresult = err.HResult;
                }
            }
        }
        AssertOwned(root, pid);
        return new Snapshot { Nodes = best.ToArray(), OwnedWindows = views.Count, ReadHresult = readHresult, DirectChildRead = directChildRead, InvalidNodeReads = best.FindAll(n => n.InvalidNodeRead).Count };
    }
}
