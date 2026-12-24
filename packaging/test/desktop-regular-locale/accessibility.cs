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

    [StructLayout(LayoutKind.Sequential)]
    private struct KeyboardInput {
        public ushort key, scan;
        public uint flags, time;
        public UIntPtr extra;
    }

    [StructLayout(LayoutKind.Sequential)]
    private struct MouseInput {
        public int dx, dy;
        public uint mouseData, flags, time;
        public UIntPtr extra;
    }

    [StructLayout(LayoutKind.Explicit)]
    private struct InputData {
        [FieldOffset(0)] public KeyboardInput keyboard;
        [FieldOffset(0)] public MouseInput mouse;
    }

    [StructLayout(LayoutKind.Sequential)]
    private struct Input {
        public uint type;
        public InputData data;
    }

    [DllImport("user32.dll")]
    private static extern bool SetForegroundWindow(IntPtr hwnd);

    [DllImport("user32.dll")]
    private static extern IntPtr GetForegroundWindow();

    [DllImport("user32.dll")]
    private static extern uint SendInput(uint count, Input[] events, int size);

    public static bool RequestForeground(IntPtr hwnd, uint pid) {
        uint owner;
        GetWindowThreadProcessId(hwnd, out owner);
        if (owner != pid || hwnd == IntPtr.Zero) return false;
        if (GetForegroundWindow() == hwnd) return true;
        return SetForegroundWindow(hwnd) && GetForegroundWindow() == hwnd;
    }

    private static bool IsForeground(IntPtr hwnd, uint pid) {
        uint owner;
        IntPtr foreground = GetForegroundWindow();
        if (foreground != hwnd || foreground == IntPtr.Zero) return false;
        GetWindowThreadProcessId(foreground, out owner);
        return owner == pid;
    }

    private static bool SendForegroundKey(IntPtr hwnd, uint pid, ushort key) {
        if (!IsForeground(hwnd, pid)) return false;
        if (key != 0x09 && key != 0x0D && key != 0x28 && key != 0x26 && key != 0x1B) return false; // Tab, Enter, Down, Up, Escape
        Input[] events = new Input[2];
        uint extended = key == 0x28 || key == 0x26 ? 1u : 0u;
        for (int index = 0; index < events.Length; index++) {
            events[index].type = 1;
            events[index].data.keyboard.key = key;
            events[index].data.keyboard.flags = extended | (index == 1 ? 2u : 0u);
        }
        return SendInput(2, events, Marshal.SizeOf(typeof(Input))) == 2;
    }

    public static bool AdvanceFocus(IntPtr hwnd, uint pid, bool menu, bool up) {
        return SendForegroundKey(hwnd, pid, (ushort)(menu ? (up ? 0x26 : 0x28) : 0x09));
    }

    public static bool DismissOwnedMenu(IntPtr hwnd, uint pid, string alternate) {
        return IsForeground(hwnd, pid) && ContainsOwnedText(hwnd, pid, alternate) &&
               SendForegroundKey(hwnd, pid, 0x1B);
    }

    public static bool EnterIfFocused(IntPtr hwnd, uint pid, string name) {
        // Re-check focus and window ownership at the activation boundary.
        return IsForeground(hwnd, pid) && OwnFocusMatches(hwnd, pid, name) &&
               SendForegroundKey(hwnd, pid, 0x0D);
    }

    private static bool MatchFocus(IAccessible root, string name, int depth) {
        if (root == null || depth > 8) return false;
        try {
            object focused = root.accFocus;
            if (focused is IAccessible) {
                IAccessible element = (IAccessible)focused;
                if (Caption(element.get_accName(0), name)) return true;
                return !Object.ReferenceEquals(root, element) && MatchFocus(element, name, depth + 1);
            }
            if (focused is int) return Caption(root.get_accName(focused), name);
        } catch (COMException) { }
        return false;
    }

    private static bool FindFocused(IAccessible node, string name, int depth, ref int budget) {
        if (node == null || depth > 40 || budget-- <= 0) return false;
        try {
            if (NodeFocused(node, 0, name)) return true;
            int count = Math.Min(node.accChildCount, 384);
            if (count <= 0) return false;
            object[] children = new object[count];
            int read;
            if (AccessibleChildren(node, 0, count, children, out read) < 0) return false;
            for (int i = 0; i < Math.Min(read, count) && budget > 0; i++) {
                object child = children[i];
                if (child is IAccessible && FindFocused((IAccessible)child, name, depth + 1, ref budget)) return true;
                if (child is int && NodeFocused(node, child, name)) return true;
            }
        } catch (COMException) { }
        return false;
    }

    private static bool NodeFocused(IAccessible node, object child, string name) {
        try {
            object state = node.get_accState(child);
            return state is int && ((int)state & 4) != 0 && Caption(node.get_accName(child), name);
        } catch (COMException) { return false; }
    }

    private static bool OwnFocusMatches(IntPtr hwnd, uint pid, string name) {
        int budget = 2500;
        foreach (IntPtr child in Handles(hwnd)) {
            IAccessible root = Root(child, pid);
            if (MatchFocus(root, name, 0) || FindFocused(root, name, 0, ref budget)) return true;
        }
        return false;
    }

    public static bool FocusMatches(IntPtr hwnd, uint pid, string caption) {
        return IsForeground(hwnd, pid) && OwnFocusMatches(hwnd, pid, caption);
    }

    private static Input KeyboardEvent(ushort key, ushort scan, uint flags) {
        Input entry = new Input();
        entry.type = 1;
        entry.data.keyboard.key = key;
        entry.data.keyboard.scan = scan;
        entry.data.keyboard.flags = flags;
        return entry;
    }

    public static bool SearchIfFocused(IntPtr hwnd, uint pid, string caption, string text) {
        // Replace only text in the verified own search field; never send
        // Return here, activate a recording, or type arbitrary strings.
        if ((text != "OCF-EXP-005" && text != "preparation") ||
            !FocusMatches(hwnd, pid, caption)) return false;
        Input[] select = new[] { KeyboardEvent(0x11, 0, 0), KeyboardEvent(0x41, 0, 0),
                                 KeyboardEvent(0x41, 0, 2), KeyboardEvent(0x11, 0, 2) };
        int size = Marshal.SizeOf(typeof(Input));
        if (SendInput((uint)select.Length, select, size) != select.Length ||
            !FocusMatches(hwnd, pid, caption)) return false;
        List<Input> keys = new List<Input>();
        foreach (char item in text) {
            keys.Add(KeyboardEvent(0, item, 4)); // KEYEVENTF_UNICODE
            keys.Add(KeyboardEvent(0, item, 6)); // Unicode key up
        }
        return IsForeground(hwnd, pid) && SendInput((uint)keys.Count, keys.ToArray(), size) == keys.Count;
    }

    private static bool ContainsText(IAccessible node, object child, string expected) {
        try {
            string name = node.get_accName(child);
            if (!String.IsNullOrEmpty(name) && name.IndexOf(expected, StringComparison.Ordinal) >= 0) return true;
        } catch (COMException) { }
        try {
            string value = node.get_accValue(child);
            return !String.IsNullOrEmpty(value) && value.IndexOf(expected, StringComparison.Ordinal) >= 0;
        } catch (COMException) { return false; }
    }

    private static bool FindText(IAccessible node, string expected, int depth, ref int budget) {
        if (node == null || depth > 40 || budget-- <= 0) return false;
        if (ContainsText(node, 0, expected)) return true;
        try {
            int count = Math.Min(node.accChildCount, 384);
            if (count <= 0) return false;
            object[] children = new object[count];
            int read;
            if (AccessibleChildren(node, 0, count, children, out read) < 0) return false;
            for (int i = 0; i < Math.Min(read, count) && budget > 0; i++) {
                object child = children[i];
                if (child is IAccessible && FindText((IAccessible)child, expected, depth + 1, ref budget)) return true;
                if (child is int && ContainsText(node, child, expected)) return true;
            }
        } catch (COMException) { }
        return false;
    }

    public static bool ContainsOwnedText(IntPtr hwnd, uint pid, string expected) {
        int budget = 2500;
        foreach (IntPtr child in Handles(hwnd)) {
            if (FindText(Root(child, pid), expected, 0, ref budget)) return true;
        }
        return false;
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
        // A real locale option may contain a comma inside its own name.
        // Respect the full option before interpreting accessibility suffixes.
        if (String.Equals(candidate.Trim(), expected, StringComparison.Ordinal) ||
            candidate.StartsWith(expected + ",", StringComparison.Ordinal) ||
            candidate.StartsWith(expected + "\n", StringComparison.Ordinal) ||
            candidate.StartsWith(expected + "\r", StringComparison.Ordinal)) return true;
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
