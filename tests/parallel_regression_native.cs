// Windows helpers for run_parallel_regression.ps1, which compiles this file with Add-Type.
using System;
using System.Collections;
using System.Collections.Generic;
using System.ComponentModel;
using System.IO;
using System.Linq;
using System.Runtime.ExceptionServices;
using System.Runtime.InteropServices;
using System.Security.Cryptography;
using System.Text;
using System.Text.RegularExpressions;
using System.Threading.Tasks;

namespace BlockholdTesty {
public static class Machine {
    [StructLayout(LayoutKind.Sequential)] struct MEMORYSTATUSEX { public uint length, load; public ulong totalPhys, availPhys, totalPage, availPage, totalVirtual, availVirtual, extended; }
    [DllImport("kernel32.dll")] static extern bool GetSystemTimes(out long idle, out long kernel, out long user);
    [DllImport("kernel32.dll")] static extern bool GlobalMemoryStatusEx(ref MEMORYSTATUSEX status);
    [DllImport("kernel32.dll")] static extern uint SetErrorMode(uint mode);
    [DllImport("kernel32.dll")] static extern uint SetThreadExecutionState(uint flags);
    [DllImport("kernel32.dll")] static extern IntPtr GetStdHandle(int kind);
    [DllImport("kernel32.dll")] static extern bool GetConsoleMode(IntPtr console, out uint mode);
    [DllImport("kernel32.dll")] static extern bool SetConsoleMode(IntPtr console, uint mode);
    static long lastIdle, lastTotal;
    static uint consoleMode;

    // Busy share of all logical processors since the previous call, 0..100.
    public static double CpuLoad() {
        GetSystemTimes(out long idle, out long kernel, out long user);
        long total = kernel + user, idleDelta = idle - lastIdle, totalDelta = total - lastTotal;
        lastIdle = idle; lastTotal = total;
        return totalDelta <= 0 ? 0 : 100.0 * (totalDelta - idleDelta) / totalDelta;
    }
    static MEMORYSTATUSEX Memory() {
        var status = new MEMORYSTATUSEX { length = (uint)Marshal.SizeOf<MEMORYSTATUSEX>() };
        GlobalMemoryStatusEx(ref status);
        return status;
    }
    public static double TotalMemoryGB() => Memory().totalPhys / 1073741824.0;
    // New programs fail when either physical memory or the commit limit runs out.
    public static double FreeMemoryGB() { var status = Memory(); return Math.Min(status.availPhys, status.availPage) / 1073741824.0; }
    // Inherited by the tests: a crash ends the process instead of waiting behind an error dialog.
    public static void DisableCrashDialogs() => SetErrorMode(0x8003);
    // A click in a classic console window selects text, and the next line of output then waits until the user ends it.
    public static void DisableConsoleSelection() {
        if (GetConsoleMode(GetStdHandle(-10), out consoleMode)) SetConsoleMode(GetStdHandle(-10), consoleMode & ~0x40u /* QUICK_EDIT */ | 0x80 /* EXTENDED_FLAGS */);
    }
    public static void RestoreConsole() { if (consoleMode != 0) SetConsoleMode(GetStdHandle(-10), consoleMode); }
    public static void KeepAwake(bool active) => SetThreadExecutionState(active ? 0x80000003 : 0x80000000);
}

// A window on its own desktop keeps the keyboard focus and stays out of the user's way.
public sealed class HiddenDesktop : IDisposable {
    [DllImport("user32.dll", CharSet = CharSet.Unicode, SetLastError = true)]
    static extern IntPtr CreateDesktopExW(string name, IntPtr device, IntPtr mode, uint flags, uint access, IntPtr security, uint heapKB, IntPtr reserved);
    [DllImport("user32.dll", SetLastError = true)] static extern bool CloseDesktop(IntPtr desktop);
    IntPtr handle;
    public string Name { get; }
    public HiddenDesktop(string name) {
        handle = CreateDesktopExW(name, IntPtr.Zero, IntPtr.Zero, 0, 0x10000000 /* GENERIC_ALL */, IntPtr.Zero, 8192, IntPtr.Zero);
        if (handle == IntPtr.Zero) throw new Win32Exception();
        Name = "winsta0\\" + name;
    }
    public void Dispose() { if (handle != IntPtr.Zero) { CloseDesktop(handle); handle = IntPtr.Zero; } }
}

// Windows ends every process in the job when the runner ends, also after its window was closed.
public sealed class KillOnCloseJob : IDisposable {
    [DllImport("kernel32.dll", CharSet = CharSet.Unicode, SetLastError = true)] static extern IntPtr CreateJobObjectW(IntPtr security, string name);
    [DllImport("kernel32.dll", SetLastError = true)] static extern bool SetInformationJobObject(IntPtr job, int kind, IntPtr information, int length);
    [DllImport("kernel32.dll")] static extern bool CloseHandle(IntPtr handle);
    internal IntPtr Handle { get; private set; }
    public KillOnCloseJob() {
        Handle = CreateJobObjectW(IntPtr.Zero, null);
        if (Handle == IntPtr.Zero) throw new Win32Exception();
        const int size = 144; // JOBOBJECT_EXTENDED_LIMIT_INFORMATION on 64-bit Windows, LimitFlags at offset 16
        IntPtr limits = Marshal.AllocHGlobal(size);
        try {
            for (int offset = 0; offset < size; offset += 4) Marshal.WriteInt32(limits, offset, 0);
            Marshal.WriteInt32(limits, 16, 0x2000 /* KILL_ON_JOB_CLOSE */);
            if (!SetInformationJobObject(Handle, 9, limits, size)) throw new Win32Exception();
        } finally { Marshal.FreeHGlobal(limits); }
    }
    public void Dispose() { if (Handle != IntPtr.Zero) { CloseHandle(Handle); Handle = IntPtr.Zero; } }
}

public sealed class TestProcess : IDisposable {
    [StructLayout(LayoutKind.Sequential)] struct SECURITY_ATTRIBUTES { public int length; public IntPtr descriptor; public int inherit; }
    [StructLayout(LayoutKind.Sequential, CharSet = CharSet.Unicode)] struct STARTUPINFO {
        public int cb; public string reserved, desktop, title; public int x, y, xSize, ySize, xChars, yChars, fill, flags; public short show, reserved2Size;
        public IntPtr reserved2, stdInput, stdOutput, stdError; }
    [StructLayout(LayoutKind.Sequential, CharSet = CharSet.Unicode)] struct STARTUPINFOEX { public STARTUPINFO info; public IntPtr attributes; }
    [StructLayout(LayoutKind.Sequential)] struct PROCESS_INFORMATION { public IntPtr process, thread; public int processId, threadId; }
    [StructLayout(LayoutKind.Sequential)] struct POWER_THROTTLING { public uint version, controlMask, stateMask; }
    [StructLayout(LayoutKind.Sequential)] struct MEMORY_COUNTERS { public uint cb, faults; public UIntPtr peakWorkingSet, workingSet, peakPaged, paged, peakNonPaged, nonPaged, pagefile, peakPagefile; }
    [DllImport("kernel32.dll", CharSet = CharSet.Unicode, SetLastError = true)]
    static extern IntPtr CreateFileW(string name, uint access, uint share, ref SECURITY_ATTRIBUTES security, uint disposition, uint flags, IntPtr template);
    [DllImport("kernel32.dll", SetLastError = true)] static extern bool InitializeProcThreadAttributeList(IntPtr list, int count, int flags, ref IntPtr size);
    [DllImport("kernel32.dll", SetLastError = true)] static extern bool UpdateProcThreadAttribute(IntPtr list, uint flags, IntPtr attribute, IntPtr value, IntPtr size, IntPtr previous, IntPtr returned);
    [DllImport("kernel32.dll")] static extern void DeleteProcThreadAttributeList(IntPtr list);
    [DllImport("kernel32.dll", CharSet = CharSet.Unicode, SetLastError = true)]
    static extern bool CreateProcessW(string application, StringBuilder command, IntPtr processSecurity, IntPtr threadSecurity, bool inherit, uint flags, IntPtr environment, string directory, ref STARTUPINFOEX startup, out PROCESS_INFORMATION information);
    [DllImport("kernel32.dll")] static extern bool SetProcessInformation(IntPtr process, int kind, ref POWER_THROTTLING information, int size);
    [DllImport("kernel32.dll")] static extern bool K32GetProcessMemoryInfo(IntPtr process, ref MEMORY_COUNTERS counters, int size);
    [DllImport("kernel32.dll")] static extern uint WaitForSingleObject(IntPtr handle, uint milliseconds);
    [DllImport("kernel32.dll", SetLastError = true)] static extern bool GetExitCodeProcess(IntPtr process, out uint code);
    [DllImport("kernel32.dll", SetLastError = true)] static extern bool TerminateProcess(IntPtr process, uint code);
    [DllImport("kernel32.dll")] static extern bool GetProcessTimes(IntPtr process, out long created, out long exited, out long kernel, out long user);
    [DllImport("kernel32.dll")] static extern bool CloseHandle(IntPtr handle);

    // The same patterns stop a suite in run_regression.ps1.
    static readonly Regex ScriptError = new Regex(@"SCRIPT ERROR|^\s*(Parse|Compile) Error:", RegexOptions.IgnoreCase | RegexOptions.Multiline | RegexOptions.Compiled);
    IntPtr process;
    string logPath, unfinishedLine = "";
    long logPosition;
    public int Id { get; private set; }

    public static TestProcess Start(string command, string directory, IDictionary overrides, string desktop, string logPath, KillOnCloseJob job, bool lowPriority) {
        var security = new SECURITY_ATTRIBUTES { length = Marshal.SizeOf<SECURITY_ATTRIBUTES>(), inherit = 1 };
        IntPtr log = CreateFileW(logPath, 0x40000000 /* GENERIC_WRITE */, 7, ref security, 2 /* CREATE_ALWAYS */, 0x80, IntPtr.Zero);
        if (log == new IntPtr(-1)) throw new Win32Exception();
        IntPtr list = IntPtr.Zero, values = IntPtr.Zero, environment = IntPtr.Zero;
        try {
            // Only the log handle is inherited, so parallel tests never hold each other's files open.
            IntPtr size = IntPtr.Zero;
            InitializeProcThreadAttributeList(IntPtr.Zero, 2, 0, ref size);
            list = Marshal.AllocHGlobal(size);
            if (!InitializeProcThreadAttributeList(list, 2, 0, ref size)) throw new Win32Exception();
            values = Marshal.AllocHGlobal(2 * IntPtr.Size);
            Marshal.WriteIntPtr(values, 0, log);
            Marshal.WriteIntPtr(values, IntPtr.Size, job.Handle);
            if (!UpdateProcThreadAttribute(list, 0, (IntPtr)0x00020002 /* HANDLE_LIST */, values, (IntPtr)IntPtr.Size, IntPtr.Zero, IntPtr.Zero)
                || !UpdateProcThreadAttribute(list, 0, (IntPtr)0x0002000D /* JOB_LIST */, values + IntPtr.Size, (IntPtr)IntPtr.Size, IntPtr.Zero, IntPtr.Zero)) throw new Win32Exception();
            var variables = new SortedDictionary<string, string>(StringComparer.OrdinalIgnoreCase);
            foreach (DictionaryEntry pair in Environment.GetEnvironmentVariables()) variables[(string)pair.Key] = (string)pair.Value;
            foreach (DictionaryEntry pair in overrides) variables[pair.Key.ToString()] = pair.Value.ToString(); // PowerShell may wrap strings.
            var block = new StringBuilder();
            foreach (var pair in variables) block.Append(pair.Key).Append('=').Append(pair.Value).Append('\0');
            environment = Marshal.StringToHGlobalUni(block.Append('\0').ToString());
            var startup = new STARTUPINFOEX { attributes = list };
            startup.info.cb = Marshal.SizeOf<STARTUPINFOEX>();
            startup.info.desktop = string.IsNullOrEmpty(desktop) ? null : desktop; // null: the user's own desktop
            startup.info.flags = 0x100; // STARTF_USESTDHANDLES
            startup.info.stdOutput = log;
            startup.info.stdError = log;
            uint flags = 0x00080000 | 0x00000400 | 0x08000000; // EXTENDED_STARTUPINFO_PRESENT | UNICODE_ENVIRONMENT | NO_WINDOW
            flags |= lowPriority ? 0x00004000u : 0x00000020u; // BELOW_NORMAL or NORMAL priority class
            if (!CreateProcessW(null, new StringBuilder(command), IntPtr.Zero, IntPtr.Zero, true, flags, environment, directory, ref startup, out var information)) throw new Win32Exception();
            CloseHandle(information.thread);
            // Windows 11 slows programs without a visible window down and coarsens their timers. Older systems refuse this call.
            var fullSpeed = new POWER_THROTTLING { version = 1, controlMask = 1 | 4, stateMask = 0 };
            SetProcessInformation(information.process, 4 /* ProcessPowerThrottling */, ref fullSpeed, Marshal.SizeOf<POWER_THROTTLING>());
            return new TestProcess { process = information.process, Id = information.processId, logPath = logPath };
        } finally {
            if (list != IntPtr.Zero) { DeleteProcThreadAttributeList(list); Marshal.FreeHGlobal(list); }
            if (values != IntPtr.Zero) Marshal.FreeHGlobal(values);
            if (environment != IntPtr.Zero) Marshal.FreeHGlobal(environment);
            CloseHandle(log);
        }
    }

    FileStream OpenLog() => new FileStream(logPath, FileMode.Open, FileAccess.Read, FileShare.ReadWrite | FileShare.Delete);
    public string ReadLog() { using var reader = new StreamReader(OpenLog(), Encoding.UTF8); return reader.ReadToEnd(); }
    // Reads what was printed since the last call. After a script error SceneTree can keep running forever.
    public bool ReportsScriptError() {
        using var stream = OpenLog();
        if (stream.Length <= logPosition) return false;
        stream.Position = logPosition;
        using var reader = new StreamReader(stream, Encoding.UTF8);
        string text = unfinishedLine + reader.ReadToEnd();
        logPosition = stream.Position;
        unfinishedLine = text.Substring(text.LastIndexOf('\n') + 1);
        return ScriptError.IsMatch(text);
    }
    public bool Wait(int milliseconds) => WaitForSingleObject(process, (uint)milliseconds) == 0;
    public bool HasExited => Wait(0);
    public int ExitCode { get { GetExitCodeProcess(process, out uint code); return unchecked((int)code); } }
    public void Kill() { TerminateProcess(process, 1); Wait(10000); }
    public double CpuSeconds { get { GetProcessTimes(process, out _, out _, out long kernel, out long user); return (kernel + user) / 1e7; } }
    public double PeakMemoryMB { get {
        var counters = new MEMORY_COUNTERS { cb = (uint)Marshal.SizeOf<MEMORY_COUNTERS>() };
        return K32GetProcessMemoryInfo(process, ref counters, (int)counters.cb) ? (ulong)counters.peakWorkingSet / 1048576.0 : 0; } }
    public void Dispose() { if (process != IntPtr.Zero) { CloseHandle(process); process = IntPtr.Zero; } }
}

public static class FileTree {
    // File.Copy keeps the modification time, which Godot compares before it trusts a cached shader.
    // The rename makes sure that an interrupted copy never passes for a complete file.
    public static void CopyNewer(string source, string destination) {
        if (!Directory.Exists(source)) return;
        foreach (string folder in Directory.GetDirectories(source, "*", SearchOption.AllDirectories).Prepend(source)) Directory.CreateDirectory(destination + folder.Substring(source.Length));
        try {
            Parallel.ForEach(Directory.GetFiles(source, "*", SearchOption.AllDirectories), file => {
                string target = destination + file.Substring(source.Length);
                if (File.Exists(target) && File.GetLastWriteTimeUtc(target) >= File.GetLastWriteTimeUtc(file)) return;
                File.Copy(file, target + ".new", true);
                File.Move(target + ".new", target, true);
            });
        } catch (AggregateException errors) { ExceptionDispatchInfo.Capture(errors.InnerException).Throw(); }
    }
    public static string[] Sha256(string[] paths) {
        var hashes = new string[paths.Length];
        Parallel.For(0, paths.Length, index => hashes[index] = Convert.ToHexString(SHA256.HashData(File.ReadAllBytes(paths[index]))));
        return hashes;
    }
}
}
