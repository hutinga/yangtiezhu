[CmdletBinding()]
param([switch]$Test)
$ErrorActionPreference = 'Stop'
$root = Split-Path -Parent $PSScriptRoot
$out = Join-Path $root 'build/yangtiezhu-windows'
$media = Join-Path $out 'Resources'
New-Item $media -ItemType Directory -Force | Out-Null
$fx = Join-Path $env:WINDIR 'Microsoft.NET/Framework64/v4.0.30319'
if (!(Test-Path "$fx/csc.exe")) { $fx = Join-Path $env:WINDIR 'Microsoft.NET/Framework/v4.0.30319' }
$refs = @('mscorlib.dll','System.Xml.dll','System.dll','System.Core.dll','System.Net.Http.dll','System.Web.Extensions.dll','System.Drawing.dll','System.Windows.Forms.dll','WPF/PresentationCore.dll','WPF/PresentationFramework.dll','WPF/WindowsBase.dll','System.Xaml.dll')
$options = @('/noconfig','/nostdlib+','/nologo','/target:winexe','/platform:anycpu','/optimize+','/codepage:65001',"/out:$out/yangtiezhu.exe","/win32manifest:$PSScriptRoot/manifest.xml","/win32icon:$PSScriptRoot/cat.ico")
$referencePack = Join-Path ${env:ProgramFiles(x86)} 'Reference Assemblies/Microsoft/Framework/.NETFramework/v4.8'
foreach ($ref in $refs) {
    $file = Split-Path -Leaf $ref
    $path = Join-Path $referencePack $file
    if (!(Test-Path $path)) { $path = Join-Path $fx $ref }
    if (!(Test-Path $path)) {
        $name = [IO.Path]::GetFileNameWithoutExtension($file)
        $path = @('GAC_MSIL','GAC_64','GAC_32') | ForEach-Object {
            Get-ChildItem "$env:WINDIR/Microsoft.NET/assembly/$_/$name/*/$file" -ErrorAction SilentlyContinue
        } | Select-Object -First 1 -ExpandProperty FullName
    }
    if (!$path) { throw "Missing .NET Framework assembly: $file" }
    $options += "/reference:$path"
}
$sources = @(Get-ChildItem "$PSScriptRoot/*.cs" | ForEach-Object { $_.FullName })
& "$fx/csc.exe" @options @sources
if ($LASTEXITCODE -ne 0) { throw 'Compilation failed.' }
Copy-Item "$root/Resources/*.png","$root/Resources/companions.json" $media -Force
Copy-Item "$root/Resources/companions" $media -Force -Recurse
Copy-Item "$root/LICENSE","$root/ASSETS.md","$PSScriptRoot/README.md" $out -Force
if ($Test) {
    $diagnostics = Join-Path $root 'build/windows-smoke.log'
    $process = Start-Process "$out/yangtiezhu.exe" -ArgumentList '--self-test' -RedirectStandardError $diagnostics -PassThru
    $null = $process.Handle
    if (!$process.WaitForExit(30000)) { $process.Kill(); throw 'Desktop smoke test timed out.' }
    Get-Content $diagnostics
    if ($process.ExitCode -ne 0) { throw "Desktop smoke test failed: $($process.ExitCode)" }
}
$zip = Join-Path $root 'build/yangtiezhu-windows.zip'
Compress-Archive -Path $out -DestinationPath $zip -Force
Write-Output $zip
