# =============================================================================
#  vhdl-run-win.ps1 - compile every VHDL file in a project and simulate a testbench
#                 with NVC.  Part of the ECE 3561 tooling.
#
#  Windows twin of tooling/bin/vhdl-run (bash); keep the two in step.
#  Started through vhdl-run.cmd, which bypasses the PowerShell
#  execution policy.  Written for Windows PowerShell 5.1.
#
#  Usage:  vhdl-run [options] <testbench.vhd>      (vhdl-run --help for more)
# =============================================================================

$VhdlRunVersion = '1.0.0'
$ErrorActionPreference = 'Stop'

# ---- defaults ----------------------------------------------------------------
$Std         = '2019'    # VHDL standard handed to nvc --std
$StopTime    = '2000ns'   # safety net for testbenches with free-running clocks
$Top         = ''        # top-level entity; empty = last entity in the testbench
$Root        = ''        # project root; empty = auto-detect
$Wave        = $true
$OpenWave    = $false
$StopOnError = $false
$Relaxed     = $false
$Clean       = $false
$Target      = ''
$RootMarkers = @('vhdl_ls.toml')

function Show-Usage {
@'
vhdl-run - compile all VHDL files in a project and simulate a testbench (NVC)

Usage:
  vhdl-run [options] <testbench.vhd>
  vhdl-run --clean [file-or-folder]

Every .vhd/.vhdl file in the project is compiled (in whatever order works),
then the testbench is elaborated and simulated. The waveform is written to
waves\<testbench>.fst inside the project folder.

The project folder is the nearest folder, starting at the testbench and
moving up, that contains a vhdl_ls.toml file. If there is none, the
testbench's own folder is used.

Options:
  --stop-time=T     Stop the simulation at time T (default 2000ns; "none" = never)
  --top=NAME        Top-level entity (default: last entity in the testbench file)
  --std=YEAR        VHDL standard: 1993, 2000, 2002, 2008 or 2019 (default 2019)
  --root=DIR        Use DIR as the project folder instead of auto-detecting
  --no-wave         Do not write a waveform file
  --open            Open the waveform in the Surfer app when the run finishes
  --stop-on-error   Stop at the first failed assertion of severity error
                    (default: keep going, only severity failure stops)
  --relaxed         Relax some strict VHDL rules during analysis (nvc --relaxed)
  --clean           Delete the build folder and exit
  -h, --help        Show this help
  --version         Show the version

Options can also live in the testbench itself, on a comment line such as:
  -- vhdl-run: --stop-time=50us --top=my_tb
Options given on the command line win over the ones in the file.
'@ | Write-Host
}

# ---- output helpers ------------------------------------------------------------
function Step([string]$m) { Write-Host '==> ' -ForegroundColor Blue -NoNewline; Write-Host $m -ForegroundColor White }
function Info([string]$m) { Write-Host "    $m" }
function Ok([string]$m)   { Write-Host '[ OK ] ' -ForegroundColor Green -NoNewline; Write-Host $m }
function Warn([string]$m) { Write-Host '[WARN] ' -ForegroundColor Yellow -NoNewline; Write-Host $m }
function Fail([string]$m) { Write-Host '[FAIL] ' -ForegroundColor Red -NoNewline; Write-Host $m }
function Die([string]$m)  { Fail $m; exit 1 }

function Rel([string]$p) {
    $sep = [IO.Path]::DirectorySeparatorChar
    if ($p.StartsWith($Root + $sep, [StringComparison]::OrdinalIgnoreCase)) { return $p.Substring($Root.Length + 1) }
    return $p
}

# Run a native program, return @{ Code; Lines } with stdout+stderr merged, as
# plain text.  (Windows PowerShell 5.1 turns native stderr into error records
# when redirected, so this goes through System.Diagnostics.Process instead.)
function Invoke-Native([string]$exe, [string[]]$argList) {
    $psi = New-Object System.Diagnostics.ProcessStartInfo
    $psi.FileName = $exe
    $psi.Arguments = ($argList | ForEach-Object { Quote-Arg $_ }) -join ' '
    $psi.UseShellExecute = $false
    $psi.RedirectStandardOutput = $true
    $psi.RedirectStandardError = $true
    $psi.CreateNoWindow = $true
    $p = [System.Diagnostics.Process]::Start($psi)
    $errTask = $p.StandardError.ReadToEndAsync()
    $out = $p.StandardOutput.ReadToEnd()
    $p.WaitForExit()
    $text = $out + $errTask.Result
    $lines = @($text -split "`r?`n" | Where-Object { $_ -ne '' })
    return @{ Code = $p.ExitCode; Lines = $lines }
}

function Quote-Arg([string]$a) {
    if ($a -notmatch '[\s"]') { return $a }
    return '"' + ($a -replace '(\\*)"', '$1$1\"' -replace '(\\+)$', '$1$1') + '"'
}

# ---- option parsing ---------------------------------------------------------------
function Parse-Opt([string]$a) {
    switch -regex ($a) {
        '^--stop-time=(.*)$' { $script:StopTime = $Matches[1]; return $true }
        '^--top=(.*)$'       { $script:Top = $Matches[1]; return $true }
        '^--std=(.*)$'       { $script:Std = $Matches[1]; return $true }
        '^--root=(.*)$'      { $script:Root = $Matches[1]; return $true }
        '^--no-wave$'        { $script:Wave = $false; return $true }
        '^--wave$'           { $script:Wave = $true; return $true }
        '^--open$'           { $script:OpenWave = $true; return $true }
        '^--stop-on-error$'  { $script:StopOnError = $true; return $true }
        '^--relaxed$'        { $script:Relaxed = $true; return $true }
        '^--clean$'          { $script:Clean = $true; return $true }
        '^(-h|--help)$'      { Show-Usage; exit 0 }
        '^--version$'        { Write-Host "vhdl-run $VhdlRunVersion"; exit 0 }
        '^-'                 { Die "Unknown option '$a' (try vhdl-run --help)" }
    }
    return $false
}

$CliArgs = @($args)
foreach ($a in $CliArgs) {
    if (-not (Parse-Opt $a)) {
        if ($Target) { Die "Only one testbench file can be given (got '$Target' and '$a')" }
        $Target = $a
    }
}

# ---- find the project root -------------------------------------------------------
function Find-Root([string]$start) {
    $d = $start
    while ($d) {
        foreach ($m in $RootMarkers) { if (Test-Path -LiteralPath (Join-Path $d $m) -PathType Leaf) { return $d } }
        $parent = Split-Path -Parent $d
        if (-not $parent -or $parent -eq $d) { break }
        $d = $parent
    }
    return $start
}

if ($Target) {
    if (-not (Test-Path -LiteralPath $Target)) { Die "File not found: $Target" }
    $Target = (Resolve-Path -LiteralPath $Target).ProviderPath
    if (Test-Path -LiteralPath $Target -PathType Container) { $StartDir = $Target } else { $StartDir = Split-Path -Parent $Target }
} else {
    $StartDir = (Get-Location).ProviderPath
}
if ($Root) {
    if (-not (Test-Path -LiteralPath $Root -PathType Container)) { Die "Project folder not found: $Root" }
    $Root = (Resolve-Path -LiteralPath $Root).ProviderPath
} else {
    $Root = Find-Root $StartDir
}
$Root = $Root.TrimEnd('\', '/')
if (-not $Root) { $Root = [IO.Path]::DirectorySeparatorChar }
$Build = Join-Path $Root 'build'
$WorkLib = Join-Path $Build 'work'

# ---- --clean --------------------------------------------------------------------------
if ($Clean) {
    if (Test-Path -LiteralPath $Build) { Remove-Item -LiteralPath $Build -Recurse -Force }
    Ok "Removed $Build"
    exit 0
}

if (-not $Target) { Show-Usage; exit 1 }
if (Test-Path -LiteralPath $Target -PathType Container) { Die "'$Target' is a folder. Open the testbench file and run again." }
if ($Target -notmatch '\.vhdl?$') { Die "'$(Split-Path -Leaf $Target)' is not a VHDL file. Select the testbench (.vhd) editor tab and run again." }

# Options written inside the testbench ("-- vhdl-run: ...").  Applied first;
# the command line is re-applied on top so it wins.
$TbText = Get-Content -LiteralPath $Target
$FileOpts = @()
foreach ($line in $TbText) {
    if ($line -match '^\s*--\s*vhdl-run:\s*(.*)$') { $FileOpts += ($Matches[1].Trim() -split '\s+' | Where-Object { $_ }) }
}
if ($FileOpts.Count -gt 0) {
    foreach ($a in $FileOpts) {
        if (-not (Parse-Opt $a)) { Die "Bad option '$a' in a '-- vhdl-run:' line of $(Split-Path -Leaf $Target)" }
    }
    foreach ($a in $CliArgs) { [void](Parse-Opt $a) }
}

$NvcCmd = Get-Command nvc -CommandType Application -ErrorAction SilentlyContinue | Select-Object -First 1
if (-not $NvcCmd) { Die 'nvc was not found on your PATH. Run the ECE 3561 setup script (or see the setup guide), then restart VS Code.' }
$Nvc = $NvcCmd.Source

# ---- collect source files -----------------------------------------------------------
# Every .vhd/.vhdl under the project root, skipping build\, waves\ and hidden
# folders.  Packages first, the testbench last.
New-Item -ItemType Directory -Force -Path $Build | Out-Null

function Get-Sources([string]$dir) {
    foreach ($item in (Get-ChildItem -LiteralPath $dir -Force | Sort-Object Name)) {
        if ($item.PSIsContainer) {
            if ($item.Name -in @('build', 'waves') -or $item.Name.StartsWith('.')) { continue }
            Get-Sources $item.FullName
        } elseif ($item.Extension -in @('.vhd', '.vhdl')) {
            $item.FullName
        }
    }
}
$All = @(Get-Sources $Root)

function Strip-Comments($lines) { $lines | ForEach-Object { $_ -replace '--.*$', '' } }
$Pkgs = @(); $Others = @()
foreach ($f in $All) {
    if ($f -eq $Target) { continue }
    if (Strip-Comments (Get-Content -LiteralPath $f) | Where-Object { $_ -match '^\s*package\s+\w+\s+is' }) { $Pkgs += $f } else { $Others += $f }
}
$Files = @($Pkgs + $Others + $Target)

# ---- top-level entity --------------------------------------------------------------
if (-not $Top) {
    $ent = Strip-Comments $TbText | Where-Object { $_ -match '^\s*entity\s+\w+\s+is' } | Select-Object -Last 1
    if (-not $ent) { Die "No 'entity ... is' found in $(Split-Path -Leaf $Target). Is this the testbench? (or pass --top=NAME)" }
    [void]($ent -match '^\s*entity\s+(\w+)\s+is')
    $Top = $Matches[1]
}

# NVC's --work=NAME:PATH takes ';' instead of ':' on Windows (drive letters).
$WorkSep = if ([IO.Path]::DirectorySeparatorChar -eq '\') { ';' } else { ':' }
$NvcGlobal = @("--std=$Std", '--ieee-warnings=off-at-0', "--work=work$WorkSep$WorkLib")
$Rel = @(); if ($Relaxed) { $Rel = @('--relaxed') }

Write-Host ''
Step "Project:   $Root"
Info "Testbench: $(Rel $Target)   (top entity: $Top)"
Info "Standard:  VHDL-$Std    Stop time: $StopTime"

# ---- analysis ---------------------------------------------------------------------------
# Try everything; whatever fails is retried after the rest has compiled, until
# a full pass makes no progress.  (See the bash version for the reasoning.)
Step "Compiling $($Files.Count) file(s)"
if (Test-Path -LiteralPath $WorkLib) { Remove-Item -LiteralPath $WorkLib -Recurse -Force }

$Log = @()
$AnalysedOk = $false
$r = Invoke-Native $Nvc ($NvcGlobal + @('-a') + $Rel + $Files)
if ($r.Code -eq 0) {
    $AnalysedOk = $true
    $Log = $r.Lines
} else {
    if (Test-Path -LiteralPath $WorkLib) { Remove-Item -LiteralPath $WorkLib -Recurse -Force }
    $Pending = $Files
    $Errors = @{}
    while ($Pending.Count -gt 0) {
        $Next = @(); $Errors = [ordered]@{}; $Log = @()
        foreach ($f in $Pending) {
            $r = Invoke-Native $Nvc ($NvcGlobal + @('-a') + $Rel + @($f))
            if ($r.Code -eq 0) { $Log += $r.Lines } else { $Next += $f; $Errors[$f] = $r.Lines }
        }
        if ($Next.Count -eq $Pending.Count) { break }
        $Pending = $Next
    }
    if ($Next.Count -eq 0) {
        $AnalysedOk = $true
    } else {
        # Files with their own errors first, then files that only failed
        # because something they use did not compile.
        foreach ($f in $Errors.Keys) { if (-not ($Errors[$f] -match 'not found in library')) { $Log += $Errors[$f] } }
        foreach ($f in $Errors.Keys) { if ($Errors[$f] -match 'not found in library') { $Log += $Errors[$f] } }
    }
}

$Log | ForEach-Object { Write-Host $_ }
if (-not $AnalysedOk) {
    Write-Host ''
    Fail "Compilation failed in $($Pending.Count) file(s):"
    foreach ($f in $Pending) { Info (Rel $f) }
    Info 'Fix the first error above first; later errors are often caused by it.'
    Info "('design unit X not found' usually means the file defining X has an error.)"
    exit 1
}
Ok 'Compiled'

# ---- elaborate + run -----------------------------------------------------------------------
$RunOpts = @()
$HasStop = $StopTime -and $StopTime -ne 'none'
if ($HasStop) { $RunOpts += "--stop-time=$StopTime" }
if ($StopOnError) { $RunOpts += '--exit-severity=error' } else { $RunOpts += '--exit-severity=failure' }
$WaveFile = ''
if ($Wave) {
    $WaveDir = Join-Path $Root 'waves'
    New-Item -ItemType Directory -Force -Path $WaveDir | Out-Null
    $WaveFile = Join-Path $WaveDir "$Top.fst"
    if (Test-Path -LiteralPath $WaveFile) { Remove-Item -LiteralPath $WaveFile -Force }
    $RunOpts += @('--dump-arrays', "--wave=$WaveFile", '--format=fst')
}

Step "Simulating $Top"
$SimLog = Join-Path $Build 'simulation.log'
# Stream the output while also saving it, so long simulations show progress.
$ErrorActionPreference = 'Continue'
& $Nvc @NvcGlobal -e --jit --no-save $Top -r @RunOpts 2>&1 | ForEach-Object { "$_" } | Tee-Object -FilePath $SimLog | Write-Host
$rc = $LASTEXITCODE
$ErrorActionPreference = 'Stop'

$SimText = @(Get-Content -LiteralPath $SimLog -ErrorAction SilentlyContinue)
$NErr  = @($SimText | Where-Object { $_ -match '^\*\* Error:' }).Count
$NFail = @($SimText | Where-Object { $_ -match '^\*\* (Failure|Fatal):' }).Count
Write-Host ''
if ($rc -ne 0) {
    if ($NFail -gt 0 -or $NErr -gt 0) { Fail "Simulation stopped: $NFail failure(s), $NErr error(s) (see messages above)" }
    else { Fail "Elaboration or simulation failed (exit code $rc, see messages above)" }
} elseif ($NErr -gt 0) {
    Warn "Simulation finished with $NErr assertion error(s) (see messages above)"
} else {
    Ok 'Simulation finished'
}
if ($HasStop) { Info "Runs end at $StopTime at the latest. Need longer? Add '-- vhdl-run: --stop-time=10us' to the testbench." }
if ($WaveFile -and (Test-Path -LiteralPath $WaveFile)) {
    Info "Waveform:  $(Rel $WaveFile)"
    if ($OpenWave) {
        $surfer = Get-Command surfer -CommandType Application -ErrorAction SilentlyContinue | Select-Object -First 1
        if ($surfer) { Start-Process -FilePath $surfer.Source -ArgumentList (Quote-Arg $WaveFile) }
        else { Warn "The Surfer app was not found on your PATH; open $WaveFile yourself." }
    }
}

if ($rc -ne 0) { exit $rc }
if ($NErr -gt 0) { exit 2 }
exit 0
