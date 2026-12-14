# =============================================================================
#  ECE 3561 - VHDL toolchain setup for Windows 10/11
#
#  Installs (asking first; the default answer is shown in capitals):
#    - NVC                 (VHDL compiler + simulator)
#    - Visual Studio Code  (+ VHDL-LS, Surfer and Task Buttons extensions)
#    - Surfer              (standalone waveform viewer app)
#    - vhdl_ls             (language server, only for non-VS Code editors)
#    - vhdl-run            (the "simulate" script used by the VS Code tasks)
#  and creates a projects folder with ready-to-use project folders.
#
#  Start it by double-clicking setup-windows.cmd.  No admin rights are needed:
#  the tools go into %LOCALAPPDATA%\Programs\ECE3561 (or a folder the user
#  picks) and the user's PATH, and VS Code uses its per-user installer.  The
#  chosen folder is remembered (ECE3561_TOOLS variable) for the next run.
#
#  Run it again at any time to update everything.  Nothing is pinned: NVC,
#  Surfer, vhdl_ls and VS Code are always fetched from their "latest release"
#  pages, so this script should not need updating for new versions.  The
#  download locations are all in the CONFIG block below.
#
#  Written for Windows PowerShell 5.1 (built into Windows).
# =============================================================================
[CmdletBinding()]
param(
    [switch]$Yes,              # accept every default without asking
    [string]$InstallDir = '',  # tools folder (default %LOCALAPPDATA%\Programs\ECE3561)
    [string]$Projects = ''     # projects folder (default %USERPROFILE%\ece-3561-projects)
)

# ---- CONFIG -------------------------------------------------------------------
$NvcReleaseApi    = 'https://api.github.com/repos/nickg/nvc/releases/latest'
$SurferReleaseApi = 'https://gitlab.com/api/v4/projects/surfer-project%2Fsurfer/releases/permalink/latest'
$VhdlLsZipUrl     = 'https://github.com/VHDL-LS/rust_hdl/releases/latest/download/vhdl_ls-x86_64-pc-windows-msvc.zip'
$VsCodeUrlBase    = 'https://update.code.visualstudio.com/latest'   # + /win32-<arch>[-user]/stable
$VsCodeExtensions = @('hbohlin.vhdl-ls', 'surfer-project.surfer', 'spencerwmiles.vscode-task-buttons')
$ProjectNames     = @('project1', 'project2', 'project3')
# -------------------------------------------------------------------------------

$ErrorActionPreference = 'Stop'
$ProgressPreference = 'SilentlyContinue'      # makes Invoke-WebRequest much faster
[Net.ServicePointManager]::SecurityProtocol = [Net.ServicePointManager]::SecurityProtocol -bor [Net.SecurityProtocolType]::Tls12

$Here = Split-Path -Parent $MyInvocation.MyCommand.Path
if (-not (Test-Path (Join-Path $Here 'bin\vhdl-run.cmd')) -or -not (Test-Path (Join-Path $Here 'template\project'))) {
    Write-Host 'Run this script from inside the ECE 3561 tooling folder (bin\ and template\ must be next to it).' -ForegroundColor Red
    exit 1
}

# ---- helpers --------------------------------------------------------------------
function Section([string]$m) { Write-Host ''; Write-Host "== $m ==" -ForegroundColor Cyan }
function Ok([string]$m)      { Write-Host '[ OK ] ' -ForegroundColor Green -NoNewline; Write-Host $m }
function Note([string]$m)    { Write-Host "       $m" }
function Warn([string]$m)    { Write-Host '[WARN] ' -ForegroundColor Yellow -NoNewline; Write-Host $m }
function Err([string]$m)     { Write-Host '[FAIL] ' -ForegroundColor Red -NoNewline; Write-Host $m }
$Summary = New-Object System.Collections.Generic.List[string]

function Ask([string]$q, [bool]$default = $true) {
    $hint = if ($default) { '[Y/n]' } else { '[y/N]' }
    if ($Yes) { Write-Host "? $q $hint $(if ($default) {'Y'} else {'N'})"; return $default }
    while ($true) {
        $r = (Read-Host "? $q $hint").Trim()
        if ($r -eq '') { return $default }
        if ($r -match '^(y|yes)$') { return $true }
        if ($r -match '^(n|no)$')  { return $false }
    }
}

function Ask-Value([string]$q, [string]$default) {
    if ($Yes) { return $default }
    $r = (Read-Host "? $q [$default]").Trim()
    if ($r -eq '') { return $default } else { return $r }
}

function Download([string]$url, [string]$dest) {
    Note "Downloading $url"
    Invoke-WebRequest -Uri $url -OutFile $dest -UseBasicParsing
}

function New-TempDir {
    $d = Join-Path ([IO.Path]::GetTempPath()) ('ece3561-' + [guid]::NewGuid().ToString('N').Substring(0, 8))
    New-Item -ItemType Directory -Path $d | Out-Null
    return $d
}

# PATH editing through the registry keeps %VARIABLES% in existing entries intact
# (Environment.SetEnvironmentVariable would expand them).
$EnvKey = 'HKCU:\Environment'

function Add-ToPath([string]$dir) {
    $key = Get-Item -Path $EnvKey
    $cur = $key.GetValue('Path', '', 'DoNotExpandEnvironmentNames')
    $parts = @($cur -split ';' | Where-Object { $_ -ne '' })
    if ($parts | Where-Object { $_.TrimEnd('\') -ieq $dir.TrimEnd('\') }) { return }
    $new = (@($parts) + $dir) -join ';'
    Set-ItemProperty -Path $EnvKey -Name 'Path' -Value $new -Type ExpandString
    Note "Added to your PATH: $dir"
}

function Remove-PathEntriesUnder([string]$dir) {
    $key = Get-Item -Path $EnvKey
    $cur = $key.GetValue('Path', '', 'DoNotExpandEnvironmentNames')
    $parts = @($cur -split ';' | Where-Object { $_ -ne '' })
    $keep = @($parts | Where-Object { -not ((Is-Under $_ $dir) -or ($_.TrimEnd('\') -ieq $dir.TrimEnd('\'))) })
    if ($keep.Count -ne $parts.Count) {
        Set-ItemProperty -Path $EnvKey -Name 'Path' -Value ($keep -join ';') -Type ExpandString
        Note "Removed the old folder $dir from your PATH."
    }
}

function Refresh-SessionPath {
    $m = [Environment]::GetEnvironmentVariable('Path', 'Machine')
    $u = [Environment]::GetEnvironmentVariable('Path', 'User')
    $env:Path = "$m;$u"
}

function Find-Exe([string]$name) {
    $c = Get-Command $name -CommandType Application -ErrorAction SilentlyContinue | Select-Object -First 1
    if ($c) { return $c.Source } else { return $null }
}

function Is-Under([string]$path, [string]$dir) {
    if (-not $path) { return $false }
    return $path.StartsWith($dir.TrimEnd('\') + '\', [StringComparison]::OrdinalIgnoreCase)
}

function New-Shortcut([string]$lnk, [string]$target) {
    $ws = New-Object -ComObject WScript.Shell
    $s = $ws.CreateShortcut($lnk)
    $s.TargetPath = $target
    $s.WorkingDirectory = Split-Path -Parent $target
    $s.Save()
}

$StartMenu = Join-Path $env:APPDATA 'Microsoft\Windows\Start Menu\Programs'

Write-Host 'ECE 3561 - VHDL tools setup (Windows)' -ForegroundColor White
Write-Host 'No admin rights are needed. Each step asks first; just press Enter to'
Write-Host 'accept the default (the capital letter, or the value in [brackets]).'

# ---- install folder -------------------------------------------------------------
# Default: the folder used last time (remembered in ECE3561_TOOLS), otherwise
# the standard per-user programs folder.  A folder the user types gets an
# ECE3561 subfolder, so picking e.g. H:\ does not scatter files over H:\.
Section 'Install folder'
$DefaultRoot = Join-Path $env:LOCALAPPDATA 'Programs\ECE3561'
$PrevRoot = [Environment]::GetEnvironmentVariable('ECE3561_TOOLS', 'User')
if ($InstallDir) { $suggest = $InstallDir } elseif ($PrevRoot) { $suggest = $PrevRoot } else { $suggest = $DefaultRoot }
Note 'The suggested folder is fine for almost everyone. Only change it if you'
Note 'need the tools on a specific drive or folder (for example a lab PC drive that'
Note 'is kept between logins).'
while ($true) {
    $answer = Ask-Value 'Install the tools in' $suggest
    $answer = [Environment]::ExpandEnvironmentVariables($answer.Trim().Trim('"'))
    try {
        if (-not [IO.Path]::IsPathRooted($answer)) { throw 'Please give a full path, such as D:\Tools.' }
        $InstallRoot = [IO.Path]::GetFullPath($answer).TrimEnd('\')
        if ((Split-Path -Leaf $InstallRoot) -ine 'ECE3561') { $InstallRoot = Join-Path $InstallRoot 'ECE3561' }
        New-Item -ItemType Directory -Force -Path $InstallRoot | Out-Null
        $probe = Join-Path $InstallRoot '.write-test'
        Set-Content -Path $probe -Value 'ok'
        Remove-Item -Force $probe
        break
    } catch {
        Err "Cannot use that folder: $($_.Exception.Message)"
        if ($Yes) { exit 1 }
    }
}
Ok "Installing into $InstallRoot"
# Moving to a new folder: take the old one off the PATH so it cannot shadow the
# new install.  (Its files are left alone; the student can delete them.)
if ($PrevRoot -and ($PrevRoot.TrimEnd('\') -ine $InstallRoot) -and (Test-Path $EnvKey)) {
    Remove-PathEntriesUnder $PrevRoot
    Refresh-SessionPath
    Note "The previous install in $PrevRoot is no longer used; you may delete that folder."
}
[Environment]::SetEnvironmentVariable('ECE3561_TOOLS', $InstallRoot, 'User')

# ---- 1. NVC ------------------------------------------------------------------------
# The NVC .msi is a per-machine installer, which needs admin rights.  Instead
# of running it, we unpack it with "msiexec /a" (an administrative image),
# which needs no admin rights, and put the files in our own folder.
Section 'NVC (VHDL simulator)'
$NvcDir = Join-Path $InstallRoot 'nvc'
function Install-Nvc {
    $rel = Invoke-RestMethod -Uri $NvcReleaseApi -UseBasicParsing
    $asset = $rel.assets | Where-Object { $_.name -like '*.msi' } | Select-Object -First 1
    if (-not $asset) { throw "No Windows installer (.msi) found in the latest NVC release ($($rel.tag_name))." }
    $tmp = New-TempDir
    try {
        $msi = Join-Path $tmp $asset.name
        Download $asset.browser_download_url $msi
        $img = Join-Path $tmp 'image'
        Note 'Unpacking...'
        $p = Start-Process -FilePath 'msiexec.exe' -ArgumentList @('/a', "`"$msi`"", '/qn', "TARGETDIR=`"$img`"") -Wait -PassThru
        if ($p.ExitCode -ne 0) { throw "msiexec /a failed with exit code $($p.ExitCode)." }
        $exe = Get-ChildItem -Path $img -Recurse -Filter 'nvc.exe' | Select-Object -First 1
        if (-not $exe) { throw 'nvc.exe was not found in the unpacked installer.' }
        $nvcRoot = Split-Path -Parent $exe.DirectoryName        # folder holding bin\, lib\, ...
        if (Test-Path $NvcDir) { Remove-Item -Recurse -Force $NvcDir }
        Move-Item -Path $nvcRoot -Destination $NvcDir
    } finally {
        Remove-Item -Recurse -Force $tmp -ErrorAction SilentlyContinue
    }
    Add-ToPath (Join-Path $NvcDir 'bin')
    $env:Path = (Join-Path $NvcDir 'bin') + ';' + $env:Path
}

$nvc = Find-Exe 'nvc'
$doNvc = $false
if ($nvc -and (Is-Under $nvc $InstallRoot)) {
    Ok "NVC installed: $((& $nvc --version | Select-Object -First 1))"
    $doNvc = Ask 'Update NVC to the latest version?' $true
} elseif ($nvc) {
    Ok "NVC found (installed separately): $nvc"
    Note "$((& $nvc --version | Select-Object -First 1)). Leaving it alone."
    $Summary.Add("NVC: existing install at $nvc")
} else {
    $doNvc = Ask 'Install NVC?' $true
    if (-not $doNvc) { Warn 'Skipped NVC. You cannot simulate without it.'; $Summary.Add('NVC: skipped') }
}
if ($doNvc) {
    try {
        Install-Nvc
        $v = & (Join-Path $NvcDir 'bin\nvc.exe') --version | Select-Object -First 1
        Ok "NVC ready: $v"
        $Summary.Add("NVC: $v")
    } catch {
        Err "NVC install failed: $($_.Exception.Message)"
        $Summary.Add('NVC: FAILED')
    }
}

# ---- 2. VS Code ----------------------------------------------------------------------
Section 'Visual Studio Code (editor)'
function Find-Code {
    $c = Find-Exe 'code.cmd'
    if ($c) { return $c }
    foreach ($d in @("$env:LOCALAPPDATA\Programs\Microsoft VS Code", "$env:ProgramFiles\Microsoft VS Code")) {
        $p = Join-Path $d 'bin\code.cmd'
        if (Test-Path $p) { return $p }
    }
    return $null
}
$Code = Find-Code
$UseVsCode = $false
if ($Code) {
    Ok 'VS Code found'
    $UseVsCode = $true
} else {
    Note 'VS Code is the recommended editor for this class (you may use another one).'
    if (Ask 'Install VS Code?' $true) {
        try {
            $arch = if ($env:PROCESSOR_ARCHITECTURE -eq 'ARM64') { 'arm64' } else { 'x64' }
            $flavor = "win32-$arch-user"
            $tmp = New-TempDir
            $setup = Join-Path $tmp 'VSCodeSetup.exe'
            Download "$VsCodeUrlBase/$flavor/stable" $setup
            Note 'Installing (this takes a minute)...'
            $p = Start-Process -FilePath $setup -ArgumentList '/VERYSILENT /NORESTART /MERGETASKS=!runcode,addcontextmenufiles,addcontextmenufolders,associatewithfiles,addtopath' -Wait -PassThru
            Remove-Item -Recurse -Force $tmp -ErrorAction SilentlyContinue
            if ($p.ExitCode -ne 0) { throw "installer exit code $($p.ExitCode)" }
            Refresh-SessionPath
            $Code = Find-Code
            if (-not $Code) { throw 'installed, but code.cmd was not found' }
            Ok 'VS Code installed'
            $UseVsCode = $true
        } catch {
            Err "VS Code install failed: $($_.Exception.Message)"
            Note 'You can install it yourself from https://code.visualstudio.com and run this script again.'
        }
    } else {
        Note 'OK, no VS Code. You can simulate from a terminal with: vhdl-run <testbench.vhd>'
    }
}

if ($UseVsCode) {
    Note 'Extensions: VHDL-LS (error checking), Surfer (waveforms in VS Code),'
    Note '            Task Buttons (the Simulate button).'
    if (Ask 'Install/update the VS Code extensions for this class?' $true) {
        foreach ($e in $VsCodeExtensions) {
            $out = & cmd.exe /d /c "`"$Code`" --install-extension $e --force 2>&1"
            if ($LASTEXITCODE -eq 0) { Ok "Extension $e" }
            else { Err "Could not install extension $e (try from the Extensions panel)"; $out | ForEach-Object { Note "$_" } }
        }
        $Summary.Add('VS Code: with class extensions')
    } else {
        $Summary.Add('VS Code: extensions skipped')
    }
} else {
    $Summary.Add('VS Code: not installed')
}

# ---- 3. Surfer app ---------------------------------------------------------------------
Section 'Surfer (standalone waveform viewer)'
$SurferDir = Join-Path $InstallRoot 'surfer'
if ($UseVsCode) {
    Note 'The Surfer VS Code extension already shows waveforms inside VS Code.'
    Note 'The standalone app is optional (bigger window, works without VS Code).'
}
$surfer = Find-Exe 'surfer'
$doSurfer = $false
if ($surfer -and (Is-Under $surfer $InstallRoot)) {
    Ok 'Surfer installed'
    $doSurfer = Ask 'Update Surfer to the latest version?' $true
} elseif ($surfer) {
    Ok "Surfer found (installed separately): $surfer"
    $Summary.Add("Surfer app: existing install at $surfer")
} else {
    $doSurfer = Ask 'Install the Surfer app?' $true
    if (-not $doSurfer) { $Summary.Add('Surfer app: skipped') }
}
if ($doSurfer) {
    try {
        $rel = Invoke-RestMethod -Uri $SurferReleaseApi -UseBasicParsing
        $link = $rel.assets.links | Where-Object { $_.name -like 'surfer_win*.zip' } | Select-Object -First 1
        if (-not $link) { throw "No Windows download found in Surfer release $($rel.tag_name)." }
        $tmp = New-TempDir
        $zip = Join-Path $tmp 'surfer.zip'
        Download $link.url $zip
        Expand-Archive -Path $zip -DestinationPath (Join-Path $tmp 'x') -Force
        $exe = Get-ChildItem -Path (Join-Path $tmp 'x') -Recurse -Filter 'surfer.exe' | Select-Object -First 1
        if (-not $exe) { throw 'surfer.exe not found in the download.' }
        if (Test-Path $SurferDir) { Remove-Item -Recurse -Force $SurferDir }
        Move-Item -Path $exe.DirectoryName -Destination $SurferDir
        Remove-Item -Recurse -Force $tmp -ErrorAction SilentlyContinue
        Add-ToPath $SurferDir
        $env:Path = "$SurferDir;$env:Path"
        New-Shortcut (Join-Path $StartMenu 'Surfer.lnk') (Join-Path $SurferDir 'surfer.exe')
        Ok "Surfer $($rel.tag_name) installed (Start menu: Surfer)"
        $Summary.Add("Surfer app: $($rel.tag_name)")
    } catch {
        Err "Surfer install failed: $($_.Exception.Message)"
        $Summary.Add('Surfer app: FAILED')
    }
}

# ---- 4. vhdl_ls (other editors only) ----------------------------------------------------
Section 'VHDL-LS language server (for editors other than VS Code)'
$VhdlLsDir = Join-Path $InstallRoot 'vhdl_ls'
if ($UseVsCode) {
    Note 'Not needed: the VS Code VHDL-LS extension includes it. Skipping.'
} elseif (Ask 'Install the vhdl_ls language server for your editor?' $true) {
    try {
        $tmp = New-TempDir
        $zip = Join-Path $tmp 'vhdl_ls.zip'
        Download $VhdlLsZipUrl $zip
        Expand-Archive -Path $zip -DestinationPath (Join-Path $tmp 'x') -Force
        $exe = Get-ChildItem -Path (Join-Path $tmp 'x') -Recurse -Filter 'vhdl_ls.exe' | Select-Object -First 1
        if (-not $exe) { throw 'vhdl_ls.exe not found in the download.' }
        if (Test-Path $VhdlLsDir) { Remove-Item -Recurse -Force $VhdlLsDir }
        # keep bin\ and vhdl_libraries\ together; vhdl_ls looks for the libraries next to bin\
        Move-Item -Path (Split-Path -Parent $exe.DirectoryName) -Destination $VhdlLsDir
        Remove-Item -Recurse -Force $tmp -ErrorAction SilentlyContinue
        Add-ToPath (Join-Path $VhdlLsDir 'bin')
        Ok "vhdl_ls installed: $VhdlLsDir\bin\vhdl_ls.exe"
        $Summary.Add('vhdl_ls: installed')
    } catch {
        Err "vhdl_ls install failed: $($_.Exception.Message)"
        $Summary.Add('vhdl_ls: FAILED')
    }
}

# ---- 5. vhdl-run --------------------------------------------------------------------------
Section 'vhdl-run (compile + simulate script)'
Note 'This is the command the VS Code Simulate button runs.'
$BinDir = Join-Path $InstallRoot 'bin'
$vr = Find-Exe 'vhdl-run.cmd'
if ($vr -and -not (Is-Under $vr $InstallRoot)) {
    Ok "vhdl-run found (installed separately): $vr"
    $Summary.Add("vhdl-run: existing install at $vr")
} elseif (Ask "Install vhdl-run to $BinDir?" $true) {
    New-Item -ItemType Directory -Force -Path $BinDir | Out-Null
    Copy-Item -Force (Join-Path $Here 'bin\vhdl-run.cmd') $BinDir
    Copy-Item -Force (Join-Path $Here 'bin\vhdl-run-win.ps1') $BinDir
    # A copy of the project template, for setting up new projects later.
    $tpl = Join-Path $InstallRoot 'template'
    if (Test-Path $tpl) { Remove-Item -Recurse -Force $tpl }
    Copy-Item -Recurse (Join-Path $Here 'template') $tpl
    Add-ToPath $BinDir
    $env:Path = "$BinDir;$env:Path"
    Ok "Installed $BinDir\vhdl-run.cmd"
    $Summary.Add("vhdl-run: $BinDir")
} else {
    $Summary.Add('vhdl-run: skipped (the Simulate button will not work)')
}

# Tell running programs (Explorer, new terminals) that PATH changed.
# SetEnvironmentVariable broadcasts WM_SETTINGCHANGE; it also leaves a handy
# variable pointing at the install folder.
[Environment]::SetEnvironmentVariable('ECE3561_TOOLS', $InstallRoot, 'User')

# ---- 6. Project folders ---------------------------------------------------------------------
Section 'Project folders'
$ProjectsDir = ''
function Copy-Template([string]$dest) {
    New-Item -ItemType Directory -Force -Path (Join-Path $dest '.vscode') | Out-Null
    foreach ($f in @('vhdl_ls.toml', '.vscode\tasks.json', '.vscode\settings.json', '.vscode\extensions.json')) {
        $target = Join-Path $dest $f
        if (Test-Path $target) { Note "kept existing $target" }
        else { Copy-Item (Join-Path $Here "template\project\$f") $target }
    }
}
if (Ask 'Create the class project folders?' $true) {
    $default = if ($Projects) { $Projects } else { Join-Path $env:USERPROFILE 'ece-3561-projects' }
    $ProjectsDir = Ask-Value 'Where should they go?' $default
    $ProjectsDir = [Environment]::ExpandEnvironmentVariables($ProjectsDir)
    New-Item -ItemType Directory -Force -Path $ProjectsDir | Out-Null
    foreach ($p in @('example') + $ProjectNames) { Copy-Template (Join-Path $ProjectsDir $p) }
    foreach ($f in Get-ChildItem (Join-Path $Here 'template\example') -Filter '*.vhd') {
        $target = Join-Path $ProjectsDir "example\$($f.Name)"
        if (-not (Test-Path $target)) { Copy-Item $f.FullName $target }
    }
    Ok "Projects folder: $ProjectsDir  (example, $($ProjectNames -join ', '))"
    $Summary.Add("Projects: $ProjectsDir")
} else {
    Note 'To set up a project yourself, copy the files in template\project into it.'
}

# ---- 7. Self-test ------------------------------------------------------------------------------
Section 'Self-test'
$vr = Find-Exe 'vhdl-run.cmd'
if ((Find-Exe 'nvc') -and $vr) {
    $t = New-TempDir
    Copy-Item (Join-Path $Here 'template\project\vhdl_ls.toml') $t
    Copy-Item (Join-Path $Here 'template\example\*.vhd') $t
    $out = & cmd.exe /d /c "`"$vr`" `"$t\counter_tb.vhd`" 2>&1"
    if ($LASTEXITCODE -eq 0) {
        Ok 'Compiled and simulated the example counter. Everything works.'
        $Summary.Add('Self-test: PASSED')
    } else {
        Err 'The example simulation failed:'
        $out | ForEach-Object { Note "$_" }
        $Summary.Add('Self-test: FAILED (see above)')
    }
    Remove-Item -Recurse -Force $t -ErrorAction SilentlyContinue
} else {
    Warn 'Skipped: NVC or vhdl-run is not installed.'
}

# ---- summary --------------------------------------------------------------------------------------
Section 'Summary'
foreach ($s in $Summary) { Note $s }
Write-Host ''
Write-Host 'Next steps' -ForegroundColor White
Write-Host '  1. Close and reopen VS Code and any terminals, so they see the new PATH.'
Write-Host '  2. In VS Code: File > Open Folder... and pick ONE project folder'
Write-Host "     (e.g. $(if ($ProjectsDir) { "$ProjectsDir\example" } else { 'your project folder' })), not the folder above it."
Write-Host '  3. Open the testbench (counter_tb.vhd) and click "Simulate" in the status bar,'
Write-Host '     or press Ctrl+Shift+B. Then click waves\counter_tb.fst to view the waveform.'
Write-Host '  Run this script again any time to update the tools.'

if ($UseVsCode -and $ProjectsDir) {
    if (Ask 'Open the example project in VS Code now?' $true) {
        # A fresh process gets the updated PATH; VS Code inherits it.
        Start-Process -FilePath 'cmd.exe' -ArgumentList @('/d', '/c', "`"`"$Code`" `"$ProjectsDir\example`" `"$ProjectsDir\example\counter_tb.vhd`"`"") -WindowStyle Hidden
    }
}
