[CmdletBinding()]
param([switch]$Test)
$ErrorActionPreference = 'Stop'
$root = Split-Path -Parent $PSScriptRoot
& "$PSScriptRoot/build.ps1" -Test:$Test
$compiler = Get-Command ISCC.exe -ErrorAction SilentlyContinue
if ($compiler) { $iscc = $compiler.Source }
else { $iscc = Join-Path ${env:ProgramFiles(x86)} 'Inno Setup 6/ISCC.exe' }
if (!(Test-Path $iscc)) { throw 'Install Inno Setup 6 to build the Windows installer.' }
& $iscc /Qp "$PSScriptRoot/installer.iss"
if ($LASTEXITCODE -ne 0) { throw 'Installer compilation failed.' }
if ($Test) {
    $tempApp = Join-Path $env:TEMP ('yangtiezhu-test-' + [Guid]::NewGuid())
    $setup = Join-Path $root 'build/yangtiezhu-windows-setup.exe'
    function RunChecked($program, $options) {
        $process = Start-Process $program -ArgumentList $options -PassThru
        $null = $process.Handle
        if (!$process.WaitForExit(90000)) { $process.Kill(); throw 'Installer test timed out.' }
        if ($process.ExitCode -ne 0) { throw "Installer test process failed: $($process.ExitCode)" }
    }
    RunChecked $setup "/VERYSILENT /SUPPRESSMSGBOXES /NORESTART /NOICONS /DIR=`"$tempApp`""
    try {
        $installed = Join-Path $tempApp 'yangtiezhu.exe'
        if ((Get-FileHash $installed).Hash -ne (Get-FileHash "$root/build/yangtiezhu-windows/yangtiezhu.exe").Hash) {
            throw 'Installed executable differs from the tested portable app.'
        }
        RunChecked $installed '--self-test'
    } finally {
        RunChecked "$tempApp/unins000.exe" '/VERYSILENT /SUPPRESSMSGBOXES /NORESTART'
    }
    if (Test-Path $installed) { throw 'Uninstall left the executable on disk.' }
    Write-Output 'PASS Windows install, installed program startup and uninstall'
}
