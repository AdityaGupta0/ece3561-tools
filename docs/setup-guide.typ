// ECE 3561 - VHDL tools setup and usage guide.
// Build:  typst compile setup-guide.typ      (produces setup-guide.pdf)
// Fonts: Noto Sans (body) and Plus Jakarta Sans (headings) must be installed, e.g.
//   brew install --cask font-noto-sans font-plus-jakarta-sans
// Code uses DejaVu Sans Mono, which is bundled with Typst.

#let course = "ECE 3561"
#let accent = rgb("#bb0000")
#let body-font = "Noto Sans"
#let head-font = "Plus Jakarta Sans"
#let mono-font = "DejaVu Sans Mono"

#set document(title: course + " VHDL Tools Guide")
#set page(
  paper: "us-letter",
  margin: (x: 1in, y: 0.9in),
  numbering: "1",
  header: context {
    if here().page() > 1 [
      #set text(size: 8pt, fill: luma(120))
      #course VHDL Tools Guide #h(1fr) NVC #sym.dot Surfer #sym.dot VHDL-LS #sym.dot VS Code
    ]
  },
)
#set text(font: body-font, size: 10pt)
#set par(justify: false, leading: 0.68em, spacing: 1.15em)
#set heading(numbering: "1.1")
#show heading: set text(font: head-font, weight: "semibold")
#show heading.where(level: 1): it => {
  pagebreak(weak: true)
  set text(size: 20pt, fill: accent)
  block(below: 1em, it)
}
#show heading.where(level: 2): set text(size: 13.5pt)
#show heading.where(level: 2): set block(above: 1.6em, below: 0.8em)
#show heading.where(level: 3): set text(size: 11pt)

// Code: grey rounded boxes, both inline and as blocks.
#show raw: set text(font: mono-font, size: 8.6pt)
#show raw.where(block: false): it => box(
  fill: luma(234), radius: 2pt,
  inset: (x: 3pt, y: 0pt), outset: (y: 3pt),
  it,
)
#show raw.where(block: true): it => block(
  fill: luma(242), radius: 5pt, inset: (x: 12pt, y: 10pt), width: 100%, breakable: false, it,
)
#show link: set text(fill: rgb("#1a5fb4"))
#set list(indent: 0.6em)
#set enum(indent: 0.6em)
#set table(stroke: 0.5pt + luma(200), inset: 6pt)
#show table.cell.where(y: 0): set text(font: head-font, weight: "semibold")

// ---- helpers ------------------------------------------------------------------
// Callout: a softly tinted card with a small coloured label on top.
#let callout(label, color, body) = block(
  width: 100%, inset: (x: 12pt, top: 9pt, bottom: 11pt), radius: 6pt,
  fill: color.lighten(91%), stroke: 0.6pt + color.lighten(65%),
  breakable: false,
  {
    box(
      fill: color, radius: 3pt, inset: (x: 5pt, y: 2.5pt),
      text(font: head-font, size: 7.5pt, weight: "bold", fill: white, tracking: 0.06em, upper(label)),
    )
    v(5pt, weak: true)
    body
  },
)
// One callout style for the whole guide: light blue.
#let note(body) = callout("Note", rgb("#3b8fd9"), body)
#let kbd(..keys) = keys.pos().map(k => box(
  inset: (x: 3pt, y: 0pt), outset: (y: 2.5pt), radius: 2pt,
  stroke: 0.6pt + luma(150), fill: white,
  text(font: mono-font, size: 8pt, k),
)).join([+])
#let menu(..items) = items.pos().map(i => text(weight: "semibold", i)).join([ #sym.arrow.r ])

// ---- title page -------------------------------------------------------------------
#page(numbering: none, header: none)[
  #v(2.2in)
  #text(font: head-font, size: 13pt, fill: accent, weight: "semibold")[#course #sym.dot Digital Design]
  #v(0.3em)
  #text(font: head-font, size: 32pt, weight: "semibold")[VHDL Tools Guide]
  #v(0.2em)
  #text(size: 14pt, fill: luma(80))[Installing and using NVC, Surfer and VHDL-LS with VS Code]
  #v(1.5em)
  #line(length: 100%, stroke: 1pt + accent)
  #v(2.5em)
  #outline(title: none, depth: 1, indent: auto)
]

= Overview <overview>

This class uses a small set of free, open-source tools that run on Windows, macOS and Linux. They replace Xilinx ISE, which only runs on Windows, is an awful piece of software, and is no longer maintained.

#table(
  columns: (auto, auto, 1fr),
  table.header[Job][Tool][Notes],
  [Edit VHDL], [*VS Code*], [Recommended editor. Any editor works; see @other-editors.],
  [Check code as you type], [*VHDL-LS*], [Underlines errors, go-to-definition, hover info. Installed as a VS Code extension.],
  [Compile and simulate], [*NVC*], [Fast VHDL compiler and simulator, used from the command line.],
  [View waveforms], [*Surfer*], [Opens the `.fst` waveform files NVC writes. Works inside VS Code (extension) or as an app.],
  [One-click simulate], [*vhdl-run*], [A bespoke class script that compiles every file in your project and runs the testbench. The VS Code *Simulate* button calls it.],
)

== What the setup scripts do

The `ece3561-tools` zip has a setup script for Windows and one for macOS
(Linux users follow the steps in @linux). Each script:

+ asks before every step (press #kbd("Enter") to accept the suggested answer;
  the capital letter in `[Y/n]` is the default),
+ installs NVC, VS Code with three extensions (VHDL-LS, Surfer, Task Buttons),
  the Surfer app and the `vhdl-run` script,
+ creates a projects folder (by default `ece-3561-projects` in your home folder)
  with an `example` project and empty `project1`, `project2` and `project3`
  folders, each already set up for VS Code,
+ compiles and simulates the example to check that everything works.

It is safe to run a script again: it updates the tools to their latest versions and never overwrites your files.

#note[Already use another editor? Say *no* when asked about VS Code. You will get the
standalone language server instead, and can simulate from a terminal.]

= Windows 10/11 <windows>

No admin rights are needed.

+ Download the `ece3561-tools` zip. In File Explorer, right-click it and choose
  *Extract All...*. Do not run the script from inside the zip.
+ Open the extracted folder and double-click *`setup-windows.cmd`*.
  - If Windows shows a blue *"Windows protected your PC"* box, click *More info*,
    then *Run anyway*. If it shows *"Open File - Security Warning"*, click *Run*.
+ Answer the questions. Pressing #kbd("Enter") each time gives the recommended
  setup.
+ When it says *Self-test: PASSED*, *close VS Code completely if it is open*, then
  continue with @using.

The first question is where to put the tools. Press #kbd("Enter") to use the
suggested folder, `%LOCALAPPDATA%\Programs\ECE3561` (that is
`C:\Users\<you>\AppData\Local\Programs\ECE3561`). Only type a different
folder if you need the tools somewhere specific, such your `U:\` drive on lab computers so it persists between logins and across machines. An `ECE3561` subfolder is created inside the
folder you give, and the script remembers your choice next time.

Everything is installed now if there were no errors. 

#note[NVC is distributed as an installer that normally needs admin rights. The script unpacks the official installer into your own folder instead, so no admin password is needed.]

== Windows notes

- *Updating:* run the same `.cmd` file again.
- *"UNC paths are not supported":* this appears when the script is started from a
  network or shared folder (a path starting with `\\`). It is harmless; the setup
  still works. Copying the folder to your computer first avoids it.
- *Antivirus:* Windows Defender has sometimes flagged `surfer.exe` by mistake.
  If Surfer disappears after setup, restore it from *Windows Security #sym.arrow.r Protection history*,
  or use the Surfer view inside VS Code, which is not affected.
- *Uninstalling:* delete the `ECE3561` folder named above and remove its
  entries from your PATH (*Settings #sym.arrow.r System #sym.arrow.r About #sym.arrow.r Advanced
  system settings #sym.arrow.r Environment Variables*). Uninstall VS Code from *Settings #sym.arrow.r Apps*.

= macOS <macos>

The macOS script uses #link("https://brew.sh")[Homebrew], the standard macOS
package manager, and installs it first if needed. Homebrew (and the Apple
Command Line Tools it relies on) will ask for your Mac login password.

+ Download the `ece3561-tools` zip and double-click it to unzip it.
+ Open *Terminal* (#kbd("Cmd", "Space"), type `Terminal`, #kbd("Enter")).
+ Type `bash ` (with a space after it), drag *`setup-macos.sh`* from Finder into the
  Terminal window, and press #kbd("Enter"). The line will look like:
  ```
  bash /Users/you/Downloads/ece3561-tools/setup-macos.sh
  ```
+ Answer the questions; #kbd("Enter") picks the recommended answer. When Homebrew
  asks for your password, type it (nothing appears while you type) and press
  #kbd("Enter").
+ When it says *Self-test: PASSED*, *quit VS Code (#kbd("Cmd", "Q")) and Terminal*,
  reopen them, and continue with @using.

What goes where: NVC, Surfer and VS Code are installed with Homebrew, and
`vhdl-run` goes to `~/.local/bin`, which the script adds to your PATH in
`~/.zprofile`.

#note[*Updating:* run the script again, or run `brew upgrade` to update everything Homebrew installed.]

= Linux <linux>

There is no Linux script, because every distribution is different. The steps
below assume you know your package manager and are decent at figuring out things (I assume this since you are on linux). You need the `ece3561-tools` zip,
unzipped; commands are run from inside that folder.

== 1. NVC

Use the newest NVC you can get; the class scripts are tested with NVC 1.23.
Check the version with `nvc --version`.

- *Ubuntu / Debian-based:* the #link("https://github.com/nickg/nvc/releases/latest")[NVC releases page]
  has `.deb` packages for recent Ubuntu versions. Download the one matching your release, then:
  ```
  sudo apt install ./nvc_*_amd64_ubuntu-24.04.deb
  ```
- *Other distributions:* look for an `nvc` package (check its version), or build
  from source as described in the
  #link("https://github.com/nickg/nvc#installing")[NVC README].

== 2. VS Code and extensions

Install VS Code from #link("https://code.visualstudio.com/download")[code.visualstudio.com]
(`.deb`, `.rpm`, or your distribution's package).

#note[Avoid the *Flatpak* version of VS Code. Its sandbox stops tasks from
finding `nvc` and `vhdl-run`, so the Simulate button will not work.]

Then add the class extensions:
```
code --install-extension hbohlin.vhdl-ls
code --install-extension surfer-project.surfer
code --install-extension spencerwmiles.vscode-task-buttons
```

== 3. Surfer app (optional)

The VS Code extension already shows waveforms. For the standalone app, use your
distribution's `surfer` package if there is one, or download the Linux zip from the
#link("https://gitlab.com/surfer-project/surfer/-/releases")[Surfer releases page]
and put the `surfer` binary in `~/.local/bin`. With a Rust toolchain you can also build it:
```
cargo install --git https://gitlab.com/surfer-project/surfer.git surfer --locked
```

== 4. vhdl-run, project folders and a test

```
install -Dm755 bin/vhdl-run ~/.local/bin/vhdl-run
for p in example project1 project2 project3; do
  mkdir -p ~/ece-3561-projects/$p
  cp -rn template/project/. ~/ece-3561-projects/$p/
done
cp -n template/example/*.vhd ~/ece-3561-projects/example/
vhdl-run ~/ece-3561-projects/example/counter_tb.vhd
```
Make sure `~/.local/bin` is on your PATH (most distributions add it at login once
the folder exists). The last command should end with *Simulation finished*.

If you are not using VS Code, install the language server with
`cargo install vhdl_ls`, or download it from the
#link("https://github.com/VHDL-LS/rust_hdl/releases/latest")[VHDL-LS releases page]
(keep its `bin` and `vhdl_libraries` folders together).

= Using the tools <using>

== Open one project folder

In VS Code choose #menu("File", "Open Folder...") and pick *one project folder*, for
example `ece-3561-projects/example`. Do *not* open `ece-3561-projects` itself.
VS Code only reads the settings (the Simulate button, the error checking) from
the folder you open, and several projects contain entities with the same name.

The first time you open a folder, VS Code asks *"Do you trust the authors of the
files in this folder?"* Click *Yes, I trust the authors*. In restricted mode the
Simulate button and the extensions are turned off.

A project folder looks like this:
#table(
  columns: (auto, 1fr),
  table.header[File or folder][What it is],
  [`counter.vhd`, `counter_tb.vhd`], [Your VHDL files. Subfolders are fine too.],
  [`vhdl_ls.toml`], [Tells VHDL-LS which files belong to the project, and marks the project's top folder.],
  [`.vscode/`], [The VS Code tasks, the Simulate button and the extension recommendations.],
  [`waves/`], [Created by a simulation: one `.fst` waveform per testbench.],
  [`build/`], [Created by a simulation: NVC's compiled files. Hidden in VS Code; safe to delete.],
)

== Simulate

+ Open the *testbench* file (e.g. `counter_tb.vhd`) so it is the active editor tab.
+ Click *#sym.triangle.filled.r Simulate* in the status bar at the bottom left, or press
  #kbd("Ctrl", "Shift", "B") (#kbd("Cmd", "Shift", "B") on a Mac).

Your files are saved, every `.vhd` file in the project is compiled, and the
testbench runs. The output appears in the terminal panel:
```
==> Project:   /Users/you/ece-3561-projects/example
    Testbench: counter_tb.vhd   (top entity: counter_tb)
    Standard:  VHDL-2019    Stop time: 500ns
==> Compiling 2 file(s)
[ OK ] Compiled
==> Simulating counter_tb
** Note: 206ns+0: Counter test complete
   Process :counter_tb:stimulus at .../counter_tb.vhd:26

[ OK ] Simulation finished
    Waveform:  waves/counter_tb.fst
```

The *VHDL* button next to *Simulate* opens a small menu with *Simulate + open
Surfer app* and *Clean build files*. The same tasks are under
#menu("Terminal", "Run Task...").

You never need to list your files or put them in order: `vhdl-run` works the
order out by itself.

== Errors

Compile errors and failed assertions are listed in the *Problems* panel
(#kbd("Ctrl", "Shift", "M"), #kbd("Cmd", "Shift", "M") on a Mac). Click one to jump to the
line. VHDL-LS also underlines most mistakes while you type, before you simulate.

- *Fix the first error first.* When a file fails to compile, every file that
  uses it fails too, with *"design unit X not found in library WORK"*. Those
  messages are listed after the real cause.
- A failed `assert ... severity error` is reported, and the simulation keeps
  going, like ISim. The summary line counts them:
  *Simulation finished with 2 assertion error(s)*.
- `severity failure` stops the simulation at once.

== Waveforms

Every run writes `waves/<testbench>.fst`. Click it in the VS Code Explorer and it
opens in the Surfer viewer inside VS Code. After you simulate again, close the
waveform tab and click the file again to load the new results.

In Surfer, the design hierarchy is on the left. Click a scope (e.g. `counter_tb`
or `uut`) to list its signals, then click the signals you want to add them to the
view. Right-click a signal to change how it is shown (binary, hexadecimal,
unsigned, signed, ...). Press #kbd("Space") to open Surfer's command line, which
lists every command with fuzzy search. The
#link("https://docs.surfer-project.org/book/")[Surfer documentation] has more.

To use the standalone app instead, run *Simulate + open Surfer app* from the
*VHDL* button, or open Surfer and load the `.fst` file.

== How long a simulation runs

A clock such as `clk <= not clk after 5 ns;` never stops, so a simulation
would never end by itself. To prevent that, every run stops after *2000 ns* of
simulated time, which is plenty for most testbenches. You can end it sooner from your testbench (VHDL-2008 and later):
```vhdl
report "All tests done";
std.env.finish;   -- ends the simulation right here
```
or change the limit with a comment anywhere in the testbench, for a
testbench that needs longer:
```vhdl
-- vhdl-run: --stop-time=20us
```

== Options

Options go on a `-- vhdl-run:` comment line in the testbench (as above), or on
the command line when you run `vhdl-run` yourself.

#table(
  columns: (auto, 1fr),
  table.header[Option][Meaning],
  [`--stop-time=T`], [Stop at simulated time `T`, e.g. `500ns`, `20us`, `2ms`. `none` = no limit. Default `2000ns`.],
  [`--top=NAME`], [Entity to simulate. Default: the last entity in the testbench file.],
  [`--std=YEAR`], [VHDL standard: `1993`, `2008`, `2019`, ... Default `2019`.],
  [`--stop-on-error`], [Stop at the first failed assertion of severity `error`.],
  [`--relaxed`], [Accept some code that strictly breaks VHDL rules (NVC `--relaxed`).],
  [`--no-wave`], [Do not write a waveform file.],
  [`--open`], [Open the waveform in the Surfer app afterwards.],
  [`--clean`], [Delete the project's `build` folder.],
)

== Starting a new project

Projects made by the setup script are ready to use. For a new folder, copy
`vhdl_ls.toml` and the `.vscode` folder from any existing project (or from
`template/project` in the tools zip) into it. These files are the same for
every project.

== Other editors and the terminal <other-editors>

`vhdl-run` is an ordinary command. In any terminal:
```
cd ~/ece-3561-projects/example
vhdl-run counter_tb.vhd
vhdl-run --help
```
Any editor with LSP support (Neovim, Helix, Zed, Emacs, Sublime Text, ...) can
use `vhdl_ls` as its VHDL language server. It reads the same `vhdl_ls.toml`
file, so open your editor in the project folder. Then view waveforms with the
Surfer app: `surfer waves/counter_tb.fst`.

= Troubleshooting <trouble>

#table(
  columns: (0.85fr, 1.4fr),
  table.header[Problem][What to do],
  [No *Simulate* button in the status bar],
  [Open a project folder (not the folder above it) and trust it. Check that the
   *Task Buttons* extension is installed. #kbd("Ctrl", "Shift", "B") works either way.],
  [*'vhdl-run' is not recognized* / *command not found*],
  [The PATH changed during setup. Quit VS Code completely (all windows) and start it
   again. On Windows, signing out and in also works. Still failing? Run the setup
   script again and check the summary.],
  [*... is not a VHDL file. Select the testbench*],
  [The task uses the active editor tab. Click into the testbench, then run again.],
  [*No 'entity ... is' found*],
  [The active file is not a testbench (or any entity). Open the testbench.],
  [*design unit X not found in library WORK*],
  [The file that defines `X` has an error (fix that first), or there is no
   such entity: check the spelling, and that the file is inside the project folder.],
  [The waveform stops before my test is done],
  [The run hit the 2000 ns limit. Add `-- vhdl-run: --stop-time=10us` (or more) to the testbench.],
  [The waveform does not show my latest changes],
  [Close the waveform tab and open the `.fst` file again.],
  [The `.fst` file opens as text or does not open],
  [Trust the folder (see @using), and check that the *Surfer* extension is installed.],
  [Red squiggles in a file that simulates fine],
  [VHDL-LS and NVC disagree occasionally. Trust NVC. Make sure the project has a
   `vhdl_ls.toml`; run #menu("Command Palette", "Developer: Reload Window") after adding one.],
  [Strange errors after renaming or deleting files],
  [Run *Clean build files* from the *VHDL* button, then simulate again.],
  [Old code using `ieee.std_logic_arith` or `std_logic_unsigned`],
  [These packages work as-is. For new code use `ieee.numeric_std`.],
)

If you are stuck, send the full terminal output to the course staff.

#heading(numbering: none)[Appendix A: What the Simulate button runs]

`vhdl-run` is a short script (`vhdl-run` on macOS/Linux, `vhdl-run.cmd` on
Windows). For the example project it is roughly the same as:
```
nvc --std=2019 --work=work:build/work -a counter.vhd counter_tb.vhd
nvc --std=2019 --work=work:build/work -e --jit --no-save counter_tb \
    -r --stop-time=500ns --exit-severity=failure \
    --dump-arrays --format=fst --wave=waves/counter_tb.fst
```
`-a` *analyses* (compiles) files into the `work` library, `-e` *elaborates* (builds
the design hierarchy from the top entity) and `-r` *runs* the simulation. If the
first command fails because of the file order, `vhdl-run` compiles the files one at a
time, again and again, until each file's dependencies are in place.

#heading(numbering: none)[Appendix B: Deployment]

*Contents of the tools folder.*
#table(
  columns: (auto, 1fr),
  table.header[Path][Purpose],
  [`setup-windows.cmd`], [Windows install, no admin needed (double-click). Runs `setup-windows.ps1`, which also takes `-Yes`, `-InstallDir DIR` and `-Projects DIR`.],
  [`setup-macos.sh`], [macOS install. `--yes` accepts all defaults; `--projects=DIR` sets the projects folder.],
  [`bin/vhdl-run`], [The runner for macOS and Linux (bash 3.2 compatible).],
  [`bin/vhdl-run.cmd`, `bin/vhdl-run-win.ps1`], [The runner for Windows (PowerShell 5.1).],
  [`template/project/`], [Files copied into every project: `vhdl_ls.toml` and `.vscode/`.],
  [`template/example/`], [The counter example, used for the self-test and for first steps.],
  [`docs/setup-guide.typ`], [This guide. Build it with `typst compile setup-guide.typ`.],
)

*Packaging.* Zip the whole tools folder as `ece3561-tools.zip` (the scripts need `bin/` and `template/`
next to them). Students extract it and run the script for their system.

*Maintenance.* Nothing is pinned. Homebrew, the GitHub "latest release" API (NVC,
VHDL-LS), the GitLab "latest release" API (Surfer) and VS Code's "latest" download link
always give the newest versions. All URLs are in the CONFIG block at the top of
`setup-windows.ps1` and the variables at the top of `setup-macos.sh`.

*Changing defaults.* The default VHDL standard and stop time are at the top of
both runner scripts (keep them in step). The project folder names are at the top of
both setup scripts.
