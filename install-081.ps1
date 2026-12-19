<#
Create a new portable Windows profile for VODKA 0.8.1 and Reflex 2.
Existing destinations are deliberately refused. No legacy EXE patch.
#>
[CmdletBinding()]
param(
    [Parameter(Mandatory)][string]$Destination,
    [string]$Archive,
    [string]$RuntimeSource
)
$ErrorActionPreference = 'Stop'
$ProgressPreference = 'SilentlyContinue'
$dest = $ExecutionContext.SessionState.Path.GetUnresolvedProviderPathFromPSPath($Destination)
if (Test-Path -LiteralPath $dest) { throw "Choose a new folder. Already exists: $dest" }
$zipHash = 'e12bd35aa927ef22825e6ae130b85f83de66baf06bf6e869c755f0d3662de040'
$exeHash = 'f48d913f99a127c7f398f8f8f375a77fc6ed1d9192754c05b188052cdefda0a5'
$warpHash = '4cd075c1602458f731480db39c8c84965fb15c36e77c5ecc3304a6c199a893d2'
function Confirm-Digest($file, $expected) {
    if ((Get-FileHash -LiteralPath $file -Algorithm SHA256).Hash -ne $expected) {
        throw "Unexpected SHA256 for $file"
    }
}
$download = $null
try {
    if (!$Archive) {
        $download = Join-Path ([IO.Path]::GetTempPath()) ("vodka-" + [guid]::NewGuid() + ".zip")
        Invoke-WebRequest -UseBasicParsing -Uri 'https://github.com/skuza-oss/vodka/releases/download/v0.8.1/vodka-win64.zip' -OutFile $download
        $Archive = $download
    }
    Confirm-Digest $Archive $zipHash
    New-Item -ItemType Directory -Path $dest | Out-Null
    Expand-Archive -LiteralPath $Archive -DestinationPath $dest
} finally {
    if ($download -and (Test-Path -LiteralPath $download)) { Remove-Item -LiteralPath $download }
}
Confirm-Digest "$dest\vodka.exe" $exeHash
New-Item -ItemType File -Path "$dest\vodka-portable.txt" | Out-Null
New-Item -ItemType Directory -Path "$dest\data\7952987A","$dest\cache" | Out-Null
$installer = "$dest\scripts\get-runtimes.ps1"
if ($RuntimeSource) {
    # Seed only files pinned in the verified release. Never copy a proxy or an old EXE.
    $manifest = Get-Content -LiteralPath $installer -Raw
    foreach ($sub in 'dlss','streamline','D3D12','.') {
        $src = Join-Path $RuntimeSource $sub
        if (!(Test-Path -LiteralPath $src)) { continue }
        $dst = Join-Path $dest $sub
        if ($sub -ne '.') { New-Item -ItemType Directory -Path $dst | Out-Null }
        foreach ($file in Get-ChildItem -LiteralPath $src -File) {
            if ($sub -eq '.' -and $file.Name -notin 'SDL3.dll','sdl3-license.txt') { continue }
            $name = [regex]::Escape($file.Name)
            if ($manifest -match "New-RuntimeFile '$name' '([A-Fa-f0-9]{64})'") {
                if ((Get-FileHash -LiteralPath $file.FullName).Hash -eq $Matches[1]) {
                    Copy-Item -LiteralPath $file.FullName -Destination $dst
                }
            }
        }
    }
}
& $installer -Destination $dest -Components D3D12,DLSS,DLSSLATEWARP,Streamline,SDL3
$warp = "$dest\dlss\nvngx_latewarp.dll"
Confirm-Digest $warp $warpHash
$sig = Get-AuthenticodeSignature -FilePath $warp
if ($sig.Status -ne 'Valid' -or $sig.SignerCertificate.Subject -notmatch 'CN=NVIDIA Corporation') {
    throw 'NVIDIA signature verification failed'
}
@"
[picture]
upscaler = dlss
reflex = boost
frame_warp = on
"@ | Set-Content -LiteralPath "$dest\data\7952987A\settings.ini" -Encoding Ascii
Write-Host "Verified VODKA 0.8.1 and NVIDIA Reflex 2 in $dest"
