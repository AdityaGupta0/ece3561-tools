# ECE 3561 VHDL tools

Setup scripts and VS Code configuration for NVC (simulator), Surfer (waveform
viewer) and VHDL-LS (language server). **Full instructions: `docs/setup-guide.pdf`.**

| You have | Run |
|---|---|
| Windows | double-click `setup-windows.cmd` (no admin needed) |
| macOS | `bash setup-macos.sh` in Terminal |
| Linux | follow the Linux section of the guide |

Contents:

- `bin/vhdl-run` (macOS/Linux) and `bin/vhdl-run.cmd` + `bin/vhdl-run-win.ps1` (Windows):
  compile every VHDL file in a project and simulate a testbench. `vhdl-run --help`.
- `template/project/`: the files every project folder needs (`vhdl_ls.toml`, `.vscode/`).
  They are generic and can be copied into any project.
- `template/example/`: a counter with a self-checking testbench, used for the self-test.
- `docs/setup-guide.typ`: the guide. Rebuild with `typst compile docs/setup-guide.typ`.

To hand this out, zip this whole folder (name it `ece3561-tools.zip`, which is the
name the guide uses). The scripts need `bin/` and `template/` next to them.
