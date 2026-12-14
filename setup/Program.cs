// vodka-fw-setup.exe: patched build 12 for VODKA v0.7.1, or build 16 for Whiskey v0.1.2 (Reflex 2 Frame Warp, smearing fix,
// 6x frame generation), set up so the normal launcher uses it. Everything it needs is packed inside; it
// downloads nothing. Reflex 2 Frame Warp stays off unless it is turned on: here when asked, with
// --frame-warp on, or in the game (F10, Picture).
//
// What it changes, all in the existing VODKA or Whiskey folder and the current Windows user:
//   1. vodka.exe / whiskey.exe  -> the patched build (the original is kept as vodka-stock.exe / whiskey-stock.exe)
//   2. dlss\nvngx_latewarp.dll  (only if a valid NVIDIA-signed one is not there already)
//   3. settings.ini             -> only what is asked for: frame_warp, frame_warp_ahead, frame_warp_reach under
//                                  [picture] (a copy is kept as settings.ini.before-fw)
// Since build 5 the fix needs no environment variables; the three LARP_FRAME_WARP_* user variables an
// older run of this setup made are removed.
//
// Options:  vodka-fw-setup.exe [folder] [--vodka | --whiskey] [--frame-warp on|off] [--truekeys on|off]
//                               [--ahead <value>] [--reach <value>] [--uninstall] [--install] [--no-pause]
//   --frame-warp on|off   turn Reflex 2 Frame Warp on or off in settings.ini; left out, it is asked for (and
//                         not touched with --no-pause or without a keyboard)
//   --vodka / --whiskey   which one to set up; left out, it is asked for first (with a folder given, or with
//                         --no-pause or no keyboard, it is found by itself)
//   --truekeys on|off     for players who use the truekeys keyboard and mouse mod: on makes Frame Warp follow
//                         the mouse that truekeys reads; left out, it is asked for when Frame Warp is turned on
//   --ahead <value>       draw ahead, written to settings.ini: off, 0.4, 0.7, 1.0, 1.5 or 2.0 (0.7 unless set)
//   --reach <value>       the most the warp turns a frame, in degrees: 1.0, 1.5, 1.9, 2.5, 3.0 or 4.0 (1.9 unless set)
//   All three are also in the game: F10, Picture.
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

[assembly: AssemblyTitle("VODKA and Whiskey Frame Warp + smearing fix setup")]
[assembly: AssemblyProduct("vodka-fw-setup")]
[assembly: AssemblyVersion("0.7.0.11")]
[assembly: AssemblyFileVersion("0.7.0.11")]

static class Program
{
    // What is set up: VODKA, or Whiskey (a fork built on VODKA v0.7.1). Each has its own exe, launcher and
    // launcher settings folder; the patched builds come from the same source changes.
    sealed class Product
    {
        public string Name, Version, Exe, Launcher, Stock, Marker, StockStart, Patched, PatchedNow, Build, Base, Resource, Sha;
        public string[] Processes;
    }

    static readonly Product Vodka = new Product
    {
        Name = "VODKA", Version = "v0.7.1", Exe = "vodka.exe", Launcher = "vodka-launcher.exe", Stock = "vodka-stock.exe",
        Marker = "VODKA-BUILD-ID", StockStart = "0585b40", Patched = "-fw-", PatchedNow = @"-fw-v0\.7\.1-", Build = "12", Base = "app.skuza.vodka",
        Resource = "vodka-fw.exe.gz", Sha = "C228FAD9AF9F25F5C0A0614427EF28702004EDCDB273B3B9A6E0BB0C2FFC57E4",
        Processes = new string[] { "vodka", "vodka-launcher", "vodka-fw" },
    };

    static readonly Product Whiskey = new Product
    {
        Name = "Whiskey", Version = "v0.1.2", Exe = "whiskey.exe", Launcher = "whiskey-launcher.exe", Stock = "whiskey-stock.exe",
        Marker = "WHISKEY-BUILD-ID", StockStart = "ea9e3187d056", Patched = @"^whiskey-0\.1\.\d+-fw", PatchedNow = @"^whiskey-0\.1\.2-fw", Build = "16", Base = "app.whiskey.launcher",
        Resource = "whiskey-fw.exe.gz", Sha = "158538E9237024A284C82E90DA13B394EF8EF409FF1CCE6287E429C4D726AB3F",
        Processes = new string[] { "whiskey", "whiskey-launcher" },
    };

    // The one this run sets up.
    static Product P = Vodka;

    static readonly string[] AheadValues = new string[] { "off", "0.4", "0.7", "1.0", "1.5", "2.0" };
    static readonly string[] ReachValues = new string[] { "1.0", "1.5", "1.9", "2.5", "3.0", "4.0" };

    const string DllSha = "4CD075C1602458F731480DB39C8C84965FB15C36E77C5ECC3304A6C199A893D2";
    const string TitleId = "7952987A";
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
        get { return BaseOf(P); }
    }

    static string BaseOf(Product product)
    {
        return Path.Combine(Environment.GetFolderPath(Environment.SpecialFolder.ApplicationData), product.Base);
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
        Product asked = null;
        string ahead = "";
        string reach = "";
        string frameWarp = "";
        string trueKeys = "";
        bool noPause = false;
        const string options = "Options: [folder] --vodka --whiskey --frame-warp on|off --truekeys on|off --ahead <value> --reach <value> --uninstall --install --no-pause";
        for (int i = 0; i < args.Length; i++)
        {
            string arg = args[i];
            if (arg.Equals("--uninstall", StringComparison.OrdinalIgnoreCase) || arg.Equals("-Uninstall", StringComparison.OrdinalIgnoreCase)) uninstall = true;
            else if (arg.Equals("--install", StringComparison.OrdinalIgnoreCase)) forceInstall = true;
            else if (arg.Equals("--no-pause", StringComparison.OrdinalIgnoreCase)) noPause = true;
            else if (arg.Equals("--truekeys", StringComparison.OrdinalIgnoreCase))
            {
                if (i + 1 >= args.Length) throw new Exception(arg + " needs on or off. " + options);
                trueKeys = args[++i].Trim().ToLowerInvariant();
                if (trueKeys != "on" && trueKeys != "off") throw new Exception("--truekeys is on or off, not '" + trueKeys + "'.");
            }
            else if (arg.Equals("--frame-warp", StringComparison.OrdinalIgnoreCase))
            {
                if (i + 1 >= args.Length) throw new Exception(arg + " needs on or off. " + options);
                frameWarp = args[++i].Trim().ToLowerInvariant();
                if (frameWarp != "on" && frameWarp != "off") throw new Exception("--frame-warp is on or off, not '" + frameWarp + "'.");
            }
            else if (arg.Equals("--vodka", StringComparison.OrdinalIgnoreCase)) asked = Vodka;
            else if (arg.Equals("--whiskey", StringComparison.OrdinalIgnoreCase) || arg.Equals("--whisky", StringComparison.OrdinalIgnoreCase)) asked = Whiskey;
            else if (arg.Equals("--ahead", StringComparison.OrdinalIgnoreCase) || arg.Equals("--reach", StringComparison.OrdinalIgnoreCase))
            {
                if (i + 1 >= args.Length) throw new Exception(arg + " needs a value. " + options);
                string value = args[++i].Trim().ToLowerInvariant();
                if (arg.Equals("--ahead", StringComparison.OrdinalIgnoreCase))
                {
                    if (value == "0") value = "off";
                    if (Array.IndexOf(AheadValues, value) < 0) throw new Exception("--ahead is one of " + string.Join(", ", AheadValues) + ", not '" + value + "'.");
                    ahead = value;
                }
                else
                {
                    if (Array.IndexOf(ReachValues, value) < 0) throw new Exception("--reach is one of " + string.Join(", ", ReachValues) + ", not '" + value + "'.");
                    reach = value;
                }
            }
            else if (arg.StartsWith("--", StringComparison.Ordinal)) throw new Exception("Unknown option " + arg + ". " + options);
            else given = arg;
        }

        Say("");
        Say("Patched build 12 for VODKA v0.7.1, build 16 for Whiskey v0.1.2: Reflex 2 Frame Warp (off until you turn it on), smearing fix, 6x frame generation");

        // Which one: asked for first, unless an option or a folder already says.
        if (asked == null && given == "" && !noPause && !Console.IsInputRedirected)
        {
            Say("");
            Colored(ConsoleColor.Yellow, "Which one do you play?");
            Say("  1 + Enter  = VODKA");
            Say("  2 + Enter  = Whiskey");
            Console.Write("> ");
            string which = Console.ReadLine();
            which = which == null ? "" : which.Trim();
            if (which == "1") asked = Vodka;
            else if (which == "2") asked = Whiskey;
            else throw new Exception("That was neither 1 nor 2. Run this again. Nothing was changed.");
        }

        Step("Finding your " + (asked == null ? "VODKA or Whiskey" : asked.Name) + " folder");
        string dir = FindInstall(given, asked);
        string exe = Path.Combine(dir, P.Exe);
        string stockCopy = Path.Combine(dir, P.Stock);
        Good(P.Name + ": " + dir);
        if (!File.Exists(Path.Combine(dir, P.Launcher)))
        {
            Warn(P.Launcher + " is not in this folder. The fix is installed anyway, but check this is the folder you play from.");
        }
        AssertNotRunning(dir);

        // A portable launcher keeps its settings beside itself, otherwise in %APPDATA%\<the launcher's own folder>.
        Dictionary<string, string> config = ReadLauncherPaths(Path.Combine(dir, "launcher-config.json"));
        if (config == null) config = ReadLauncherPaths(Path.Combine(LauncherBase, "launcher-config.json"));
        string savedExe = ConfigPath(config, "larpExe");
        if (savedExe != "" && File.Exists(savedExe) && !SamePath(savedExe, exe))
        {
            Warn("Your launcher is set to start another file: " + Path.GetFullPath(savedExe));
            Warn("This setup changes " + exe + ". In the launcher, Settings -> Game & Paths, pick that " + P.Exe + ".");
        }

        string build = GetBuildId(exe);
        bool patched = Regex.IsMatch(build, P.Patched);
        bool current = patched && Sha256File(exe) == P.Sha;

        if (!uninstall && !forceInstall && current && File.Exists(stockCopy) && !Console.IsInputRedirected)
        {
            Say("");
            Say("The fix is already installed here.");
            Say("  Enter      = set everything up again (repair)");
            Say("  U + Enter  = uninstall (put the original " + P.Exe + " back)");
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
        Step("Checking your " + P.Name + " version");
        if (build == "")
        {
            throw new Exception(P.Exe + " in " + dir + " has no build id, so it is not a " + P.Name + " build this fix knows. Nothing was changed.");
        }
        if (!patched && !build.StartsWith(P.StockStart, StringComparison.Ordinal))
        {
            throw new Exception("This fix is made for " + P.Name + " " + P.Version + ", and yours is another version (build " + build + "). Update " + P.Name + " to " + P.Version
                + " in the launcher and run this again. If yours is newer than " + P.Version + ", the fix has not been moved to it yet. Nothing was changed.");
        }
        if (patched && !System.Text.RegularExpressions.Regex.IsMatch(build, P.PatchedNow))
        {
            throw new Exception(P.Exe + " is a patched build made for an older " + P.Name + " (build " + build + "). Update " + P.Name + " to " + P.Version
                + " in the launcher first (that puts the original " + P.Exe + " back) and run this again. Nothing was changed.");
        }
        if (current) Good(P.Exe + " is already the patched build (" + build + ").");
        else if (patched) Good(P.Exe + " is another patched build (" + build + "); it will be replaced by build " + P.Build + ".");
        else Good("Original " + P.Name + " " + P.Version + " (build " + build + ").");

        byte[] fw = Unpack(P.Resource);
        if (Sha256Bytes(fw) != P.Sha) throw new Exception("The patched " + P.Exe + " packed in this setup is damaged. Download the setup again. Nothing was changed.");
        byte[] dllBytes = Unpack(DllResource);
        if (Sha256Bytes(dllBytes) != DllSha) throw new Exception("The nvngx_latewarp.dll packed in this setup is damaged. Download the setup again. Nothing was changed.");

        // ---- 1. the patched exe
        Step("Patched " + P.Exe);
        if (!current)
        {
            if (!patched)
            {
                File.Copy(exe, stockCopy, true);
                Good("Your original was saved as " + P.Stock + ".");
            }
            else if (!File.Exists(stockCopy))
            {
                Warn("No " + P.Stock + " to keep: the original was already replaced before this run.");
            }
            WriteFile(exe, fw);
            Good(P.Exe + " is now the patched build (" + GetBuildId(exe) + ").");
        }
        else
        {
            Good("Nothing to replace.");
        }

        // ---- 2. nvngx_latewarp.dll
        Step("nvngx_latewarp.dll (NVIDIA Reflex 2)");
        // The launcher uses dlss\ beside the exe when DLSS is there, else <game folder>\bin\dlss.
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
        Step("settings.ini");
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
        // Frame Warp as the game will find it: on only if a settings.ini says so.
        bool warpOn = false;
        foreach (string file in settingsFiles)
        {
            try
            {
                if (GetPictureValue(file, "frame_warp") == "on") warpOn = true;
            }
            catch (Exception error)
            {
                Warn("Could not read " + file + " (GetPictureValue): " + error.Message);
            }
        }
        if (frameWarp == "" && !warpOn && settingsFiles.Count > 0 && !noPause && !Console.IsInputRedirected)
        {
            Say("");
            Colored(ConsoleColor.Yellow, "Reflex 2 Frame Warp is OFF. Turn it on now?");
            Say("  Y + Enter  = turn it on");
            Say("  Enter      = leave it off (you can turn it on later in the game: F10, Picture)");
            Console.Write("> ");
            string answer = Console.ReadLine();
            if (answer != null && answer.Trim().Equals("y", StringComparison.OrdinalIgnoreCase)) frameWarp = "on";
        }
        // truekeys: asked for only where Frame Warp is or is being turned on, and not set already.
        bool trueKeysOn = false;
        foreach (string file in settingsFiles)
        {
            try
            {
                if (GetPictureValue(file, "frame_warp_truekeys") == "on") trueKeysOn = true;
            }
            catch (Exception error)
            {
                Warn("Could not read " + file + " (GetPictureValue): " + error.Message);
            }
        }
        bool warpWillBeOn = frameWarp == "on" || (frameWarp == "" && warpOn);
        if (trueKeys == "" && !trueKeysOn && warpWillBeOn && settingsFiles.Count > 0 && !noPause && !Console.IsInputRedirected)
        {
            Say("");
            Colored(ConsoleColor.Yellow, "Do you use the truekeys keyboard and mouse mod (github.com/FiveNine/truekeys)?");
            Say("  Y + Enter  = yes: Frame Warp follows the mouse that truekeys reads");
            Say("  Enter      = no (most people)");
            Console.Write("> ");
            string answer = Console.ReadLine();
            if (answer != null && answer.Trim().Equals("y", StringComparison.OrdinalIgnoreCase)) trueKeys = "on";
        }
        bool settingsDone = false;
        bool nothingWanted = frameWarp == "" && trueKeys == "" && ahead == "" && reach == "";
        if (nothingWanted) Good("Nothing to change.");
        foreach (string file in settingsFiles)
        {
            if (nothingWanted) break;
            try
            {
                List<string[]> wanted = new List<string[]>();
                if (frameWarp != "") wanted.Add(new string[] { "frame_warp", frameWarp });
                if (trueKeys != "") wanted.Add(new string[] { "frame_warp_truekeys", trueKeys });
                if (ahead != "") wanted.Add(new string[] { "frame_warp_ahead", ahead });
                if (reach != "") wanted.Add(new string[] { "frame_warp_reach", reach });
                foreach (string[] pair in wanted)
                {
                    if (SetPictureValue(file, pair[0], pair[1])) Good(pair[0] + " = " + pair[1] + " set in " + file);
                    else Good(pair[0] + " = " + pair[1] + " already in " + file);
                }
                settingsDone = true;
            }
            catch (Exception error)
            {
                Warn("Could not change " + file + " (SetPictureValue): " + error.Message);
            }
        }
        if (!settingsDone && !nothingWanted)
        {
            Warn("No settings.ini was changed. Start the game once from the launcher, close it, and run this again,");
            Warn("or change the settings in the game: F10, Picture.");
        }
        if (settingsDone && frameWarp != "") warpOn = frameWarp == "on";

        // ---- 4. variables of older setups
        Step("Environment variables of older setups (no longer needed)");
        RemoveOldEnvVars();

        Say("");
        Colored(ConsoleColor.Green, "Done.");
        Say("Play as usual: open the " + P.Name + " launcher and press Play. Frame generation can stay on.");
        Say("");
        if (warpOn)
        {
            Colored(ConsoleColor.Yellow, "Reflex 2 Frame Warp is ON in your settings.");
            Say("In the game press F10 and turn the camera: the overlay should say \"NVIDIA Reflex 2 (NGX)\".");
            Say("To turn it off: F10, Picture page, \"Reflex 2 Frame Warp (Experimental)\", off. Or run this with --frame-warp off.");
        }
        else
        {
            Colored(ConsoleColor.Yellow, "Reflex 2 Frame Warp is OFF. To turn it ON:");
            Say("   1. Start the game and press F10.");
            Say("   2. On the Picture page go down to \"Reflex 2 Frame Warp (Experimental)\".");
            Say("   3. Set it to on (Enter, or A on a controller). It is saved and needs no restart.");
            Say("   Then turn the camera: the F10 overlay should say \"NVIDIA Reflex 2 (NGX)\".");
            Say("   Or, with the game closed, run this setup again and answer Y.");
        }
        Say("\"Frame Warp draw ahead\" and \"Frame Warp reach\" are on the same page.");
        Say("If you use the truekeys keyboard and mouse mod, also set \"Frame Warp with truekeys (Experimental)\" to on there.");
        Say("");
        Say("After you update " + P.Name + " in the launcher, " + P.Exe + " is the original again: run this once more (the fix is for " + P.Version + ").");
        Say("To undo everything, run this again and type U, or run it with --uninstall.");
        return 0;
    }

    static void Uninstall(string exe, string stockCopy)
    {
        Step("Putting the original " + P.Exe + " back");
        if (File.Exists(stockCopy))
        {
            File.Copy(stockCopy, exe, true);
            File.Delete(stockCopy);
            Good(P.Exe + " is the original again (build " + GetBuildId(exe) + ").");
        }
        else
        {
            Warn("No " + P.Stock + " here, so " + P.Exe + " was left as it is. Reinstall or repair " + P.Name + " from its launcher to get the original.");
        }
        Step("Removing the Frame Warp environment variables of older setups");
        RemoveOldEnvVars();
        Say("");
        Say("Done. nvngx_latewarp.dll and the frame_warp lines in settings.ini were left in place; they do nothing harmful.");
        Say("With frame generation on, the original " + P.Name + " now skips Frame Warp again.");
    }

    // ------------------------------------------------------------------ finding the install

    // Accepts a folder, or a path to the exe or its launcher. Returns the folder holding the exe, or "".
    static string ResolveFolder(string given, string exeName)
    {
        if (given == null) return "";
        string clean = given.Trim().Trim('"').Trim('\'');
        if (clean == "") return "";
        try
        {
            if (File.Exists(clean)) clean = Path.GetDirectoryName(Path.GetFullPath(clean));
            if (!Directory.Exists(clean)) return "";
            string full = Path.GetFullPath(clean);
            return File.Exists(Path.Combine(full, exeName)) ? full : "";
        }
        catch (Exception error)
        {
            Warn("Could not look at '" + clean + "' (ResolveFolder): " + error.Message);
            return "";
        }
    }

    // Finds the folder and sets P to the product it holds: the one asked for, else whichever is found.
    static string FindInstall(string given, Product asked)
    {
        Product[] products = asked != null ? new Product[] { asked } : new Product[] { Vodka, Whiskey };
        List<string> exeNames = new List<string>();
        foreach (Product product in products) exeNames.Add(product.Exe);
        string names = string.Join(" or ", exeNames.ToArray());
        string dir;
        if (given != "")
        {
            foreach (Product product in products)
            {
                dir = ResolveFolder(given, product.Exe);
                if (dir != "") { P = product; return dir; }
            }
            throw new Exception("No " + names + " in '" + given + "'. Give the folder that holds the launcher and the exe.");
        }
        foreach (string place in new string[] { AppDomain.CurrentDomain.BaseDirectory, Environment.CurrentDirectory })
        {
            foreach (Product product in products)
            {
                dir = ResolveFolder(place, product.Exe);
                if (dir != "") { P = product; return dir; }
            }
        }
        foreach (Product product in products)
        {
            dir = ResolveFolder(ConfigPath(ReadLauncherPaths(Path.Combine(BaseOf(product), "launcher-config.json")), "larpExe"), product.Exe);
            if (dir != "") { P = product; return dir; }
        }
        foreach (Product product in products)
        {
            foreach (string name in product.Processes)
            {
                foreach (Process process in Process.GetProcessesByName(name))
                {
                    dir = ResolveFolder(ProcessPath(process), product.Exe);
                    if (dir != "") { P = product; return dir; }
                }
            }
        }

        P = products[0];
        if (products.Length > 1)
        {
            Say("   Could not find a VODKA or Whiskey folder by itself. Which one do you play?");
            Say("     1 = VODKA      2 = Whiskey");
            Console.Write("   Type 1 or 2, then Enter > ");
            string which = Console.ReadLine();
            which = which == null ? "" : which.Trim();
            if (which == "2") P = Whiskey;
            else if (which != "1") throw new Exception("That was neither 1 nor 2. Run this again. Nothing was changed.");
        }
        Say("   A window opens: pick the folder that holds " + P.Launcher + ".");
        using (FolderBrowserDialog dialog = new FolderBrowserDialog())
        {
            dialog.Description = "Pick your " + P.Name + " folder (the one with " + P.Launcher + " and " + P.Exe + ")";
            dialog.ShowNewFolderButton = false;
            if (dialog.ShowDialog() != DialogResult.OK) throw new Exception("No folder was picked. Nothing was changed.");
            dir = ResolveFolder(dialog.SelectedPath, P.Exe);
            if (dir == "") throw new Exception("No " + P.Exe + " in '" + dialog.SelectedPath + "'. Run this again and pick the folder with " + P.Launcher + ". Nothing was changed.");
            return dir;
        }
    }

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
        foreach (string name in P.Processes)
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
            throw new Exception("Close the game and the " + P.Name + " launcher first (" + string.Join(", ", busy.ToArray()) + " is running), then run this again.");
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
        Match found = Regex.Match(text, Regex.Escape(P.Marker) + ":([^;]{1,80});");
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

    // The value of name under [picture], lower case; "" when it is not set there.
    static string GetPictureValue(string file, string name)
    {
        bool inside = false;
        foreach (string line in Regex.Split(File.ReadAllText(file), "\r?\n"))
        {
            if (Regex.IsMatch(line, @"^\s*\[picture\]\s*$", RegexOptions.IgnoreCase)) { inside = true; continue; }
            if (Regex.IsMatch(line, @"^\s*\[")) { inside = false; continue; }
            if (!inside) continue;
            Match found = Regex.Match(line, @"^\s*" + Regex.Escape(name) + @"\s*=\s*([^;]*)", RegexOptions.IgnoreCase);
            if (found.Success) return found.Groups[1].Value.Trim().ToLowerInvariant();
        }
        return "";
    }

    // Sets name = value under [picture]. Returns true when the file was changed, false when it was so already.
    static bool SetPictureValue(string file, string name, string value)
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
            lines.Add(name + " = " + value);
            lines.Add("");
        }
        else
        {
            int at = -1;
            for (int i = start + 1; i < end; i++)
            {
                if (Regex.IsMatch(lines[i], @"^\s*" + Regex.Escape(name) + @"\s*=", RegexOptions.IgnoreCase)) { at = i; break; }
            }
            if (at >= 0)
            {
                if (Regex.IsMatch(lines[at], @"^\s*" + Regex.Escape(name) + @"\s*=\s*" + Regex.Escape(value) + @"\s*(;.*)?$", RegexOptions.IgnoreCase)) return false;
                lines[at] = name + " = " + value;
            }
            else
            {
                int insert = end;
                while (insert > start + 1 && lines[insert - 1].Trim() == "") insert--;
                lines.Insert(insert, name + " = " + value);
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
