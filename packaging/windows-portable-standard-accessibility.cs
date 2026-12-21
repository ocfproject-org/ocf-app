// SPDX-License-Identifier: Apache-2.0
// Ask only the verified app's own HWNDs for their real screen-reader text.
using System;
using System.Collections.Generic;
using System.Runtime.InteropServices;
using Accessibility;

public static class OcfWindowsAccessibility {
    [DllImport("kernel32.dll", CharSet = CharSet.Unicode, SetLastError = true)]
    [return: MarshalAs(UnmanagedType.Bool)]
    private static extern bool GetThreadPreferredUILanguages(uint flags, out uint count,
        [Out] char[] languages, ref uint length);

    public static string ReadNativeFirstLanguage() {
        // Match the pinned Flutter Windows engine's MUI_LANGUAGE_NAME |
        // MUI_UI_FALLBACK. Query only; never modify thread or user settings.
        const uint flags = 0x08 | 0x10 | 0x20;
        uint count, length = 0;
        if (!GetThreadPreferredUILanguages(flags, out count, null, ref length) ||
            length < 2 || length > 4096) return null;
        char[] buffer = new char[length];
        if (!GetThreadPreferredUILanguages(flags, out count, buffer, ref length)) return null;
        int end = Array.IndexOf(buffer, '\0');
        return end > 0 ? new string(buffer, 0, end) : null;
    }

    private delegate bool ChildWindow(IntPtr hwnd, IntPtr data);

    [DllImport("user32.dll")]
    private static extern bool EnumChildWindows(IntPtr root, ChildWindow visit, IntPtr data);

    [DllImport("user32.dll")]
    private static extern uint GetWindowThreadProcessId(IntPtr hwnd, out uint pid);

    [DllImport("oleacc.dll")]
    private static extern int AccessibleObjectFromWindow(IntPtr hwnd, uint id,
        ref Guid iid, [MarshalAs(UnmanagedType.Interface)] out IAccessible value);

    [DllImport("oleacc.dll")]
    private static extern int AccessibleChildren(IAccessible parent, int start, int count,
        [Out, MarshalAs(UnmanagedType.LPArray, SizeParamIndex = 2,
                         ArraySubType = UnmanagedType.Struct)] object[] children, out int found);

    private static bool Caption(string candidate, string expected) {
        if (String.IsNullOrWhiteSpace(candidate)) return false;
        int split = candidate.IndexOfAny(new[] { '\r', '\n', ',' });
        string first = (split < 0 ? candidate : candidate.Substring(0, split)).Trim();
        return String.Equals(first, expected, StringComparison.Ordinal);
    }

    private static void Compare(string name, string home, string settings, ref int mask) {
        if (Caption(name, home)) mask |= 1;
        if (Caption(name, settings)) mask |= 2;
    }

    private static void Traverse(IAccessible node, string home, string settings,
                                 int depth, ref int budget, ref int mask) {
        if (node == null || depth > 40 || budget-- <= 0 || mask == 3) return;
        try {
            Compare(node.get_accName(0), home, settings, ref mask);
            int count = Math.Min(node.accChildCount, 384);
            if (count <= 0) return;
            object[] children = new object[count];
            int read;
            if (AccessibleChildren(node, 0, count, children, out read) < 0) return;
            for (int index = 0; index < Math.Min(read, count) && budget > 0 && mask != 3; index++) {
                object child = children[index];
                if (child is IAccessible) {
                    Traverse((IAccessible)child, home, settings, depth + 1, ref budget, ref mask);
                } else if (child is int) {
                    budget--;
                    try { Compare(node.get_accName(child), home, settings, ref mask); }
                    catch (COMException) { }
                }
            }
        } catch (COMException) { }
    }

    private static bool TryActivate(IAccessible node, object child, string desired) {
        try {
            if (!Caption(node.get_accName(child), desired) ||
                String.IsNullOrWhiteSpace(node.get_accDefaultAction(child))) return false;
            node.accDoDefaultAction(child);
            return true;
        } catch (COMException) { return false; }
    }

    private static bool ActivateUnder(IAccessible node, string desired, int depth, ref int budget) {
        if (node == null || depth > 40 || budget-- <= 0) return false;
        try {
            if (TryActivate(node, 0, desired)) return true;
            int count = Math.Min(node.accChildCount, 384);
            if (count <= 0) return false;
            object[] children = new object[count];
            int read;
            if (AccessibleChildren(node, 0, count, children, out read) < 0) return false;
            for (int index = 0; index < Math.Min(read, count) && budget > 0; index++) {
                object child = children[index];
                if (child is IAccessible) {
                    if (ActivateUnder((IAccessible)child, desired, depth + 1, ref budget)) return true;
                } else if (child is int) {
                    budget--;
                    if (TryActivate(node, child, desired)) return true;
                }
            }
        } catch (COMException) { }
        return false;
    }

    private static List<IntPtr> Handles(IntPtr window) {
        List<IntPtr> handles = new List<IntPtr>();
        handles.Add(window);
        EnumChildWindows(window, delegate(IntPtr child, IntPtr unused) {
            if (handles.Count >= 32) return false;
            handles.Add(child);
            return true;
        }, IntPtr.Zero);
        return handles;
    }

    private static IAccessible Root(IntPtr hwnd, uint pid) {
        uint owner;
        GetWindowThreadProcessId(hwnd, out owner);
        if (owner != pid) return null;
        Guid iid = typeof(IAccessible).GUID;
        IAccessible root;
        int result = AccessibleObjectFromWindow(hwnd, 0xFFFFFFFC, ref iid, out root);
        return result >= 0 ? root : null;
    }

    public static int ReadNames(IntPtr window, uint pid, string home, string settings) {
        int mask = 0, budget = 2500;
        foreach (IntPtr hwnd in Handles(window)) {
            Traverse(Root(hwnd, pid), home, settings, 0, ref budget, ref mask);
            if (mask == 3) break;
        }
        return mask;
    }

    // Invoke only the known control's normal screen-reader default action,
    // restricted to the verified process; no keyboard/pointer synthesis.
    public static bool Activate(IntPtr window, uint pid, string desired) {
        int budget = 2500;
        foreach (IntPtr hwnd in Handles(window)) {
            if (ActivateUnder(Root(hwnd, pid), desired, 0, ref budget)) return true;
        }
        return false;
    }
}
