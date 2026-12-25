# Example from a PowerShell prompt in the project directory:
# .\tests\check_windows.ps1 -Godot 'C:\Godot\Godot_v4.8-stable_win64_console.exe' -Render
# With -Template, use your own Godot 4.8 x86_64 release template without installing it.
param(
    [Parameter(Mandatory=$true)][string]$Godot,
    [string]$Template,
    [switch]$Render
)
$ErrorActionPreference = 'Stop'
$engine = (Resolve-Path -LiteralPath $Godot).Path
$root = Split-Path -Parent $PSScriptRoot
$build = Join-Path $root 'build'
$release = Join-Path $build 'windows'
$qa = Join-Path $build 'qa'
$source = Join-Path $qa ('source-' + [guid]::NewGuid().ToString("N"))
$play = Join-Path $PSScriptRoot 'playthrough.gd'
$previousOutput = $env:CAMPUS_CHECK_DIR
New-Item -ItemType Directory -Force -Path $source,$release | Out-Null
if (-not (Test-Path -LiteralPath (Join-Path $build '.gdignore'))) {
    New-Item -ItemType File -Path (Join-Path $build '.gdignore') | Out-Null
}
$env:CAMPUS_CHECK_DIR = $qa
function Start-CampusCheck([string]$Name, [string[]]$Options, [string]$Directory) {
    $log = Join-Path $qa ($Name + '.log')
    $arguments = @('--log-file',$log) + $Options
    $escaped = ($arguments | ForEach-Object { '"' + $_ + '"' }) -join ' '
    Start-Process -FilePath $engine -ArgumentList $escaped -WorkingDirectory $Directory -PassThru -WindowStyle Hidden
}
function Confirm-CampusCheck($Process, [string]$Name, [string]$Expected) {
    if (-not $Process.WaitForExit(210000)) { $Process.Kill(); throw "$Name timed out." }
    $log = Join-Path $qa ($Name + '.log')
    $lines = Get-Content -LiteralPath $log -Encoding UTF8
    if ($Process.ExitCode -ne 0 -or ($lines -match 'ERROR:|FAIL |WARNING:') -or ($Expected -and -not ($lines -match $Expected))) {
        $lines | Select-Object -Last 30 | Write-Host
        throw "Check failed. See $log"
    }
    Write-Host "OK $Name" ($lines | Select-String 'DONE (solo|host|guest)|LESSON TESTS|MOUSE |SPOON |DEFENSE |CORE |STUDY |PASS (host|guest) step')
}
try {
    # Make a clean build from runtime sources only. A global cache or stale imports
    # must not hide missing dependencies in a team member's checkout.
    foreach ($name in 'game','assets','campus.gd','campus.gd.uid','campus.tscn','project.godot','export_presets.cfg') {
        Copy-Item -LiteralPath (Join-Path $root $name) -Destination $source -Recurse
    }
    $config = Join-Path $source 'export_presets.cfg'
    $preset = [IO.File]::ReadAllText($config)
    if ($Template) {
        $custom = (Resolve-Path -LiteralPath $Template).Path.Replace('\','/')
        $preset = $preset.Replace('custom_template/release=""','custom_template/release="'+$custom+'"')
        [IO.File]::WriteAllText($config,$preset)
    }
    $exe = Join-Path $release ([IO.Path]::GetFileName(([regex]::Match($preset,'export_path="([^"]+)"')).Groups[1].Value))
    $proc = Start-CampusCheck 'import' @('--headless','--import') $source
    Confirm-CampusCheck $proc 'import' ''
    $proc = Start-CampusCheck 'export' @('--headless','--export-release','Windows Desktop',$exe) $source
    Confirm-CampusCheck $proc 'export' ''
    if (-not (Test-Path -LiteralPath $exe)) { throw "Missing executable" }
    $proc = Start-CampusCheck 'lesson' @('--headless','-s','tests/lesson_test.gd') $root
    Confirm-CampusCheck $proc 'lesson' 'failed: 0'
    foreach ($kind in 'core','balance','defense','study') {
        $proc = Start-CampusCheck $kind @('--headless','-s',("tests/" + $kind + "_test.gd")) $root
        Confirm-CampusCheck $proc $kind 'failed: 0'
    }
    $proc = Start-CampusCheck 'events' @('--headless','--fixed-fps','20','-s','tests/incident_paths.gd') $root
    Confirm-CampusCheck $proc 'events' 'DONE event paths'
    $slot = 'p' + [guid]::NewGuid().ToString('N')
    foreach ($action in 'write','read') {
        $proc = Start-CampusCheck $action @('--headless','--main-pack',$exe,'-s',(Join-Path $PSScriptRoot 'resume_test.gd'),'--',$action,$slot) $release
        Confirm-CampusCheck $proc $action 'SAVE closing process|PASS restored after process exit'
    }
    $hostProc = Start-CampusCheck 'network-host' @('--headless','-s','tests/network_test.gd','--','host') $root
    Start-Sleep -Milliseconds 900
    $guestProc = Start-CampusCheck 'network-guest' @('--headless','-s','tests/network_test.gd','--','guest') $root
    Confirm-CampusCheck $hostProc 'network-host' 'PASS host step'
    Confirm-CampusCheck $guestProc 'network-guest' 'PASS guest step'
    $display = if ($Render) { @('--audio-driver','Dummy','--disable-vsync') } else { @('--headless') }
    $shared = @('--main-pack',$exe,'-s',$play,'--headless')
    if ($Render) {
        $proc = Start-CampusCheck 'mouse' (@('--main-pack',$exe,'-s',(Join-Path $PSScriptRoot 'mouse_test.gd')) + $display) $release
        Confirm-CampusCheck $proc 'mouse' 'MOUSE .*failed: 0'
    }
    $proc = Start-CampusCheck 'solo' (@('--main-pack',$exe,'-s',$play) + $display + @('--fixed-fps','20','--','--full')) $release
    Confirm-CampusCheck $proc 'solo' 'DONE solo'
    $hostProc = Start-CampusCheck 'host' ($shared + @('--max-fps','60','--','--host')) $release
    Start-Sleep -Milliseconds 1800
    $guestProc = Start-CampusCheck 'guest' ($shared + @('--max-fps','60','--','--guest')) $release
    Confirm-CampusCheck $hostProc 'host' 'DONE host'
    Confirm-CampusCheck $guestProc 'guest' 'DONE guest'
    $file = Join-Path $qa 'windows.log'
    $flags = if ($Render) { '--audio-driver Dummy' } else { '--headless' }
    $proc = Start-Process -FilePath $exe -WorkingDirectory $release -ArgumentList ($flags + ' --quit-after 120 --log-file "' + $file + '"') -WindowStyle Hidden -PassThru
    Confirm-CampusCheck $proc 'windows' 'Godot Engine'
    Write-Host "Playable build at $exe"
} finally {
    $env:CAMPUS_CHECK_DIR = $previousOutput
}
