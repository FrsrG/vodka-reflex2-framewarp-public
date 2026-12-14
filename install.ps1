<#
  Patched build 12 for VODKA v0.7.1, or build 11 for Whiskey v0.1.1 (Reflex 2 Frame Warp, smearing fix, frame generation up
  to 6x), set up so the normal launcher uses it.

  REFLEX 2 FRAME WARP IS OFF AFTER THE INSTALL. To turn it on, either:
    - in the game: press F10, on the Picture page set "Reflex 2 Frame Warp (Experimental)" to on, or
    - run this with -FrameWarp on.

  Run it in PowerShell:
      irm https://raw.githubusercontent.com/tomk134/vodka-reflex2-framewarp-public/main/install.ps1 | iex

  With options (a folder, or to undo):
      & ([scriptblock]::Create((irm https://raw.githubusercontent.com/tomk134/vodka-reflex2-framewarp-public/main/install.ps1))) -Path 'D:\Games\vodka-win64'
      & ([scriptblock]::Create((irm https://raw.githubusercontent.com/tomk134/vodka-reflex2-framewarp-public/main/install.ps1))) -Uninstall
      -Steam               get nvngx_latewarp.dll from Steam (DepotDownloader, QR sign-in) instead of the bundled copy
      -SteamUser <name>    same, signing in with your Steam name instead of the QR code (DepotDownloader asks the password)
      -Target vodka|whiskey   which one to set up. Left out, you are asked first (with -Path, the folder says)
      -FrameWarp on|off    turn Reflex 2 Frame Warp on or off in settings.ini. Left out, the setting is not
                           touched: off on a new install, and as you had it if you set it before.
      -TrueKeys on|off     for players who use the truekeys keyboard and mouse mod (github.com/FiveNine/truekeys):
                           on makes Frame Warp follow the mouse that truekeys reads. Off unless set.
      -Ahead <value>       draw ahead, written to settings.ini (off, 0.4, 0.7, 1.0, 1.5 or 2.0; 0.7 unless set)
      -Reach <value>       the most the warp turns a frame in degrees (1.0, 1.5, 1.9, 2.5, 3.0 or 4.0; 1.9 unless set)
                           All of these can also be changed in the game: F10, Picture.
      -Experimental        no longer needed (build 11 is the release); accepted and ignored.
      -Preset tomk134      Whiskey only: the author's whole setup. It installs Whiskey build 12 (build 11 plus the
                           fix for coloured outlines at water) and gets the Ray Reconstruction DLL from NVIDIA
                           when it is missing. Besides the patched exe it writes these to
                           settings.ini: DLSS at native resolution (no upscaling) with Ray Reconstruction, DLSS
                           frame generation 6x, Reflex boost, Frame Warp on, motion blur off; and it puts play.cmd
                           and launch.ps1 in the Whiskey folder, which start the game the same way (60 fps game
                           rate, borderless at the screen's resolution, weather fix, DLSS preset M, and the
                           Ultimate Edition and Vice City Pack add-ons marked as owned, as the launcher's two
                           switches do; delete that line in launch.ps1 if you do not own them).
                           whiskey-tomk134.ps1 in this repo runs exactly this.

  What it changes, all in your existing VODKA or Whiskey folder and your own Windows user:
    1. vodka.exe / whiskey.exe  -> the patched build (your original is kept as vodka-stock.exe / whiskey-stock.exe)
    2. dlss\nvngx_latewarp.dll  (only if it is not there already; from this repo's bundled copy, or from Steam)
    3. settings.ini       -> only with -FrameWarp, -Ahead or -Reach: those lines under [picture] (a copy is kept
                             as settings.ini.before-fw)
  Since build 5 the fix needs no environment variables: warp with frame generation and both smearing fixes
  are built into the patched vodka.exe. The three LARP_FRAME_WARP_* user variables an older run of this
  setup made are removed.
#>
param(
    [string]$Path = '',
    [switch]$Uninstall,
    [switch]$Steam,
    [string]$SteamUser = '',
    [switch]$Experimental,
    [string]$FrameWarp = '',
    [string]$TrueKeys = '',
    [string]$Target = 'auto',
    [string]$Ahead = '',
    [string]$Reach = '',
    [string]$Preset = ''
)

function Invoke-VodkaFwSetup {
    param(
        [string]$Path = '',
        [switch]$Uninstall,
        [switch]$Steam,
        [string]$SteamUser = '',
        [switch]$Experimental,
        [string]$FrameWarp = '',
        [string]$TrueKeys = '',
        [string]$Target = 'auto',
        [string]$Ahead = '',
        [string]$Reach = '',
        [string]$Preset = ''
    )

    $ErrorActionPreference = 'Stop'
    $ProgressPreference = 'SilentlyContinue'
    [Net.ServicePointManager]::SecurityProtocol = [Net.ServicePointManager]::SecurityProtocol -bor [Net.SecurityProtocolType]::Tls12

    # What is set up: VODKA or Whiskey (a fork built on VODKA v0.7.0). Each has its own exe, launcher and
    # launcher settings folder; the patched builds come from the same source changes.
    $Products = @{
        vodka = @{
            Name = 'VODKA'; Version = 'v0.7.1'; Exe = 'vodka.exe'; Launcher = 'vodka-launcher.exe'; Stock = 'vodka-stock.exe'
            Marker = 'VODKA-BUILD-ID'; StockStart = '0585b40'; Patched = '-fw-'; PatchedNow = '-fw-v0\.7\.1-'; Base = 'app.skuza.vodka'
            Processes = @('vodka', 'vodka-launcher', 'vodka-fw'); File = 'vodka-fw.exe'
            # Build 12: build 11 on VODKA v0.7.1.
            Url = 'https://github.com/tomk134/vodka-fw/releases/download/v0.7.1-fw12/vodka-fw.exe'
            Sha = 'C228FAD9AF9F25F5C0A0614427EF28702004EDCDB273B3B9A6E0BB0C2FFC57E4'
        }
        whiskey = @{
            Name = 'Whiskey'; Version = 'v0.1.1'; Exe = 'whiskey.exe'; Launcher = 'whiskey-launcher.exe'; Stock = 'whiskey-stock.exe'
            Marker = 'WHISKEY-BUILD-ID'; StockStart = 'a0ffb059b5ea'; Patched = '^whiskey-0\.1\.1-fw'; PatchedNow = '^whiskey-0\.1\.1-fw'; Base = 'app.whiskey.launcher'
            Processes = @('whiskey', 'whiskey-launcher'); File = 'whiskey-fw.exe'
            # Build 11.
            Url = 'https://github.com/tomk134/vodka-fw/releases/download/v0.7.0-fw11/whiskey-fw.exe'
            Sha = 'FCE74DB2B0658E3FC1393427359AC6D2ED8644AA9F03A9DCBF118ACA17D60089'
        }
    }
    $Target = $Target.Trim().ToLowerInvariant()
    if ($Target -eq 'whisky') { $Target = 'whiskey' }
    if (@('auto', 'vodka', 'whiskey') -notcontains $Target) { throw "-Target is 'vodka' or 'whiskey' (or left out to find it), not '$Target'." }
    $AheadValues = @('off', '0.4', '0.7', '1.0', '1.5', '2.0')
    $ReachValues = @('1.0', '1.5', '1.9', '2.5', '3.0', '4.0')
    $FrameWarp = $FrameWarp.Trim().ToLowerInvariant()
    if (@('', 'on', 'off') -notcontains $FrameWarp) { throw "-FrameWarp is 'on' or 'off', not '$FrameWarp'." }
    $TrueKeys = $TrueKeys.Trim().ToLowerInvariant()
    if (@('', 'on', 'off') -notcontains $TrueKeys) { throw "-TrueKeys is 'on' or 'off', not '$TrueKeys'." }
    $Preset = $Preset.Trim().ToLowerInvariant()
    if (@('', 'tomk134') -notcontains $Preset) { throw "-Preset is 'tomk134', not '$Preset'." }
    if ($Preset -ne '') {
        if ($Target -eq 'auto') { $Target = 'whiskey' }
        if ($Target -ne 'whiskey') { throw '-Preset tomk134 is for Whiskey only.' }
        if ($FrameWarp -eq '') { $FrameWarp = 'on' }
    }
    # [picture] lines of the preset: DLSS at native resolution (no upscaling) with Ray Reconstruction.
    $PresetPicture = @(
        @('upscaler', 'dlss'), @('upscaler_mode', 'native'), @('ray_reconstruction', 'on'),
        @('frame_generation', '6x'), @('frame_generator', 'dlss'), @('reflex', 'boost'),
        @('motion_blur', 'off'), @('aim_vignette', 'off'), @('first_person', 'off')
    )
    $Ahead = $Ahead.Trim().ToLowerInvariant()
    $Reach = $Reach.Trim()
    if ($Ahead -eq '0') { $Ahead = 'off' }
    if ($Ahead -ne '' -and $AheadValues -notcontains $Ahead) { throw "-Ahead is one of $($AheadValues -join ', '), not '$Ahead'." }
    if ($Reach -ne '' -and $ReachValues -notcontains $Reach) { throw "-Reach is one of $($ReachValues -join ', '), not '$Reach'." }
    $DatUrl = 'https://raw.githubusercontent.com/tomk134/vodka-reflex2-framewarp-public/main/dlls/nvngx_latewarp.dat'
    $DatKey = 'vodkaframewarp'
    $DllSha = '4CD075C1602458F731480DB39C8C84965FB15C36E77C5ECC3304A6C199A893D2'
    $DepotUrl = 'https://github.com/SteamRE/DepotDownloader/releases/latest/download/DepotDownloader-windows-x64.zip'
    $FinalsApp = '2073850'      # THE FINALS on Steam, which ships nvngx_latewarp.dll
    $TitleId = '7952987A'
    # Set by this setup up to build 4. Build 5 has them built in, so they are only removed now.
    $OldEnvVars = @('LARP_FRAME_WARP_WITH_FG', 'LARP_FRAME_WARP_ORBIT', 'LARP_FRAME_WARP_PITCH')

    function Remove-OldEnvVars {
        $removed = 0
        foreach ($name in $OldEnvVars) {
            if ($null -ne [Environment]::GetEnvironmentVariable($name, 'User')) {
                [Environment]::SetEnvironmentVariable($name, $null, 'User')
                Good "$name removed"
                $removed++
            }
        }
        if ($removed -eq 0) { Good 'None were set.' }
    }

    function Say([string]$text)  { Write-Host $text }
    function Step([string]$text) { Write-Host ''; Write-Host "== $text" -ForegroundColor Cyan }
    function Good([string]$text) { Write-Host "   $text" -ForegroundColor Green }
    function Warn([string]$text) { Write-Host "   $text" -ForegroundColor Yellow }

    function Get-Sha([string]$file) {
        return (Get-FileHash -LiteralPath $file -Algorithm SHA256).Hash.ToUpperInvariant()
    }

    function Get-BuildId([string]$file, [string]$marker) {
        $bytes = [IO.File]::ReadAllBytes($file)
        $text = [Text.Encoding]::GetEncoding(28591).GetString($bytes)
        $found = [regex]::Match($text, [regex]::Escape($marker) + ':([^;]{1,80});')
        if ($found.Success) { return $found.Groups[1].Value }
        return ''
    }

    function Test-NvidiaSigned([string]$file) {
        try {
            $sig = Get-AuthenticodeSignature -LiteralPath $file
            return ($sig.Status -eq 'Valid' -and $sig.SignerCertificate -and $sig.SignerCertificate.Subject -match 'NVIDIA')
        } catch {
            Warn "Could not check the signature of $file (Test-NvidiaSigned): $($_.Exception.Message)"
            return $false
        }
    }

    function Read-LauncherConfig([string]$file) {
        if (-not (Test-Path -LiteralPath $file -PathType Leaf)) { return $null }
        try {
            return ([IO.File]::ReadAllText($file).TrimStart([char]0xFEFF) | ConvertFrom-Json)
        } catch {
            Warn "Could not read $file (Read-LauncherConfig): $($_.Exception.Message)"
            return $null
        }
    }

    function Get-ConfigPath($config, [string]$name) {
        if ($null -eq $config -or $null -eq $config.paths) { return '' }
        $value = $config.paths.$name
        if ($null -eq $value) { return '' }
        return [string]$value
    }

    function Resolve-Folder([string]$given, [string]$exeName) {
        # Accepts a folder, or a path to the exe or its launcher. Returns the folder holding the exe, or ''.
        $clean = $given.Trim().Trim('"').Trim("'")
        if ($clean -eq '') { return '' }
        if (Test-Path -LiteralPath $clean -PathType Leaf) { $clean = Split-Path -Parent $clean }
        if (-not (Test-Path -LiteralPath $clean -PathType Container)) { return '' }
        $full = (Resolve-Path -LiteralPath $clean).ProviderPath
        if (Test-Path -LiteralPath (Join-Path $full $exeName) -PathType Leaf) { return $full }
        return ''
    }

    function Find-Install {
        # Returns the product's key and its folder: the one asked for with -Target, else whichever is found.
        $keys = @('vodka', 'whiskey')
        if ($Target -ne 'auto') { $keys = @($Target) }
        $exeNames = ($keys | ForEach-Object { $Products[$_].Exe }) -join ' or '
        if ($Path -ne '') {
            foreach ($key in $keys) {
                $dir = Resolve-Folder $Path $Products[$key].Exe
                if ($dir -ne '') { return @{ Key = $key; Dir = $dir } }
            }
            throw "No $exeNames in '$Path'. Give the folder that holds the launcher and the exe."
        }
        foreach ($key in $keys) {
            $dir = Resolve-Folder (Get-Location).ProviderPath $Products[$key].Exe
            if ($dir -ne '') { return @{ Key = $key; Dir = $dir } }
        }
        foreach ($key in $keys) {
            $base = Join-Path $env:APPDATA $Products[$key].Base
            $saved = Get-ConfigPath (Read-LauncherConfig (Join-Path $base 'launcher-config.json')) 'larpExe'
            if ($saved -ne '') {
                $dir = Resolve-Folder $saved $Products[$key].Exe
                if ($dir -ne '') { return @{ Key = $key; Dir = $dir } }
            }
        }
        foreach ($key in $keys) {
            foreach ($proc in @(Get-Process -Name $Products[$key].Processes -ErrorAction SilentlyContinue)) {
                if ($proc.Path) {
                    $dir = Resolve-Folder $proc.Path $Products[$key].Exe
                    if ($dir -ne '') { return @{ Key = $key; Dir = $dir } }
                }
            }
        }
        Say ''
        $key = $keys[0]
        if ($keys.Count -gt 1) {
            Say 'Could not find a VODKA or Whiskey folder by itself. Which one do you play?'
            Say '  1 = VODKA      2 = Whiskey'
            [string]$which = Read-Host 'Type 1 or 2, then Enter'
            if ($which.Trim() -eq '2') { $key = 'whiskey' } elseif ($which.Trim() -ne '1') { throw "That was neither 1 nor 2. Run this again." }
        } else {
            Say "Could not find your $($Products[$key].Name) folder by itself."
        }
        $product = $Products[$key]
        Say "Type or paste the folder that holds $($product.Launcher) (you can drag the folder into this window), then Enter."
        [string]$answer = Read-Host "$($product.Name) folder"
        $dir = Resolve-Folder $answer $product.Exe
        if ($dir -eq '') { throw "No $($product.Exe) in '$answer'. Run this again with the right folder." }
        return @{ Key = $key; Dir = $dir }
    }

    function Test-InFolder([string]$file, [string]$folder) {
        $root = $folder.TrimEnd('\') + '\'
        return $file.StartsWith($root, [StringComparison]::OrdinalIgnoreCase)
    }

    function Assert-NotRunning([string]$folder) {
        $busy = @()
        foreach ($proc in @(Get-Process -Name $P.Processes -ErrorAction SilentlyContinue)) {
            # A process whose path cannot be read (run as administrator) is counted as running from here.
            if (-not $proc.Path -or (Test-InFolder $proc.Path $folder)) { $busy += "$($proc.ProcessName).exe" }
        }
        if ($busy.Count -gt 0) {
            throw "Close the game and the $($P.Name) launcher first ($(($busy | Select-Object -Unique) -join ', ') is running), then run this again."
        }
    }

    function Get-PictureValue([string]$file, [string]$name) {
        # The value of name under [picture], lower case; '' when it is not set there.
        $in = $false
        foreach ($line in ([IO.File]::ReadAllText($file) -split "`r?`n")) {
            if ($line -match '^\s*\[picture\]\s*$') { $in = $true; continue }
            if ($line -match '^\s*\[') { $in = $false; continue }
            if ($in -and $line -match ('^\s*' + [regex]::Escape($name) + '\s*=\s*([^;]*)')) { return $Matches[1].Trim().ToLowerInvariant() }
        }
        return ''
    }

    function Set-PictureValue([string]$file, [string]$name, [string]$value, [string]$section = 'picture') {
        # Sets name = value under [picture] (or the section given). Returns $true when the file was changed,
        # $false when it was so already.
        $header = '^\s*\[' + [regex]::Escape($section) + '\]\s*$'
        $text = [IO.File]::ReadAllText($file)
        $newline = "`r`n"
        if ($text -notmatch "`r`n") { $newline = "`n" }
        $lines = New-Object 'System.Collections.Generic.List[string]'
        $lines.AddRange([string[]]($text -split "`r?`n"))

        $start = -1
        $end = $lines.Count
        for ($i = 0; $i -lt $lines.Count; $i++) {
            if ($start -lt 0) {
                if ($lines[$i] -match $header) { $start = $i }
            } elseif ($lines[$i] -match '^\s*\[') {
                $end = $i
                break
            }
        }

        if ($start -lt 0) {
            while ($lines.Count -gt 0 -and $lines[$lines.Count - 1].Trim() -eq '') { $lines.RemoveAt($lines.Count - 1) }
            if ($lines.Count -gt 0) { $lines.Add('') }
            $lines.Add("[$section]")
            $lines.Add("$name = $value")
            $lines.Add('')
        } else {
            $at = -1
            for ($i = $start + 1; $i -lt $end; $i++) {
                if ($lines[$i] -match ('^\s*' + [regex]::Escape($name) + '\s*=')) { $at = $i; break }
            }
            if ($at -ge 0) {
                if ($lines[$at] -match ('^\s*' + [regex]::Escape($name) + '\s*=\s*' + [regex]::Escape($value) + '\s*(;.*)?$')) { return $false }
                $lines[$at] = "$name = $value"
            } else {
                $insert = $end
                while ($insert -gt $start + 1 -and $lines[$insert - 1].Trim() -eq '') { $insert-- }
                $lines.Insert($insert, "$name = $value")
            }
        }

        $backup = "$file.before-fw"
        if (-not (Test-Path -LiteralPath $backup)) { Copy-Item -LiteralPath $file -Destination $backup }
        [IO.File]::WriteAllText($file, ($lines -join $newline), (New-Object Text.UTF8Encoding($false)))
        return $true
    }

    function Get-BundledLatewarp([string]$workDir, [string]$out) {
        # The copy bundled in this repo, checked against the known SHA-256.
        $dat = Join-Path $workDir 'nvngx_latewarp.dat'
        Say '   Downloading the bundled copy (under 1 MB)...'
        Invoke-WebRequest -Uri $DatUrl -OutFile $dat -UseBasicParsing
        $bytes = [IO.File]::ReadAllBytes($dat)
        $key = [Text.Encoding]::ASCII.GetBytes($DatKey)
        for ($i = 0; $i -lt $bytes.Length; $i++) { $bytes[$i] = $bytes[$i] -bxor $key[$i % $key.Length] }
        [IO.File]::WriteAllBytes($out, $bytes)
        $got = Get-Sha $out
        if ($got -ne $DllSha) { throw "the bundled copy is not the expected file (SHA-256 $got, expected $DllSha)" }
    }

    function Get-SteamLatewarp([string]$workDir, [string]$out) {
        # Pulls only nvngx_latewarp.dll out of THE FINALS with DepotDownloader. The Steam sign-in happens in
        # DepotDownloader's own window; this script never sees a password.
        if ($SteamUser -ne '' -and $SteamUser -notmatch '^[A-Za-z0-9_.@-]+$') {
            throw "the Steam name '$SteamUser' has characters this script does not pass on; use the QR sign-in instead"
        }
        $tool = $null
        $installed = Get-Command 'DepotDownloader' -CommandType Application -ErrorAction SilentlyContinue | Select-Object -First 1
        if ($installed) {
            $tool = $installed.Source
        } else {
            Say '   Downloading DepotDownloader (about 33 MB, from github.com/SteamRE; deleted again afterwards)...'
            $zip = Join-Path $workDir 'DepotDownloader.zip'
            Invoke-WebRequest -Uri $DepotUrl -OutFile $zip -UseBasicParsing
            $toolDir = Join-Path $workDir 'DepotDownloader'
            Expand-Archive -LiteralPath $zip -DestinationPath $toolDir -Force
            $tool = Join-Path $toolDir 'DepotDownloader.exe'
            if (-not (Test-Path -LiteralPath $tool -PathType Leaf)) { throw 'DepotDownloader.exe was not in the downloaded archive' }
        }
        $list = Join-Path $workDir 'latewarp-file.txt'
        [IO.File]::WriteAllText($list, 'regex:(?i)(^|/)nvngx_latewarp\.dll$' + "`r`n", [Text.Encoding]::ASCII)
        $dest = Join-Path $workDir 'finals'
        $login = '-qr'
        $how = 'Scan the QR code with the Steam app on your phone and approve the sign-in.'
        if ($SteamUser -ne '') {
            $login = "-username $SteamUser"
            $how = 'Type your Steam password and Steam Guard code when DepotDownloader asks.'
        }
        $runner = Join-Path $workDir 'steam-download.cmd'
        $lines = @(
            '@echo off',
            'chcp 65001 >nul',
            'color F0',
            'title DepotDownloader: nvngx_latewarp.dll from THE FINALS (you asked for this with -Steam)',
            'echo.',
            'echo  You ran the setup with -Steam, so this is DepotDownloader (open source, github.com/SteamRE/DepotDownloader)',
            'echo  taking nvngx_latewarp.dll from THE FINALS on Steam. Only that one file is downloaded.',
            'echo  The sign-in below is between DepotDownloader and Steam. The setup script never sees it.',
            'echo  Do not want to sign in? Close this window: the setup then uses the bundled copy instead.',
            'echo.',
            "echo  $how",
            'echo  THE FINALS has to be in your Steam library (it is free: add it on its store page).',
            'echo.',
            "`"$tool`" -app $FinalsApp $login -filelist `"$list`" -dir `"$dest`"",
            'if errorlevel 1 (echo. & echo  DepotDownloader reported a problem. Read the lines above, then press a key. & pause >nul)'
        )
        [IO.File]::WriteAllText($runner, ($lines -join "`r`n") + "`r`n", (New-Object Text.UTF8Encoding($false)))
        Say '   A white DepotDownloader window opens for the Steam sign-in (you asked for it with -Steam). This one waits until it closes.'
        Start-Process -FilePath $env:ComSpec -ArgumentList "/c `"`"$runner`"`"" -Wait
        $found = $null
        if (Test-Path -LiteralPath $dest -PathType Container) {
            $found = Get-ChildItem -LiteralPath $dest -Recurse -File -Filter 'nvngx_latewarp.dll' | Select-Object -First 1
        }
        if ($null -eq $found) {
            throw 'Steam did not give the file. THE FINALS (free) has to be in your Steam library and the sign-in has to be approved'
        }
        Copy-Item -LiteralPath $found.FullName -Destination $out -Force
    }

    # ---------------------------------------------------------------- find the install

    Say ''
    Say 'Patched build 12 for VODKA v0.7.1, build 11 for Whiskey v0.1.1: Reflex 2 Frame Warp (off until you turn it on), smearing fix, 6x frame generation'

    Step 'Finding your VODKA or Whiskey folder'
    # Which one: asked for first, unless -Target or -Path already says.
    if ($Target -eq 'auto' -and $Path -eq '' -and [Environment]::UserInteractive -and -not [Console]::IsInputRedirected) {
        Say ''
        Write-Host 'Which one do you play?' -ForegroundColor Yellow
        Say '  1 = VODKA      2 = Whiskey'
        [string]$which = Read-Host 'Type 1 or 2, then Enter'
        if ($which.Trim() -eq '1') { $Target = 'vodka' } elseif ($which.Trim() -eq '2') { $Target = 'whiskey' } else { throw 'That was neither 1 nor 2. Run this again. Nothing was changed.' }
    }
    $install = Find-Install
    $P = $Products[$install.Key]
    $dir = $install.Dir
    $exe = Join-Path $dir $P.Exe
    $stockCopy = Join-Path $dir $P.Stock
    $LauncherBase = Join-Path $env:APPDATA $P.Base
    Good "$($P.Name): $dir"
    if (-not (Test-Path -LiteralPath (Join-Path $dir $P.Launcher) -PathType Leaf)) {
        Warn "$($P.Launcher) is not in this folder. The fix is installed anyway, but check this is the folder you play from."
    }
    Assert-NotRunning $dir

    $FwUrl = $P.Url
    $FwSha = $P.Sha
    if ($Preset -ne '') {
        # The preset takes Whiskey build 12: build 11 plus the fix for the coloured outlines at water.
        $FwUrl = 'https://github.com/tomk134/vodka-reflex2-framewarp-public/releases/download/whiskey-0.1.1-fw12/whiskey-fw.exe'
        $FwSha = 'A3CB04CAB1F449D0B0A51B78A8866112C44035F20ED1D7A4F50F9A8D8E678C67'
    }

    # A portable launcher keeps its settings beside itself, otherwise in %APPDATA%\<the launcher's own folder>.
    $config = Read-LauncherConfig (Join-Path $dir 'launcher-config.json')
    if ($null -eq $config) { $config = Read-LauncherConfig (Join-Path $LauncherBase 'launcher-config.json') }
    $savedExe = Get-ConfigPath $config 'larpExe'
    if ($savedExe -ne '' -and (Test-Path -LiteralPath $savedExe -PathType Leaf)) {
        $savedFull = (Resolve-Path -LiteralPath $savedExe).ProviderPath
        if ($savedFull -ne $exe) {
            Warn "Your launcher is set to start another file: $savedFull"
            Warn "This setup changes $exe. In the launcher, Settings -> Game & Paths, pick that $($P.Exe)."
        }
    }

    # ---------------------------------------------------------------- undo

    if ($Uninstall) {
        Step "Putting the original $($P.Exe) back"
        if (Test-Path -LiteralPath $stockCopy -PathType Leaf) {
            Copy-Item -LiteralPath $stockCopy -Destination $exe -Force
            Remove-Item -LiteralPath $stockCopy -Force
            Good "$($P.Exe) is the original again (build $(Get-BuildId $exe $P.Marker))."
        } else {
            Warn "No $($P.Stock) here, so $($P.Exe) was left as it is. Reinstall or repair $($P.Name) from its launcher to get the original."
        }
        Step 'Removing the Frame Warp environment variables of older setups'
        Remove-OldEnvVars
        Say ''
        Say 'Done. nvngx_latewarp.dll and the frame_warp lines in settings.ini were left in place; they do nothing harmful.'
        Say "With frame generation on, the original $($P.Name) now skips Frame Warp again."
        return
    }

    # ---------------------------------------------------------------- check before changing anything

    Step "Checking your $($P.Name) version"
    $build = Get-BuildId $exe $P.Marker
    $alreadyPatched = $false
    if ($build -eq '') {
        throw "$($P.Exe) in $dir has no build id, so it is not a $($P.Name) build this fix knows. Nothing was changed."
    }
    $isPatched = ($build -match $P.Patched)
    if (-not $isPatched -and -not $build.StartsWith($P.StockStart)) {
        throw "This fix is made for $($P.Name) $($P.Version), and yours is another version (build $build). Update $($P.Name) to $($P.Version) in the launcher and run this again. If yours is newer than $($P.Version), the fix has not been moved to it yet. Nothing was changed."
    }
    if ($isPatched -and $build -notmatch $P.PatchedNow) {
        throw "$($P.Exe) is a patched build made for an older $($P.Name) (build $build). Update $($P.Name) to $($P.Version) in the launcher first (that puts the original $($P.Exe) back) and run this again. Nothing was changed."
    }
    if ($isPatched) {
        if ((Get-Sha $exe) -eq $FwSha) {
            $alreadyPatched = $true
            Good "$($P.Exe) is already the patched build ($build)."
        } else {
            Good "$($P.Exe) is another patched build ($build); it will be replaced."
        }
    } else {
        Good "Original $($P.Name) $($P.Version) (build $build)."
    }

    $temp = Join-Path $env:TEMP ('vodka-fw-setup-' + [guid]::NewGuid().ToString('N'))
    New-Item -ItemType Directory -Path $temp | Out-Null
    try {
        # ------------------------------------------------------------ 1. the patched vodka.exe

        Step "Patched $($P.Exe)"
        if (-not $alreadyPatched) {
            $new = Join-Path $temp $P.File
            Say '   Downloading (about 30 MB)...'
            Invoke-WebRequest -Uri $FwUrl -OutFile $new -UseBasicParsing
            $got = Get-Sha $new
            if ($got -ne $FwSha) {
                throw "The downloaded $($P.File) is not the expected file (SHA-256 $got, expected $FwSha). Nothing was changed."
            }
            if (-not $isPatched) {
                Copy-Item -LiteralPath $exe -Destination $stockCopy -Force
                Good "Your original was saved as $($P.Stock)."
            } elseif (-not (Test-Path -LiteralPath $stockCopy -PathType Leaf)) {
                Warn "No $($P.Stock) to keep: the original was already replaced before this run."
            }
            Copy-Item -LiteralPath $new -Destination $exe -Force
            Good "$($P.Exe) is now the patched build ($(Get-BuildId $exe $P.Marker))."
        } else {
            Good 'Nothing to download.'
        }

        # ------------------------------------------------------------ 2. nvngx_latewarp.dll

        Step 'nvngx_latewarp.dll (NVIDIA Reflex 2)'
        # The launcher uses dlss\ beside the exe when DLSS is there, else <game folder>\bin\dlss.
        $dlssDirs = @((Join-Path $dir 'dlss'))
        $gameDir = Get-ConfigPath $config 'gameDir'
        if ($gameDir -ne '') { $dlssDirs += (Join-Path (Join-Path $gameDir 'bin') 'dlss') }
        $dlss = $null
        foreach ($candidate in $dlssDirs) {
            if (Test-Path -LiteralPath (Join-Path $candidate 'nvngx_dlss.dll') -PathType Leaf) { $dlss = $candidate; break }
        }
        if ($null -eq $dlss) {
            $dlss = $dlssDirs[0]
            Warn "nvngx_dlss.dll was not found in $dlss. Frame Warp needs DLSS: get the DLSS files in the launcher (PC Setup) if DLSS does not work."
            if (-not (Test-Path -LiteralPath $dlss -PathType Container)) { New-Item -ItemType Directory -Path $dlss | Out-Null }
        }
        $dll = Join-Path $dlss 'nvngx_latewarp.dll'
        if ((Test-Path -LiteralPath $dll -PathType Leaf) -and (Test-NvidiaSigned $dll)) {
            Good "Already there and signed by NVIDIA: $dll"
        } else {
            if (Test-Path -LiteralPath $dll -PathType Leaf) { Warn 'The one in your dlss folder is not a valid NVIDIA-signed file; replacing it.' }
            $out = Join-Path $temp 'nvngx_latewarp.dll'
            $useSteam = ($Steam -or $SteamUser -ne '')
            # Steam is used only when asked for with -Steam or -SteamUser: a sign-in window nobody asked for
            # looks like an account stealer. Without those, only the bundled copy is tried.
            $sources = @('bundled')
            if ($useSteam) { $sources = @('steam', 'bundled') }
            $from = ''
            foreach ($source in $sources) {
                try {
                    if (Test-Path -LiteralPath $out) { Remove-Item -LiteralPath $out -Force }
                    if ($source -eq 'steam') { Get-SteamLatewarp $temp $out } else { Get-BundledLatewarp $temp $out }
                    if (-not (Test-NvidiaSigned $out)) { throw 'the file does not carry a valid NVIDIA signature' }
                    $from = $source
                    break
                } catch {
                    $label = 'The bundled copy'
                    $other = 'Steam'
                    if ($source -eq 'steam') { $label = 'Steam'; $other = 'the bundled copy' }
                    Warn "$label did not work (nvngx_latewarp.dll): $($_.Exception.Message)."
                    if ($source -eq $sources[0] -and $sources.Count -gt 1) { Warn "Trying $other instead." }
                }
            }
            if ($from -eq '') {
                throw "Could not get nvngx_latewarp.dll. $($P.Exe) is already the patched build; run this again (add -Steam to take the file from Steam instead), or put the DLL in $dlss yourself (see the README)."
            }
            Copy-Item -LiteralPath $out -Destination $dll -Force
            $version = ([string](Get-Item -LiteralPath $dll).VersionInfo.FileVersion) -replace ',\s*', '.'
            Good "Installed from $from (version $version, signed by NVIDIA): $dll"
        }

        # ------------------------------------------------------------ 3. settings.ini

        Step 'settings.ini'
        $wanted = @()
        if ($FrameWarp -ne '') { $wanted += , @('frame_warp', $FrameWarp) }
        if ($TrueKeys -ne '') { $wanted += , @('frame_warp_truekeys', $TrueKeys) }
        if ($Ahead -ne '') { $wanted += , @('frame_warp_ahead', $Ahead) }
        if ($Reach -ne '') { $wanted += , @('frame_warp_reach', $Reach) }
        if ($Preset -ne '') { $wanted += $PresetPicture }
        $dataDirs = @(
            (Get-ConfigPath $config 'dataDir'),
            (Join-Path $dir 'data'),
            (Join-Path $LauncherBase 'data'),
            (Join-Path $env:LOCALAPPDATA 'larp\data')
        )
        if ($gameDir -ne '') { $dataDirs += (Join-Path $gameDir 'data') }
        $settingsFiles = @()
        foreach ($data in $dataDirs) {
            if ($data -eq '') { continue }
            $file = Join-Path (Join-Path $data $TitleId) 'settings.ini'
            if (Test-Path -LiteralPath $file -PathType Leaf) {
                $full = (Resolve-Path -LiteralPath $file).ProviderPath
                if ($settingsFiles -notcontains $full) { $settingsFiles += $full }
            }
        }
        if ($Preset -ne '' -and $settingsFiles.Count -eq 0) {
            # The game was never started here: the preset makes the settings file the game will read.
            $data = Get-ConfigPath $config 'dataDir'
            if ($data -eq '' -and $gameDir -ne '' -and (Test-Path -LiteralPath (Join-Path $gameDir 'data') -PathType Container)) { $data = Join-Path $gameDir 'data' }
            if ($data -eq '') { $data = Join-Path $LauncherBase 'data' }
            $titleData = Join-Path $data $TitleId
            if (-not (Test-Path -LiteralPath $titleData -PathType Container)) { New-Item -ItemType Directory -Path $titleData -Force | Out-Null }
            $file = Join-Path $titleData 'settings.ini'
            [IO.File]::WriteAllText($file, "[picture]`r`n", (New-Object Text.UTF8Encoding($false)))
            $settingsFiles += $file
            Good "No settings.ini yet: made $file"
        }
        $settingsDone = $false
        foreach ($file in $settingsFiles) {
            try {
                if ($Preset -ne '') {
                    if (Set-PictureValue $file 'desired_fps' '60' 'untested') { Good "desired_fps = 60 set in $file" } else { Good "desired_fps = 60 already in $file" }
                }
                foreach ($pair in $wanted) {
                    if (Set-PictureValue $file $pair[0] $pair[1]) { Good "$($pair[0]) = $($pair[1]) set in $file" } else { Good "$($pair[0]) = $($pair[1]) already in $file" }
                }
                $settingsDone = $true
            } catch {
                Warn "Could not change $file (Set-PictureValue): $($_.Exception.Message)"
            }
        }
        if ($wanted.Count -eq 0) {
            Good 'Nothing to change (no -FrameWarp, -TrueKeys, -Ahead or -Reach given).'
        } elseif (-not $settingsDone) {
            Warn 'No settings.ini was changed. Start the game once from the launcher, close it, and run this again,'
            Warn 'or change the settings in the game: F10, Picture.'
        }
        # Frame Warp as the game will find it: on only if a settings.ini says so.
        $warpOn = $false
        foreach ($file in $settingsFiles) {
            try {
                if ((Get-PictureValue $file 'frame_warp') -eq 'on') { $warpOn = $true }
            } catch {
                Warn "Could not read $file (Get-PictureValue): $($_.Exception.Message)"
            }
        }

        # ------------------------------------------------------------ 3b. the preset's start files

        if ($Preset -ne '') {
            Step 'play.cmd and launch.ps1 (the preset''s way to start the game)'
            $title = 'game_scarlett_master.exe'
            if ($gameDir -eq '' -or -not (Test-Path -LiteralPath (Join-Path $gameDir $title) -PathType Leaf)) {
                $gameDir = ''
                $saved = Join-Path $dir 'game-dir.txt'
                if (Test-Path -LiteralPath $saved -PathType Leaf) {
                    $line = ([string](Get-Content -LiteralPath $saved -TotalCount 1)).Trim()
                    if ($line -ne '' -and (Test-Path -LiteralPath (Join-Path $line $title) -PathType Leaf)) { $gameDir = $line }
                }
            }
            if ($gameDir -eq '') {
                Say "Type or paste the game folder, the one that holds $title (you can drag the folder into this window), then Enter."
                [string]$answer = Read-Host 'Game folder'
                $answer = $answer.Trim().Trim('"').Trim("'")
                if ($answer -eq '' -or -not (Test-Path -LiteralPath (Join-Path $answer $title) -PathType Leaf)) { throw "No $title in '$answer'. Run this again with the right folder. The patched exe and the settings are in place already." }
                $gameDir = (Resolve-Path -LiteralPath $answer).ProviderPath
            }
            $playData = Join-Path $LauncherBase 'data'
            if ($settingsFiles.Count -gt 0) { $playData = Split-Path -Parent (Split-Path -Parent $settingsFiles[0]) }
            $playCache = Get-ConfigPath $config 'cacheDir'
            if ($playCache -eq '') { $playCache = Join-Path $dir 'cache' }
            $playBindings = Get-ConfigPath $config 'bindings'
            if ($playBindings -eq '' -and (Test-Path -LiteralPath (Join-Path $gameDir 'bindings.ini') -PathType Leaf)) { $playBindings = Join-Path $gameDir 'bindings.ini' }
            $launch = @'
# Whiskey v0.1.1 with the patched build, started as in the tomk134 preset of
# https://github.com/tomk134/vodka-reflex2-framewarp-public (written by its install.ps1 -Preset tomk134).
# Run play.cmd. Options: -Resolution 1920x1080, -Intro (do not skip the intro), -NoWeatherFix.
param([switch]$Intro, [string]$Resolution = '', [switch]$NoWeatherFix)
$ErrorActionPreference = 'Stop'
$here = $PSScriptRoot
$gameDir = '@GAME@'
$dataDir = '@DATA@'
$cacheDir = '@CACHE@'
$bindings = '@BINDINGS@'

$title = Join-Path $gameDir 'game_scarlett_master.exe'
if (-not (Test-Path -LiteralPath $title)) { throw "no game at ${title}: run the setup again" }

if ($Resolution -eq '') {
    # The primary screen in real pixels, whatever the Windows scaling is.
    try {
        Add-Type -Namespace WhiskeyPlay -Name Screen -MemberDefinition @"
[System.Runtime.InteropServices.DllImport("user32.dll")] public static extern int GetSystemMetrics(int index);
[System.Runtime.InteropServices.DllImport("user32.dll")] public static extern bool SetProcessDPIAware();
"@
        [void][WhiskeyPlay.Screen]::SetProcessDPIAware()
        $Resolution = '{0}x{1}' -f [WhiskeyPlay.Screen]::GetSystemMetrics(0), [WhiskeyPlay.Screen]::GetSystemMetrics(1)
    } catch {
        Write-Host "could not read the screen's resolution (launch.ps1, GetSystemMetrics): $($_.Exception.Message)"
        $Resolution = '1920x1080'
        Write-Host "using $Resolution; give another with: play.cmd -Resolution 2560x1440"
    }
}

function Find-Runtime([string]$name, [string]$file) {
    # As the launcher does: the folder beside the exe when the file is there, else <game folder>in\<name>.
    $beside = Join-Path $here $name
    if (Test-Path -LiteralPath (Join-Path $beside $file)) { return $beside }
    $inGame = Join-Path (Join-Path $gameDir 'bin') $name
    if (Test-Path -LiteralPath (Join-Path $inGame $file)) { return $inGame }
    return $beside
}

# Only these switches: none taken over from the shell this is started in.
Get-ChildItem env:LARP_* | ForEach-Object { Remove-Item "env:$($_.Name)" }
$env:LARP_DATA_DIR = $dataDir
$env:LARP_CACHE_DIR = $cacheDir
$env:LARP_SHADER_REPLACE = Join-Path $here 'shader-replace'
$env:LARP_FRAME_RATE = '60'
$env:LARP_RESOLUTION = $Resolution
$env:LARP_DISPLAY_MODE = 'borderless'
$env:LARP_PROMPTS = 'playstation'
$env:LARP_DLSS_PATH = Find-Runtime 'dlss' 'nvngx_dlss.dll'
$env:LARP_STREAMLINE_DIR = Find-Runtime 'streamline' 'sl.interposer.dll'
$env:LARP_FSR_PATH = Find-Runtime 'fsr' 'amd_fidelityfx_loader_dx12.dll'
$env:LARP_DLSS_PRESET = 'M'
$env:LARP_RR_PRESET = 'default'
$env:LARP_KEPT_MIPS_MB = '2048'
# Add-ons owned, the same as the launcher's two switches "Ultimate Edition" and "Vice City Pack".
# Delete this line if you do not own them.
$env:LARP_OWNED = '9PN4LLBR8RCH,9PLVSSH8849X'
if ($bindings -ne '') { $env:LARP_MNK_BINDINGS = $bindings }
if (-not $NoWeatherFix) { $env:LARP_WEATHER_FIX = '1' }

$logs = Join-Path $here 'logs'
New-Item -ItemType Directory -Force $env:LARP_CACHE_DIR, $env:LARP_DATA_DIR, $logs | Out-Null
$log = Join-Path $logs 'play.log'
Set-Location $here
$args_ = @('run', "`"$title`"", '--execute', '--')
if (-not $Intro) { $args_ += '-skipToIIS' }
Write-Host "Whiskey: $title at $Resolution"
Write-Host "saves: $($env:LARP_DATA_DIR)"
Write-Host "cache: $($env:LARP_CACHE_DIR)"
Write-Host "log:   $log"
$p = Start-Process -FilePath (Join-Path $here 'whiskey.exe') -ArgumentList $args_ -NoNewWindow -PassThru `
    -RedirectStandardOutput $log -RedirectStandardError "$log.err"
$null = $p.Handle
$p.WaitForExit()
Get-Content "$log.err" | Add-Content $log
Remove-Item -LiteralPath "$log.err"
Write-Host "exit $($p.ExitCode)"
exit $p.ExitCode
'@
            $launch = $launch.Replace('@GAME@', $gameDir.Replace("'", "''")).Replace('@DATA@', $playData.Replace("'", "''")).Replace('@CACHE@', $playCache.Replace("'", "''")).Replace('@BINDINGS@', $playBindings.Replace("'", "''"))
            $play = "@echo off`r`nstart `"Whiskey`" /min powershell -NoProfile -ExecutionPolicy Bypass -File `"%~dp0launch.ps1`" %*`r`n"
            foreach ($pair in @(, @('launch.ps1', ($launch -replace "`r?`n", "`r`n"))) + @(, @('play.cmd', $play))) {
                $file = Join-Path $dir $pair[0]
                if ((Test-Path -LiteralPath $file -PathType Leaf) -and ([IO.File]::ReadAllText($file) -ne $pair[1]) -and -not (Test-Path -LiteralPath "$file.before-fw")) {
                    Copy-Item -LiteralPath $file -Destination "$file.before-fw"
                    Warn "$($pair[0]) was there already: yours is kept as $($pair[0]).before-fw"
                }
                [IO.File]::WriteAllText($file, $pair[1], (New-Object Text.UTF8Encoding($false)))
                Good "Written: $file"
            }
            Good "Game: $gameDir"
            Good "Saves and settings: $playData"
            Good "Shader cache: $playCache"
            # Ray Reconstruction's DLL is not among the runtime files Whiskey's own download fetches unless
            # asked: it is taken from NVIDIA's DLSS repository, the file and hash Whiskey's get-runtimes.ps1 names.
            $rr = Join-Path $dlss 'nvngx_dlssd.dll'
            $rrInGame = Join-Path (Join-Path (Join-Path $gameDir 'bin') 'dlss') 'nvngx_dlssd.dll'
            if (-not (Test-Path -LiteralPath $rr -PathType Leaf) -and -not (Test-Path -LiteralPath $rrInGame -PathType Leaf)) {
                try {
                    $rrNew = Join-Path $temp 'nvngx_dlssd.dll'
                    Say '   Ray Reconstruction: nvngx_dlssd.dll is missing. Downloading it from NVIDIA (about 48 MB)...'
                    Invoke-WebRequest -Uri 'https://github.com/NVIDIA/DLSS/raw/9981c6350dc58c0ce21f024fd65e31e851c31689/lib/Windows_x86_64/rel/nvngx_dlssd.dll' -OutFile $rrNew -UseBasicParsing
                    $got = Get-Sha $rrNew
                    if ($got -ne 'B49435AE346F227FEAFE7BBE937D88277EA0EE7323975EC06488F377FDB46CEE') { throw "not the expected file (SHA-256 $got)" }
                    if (-not (Test-NvidiaSigned $rrNew)) { throw 'not signed by NVIDIA' }
                    Copy-Item -LiteralPath $rrNew -Destination $rr -Force
                    Good "Ray Reconstruction DLL installed (signed by NVIDIA): $rr"
                } catch {
                    Warn "Could not get nvngx_dlssd.dll (Ray Reconstruction download): $($_.Exception.Message)"
                }
            }
            foreach ($need in @(@('dlss', 'nvngx_dlss.dll', 'DLSS'), @('dlss', 'nvngx_dlssd.dll', 'DLSS Ray Reconstruction'), @('streamline', 'sl.interposer.dll', 'DLSS frame generation (Streamline)'))) {
                $beside = Join-Path (Join-Path $dir $need[0]) $need[1]
                $inGame = Join-Path (Join-Path (Join-Path $gameDir 'bin') $need[0]) $need[1]
                if (-not (Test-Path -LiteralPath $beside -PathType Leaf) -and -not (Test-Path -LiteralPath $inGame -PathType Leaf)) {
                    Warn "$($need[1]) is missing ($($need[2])): get the runtime files in the Whiskey launcher (PC Setup), or run scripts\get-runtimes.ps1 in the Whiskey folder."
                }
            }
        }

        # ------------------------------------------------------------ 4. variables of older setups

        Step 'Environment variables of older setups (no longer needed)'
        Remove-OldEnvVars
    } finally {
        try {
            Remove-Item -LiteralPath $temp -Recurse -Force
        } catch {
            Warn "Could not delete the temporary folder $temp (cleanup): $($_.Exception.Message)"
        }
    }

    Say ''
    Write-Host 'Done.' -ForegroundColor Green
    if ($Preset -ne '') {
        Write-Host "Start the game with play.cmd in $dir" -ForegroundColor Yellow
        Say 'Set in settings.ini: DLSS at native resolution (no upscaling), Ray Reconstruction on, DLSS frame generation 6x,'
        Say 'Reflex boost, Frame Warp on, motion blur off. All of it can be changed in the game: F10, Picture.'
        Say 'play.cmd marks the Ultimate Edition and Vice City Pack add-ons as owned (the LARP_OWNED line in launch.ps1).'
        Say "Got a shader zip? With the game closed, put its pipelines and shaders folders into: $playCache"
        Say "The $($P.Name) launcher still works too, with its own start settings."
    } else {
        Say "Play as usual: open the $($P.Name) launcher and press Play. Frame generation can stay on."
    }
    Say ''
    if ($warpOn) {
        Write-Host 'Reflex 2 Frame Warp is ON in your settings.' -ForegroundColor Yellow
        Say 'In the game press F10 and turn the camera: the overlay should say "NVIDIA Reflex 2 (NGX)".'
        Say 'To turn it off: F10, Picture page, "Reflex 2 Frame Warp (Experimental)", off. Or run this with -FrameWarp off.'
    } else {
        Write-Host 'Reflex 2 Frame Warp is OFF. To turn it ON:' -ForegroundColor Yellow
        Say '   1. Start the game and press F10.'
        Say '   2. On the Picture page go down to "Reflex 2 Frame Warp (Experimental)".'
        Say '   3. Set it to on (Enter, or A on a controller). It is saved and needs no restart.'
        Say '   Then turn the camera: the F10 overlay should say "NVIDIA Reflex 2 (NGX)".'
        Say '   Or, with the game closed, run this again with -FrameWarp on.'
    }
    Say '"Frame Warp draw ahead" and "Frame Warp reach" are on the same page.'
    Say 'If you use the truekeys keyboard and mouse mod, also set "Frame Warp with truekeys (Experimental)" to on there (or run this with -TrueKeys on).'
    Say ''
    Say "After you update $($P.Name) in the launcher, $($P.Exe) is the original again: run this once more (the fix is for $($P.Version))."
    Say 'To undo everything, run this with -Uninstall (see the README).'
}

try {
    Invoke-VodkaFwSetup -Path $Path -Uninstall:$Uninstall -Steam:$Steam -SteamUser $SteamUser -Experimental:$Experimental -FrameWarp $FrameWarp -TrueKeys $TrueKeys -Target $Target -Ahead $Ahead -Reach $Reach -Preset $Preset
} catch {
    Write-Host ''
    Write-Host "Stopped: $($_.Exception.Message)" -ForegroundColor Red
}
