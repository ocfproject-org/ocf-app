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
            catch (InvalidCastException) { IsOffscreen = true; IsEnabled = false; }
            catch (FormatException) { IsOffscreen = true; IsEnabled = false; }
            catch (OverflowException) { IsOffscreen = true; IsEnabled = false; }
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
    private static List<Node> ReadTree(IntPtr hwnd, IntPtr root, int pid) {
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
        if (views.Count == 1) {
            // A route change can invalidate a COM accessible object between
            // child-count and traversal. Discard the entire read, never use
            // partial nodes, and allow the caller's existing bounded deadline
            // to collect a fresh snapshot without repeating any action.
            try { best = ReadTree(views[0], root, pid); }
            catch (COMException err) { readHresult = err.ErrorCode; }
        }
        AssertOwned(root, pid);
        return new Snapshot { Nodes = best.ToArray(), OwnedWindows = views.Count, ReadHresult = readHresult };
    }
}
