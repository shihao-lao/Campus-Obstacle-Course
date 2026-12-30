# Build and exercise the Windows release from a fresh copy of runtime resources.
# .\tests\check_windows.ps1 -Godot 'C:\Godot\Godot_v4.8-stable_win64_console.exe' -Render
param(
    [Parameter(Mandatory=$true)][string]$Godot,
    [string]$Template,
    [string]$OutputDirectory,
    [switch]$Render
)
$ErrorActionPreference = 'Stop'
$engine = (Resolve-Path -LiteralPath $Godot).Path
$root = Split-Path -Parent $PSScriptRoot
$build = Join-Path $root 'build'
$qa = Join-Path $build 'standalone'
if (!$OutputDirectory) { $OutputDirectory = Join-Path $build 'windows' }
[IO.Directory]::CreateDirectory($qa) | Out-Null
[IO.Directory]::CreateDirectory($ExecutionContext.SessionState.Path.GetUnresolvedProviderPathFromPSPath($OutputDirectory)) | Out-Null
$release = (Resolve-Path -LiteralPath $OutputDirectory).Path
if (!(Test-Path -LiteralPath (Join-Path $build '.gdignore'))) {
    New-Item -ItemType File -Path (Join-Path $build '.gdignore') | Out-Null
}
$source = Join-Path $qa ('source-' + [guid]::NewGuid().ToString('N'))
New-Item -ItemType Directory -Path $source | Out-Null
$exe = Join-Path $release 'HUBU-Explore.exe'
function Invoke-HubuCheck {
    param([string]$Name,[string]$Program,[string]$Directory,[string[]]$Options,[string]$Expected)
    $log = Join-Path $qa ($Name + '.log')
    $arguments = @('--log-file',$log) + $Options
    $escaped = ($arguments | ForEach-Object { '"' + $_ + '"' }) -join ' '
    $proc = Start-Process -FilePath $Program -WorkingDirectory $Directory -ArgumentList $escaped -PassThru -WindowStyle Hidden
    if (!$proc.WaitForExit(900000)) {
        $proc.Kill()
        throw "$Name timed out"
    }
    $lines = Get-Content -LiteralPath $log -Encoding UTF8
    if ($proc.ExitCode -ne 0 -or !$lines -or ($lines -match 'ERROR:|WARNING:|^FAIL ') -or ($Expected -and !($lines -match $Expected))) {
        $lines | Select-Object -Last 15 | Write-Host
        throw "Check failed. See $log"
    }
    Write-Host "OK $Name" ($lines | Select-String '^HUBU (TITLE|PARK|PLAYTEST|VISUAL|ROUTE|KERB|ACTIONS|CHARACTER|QUALITY)')
}

try {
    foreach ($name in 'assets','scenes','scripts','shaders','project.godot','export_presets.cfg') {
        Copy-Item -LiteralPath (Join-Path $root $name) -Destination $source -Recurse
    }
    if ($Template) {
        $config = Join-Path $source 'export_presets.cfg'
        $custom = (Resolve-Path -LiteralPath $Template).Path.Replace('\','/')
        $preset = [IO.File]::ReadAllText($config).Replace('custom_template/release=""','custom_template/release="'+$custom+'"')
        [IO.File]::WriteAllText($config,$preset)
    }
    Invoke-HubuCheck 'import' $engine $source @('--headless','--import')
    Invoke-HubuCheck 'export' $engine $source @('--headless','--export-release','Windows Desktop',$exe)
    if (!(Test-Path -LiteralPath $exe)) { throw "Missing $exe" }
    $title = Join-Path $PSScriptRoot 'title_menu.gd'
    $prefs = (Join-Path $source 'test-title.cfg').Replace('\','/')
    $titleArgs = @('--fixed-fps','60','--main-pack',$exe,'-s',$title,'--',"config=$prefs")
    $titlePattern = 'HUBU TITLE checks: [1-9]\d* failed: 0'
    Invoke-HubuCheck 'title' $engine $release (@('--headless') + $titleArgs) $titlePattern
    Invoke-HubuCheck 'restart' $engine $release (@('--headless') + $titleArgs + @('verify')) $titlePattern
    $test = Join-Path $PSScriptRoot 'hubu_playtest.gd'
    Invoke-HubuCheck 'playtest' $engine $release @('--headless','--fixed-fps','60','--main-pack',$exe,'-s',$test,'--','campus-qa') 'HUBU PLAYTEST checks: [1-9]\d* failed: 0'
    # Exercise the embedded scripts and animation resources in the new binary.
    $courtChecks = [ordered]@{
        'campus_mobility' = '^MOBILITY [1-9]\d* checks failed=0'
        'ride_layout' = '^LAYOUT [1-9]\d* failed=0'
        'ride_alignment' = '^ALIGNMENT [1-9]\d* failed=0'
        'ride_session' = '^SESSION [1-9]\d* failed=0'
        'ride_contacts' = '^CONTACTS [1-9]\d* failed=0'
        'ride_terrain' = '^TERRAIN checks=[1-9]\d* failed=0'
        'ride_guards' = '^GUARDS [1-9]\d* failed=0'
        'ride_facade' = '^FACADE [1-9]\d* failed=0'
        'ride_reactions' = '^REACTIONS [1-9]\d* failed=0'
        'contact_motion' = '^MOTION [1-9]\d* failed=0'
        'campus_encounters' = '^ENCOUNTERS [1-9]\d* failed=0'
        'campus_storefront' = '^STOREFRONT [1-9]\d* failed=0'
        'three_rules' = '^RULES [1-9]\d* checks failed=0'
        'three_sim' = '^SIM [1-9]\d* checks failed=0'
        'three_jump' = '^JUMP [1-9]\d* checks failed=0'
        'three_moves' = '^MOVES [1-9]\d* checks failed=0'
        'three_court' = '^THREE checks [1-9]\d* failed 0'
        'three_demo' = '^DEMO [1-9]\d* checks [1-9]\d* failures 0'
        'pickup_court' = '^PICKUP checks: [1-9]\d* failed: 0'
        'park_checks' = '^HUBU PARK checks: [1-9]\d* failed: 0'
        'sports_interactions' = '^HUBU SPORTS checks: [1-9]\d* failed: 0'
        'semester_rules' = '^SEMESTER RULES [1-9]\d* failed=0'
        'semester_population' = '^POPULATION [1-9]\d* failed=0'
        'semester' = '^SEMESTER [1-9]\d* failed=0'
    }
    foreach ($case in $courtChecks.Keys) {
        $scriptPath = Join-Path $PSScriptRoot ($case + '.gd')
        $argsForCourt = @('--headless','--fixed-fps','60','--main-pack',$exe,'-s',$scriptPath,'--','campus-qa')
        Invoke-HubuCheck $case $engine $release $argsForCourt $courtChecks[$case]
        if ($case -eq 'three_moves') {
            Invoke-HubuCheck 'practice_moves' $engine $release ($argsForCourt + @('practice')) $courtChecks[$case]
        }
    }
    $direct = Join-Path $PSScriptRoot 'three_title.gd'
    Invoke-HubuCheck 'three_title' $engine $release @('--headless','--fixed-fps','60','--main-pack',$exe,'-s',$direct) '^DIRECT ENTRY [1-9]\d* checks failed=0'
    foreach ($kind in 'route','kerb','stride') {
        $controllerTest = Join-Path $PSScriptRoot ("character_$kind.gd")
        $expect = if ($kind -eq 'stride') { '^sprint .+planted=' } else { "HUBU $($kind.ToUpperInvariant()) checks: [1-9]\d* failed: 0" }
        Invoke-HubuCheck $kind $engine $release @('--headless','--fixed-fps','60','--main-pack',$exe,'-s',$controllerTest,'--','campus-qa') $expect
    }
    $actions = Join-Path $PSScriptRoot 'character_actions.gd'
    if (!$Render) {
        Invoke-HubuCheck 'actions' $engine $release @('--headless','--fixed-fps','60','--main-pack',$exe,'-s',$actions,'--','campus-qa') 'HUBU ACTIONS checks: [1-9]\d* failed: 0'
    }
    if ($Render) {
        $options = @('--audio-driver','Dummy','--position','-5100,-4200')
        Invoke-HubuCheck 'release' $exe $release ($options + @('--quit-after','205','--','campus-qa'))
        $titleShots = (Join-Path $qa 'title-views').Replace('\','/')
        $renderPrefs = (Join-Path $source 'render-title.cfg').Replace('\','/')
        $titleOptions = @('--resolution','1920x1080','--fixed-fps','60','--main-pack',$exe,'-s',$title,'--',"config=$renderPrefs","shots=$titleShots")
        Invoke-HubuCheck 'title-render' $engine $release ($options + $titleOptions) $titlePattern
        Invoke-HubuCheck 'title-restart' $engine $release ($options + $titleOptions + @('verify')) $titlePattern
        $walk = Join-Path $PSScriptRoot 'hubu_walk.gd'
        $shots = (Join-Path $qa 'views').Replace('\','/')
        $capture = @('--main-pack',$exe,'--resolution','1920x1080','--disable-vsync','-s',$walk,'--','campus-qa',"shots=$shots")
        Invoke-HubuCheck 'views' $engine $release ($options + $capture) 'HUBU VISUAL failed: 0'
        $actorShots = (Join-Path $qa 'character').Replace('\','/')
        $avatar = Join-Path $PSScriptRoot 'character_views.gd'
        $actorOptions = $options + @('--main-pack',$exe,'--resolution','1600x900','--disable-vsync','--fixed-fps','60','-s')
        Invoke-HubuCheck 'actor' $engine $release ($actorOptions + @($avatar,'--','campus-qa',"shots=$actorShots")) 'HUBU CHARACTER failed=false'
        Invoke-HubuCheck 'actions' $engine $release ($actorOptions + @($actions,'--','campus-qa',"shots=$actorShots")) 'HUBU ACTIONS checks: [1-9]\d* failed: 0'
        $qualityTest = Join-Path $PSScriptRoot 'hubu_quality.gd'
        $switches = @('--main-pack',$exe,'--resolution','1920x1080','--disable-vsync','-s',$qualityTest,'--','campus-qa')
        Invoke-HubuCheck 'quality' $engine $release ($options + $switches) 'HUBU QUALITY 12 switches and resume passed'
    }
    Write-Host "Windows release ready at $exe"
} finally {
    $resolved = (Resolve-Path -LiteralPath $source).Path
    $qaPath = (Resolve-Path -LiteralPath $qa).Path
    if ($resolved -eq $source -and (Split-Path -Parent $resolved) -eq $qaPath -and
        (Split-Path -Leaf $resolved) -match '^source-[a-f0-9]{32}$' -and
        $resolved.StartsWith($root+'\',[StringComparison]::OrdinalIgnoreCase) -and
        !((Get-Item -LiteralPath $resolved -Force).Attributes -band [IO.FileAttributes]::ReparsePoint)) {
        Remove-Item -LiteralPath $resolved -Recurse -Force
    }
}
