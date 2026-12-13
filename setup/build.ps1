# Builds vodka-fw-setup.exe with the C# compiler that ships with Windows (.NET Framework 4).
#   .\build.ps1 -PatchedExe <vodka-fw.exe> -WhiskeyExe <whiskey-fw.exe> -LatewarpDll <nvngx_latewarp.dll> [-Out <vodka-fw-setup.exe>]
# The three files are gzip-packed into the exe; Program.cs checks their SHA-256 before using them.
param(
    [Parameter(Mandatory = $true)][string]$PatchedExe,
    [Parameter(Mandatory = $true)][string]$WhiskeyExe,
    [Parameter(Mandatory = $true)][string]$LatewarpDll,
    [string]$Out = (Join-Path $PSScriptRoot 'vodka-fw-setup.exe')
)
$ErrorActionPreference = 'Stop'
$csc = Join-Path $env:WINDIR 'Microsoft.NET\Framework64\v4.0.30319\csc.exe'
$work = Join-Path $env:TEMP ('vodka-fw-setup-build-' + [guid]::NewGuid().ToString('N'))
New-Item -ItemType Directory -Path $work | Out-Null
try {
    $packed = @{}
    foreach ($item in @(@($PatchedExe, 'vodka-fw.exe.gz'), @($WhiskeyExe, 'whiskey-fw.exe.gz'), @($LatewarpDll, 'nvngx_latewarp.dll.gz'))) {
        $target = Join-Path $work $item[1]
        $in = [IO.File]::OpenRead((Resolve-Path -LiteralPath $item[0]).ProviderPath)
        $outFile = [IO.File]::Create($target)
        $gzip = New-Object IO.Compression.GZipStream($outFile, [IO.Compression.CompressionLevel]::Optimal)
        $in.CopyTo($gzip)
        $gzip.Dispose(); $outFile.Dispose(); $in.Dispose()
        $packed[$item[1]] = $target
    }
    & $csc /nologo /target:exe /platform:x64 /optimize+ "/out:$Out" `
        /r:System.Windows.Forms.dll /r:System.Web.Extensions.dll `
        "/resource:$($packed['vodka-fw.exe.gz']),vodka-fw.exe.gz" `
        "/resource:$($packed['whiskey-fw.exe.gz']),whiskey-fw.exe.gz" `
        "/resource:$($packed['nvngx_latewarp.dll.gz']),nvngx_latewarp.dll.gz" `
        (Join-Path $PSScriptRoot 'Program.cs')
    if ($LASTEXITCODE -ne 0) { throw "csc failed with exit code $LASTEXITCODE" }
    Get-Item -LiteralPath $Out | Select-Object Name, Length
} finally {
    Remove-Item -LiteralPath $work -Recurse -Force
}
