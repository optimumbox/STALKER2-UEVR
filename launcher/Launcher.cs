// STALKER 2 VR with eye-tracked quad views: installs the mod, starts the game and loads the mod into it.
// Everything it needs is inside this one file (payload.zip, see build.ps1). C# 5: compiled with what every Windows has.
using System;
using System.Collections.Generic;
using System.Diagnostics;
using System.Drawing;
using System.IO;
using System.IO.Compression;
using System.Linq;
using System.Reflection;
using System.Runtime.InteropServices;
using System.Text;
using System.Threading;
using System.Windows.Forms;

[assembly: AssemblyTitle("STALKER 2 VR Quad Views Launcher")]
[assembly: AssemblyProduct("STALKER 2 VR Quad Views")]

static class Mod
{
    public const string Game = "Stalker2-Win64-Shipping";
    const string SteamStart = "steam://rungameid/1643320";
    const string Stamp = "quad_views_release.txt";
    // Kept when a newer release of this mod goes over an older one. From any other profile only the options of the scripts are taken.
    static readonly string[] Kept = { "config.txt", "imgui.ini", "cameras.txt", @"data\settings.json", @"data\tutorial_state.json" };
    static readonly string[] KeptFromOthers = { @"data\settings.json", @"data\tutorial_state.json" };

    // For tests: other folders instead of the player's own.
    static string Root(string variable, Environment.SpecialFolder folder) { return Environment.GetEnvironmentVariable(variable) ?? Environment.GetFolderPath(folder); }
    public static string Profiles { get { return Path.Combine(Root("S2QV_APPDATA", Environment.SpecialFolder.ApplicationData), "UnrealVRMod"); } }
    public static string Profile { get { return Path.Combine(Profiles, Game); } }
    public static string Home { get { return Path.Combine(Root("S2QV_LOCALAPPDATA", Environment.SpecialFolder.LocalApplicationData), "Stalker2QuadViews"); } }
    public static string Version { get { return Text("version.txt").Trim(); } }

    static Stream Resource(string name) { return Assembly.GetExecutingAssembly().GetManifestResourceStream(name); }
    static string Text(string name) { using (var r = new StreamReader(Resource(name))) return r.ReadToEnd(); }

    public static void Log(string line)
    {
        try { Directory.CreateDirectory(Home); File.AppendAllText(Path.Combine(Home, "launcher.log"), DateTime.Now.ToString("yyyy-MM-dd HH:mm:ss ") + line + Environment.NewLine); } catch (Exception) { }
    }

    public static Process Running() { return Process.GetProcessesByName(Game).FirstOrDefault(); }

    static bool Installed()
    {
        var stamp = Path.Combine(Profile, Stamp);
        return File.Exists(stamp) && File.ReadAllText(stamp).Trim() == Version && File.Exists(Path.Combine(Library, "UEVRBackend.dll")) && File.Exists(Path.Combine(Library, "dxcompiler.dll"));
    }
    static string Library { get { return Path.Combine(Home, "uevr-" + Version); } }

    static void CopyAll(string from, string to)
    {
        foreach (var file in Directory.GetFiles(from, "*", SearchOption.AllDirectories))
        {
            var target = Path.Combine(to, file.Substring(from.Length + 1));
            Directory.CreateDirectory(Path.GetDirectoryName(target));
            File.Copy(file, target, true);
        }
    }

    // The new profile is made complete beside the old one, which is then moved aside, never deleted.
    public static void Install(Action<string> say)
    {
        if (Installed()) return;
        if (Running() != null && Environment.GetEnvironmentVariable("S2QV_APPDATA") == null) throw new ApplicationException("Close the game first, then press the button again.");
        say("Installing the mod...");
        var fresh = Path.Combine(Home, "unpacked");
        if (Directory.Exists(fresh)) Directory.Delete(fresh, true);
        Directory.CreateDirectory(fresh);
        using (var zip = new ZipArchive(Resource("payload.zip"), ZipArchiveMode.Read)) zip.ExtractToDirectory(fresh);
        CopyAll(Path.Combine(fresh, "uevr"), Library);

        var made = Path.Combine(fresh, "profile");
        if (Directory.Exists(Profile))
        {
            foreach (var name in File.Exists(Path.Combine(Profile, Stamp)) ? Kept : KeptFromOthers)
            {
                var mine = Path.Combine(Profile, name);
                if (File.Exists(mine)) { Directory.CreateDirectory(Path.GetDirectoryName(Path.Combine(made, name))); File.Copy(mine, Path.Combine(made, name), true); }
            }
            var aside = Profile + ".backup-" + DateTime.Now.ToString("yyyy-MM-dd-HHmmss");
            Directory.Move(Profile, aside);
            Log("the profile before is now " + aside);
        }
        Directory.CreateDirectory(Profiles);
        CopyAll(made, Profile);
        File.WriteAllText(Path.Combine(Profile, Stamp), Version);
        Directory.Delete(fresh, true);
        Log("installed " + Version);
    }

    // One "Key=value" of the mod's config.
    public static void SetOption(string key, string value)
    {
        var path = Path.Combine(Profile, "config.txt");
        var lines = File.Exists(path) ? File.ReadAllLines(path).ToList() : new List<string>();
        var at = lines.FindIndex(l => l.StartsWith(key + "="));
        if (at >= 0) lines[at] = key + "=" + value; else lines.Add(key + "=" + value);
        File.WriteAllLines(path, lines);
    }

    public static void Play(bool openvr, Action<string> say, CancellationToken stop)
    {
        Install(say);
        var loader = openvr ? "openvr_api.dll" : "openxr_loader.dll";
        SetOption("Frontend_RequestedRuntime", loader);
        var game = Running();
        if (game == null)
        {
            say("Starting the game through Steam...");
            Process.Start(new ProcessStartInfo(SteamStart) { UseShellExecute = true });
            var until = DateTime.Now.AddMinutes(5);
            while ((game = Running()) == null) { if (DateTime.Now > until) throw new ApplicationException("The game did not start. Start it in Steam, then press the button again."); Wait(500, stop); }
        }
        if (Loaded(game)) { say("The mod is already running in the game."); return; }
        say("Waiting for the game's window...");
        while (true)
        {
            game.Refresh();
            if (game.HasExited) throw new ApplicationException("The game closed before the mod was loaded.");
            if (game.MainWindowHandle != IntPtr.Zero) break;
            Wait(300, stop);
        }
        Wait(5000, stop); // The mod waits for the main menu by itself.
        say("Loading the mod...");
        foreach (var name in new[] { loader, "UEVRBackend.dll" }) Inject(game, Path.Combine(Library, name));
        Log("loaded with " + loader);
        say("Done. Put on your headset. The first start can take a few minutes while the game prepares its shaders.");
    }

    static void Wait(int ms, CancellationToken stop) { if (stop.WaitHandle.WaitOne(ms)) throw new OperationCanceledException(); }

    static bool Loaded(Process game)
    {
        try { return game.Modules.Cast<ProcessModule>().Any(m => m.ModuleName.Equals("UEVRBackend.dll", StringComparison.OrdinalIgnoreCase)); }
        catch (Exception) { return false; }
    }

    [DllImport("kernel32", SetLastError = true)] static extern IntPtr OpenProcess(uint access, bool inherit, int id);
    [DllImport("kernel32", SetLastError = true)] static extern IntPtr VirtualAllocEx(IntPtr process, IntPtr at, UIntPtr size, uint type, uint protect);
    [DllImport("kernel32", SetLastError = true)] static extern bool VirtualFreeEx(IntPtr process, IntPtr at, UIntPtr size, uint type);
    [DllImport("kernel32", SetLastError = true)] static extern bool WriteProcessMemory(IntPtr process, IntPtr at, byte[] data, UIntPtr size, IntPtr written);
    [DllImport("kernel32", CharSet = CharSet.Unicode)] static extern IntPtr GetModuleHandleW(string name);
    [DllImport("kernel32", CharSet = CharSet.Ansi)] static extern IntPtr GetProcAddress(IntPtr module, string name);
    [DllImport("kernel32", SetLastError = true)] static extern IntPtr CreateRemoteThread(IntPtr process, IntPtr security, UIntPtr stack, IntPtr start, IntPtr parameter, uint flags, IntPtr id);
    [DllImport("kernel32")] static extern uint WaitForSingleObject(IntPtr handle, uint ms);
    [DllImport("kernel32")] static extern bool GetExitCodeThread(IntPtr thread, out uint code);
    [DllImport("kernel32")] static extern bool CloseHandle(IntPtr handle);

    public static void Inject(Process game, string library)
    {
        if (!File.Exists(library)) throw new ApplicationException("A file of the mod is missing, maybe removed by an antivirus program:\n" + library);
        var process = OpenProcess(0x43A, false, game.Id);
        if (process == IntPtr.Zero) throw new ApplicationException("Windows does not allow access to the game. If the game or Steam runs as administrator, start this launcher as administrator too.");
        try
        {
            var name = Encoding.Unicode.GetBytes(library + "\0");
            var size = new UIntPtr((uint)name.Length);
            var there = VirtualAllocEx(process, IntPtr.Zero, size, 0x3000, 4);
            var thread = there != IntPtr.Zero && WriteProcessMemory(process, there, name, size, IntPtr.Zero)
                ? CreateRemoteThread(process, IntPtr.Zero, UIntPtr.Zero, GetProcAddress(GetModuleHandleW("kernel32.dll"), "LoadLibraryW"), there, 0, IntPtr.Zero) : IntPtr.Zero;
            if (thread == IntPtr.Zero) throw new ApplicationException("The mod could not be loaded into the game. An antivirus program may have blocked it.");
            uint code = 0;
            var done = WaitForSingleObject(thread, 60000) == 0 && GetExitCodeThread(thread, out code) && code != 0;
            CloseHandle(thread);
            if (!done) throw new ApplicationException("The game did not accept " + Path.GetFileName(library) + ". An antivirus program may have blocked it.");
            VirtualFreeEx(process, there, UIntPtr.Zero, 0x8000);
        }
        finally { CloseHandle(process); }
    }
}

class Window : Form
{
    readonly Button play = new Button { Text = "Play in VR", Font = new Font("Segoe UI", 16), Dock = DockStyle.Top, Height = 64 };
    readonly ComboBox runtime = new ComboBox { DropDownStyle = ComboBoxStyle.DropDownList, Dock = DockStyle.Top };
    readonly Label status = new Label { Dock = DockStyle.Fill, Font = new Font("Segoe UI", 10), Padding = new Padding(0, 12, 0, 0) };
    readonly CancellationTokenSource stop = new CancellationTokenSource();
    static string Choice { get { return Path.Combine(Mod.Home, "runtime.txt"); } }

    public Window()
    {
        Text = "STALKER 2 VR Quad Views " + Mod.Version;
        ClientSize = new Size(460, 250);
        Padding = new Padding(16);
        FormBorderStyle = FormBorderStyle.FixedSingle;
        MaximizeBox = false;
        StartPosition = FormStartPosition.CenterScreen;
        runtime.Items.AddRange(new object[] { "OpenXR (recommended)", "SteamVR (OpenVR)" });
        runtime.SelectedIndex = File.Exists(Choice) && File.ReadAllText(Choice).Trim() == "1" ? 1 : 0;
        status.Text = "Connect your headset, then press the button. The mod is installed the first time; your old profile is kept as a backup.";
        Controls.Add(status);
        Controls.Add(runtime);
        Controls.Add(new Panel { Dock = DockStyle.Top, Height = 10 });
        Controls.Add(play);
        play.Click += delegate { Start(); };
        FormClosing += delegate { stop.Cancel(); };
    }

    void Say(string text) { Mod.Log(text); if (!IsDisposed) BeginInvoke((Action)delegate { status.Text = text; }); }

    void Start()
    {
        play.Enabled = runtime.Enabled = false;
        var openvr = runtime.SelectedIndex == 1;
        var thread = new Thread(delegate()
        {
            try
            {
                Directory.CreateDirectory(Mod.Home);
                File.WriteAllText(Choice, openvr ? "1" : "0");
                Mod.Play(openvr, Say, stop.Token);
            }
            catch (OperationCanceledException) { return; }
            catch (Exception e) { Mod.Log(e.ToString()); if (!stop.IsCancellationRequested) Say(e.Message); }
            if (!stop.IsCancellationRequested) BeginInvoke((Action)delegate { play.Enabled = runtime.Enabled = true; });
        });
        thread.IsBackground = true;
        thread.Start();
    }
}

static class Program
{
    [STAThread]
    static int Main(string[] args)
    {
        if (args.Length == 1 && args[0] == "--install") // Without a window, for tests and for those who start the game themselves.
        {
            try { Mod.Install(Mod.Log); return 0; } catch (Exception e) { Mod.Log(e.ToString()); return 1; }
        }
        if (args.Length == 1 && args[0] == "--play") // The button without the window, with OpenXR.
        {
            try { Mod.Play(false, Mod.Log, CancellationToken.None); return 0; } catch (Exception e) { Mod.Log(e.ToString()); return 1; }
        }
        Application.EnableVisualStyles();
        Application.SetCompatibleTextRenderingDefault(false);
        Application.Run(new Window());
        return 0;
    }
}
