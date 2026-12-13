<#
  Reflex 2 Frame Warp + smearing fix for VODKA v0.7.0, set up so the normal VODKA launcher uses it.

  Run it in PowerShell:
      irm https://raw.githubusercontent.com/tomk134/vodka-reflex2-framewarp-public/main/install.ps1 | iex

  With options (a folder, or to undo):
      & ([scriptblock]::Create((irm https://raw.githubusercontent.com/tomk134/vodka-reflex2-framewarp-public/main/install.ps1))) -Path 'D:\Games\vodka-win64'
      & ([scriptblock]::Create((irm https://raw.githubusercontent.com/tomk134/vodka-reflex2-framewarp-public/main/install.ps1))) -Uninstall
      -Steam               get nvngx_latewarp.dll from Steam (DepotDownloader, QR sign-in) instead of the bundled copy
      -SteamUser <name>    same, signing in with your Steam name instead of the QR code (DepotDownloader asks the password)
      -Experimental        install the experimental build 6 (draw ahead) instead of build 5; run without it to go back

  What it changes, all in your existing VODKA folder and your own Windows user:
    1. vodka.exe          -> the patched build (your original is kept as vodka-stock.exe)
    2. dlss\nvngx_latewarp.dll  (only if it is not there already; from this repo's bundled copy, or from Steam)
    3. settings.ini       -> frame_warp = on under [picture] (a copy is kept as settings.ini.before-fw)
  Since build 5 the fix needs no environment variables: warp with frame generation and both smearing fixes
  are built into the patched vodka.exe. The three LARP_FRAME_WARP_* user variables an older run of this
  setup made are removed.
#>
param(
    [string]$Path = '',
    [switch]$Uninstall,
    [switch]$Steam,
    [string]$SteamUser = '',
    [switch]$Experimental
)

function Invoke-VodkaFwSetup {
    param(
        [string]$Path = '',
        [switch]$Uninstall,
        [switch]$Steam,
        [string]$SteamUser = '',
        [switch]$Experimental
    )

    $ErrorActionPreference = 'Stop'
    $ProgressPreference = 'SilentlyContinue'
    [Net.ServicePointManager]::SecurityProtocol = [Net.ServicePointManager]::SecurityProtocol -bor [Net.SecurityProtocolType]::Tls12

    $VodkaCommit = 'ad61e45'    # VODKA v0.7.0
    $VodkaName   = 'v0.7.0'
    $FwUrl  = 'https://github.com/tomk134/vodka-fw/releases/download/v0.7.0-fw5/vodka-fw.exe'
    $FwSha  = 'F4B5C94C18105FAF4575EA7F7A7E898479F20A45EEF113304BF6264DCB93ABBD'
    if ($Experimental) {
        # Build 6, experimental: build 5 plus draw ahead (see the README).
        $FwUrl = 'https://github.com/tomk134/vodka-fw/releases/download/v0.7.0-fw6-experimental/vodka-fw.exe'
        $FwSha = 'C0AB6F997E7DDDC01C79A63F9212A95DF4CE9964C0291744F28371ADB5567761'
    }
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
    $LauncherBase = Join-Path $env:APPDATA 'app.skuza.vodka'

    function Say([string]$text)  { Write-Host $text }
    function Step([string]$text) { Write-Host ''; Write-Host "== $text" -ForegroundColor Cyan }
    function Good([string]$text) { Write-Host "   $text" -ForegroundColor Green }
    function Warn([string]$text) { Write-Host "   $text" -ForegroundColor Yellow }

    function Get-Sha([string]$file) {
        return (Get-FileHash -LiteralPath $file -Algorithm SHA256).Hash.ToUpperInvariant()
    }

    function Get-BuildId([string]$file) {
        $bytes = [IO.File]::ReadAllBytes($file)
        $text = [Text.Encoding]::GetEncoding(28591).GetString($bytes)
        $found = [regex]::Match($text, 'VODKA-BUILD-ID:([^;]{1,80});')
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

    function Resolve-Folder([string]$given) {
        # Accepts a folder, or a path to vodka.exe / vodka-launcher.exe. Returns the folder holding vodka.exe, or ''.
        $clean = $given.Trim().Trim('"').Trim("'")
        if ($clean -eq '') { return '' }
        if (Test-Path -LiteralPath $clean -PathType Leaf) { $clean = Split-Path -Parent $clean }
        if (-not (Test-Path -LiteralPath $clean -PathType Container)) { return '' }
        $full = (Resolve-Path -LiteralPath $clean).ProviderPath
        if (Test-Path -LiteralPath (Join-Path $full 'vodka.exe') -PathType Leaf) { return $full }
        return ''
    }

    function Find-VodkaFolder {
        if ($Path -ne '') {
            $dir = Resolve-Folder $Path
            if ($dir -eq '') { throw "No vodka.exe in '$Path'. Give the folder that holds vodka-launcher.exe and vodka.exe." }
            return $dir
        }
        $dir = Resolve-Folder (Get-Location).ProviderPath
        if ($dir -ne '') { return $dir }
        $saved = Get-ConfigPath (Read-LauncherConfig (Join-Path $LauncherBase 'launcher-config.json')) 'larpExe'
        if ($saved -ne '') {
            $dir = Resolve-Folder $saved
            if ($dir -ne '') { return $dir }
        }
        foreach ($proc in @(Get-Process -Name 'vodka-launcher', 'vodka' -ErrorAction SilentlyContinue)) {
            if ($proc.Path) {
                $dir = Resolve-Folder $proc.Path
                if ($dir -ne '') { return $dir }
            }
        }
        Say ''
        Say 'Could not find your VODKA folder by itself.'
        Say 'Type or paste the folder that holds vodka-launcher.exe (you can drag the folder into this window), then Enter.'
        [string]$answer = Read-Host 'VODKA folder'
        $dir = Resolve-Folder $answer
        if ($dir -eq '') { throw "No vodka.exe in '$answer'. Run this again with the right folder." }
        return $dir
    }

    function Test-InFolder([string]$file, [string]$folder) {
        $root = $folder.TrimEnd('\') + '\'
        return $file.StartsWith($root, [StringComparison]::OrdinalIgnoreCase)
    }

    function Assert-NotRunning([string]$folder) {
        $busy = @()
        foreach ($proc in @(Get-Process -Name 'vodka', 'vodka-launcher', 'vodka-fw' -ErrorAction SilentlyContinue)) {
            # A process whose path cannot be read (run as administrator) is counted as running from here.
            if (-not $proc.Path -or (Test-InFolder $proc.Path $folder)) { $busy += "$($proc.ProcessName).exe" }
        }
        if ($busy.Count -gt 0) {
            throw "Close the game and the VODKA launcher first ($(($busy | Select-Object -Unique) -join ', ') is running), then run this again."
        }
    }

    function Set-FrameWarpOn([string]$file) {
        # Returns $true when the file was changed, $false when frame_warp was already on.
        $text = [IO.File]::ReadAllText($file)
        $newline = "`r`n"
        if ($text -notmatch "`r`n") { $newline = "`n" }
        $lines = New-Object 'System.Collections.Generic.List[string]'
        $lines.AddRange([string[]]($text -split "`r?`n"))

        $start = -1
        $end = $lines.Count
        for ($i = 0; $i -lt $lines.Count; $i++) {
            if ($start -lt 0) {
                if ($lines[$i] -match '^\s*\[picture\]\s*$') { $start = $i }
            } elseif ($lines[$i] -match '^\s*\[') {
                $end = $i
                break
            }
        }

        if ($start -lt 0) {
            while ($lines.Count -gt 0 -and $lines[$lines.Count - 1].Trim() -eq '') { $lines.RemoveAt($lines.Count - 1) }
            if ($lines.Count -gt 0) { $lines.Add('') }
            $lines.Add('[picture]')
            $lines.Add('frame_warp = on')
            $lines.Add('')
        } else {
            $at = -1
            for ($i = $start + 1; $i -lt $end; $i++) {
                if ($lines[$i] -match '^\s*frame_warp\s*=') { $at = $i; break }
            }
            if ($at -ge 0) {
                if ($lines[$at] -match '^\s*frame_warp\s*=\s*on\s*(;.*)?$') { return $false }
                $lines[$at] = 'frame_warp = on'
            } else {
                $insert = $end
                while ($insert -gt $start + 1 -and $lines[$insert - 1].Trim() -eq '') { $insert-- }
                $lines.Insert($insert, 'frame_warp = on')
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
    Say "Reflex 2 Frame Warp + smearing fix for VODKA $VodkaName (launcher setup)"

    Step 'Finding your VODKA folder'
    $dir = Find-VodkaFolder
    $exe = Join-Path $dir 'vodka.exe'
    $stockCopy = Join-Path $dir 'vodka-stock.exe'
    Good $dir
    if (-not (Test-Path -LiteralPath (Join-Path $dir 'vodka-launcher.exe') -PathType Leaf)) {
        Warn 'vodka-launcher.exe is not in this folder. The fix is installed anyway, but check this is the folder you play from.'
    }
    Assert-NotRunning $dir

    # A portable launcher keeps its settings beside itself, otherwise in %APPDATA%\app.skuza.vodka.
    $config = Read-LauncherConfig (Join-Path $dir 'launcher-config.json')
    if ($null -eq $config) { $config = Read-LauncherConfig (Join-Path $LauncherBase 'launcher-config.json') }
    $savedExe = Get-ConfigPath $config 'larpExe'
    if ($savedExe -ne '' -and (Test-Path -LiteralPath $savedExe -PathType Leaf)) {
        $savedFull = (Resolve-Path -LiteralPath $savedExe).ProviderPath
        if ($savedFull -ne $exe) {
            Warn "Your launcher is set to start another file: $savedFull"
            Warn "This setup changes $exe. In the launcher, Settings -> Game & Paths, pick that vodka.exe."
        }
    }

    # ---------------------------------------------------------------- undo

    if ($Uninstall) {
        Step 'Putting the original vodka.exe back'
        if (Test-Path -LiteralPath $stockCopy -PathType Leaf) {
            Copy-Item -LiteralPath $stockCopy -Destination $exe -Force
            Remove-Item -LiteralPath $stockCopy -Force
            Good "vodka.exe is the original again (build $(Get-BuildId $exe))."
        } else {
            Warn 'No vodka-stock.exe here, so vodka.exe was left as it is. Reinstall or repair VODKA from its launcher to get the original.'
        }
        Step 'Removing the Frame Warp environment variables of older setups'
        Remove-OldEnvVars
        Say ''
        Say 'Done. nvngx_latewarp.dll and the frame_warp line in settings.ini were left in place; they do nothing harmful.'
        Say 'With frame generation on, the original VODKA now skips Frame Warp again.'
        return
    }

    # ---------------------------------------------------------------- check before changing anything

    Step 'Checking your VODKA version'
    $build = Get-BuildId $exe
    $alreadyPatched = $false
    if ($build -eq '') {
        throw "vodka.exe in $dir has no build id, so it is not a VODKA build this fix knows. Nothing was changed."
    }
    if (-not $build.StartsWith($VodkaCommit)) {
        throw "This fix is made for VODKA $VodkaName, and yours is another version (build $build). Update VODKA to $VodkaName in the launcher and run this again. If yours is newer than $VodkaName, the fix has not been moved to it yet. Nothing was changed."
    }
    if ($build -match '-fw-') {
        if ((Get-Sha $exe) -eq $FwSha) {
            $alreadyPatched = $true
            Good "vodka.exe is already the patched build ($build)."
        } else {
            Good "vodka.exe is another patched build ($build); it will be replaced."
        }
    } else {
        Good "Original VODKA $VodkaName (build $build)."
    }

    $temp = Join-Path $env:TEMP ('vodka-fw-setup-' + [guid]::NewGuid().ToString('N'))
    New-Item -ItemType Directory -Path $temp | Out-Null
    try {
        # ------------------------------------------------------------ 1. the patched vodka.exe

        Step 'Patched vodka.exe'
        if (-not $alreadyPatched) {
            $new = Join-Path $temp 'vodka-fw.exe'
            Say '   Downloading (about 27 MB)...'
            Invoke-WebRequest -Uri $FwUrl -OutFile $new -UseBasicParsing
            $got = Get-Sha $new
            if ($got -ne $FwSha) {
                throw "The downloaded vodka-fw.exe is not the expected file (SHA-256 $got, expected $FwSha). Nothing was changed."
            }
            if ($build -notmatch '-fw-') {
                Copy-Item -LiteralPath $exe -Destination $stockCopy -Force
                Good 'Your original was saved as vodka-stock.exe.'
            } elseif (-not (Test-Path -LiteralPath $stockCopy -PathType Leaf)) {
                Warn 'No vodka-stock.exe to keep: the original was already replaced before this run.'
            }
            Copy-Item -LiteralPath $new -Destination $exe -Force
            Good "vodka.exe is now the patched build ($(Get-BuildId $exe))."
        } else {
            Good 'Nothing to download.'
        }

        # ------------------------------------------------------------ 2. nvngx_latewarp.dll

        Step 'nvngx_latewarp.dll (NVIDIA Reflex 2)'
        # The launcher uses dlss\ beside vodka.exe when DLSS is there, else <game folder>\bin\dlss.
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
                throw "Could not get nvngx_latewarp.dll. vodka.exe is already the patched build; run this again (add -Steam to take the file from Steam instead), or put the DLL in $dlss yourself (see the README)."
            }
            Copy-Item -LiteralPath $out -Destination $dll -Force
            $version = ([string](Get-Item -LiteralPath $dll).VersionInfo.FileVersion) -replace ',\s*', '.'
            Good "Installed from $from (version $version, signed by NVIDIA): $dll"
        }

        # ------------------------------------------------------------ 3. settings.ini

        Step 'settings.ini: frame_warp = on'
        $dataDirs = @(
            (Get-ConfigPath $config 'dataDir'),
            (Join-Path $dir 'data'),
            (Join-Path $LauncherBase 'data'),
            (Join-Path $env:LOCALAPPDATA 'larp\data')
        )
        $settingsFiles = @()
        foreach ($data in $dataDirs) {
            if ($data -eq '') { continue }
            $file = Join-Path (Join-Path $data $TitleId) 'settings.ini'
            if (Test-Path -LiteralPath $file -PathType Leaf) {
                $full = (Resolve-Path -LiteralPath $file).ProviderPath
                if ($settingsFiles -notcontains $full) { $settingsFiles += $full }
            }
        }
        $settingsDone = $false
        foreach ($file in $settingsFiles) {
            try {
                if (Set-FrameWarpOn $file) { Good "Turned on in $file" } else { Good "Already on in $file" }
                $settingsDone = $true
            } catch {
                Warn "Could not change $file (Set-FrameWarpOn): $($_.Exception.Message)"
            }
        }
        if (-not $settingsDone) {
            Warn 'No settings.ini was changed. Start the game once from the launcher, close it, and run this again,'
            Warn 'or add this line under [picture] in your settings.ini yourself:   frame_warp = on'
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
    Say 'Play as usual: open the VODKA launcher and press Play. Frame generation can stay on.'
    Say 'In the game press F10 and turn the camera: the overlay should say "NVIDIA Reflex 2 (NGX)".'
    Say ''
    Say "After you update VODKA in the launcher, vodka.exe is the original again: run this once more (the fix is for $VodkaName)."
    Say 'To undo everything, run this with -Uninstall (see the README).'
}

try {
    Invoke-VodkaFwSetup -Path $Path -Uninstall:$Uninstall -Steam:$Steam -SteamUser $SteamUser -Experimental:$Experimental
} catch {
    Write-Host ''
    Write-Host "Stopped: $($_.Exception.Message)" -ForegroundColor Red
}
