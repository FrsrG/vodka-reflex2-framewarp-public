// vodka-fw-setup.exe: Reflex 2 Frame Warp + smearing fix for VODKA v0.7.0, set up so the normal
// VODKA launcher uses it. Everything it needs is packed inside; it downloads nothing.
//
// What it changes, all in the existing VODKA folder and the current Windows user:
//   1. vodka.exe                -> the patched build (the original is kept as vodka-stock.exe)
//   2. dlss\nvngx_latewarp.dll  (only if a valid NVIDIA-signed one is not there already)
//   3. settings.ini             -> frame_warp = on under [picture] (a copy is kept as settings.ini.before-fw)
// Since build 5 the fix needs no environment variables; the three LARP_FRAME_WARP_* user variables an
// older run of this setup made are removed.
//
// Options:  vodka-fw-setup.exe [folder] [--uninstall] [--install] [--no-pause]
// Build:    see build.ps1 (the .NET Framework C# compiler that ships with Windows).
using System;
using System.Collections.Generic;
using System.Diagnostics;
using System.IO;
using System.IO.Compression;
using System.Reflection;
using System.Runtime.InteropServices;
using System.Security.Cryptography;
using System.Security.Cryptography.X509Certificates;
using System.Text;
using System.Text.RegularExpressions;
using System.Web.Script.Serialization;
using System.Windows.Forms;

[assembly: AssemblyTitle("VODKA Frame Warp + smearing fix setup")]
[assembly: AssemblyProduct("vodka-fw-setup")]
[assembly: AssemblyVersion("0.7.0.5")]
[assembly: AssemblyFileVersion("0.7.0.5")]

static class Program
{
    const string VodkaCommit = "ad61e45";   // VODKA v0.7.0
    const string VodkaName = "v0.7.0";
    const string FwSha = "F4B5C94C18105FAF4575EA7F7A7E898479F20A45EEF113304BF6264DCB93ABBD";
    const string DllSha = "4CD075C1602458F731480DB39C8C84965FB15C36E77C5ECC3304A6C199A893D2";
    const string TitleId = "7952987A";
    const string FwResource = "vodka-fw.exe.gz";
    const string DllResource = "nvngx_latewarp.dll.gz";

    // Set by this setup up to build 4. Build 5 has them built in, so they are only removed now.
    static readonly string[] OldEnvVars = new string[] { "LARP_FRAME_WARP_WITH_FG", "LARP_FRAME_WARP_ORBIT", "LARP_FRAME_WARP_PITCH" };

    static void RemoveOldEnvVars()
    {
        int removed = 0;
        foreach (string name in OldEnvVars)
        {
            if (Environment.GetEnvironmentVariable(name, EnvironmentVariableTarget.User) != null)
            {
                Environment.SetEnvironmentVariable(name, null, EnvironmentVariableTarget.User);
                Good(name + " removed");
                removed++;
            }
        }
        if (removed == 0) Good("None were set.");
    }

    static string LauncherBase
    {
        get { return Path.Combine(Environment.GetFolderPath(Environment.SpecialFolder.ApplicationData), "app.skuza.vodka"); }
    }

    // ------------------------------------------------------------------ console

    static void Say(string text) { Console.WriteLine(text); }

    static void Colored(ConsoleColor color, string text)
    {
        ConsoleColor before = Console.ForegroundColor;
        Console.ForegroundColor = color;
        Console.WriteLine(text);
        Console.ForegroundColor = before;
    }

    static void Step(string text) { Console.WriteLine(); Colored(ConsoleColor.Cyan, "== " + text); }
    static void Good(string text) { Colored(ConsoleColor.Green, "   " + text); }
    static void Warn(string text) { Colored(ConsoleColor.Yellow, "   " + text); }

    // ------------------------------------------------------------------ entry

    [STAThread]
    static int Main(string[] args)
    {
        bool pause = true;
        foreach (string arg in args)
        {
            if (arg.Equals("--no-pause", StringComparison.OrdinalIgnoreCase)) pause = false;
        }
        int code;
        try
        {
            code = Run(args);
        }
        catch (Exception error)
        {
            Console.WriteLine();
            Colored(ConsoleColor.Red, "Stopped: " + error.Message);
            code = 1;
        }
        if (pause && !Console.IsInputRedirected)
        {
            Console.WriteLine();
            Console.Write("Press Enter to close this window.");
            Console.ReadLine();
        }
        return code;
    }

    static int Run(string[] args)
    {
        string given = "";
        bool uninstall = false;
        bool forceInstall = false;
        foreach (string arg in args)
        {
            if (arg.Equals("--uninstall", StringComparison.OrdinalIgnoreCase) || arg.Equals("-Uninstall", StringComparison.OrdinalIgnoreCase)) uninstall = true;
            else if (arg.Equals("--install", StringComparison.OrdinalIgnoreCase)) forceInstall = true;
            else if (arg.Equals("--no-pause", StringComparison.OrdinalIgnoreCase)) { }
            else if (arg.StartsWith("--", StringComparison.Ordinal)) throw new Exception("Unknown option " + arg + ". Options: [folder] --uninstall --install --no-pause");
            else given = arg;
        }

        Say("");
        Say("Reflex 2 Frame Warp + smearing fix for VODKA " + VodkaName + " (launcher setup)");

        Step("Finding your VODKA folder");
        string dir = FindVodkaFolder(given);
        string exe = Path.Combine(dir, "vodka.exe");
        string stockCopy = Path.Combine(dir, "vodka-stock.exe");
        Good(dir);
        if (!File.Exists(Path.Combine(dir, "vodka-launcher.exe")))
        {
            Warn("vodka-launcher.exe is not in this folder. The fix is installed anyway, but check this is the folder you play from.");
        }
        AssertNotRunning(dir);

        // A portable launcher keeps its settings beside itself, otherwise in %APPDATA%\app.skuza.vodka.
        Dictionary<string, string> config = ReadLauncherPaths(Path.Combine(dir, "launcher-config.json"));
        if (config == null) config = ReadLauncherPaths(Path.Combine(LauncherBase, "launcher-config.json"));
        string savedExe = ConfigPath(config, "larpExe");
        if (savedExe != "" && File.Exists(savedExe) && !SamePath(savedExe, exe))
        {
            Warn("Your launcher is set to start another file: " + Path.GetFullPath(savedExe));
            Warn("This setup changes " + exe + ". In the launcher, Settings -> Game & Paths, pick that vodka.exe.");
        }

        string build = GetBuildId(exe);
        bool patched = build.Contains("-fw-");
        bool current = patched && Sha256File(exe) == FwSha;

        if (!uninstall && !forceInstall && current && File.Exists(stockCopy) && !Console.IsInputRedirected)
        {
            Say("");
            Say("The fix is already installed here.");
            Say("  Enter      = set everything up again (repair)");
            Say("  U + Enter  = uninstall (put the original vodka.exe back)");
            Console.Write("> ");
            string answer = Console.ReadLine();
            if (answer != null && answer.Trim().Equals("u", StringComparison.OrdinalIgnoreCase)) uninstall = true;
        }

        if (uninstall)
        {
            Uninstall(exe, stockCopy);
            return 0;
        }

        // ---- check before changing anything
        Step("Checking your VODKA version");
        if (build == "")
        {
            throw new Exception("vodka.exe in " + dir + " has no build id, so it is not a VODKA build this fix knows. Nothing was changed.");
        }
        if (!build.StartsWith(VodkaCommit, StringComparison.Ordinal))
        {
            throw new Exception("This fix is made for VODKA " + VodkaName + ", and yours is another version (build " + build + "). Update VODKA to " + VodkaName
                + " in the launcher and run this again. If yours is newer than " + VodkaName + ", the fix has not been moved to it yet. Nothing was changed.");
        }
        if (current) Good("vodka.exe is already the patched build (" + build + ").");
        else if (patched) Good("vodka.exe is an older patched build (" + build + "); it will be replaced by the newest.");
        else Good("Original VODKA " + VodkaName + " (build " + build + ").");

        byte[] fw = Unpack(FwResource);
        if (Sha256Bytes(fw) != FwSha) throw new Exception("The patched vodka.exe packed in this setup is damaged. Download the setup again. Nothing was changed.");
        byte[] dllBytes = Unpack(DllResource);
        if (Sha256Bytes(dllBytes) != DllSha) throw new Exception("The nvngx_latewarp.dll packed in this setup is damaged. Download the setup again. Nothing was changed.");

        // ---- 1. the patched vodka.exe
        Step("Patched vodka.exe");
        if (!current)
        {
            if (!patched)
            {
                File.Copy(exe, stockCopy, true);
                Good("Your original was saved as vodka-stock.exe.");
            }
            else if (!File.Exists(stockCopy))
            {
                Warn("No vodka-stock.exe to keep: the original was already replaced before this run.");
            }
            WriteFile(exe, fw);
            Good("vodka.exe is now the patched build (" + GetBuildId(exe) + ").");
        }
        else
        {
            Good("Nothing to replace.");
        }

        // ---- 2. nvngx_latewarp.dll
        Step("nvngx_latewarp.dll (NVIDIA Reflex 2)");
        // The launcher uses dlss\ beside vodka.exe when DLSS is there, else <game folder>\bin\dlss.
        List<string> dlssDirs = new List<string>();
        dlssDirs.Add(Path.Combine(dir, "dlss"));
        string gameDir = ConfigPath(config, "gameDir");
        if (gameDir != "") dlssDirs.Add(Path.Combine(Path.Combine(gameDir, "bin"), "dlss"));
        string dlss = null;
        foreach (string candidate in dlssDirs)
        {
            if (File.Exists(Path.Combine(candidate, "nvngx_dlss.dll"))) { dlss = candidate; break; }
        }
        if (dlss == null)
        {
            dlss = dlssDirs[0];
            Warn("nvngx_dlss.dll was not found in " + dlss + ". Frame Warp needs DLSS: get the DLSS files in the launcher (PC Setup) if DLSS does not work.");
            Directory.CreateDirectory(dlss);
        }
        string dll = Path.Combine(dlss, "nvngx_latewarp.dll");
        if (File.Exists(dll) && IsNvidiaSigned(dll))
        {
            Good("Already there and signed by NVIDIA: " + dll);
        }
        else
        {
            if (File.Exists(dll)) Warn("The one in your dlss folder is not a valid NVIDIA-signed file; replacing it.");
            WriteFile(dll, dllBytes);
            if (!IsNvidiaSigned(dll)) Warn("Windows could not confirm the NVIDIA signature of the installed file, but its SHA-256 is the known one.");
            Good("Installed (version 310.7.0.0, signed by NVIDIA): " + dll);
        }

        // ---- 3. settings.ini
        Step("settings.ini: frame_warp = on");
        string[] dataDirs = new string[]
        {
            ConfigPath(config, "dataDir"),
            Path.Combine(dir, "data"),
            gameDir == "" ? "" : Path.Combine(gameDir, "data"),
            Path.Combine(LauncherBase, "data"),
            Path.Combine(Environment.GetFolderPath(Environment.SpecialFolder.LocalApplicationData), @"larp\data"),
        };
        List<string> settingsFiles = new List<string>();
        foreach (string data in dataDirs)
        {
            if (data == "") continue;
            string file = Path.Combine(Path.Combine(data, TitleId), "settings.ini");
            if (!File.Exists(file)) continue;
            string full = Path.GetFullPath(file);
            bool seen = false;
            foreach (string known in settingsFiles) { if (SamePath(known, full)) seen = true; }
            if (!seen) settingsFiles.Add(full);
        }
        bool settingsDone = false;
        foreach (string file in settingsFiles)
        {
            try
            {
                if (SetFrameWarpOn(file)) Good("Turned on in " + file); else Good("Already on in " + file);
                settingsDone = true;
            }
            catch (Exception error)
            {
                Warn("Could not change " + file + " (SetFrameWarpOn): " + error.Message);
            }
        }
        if (!settingsDone)
        {
            Warn("No settings.ini was changed. Start the game once from the launcher, close it, and run this again,");
            Warn("or add this line under [picture] in your settings.ini yourself:   frame_warp = on");
        }

        // ---- 4. variables of older setups
        Step("Environment variables of older setups (no longer needed)");
        RemoveOldEnvVars();

        Say("");
        Colored(ConsoleColor.Green, "Done.");
        Say("Play as usual: open the VODKA launcher and press Play. Frame generation can stay on.");
        Say("In the game press F10 and turn the camera: the overlay should say \"NVIDIA Reflex 2 (NGX)\".");
        Say("");
        Say("After you update VODKA in the launcher, vodka.exe is the original again: run this once more (the fix is for " + VodkaName + ").");
        Say("To undo everything, run this again and type U, or run it with --uninstall.");
        return 0;
    }

    static void Uninstall(string exe, string stockCopy)
    {
        Step("Putting the original vodka.exe back");
        if (File.Exists(stockCopy))
        {
            File.Copy(stockCopy, exe, true);
            File.Delete(stockCopy);
            Good("vodka.exe is the original again (build " + GetBuildId(exe) + ").");
        }
        else
        {
            Warn("No vodka-stock.exe here, so vodka.exe was left as it is. Reinstall or repair VODKA from its launcher to get the original.");
        }
        Step("Removing the Frame Warp environment variables of older setups");
        RemoveOldEnvVars();
        Say("");
        Say("Done. nvngx_latewarp.dll and the frame_warp line in settings.ini were left in place; they do nothing harmful.");
        Say("With frame generation on, the original VODKA now skips Frame Warp again.");
    }

    // ------------------------------------------------------------------ finding the install

    // Accepts a folder, or a path to vodka.exe / vodka-launcher.exe. Returns the folder holding vodka.exe, or "".
    static string ResolveFolder(string given)
    {
        if (given == null) return "";
        string clean = given.Trim().Trim('"').Trim('\'');
        if (clean == "") return "";
        try
        {
            if (File.Exists(clean)) clean = Path.GetDirectoryName(Path.GetFullPath(clean));
            if (!Directory.Exists(clean)) return "";
            string full = Path.GetFullPath(clean);
            return File.Exists(Path.Combine(full, "vodka.exe")) ? full : "";
        }
        catch (Exception error)
        {
            Warn("Could not look at '" + clean + "' (ResolveFolder): " + error.Message);
            return "";
        }
    }

    static string FindVodkaFolder(string given)
    {
        string dir;
        if (given != "")
        {
            dir = ResolveFolder(given);
            if (dir == "") throw new Exception("No vodka.exe in '" + given + "'. Give the folder that holds vodka-launcher.exe and vodka.exe.");
            return dir;
        }
        dir = ResolveFolder(AppDomain.CurrentDomain.BaseDirectory);
        if (dir != "") return dir;
        dir = ResolveFolder(Environment.CurrentDirectory);
        if (dir != "") return dir;
        dir = ResolveFolder(ConfigPath(ReadLauncherPaths(Path.Combine(LauncherBase, "launcher-config.json")), "larpExe"));
        if (dir != "") return dir;
        foreach (string name in new string[] { "vodka-launcher", "vodka" })
        {
            foreach (Process process in Process.GetProcessesByName(name))
            {
                dir = ResolveFolder(ProcessPath(process));
                if (dir != "") return dir;
            }
        }

        Say("   Could not find it by itself. A window opens: pick the folder that holds vodka-launcher.exe.");
        using (FolderBrowserDialog dialog = new FolderBrowserDialog())
        {
            dialog.Description = "Pick your VODKA folder (the one with vodka-launcher.exe and vodka.exe)";
            dialog.ShowNewFolderButton = false;
            if (dialog.ShowDialog() != DialogResult.OK) throw new Exception("No folder was picked. Nothing was changed.");
            dir = ResolveFolder(dialog.SelectedPath);
            if (dir == "") throw new Exception("No vodka.exe in '" + dialog.SelectedPath + "'. Run this again and pick the folder with vodka-launcher.exe. Nothing was changed.");
            return dir;
        }
    }

    // The path of a running process, or "" when Windows will not tell (for example one run as administrator).
    static string ProcessPath(Process process)
    {
        try
        {
            return process.MainModule.FileName;
        }
        catch (Exception error)
        {
            Warn("Could not read where " + process.ProcessName + ".exe runs from (ProcessPath): " + error.Message);
            return "";
        }
    }

    static bool SamePath(string a, string b)
    {
        return string.Equals(Path.GetFullPath(a).TrimEnd('\\'), Path.GetFullPath(b).TrimEnd('\\'), StringComparison.OrdinalIgnoreCase);
    }

    static void AssertNotRunning(string folder)
    {
        string root = folder.TrimEnd('\\') + "\\";
        List<string> busy = new List<string>();
        foreach (string name in new string[] { "vodka", "vodka-launcher", "vodka-fw" })
        {
            foreach (Process process in Process.GetProcessesByName(name))
            {
                // A process whose path cannot be read is counted as running from here.
                string path = ProcessPath(process);
                if (path == "" || path.StartsWith(root, StringComparison.OrdinalIgnoreCase))
                {
                    if (!busy.Contains(name + ".exe")) busy.Add(name + ".exe");
                }
            }
        }
        if (busy.Count > 0)
        {
            throw new Exception("Close the game and the VODKA launcher first (" + string.Join(", ", busy.ToArray()) + " is running), then run this again.");
        }
    }

    // The "paths" object of launcher-config.json, or null when the file is missing or unreadable.
    static Dictionary<string, string> ReadLauncherPaths(string file)
    {
        if (!File.Exists(file)) return null;
        try
        {
            string json = File.ReadAllText(file).TrimStart('\uFEFF');
            Dictionary<string, object> root = new JavaScriptSerializer().Deserialize<Dictionary<string, object>>(json);
            Dictionary<string, string> paths = new Dictionary<string, string>();
            object raw;
            if (root != null && root.TryGetValue("paths", out raw))
            {
                Dictionary<string, object> table = raw as Dictionary<string, object>;
                if (table != null)
                {
                    foreach (KeyValuePair<string, object> entry in table)
                    {
                        if (entry.Value is string) paths[entry.Key] = (string)entry.Value;
                    }
                }
            }
            return paths;
        }
        catch (Exception error)
        {
            Warn("Could not read " + file + " (ReadLauncherPaths): " + error.Message);
            return null;
        }
    }

    static string ConfigPath(Dictionary<string, string> config, string name)
    {
        string value;
        if (config != null && config.TryGetValue(name, out value) && value != null) return value;
        return "";
    }

    // ------------------------------------------------------------------ files

    static string Hex(byte[] hash)
    {
        StringBuilder text = new StringBuilder(hash.Length * 2);
        foreach (byte b in hash) text.Append(b.ToString("X2"));
        return text.ToString();
    }

    static string Sha256Bytes(byte[] bytes)
    {
        using (SHA256 sha = SHA256.Create()) return Hex(sha.ComputeHash(bytes));
    }

    static string Sha256File(string file)
    {
        using (SHA256 sha = SHA256.Create())
        using (FileStream stream = File.OpenRead(file)) return Hex(sha.ComputeHash(stream));
    }

    static string GetBuildId(string file)
    {
        string text = Encoding.GetEncoding(28591).GetString(File.ReadAllBytes(file));
        Match found = Regex.Match(text, "VODKA-BUILD-ID:([^;]{1,80});");
        return found.Success ? found.Groups[1].Value : "";
    }

    static byte[] Unpack(string resource)
    {
        using (Stream packed = Assembly.GetExecutingAssembly().GetManifestResourceStream(resource))
        {
            if (packed == null) throw new Exception("This setup is missing its packed file " + resource + ". Download the setup again.");
            using (GZipStream gzip = new GZipStream(packed, CompressionMode.Decompress))
            using (MemoryStream output = new MemoryStream())
            {
                gzip.CopyTo(output);
                return output.ToArray();
            }
        }
    }

    static void WriteFile(string file, byte[] bytes)
    {
        try
        {
            File.WriteAllBytes(file, bytes);
        }
        catch (UnauthorizedAccessException error)
        {
            throw new Exception("Windows did not allow writing " + file + " (" + error.Message + "). Right-click this setup and choose Run as administrator.");
        }
    }

    // Returns true when the file was changed, false when frame_warp was already on.
    static bool SetFrameWarpOn(string file)
    {
        string text = File.ReadAllText(file);
        string newline = text.Contains("\r\n") ? "\r\n" : "\n";
        List<string> lines = new List<string>(Regex.Split(text, "\r?\n"));

        int start = -1;
        int end = lines.Count;
        for (int i = 0; i < lines.Count; i++)
        {
            if (start < 0)
            {
                if (Regex.IsMatch(lines[i], @"^\s*\[picture\]\s*$", RegexOptions.IgnoreCase)) start = i;
            }
            else if (Regex.IsMatch(lines[i], @"^\s*\["))
            {
                end = i;
                break;
            }
        }

        if (start < 0)
        {
            while (lines.Count > 0 && lines[lines.Count - 1].Trim() == "") lines.RemoveAt(lines.Count - 1);
            if (lines.Count > 0) lines.Add("");
            lines.Add("[picture]");
            lines.Add("frame_warp = on");
            lines.Add("");
        }
        else
        {
            int at = -1;
            for (int i = start + 1; i < end; i++)
            {
                if (Regex.IsMatch(lines[i], @"^\s*frame_warp\s*=", RegexOptions.IgnoreCase)) { at = i; break; }
            }
            if (at >= 0)
            {
                if (Regex.IsMatch(lines[at], @"^\s*frame_warp\s*=\s*on\s*(;.*)?$", RegexOptions.IgnoreCase)) return false;
                lines[at] = "frame_warp = on";
            }
            else
            {
                int insert = end;
                while (insert > start + 1 && lines[insert - 1].Trim() == "") insert--;
                lines.Insert(insert, "frame_warp = on");
            }
        }

        string backup = file + ".before-fw";
        if (!File.Exists(backup)) File.Copy(file, backup);
        File.WriteAllText(file, string.Join(newline, lines.ToArray()), new UTF8Encoding(false));
        return true;
    }

    // ------------------------------------------------------------------ signature check

    [StructLayout(LayoutKind.Sequential, CharSet = CharSet.Unicode)]
    struct WinTrustFileInfo
    {
        public uint Size;
        public string FilePath;
        public IntPtr File;
        public IntPtr KnownSubject;
    }

    [StructLayout(LayoutKind.Sequential)]
    struct WinTrustData
    {
        public uint Size;
        public IntPtr PolicyCallbackData;
        public IntPtr SipClientData;
        public uint UiChoice;
        public uint RevocationChecks;
        public uint UnionChoice;
        public IntPtr FileInfo;
        public uint StateAction;
        public IntPtr StateData;
        public IntPtr UrlReference;
        public uint ProviderFlags;
        public uint UiContext;
        public IntPtr SignatureSettings;
    }

    [DllImport("wintrust.dll", CharSet = CharSet.Unicode)]
    static extern int WinVerifyTrust(IntPtr window, [MarshalAs(UnmanagedType.LPStruct)] Guid action, ref WinTrustData data);

    // True when Windows accepts the file's Authenticode signature and the signer is NVIDIA.
    static bool IsNvidiaSigned(string file)
    {
        IntPtr info = IntPtr.Zero;
        try
        {
            WinTrustFileInfo fileInfo = new WinTrustFileInfo();
            fileInfo.Size = (uint)Marshal.SizeOf(typeof(WinTrustFileInfo));
            fileInfo.FilePath = file;
            info = Marshal.AllocHGlobal(Marshal.SizeOf(typeof(WinTrustFileInfo)));
            Marshal.StructureToPtr(fileInfo, info, false);

            WinTrustData data = new WinTrustData();
            data.Size = (uint)Marshal.SizeOf(typeof(WinTrustData));
            data.UiChoice = 2;          // WTD_UI_NONE
            data.RevocationChecks = 0;  // WTD_REVOKE_NONE
            data.UnionChoice = 1;       // WTD_CHOICE_FILE
            data.FileInfo = info;
            data.ProviderFlags = 0x1000; // WTD_CACHE_ONLY_URL_RETRIEVAL: no network

            Guid genericVerify = new Guid("00AAC56B-CD44-11d0-8CC2-00C04FC295EE");
            int result = WinVerifyTrust(IntPtr.Zero, genericVerify, ref data);
            if (result != 0) return false;
            string subject = X509Certificate.CreateFromSignedFile(file).Subject;
            return subject.IndexOf("NVIDIA", StringComparison.OrdinalIgnoreCase) >= 0;
        }
        catch (Exception error)
        {
            Warn("Could not check the signature of " + file + " (IsNvidiaSigned): " + error.Message);
            return false;
        }
        finally
        {
            if (info != IntPtr.Zero)
            {
                Marshal.DestroyStructure(info, typeof(WinTrustFileInfo));
                Marshal.FreeHGlobal(info);
            }
        }
    }
}
