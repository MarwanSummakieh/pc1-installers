# pc1-installers

Installs and launches Windows EXE/MSI applications on PC1 in managed Wine/Proton
prefixes, with a native bridge that lets setup wizards be completed with a controller.

## What it is

PC1 is a controller-only console OS (see
[MarwanOS](https://github.com/MarwanSummakieh/MarwanOS)). When the player picks an
`.exe` or `.msi` in Files, this component runs the setup through `umu-run`
(Proton) in a fresh managed prefix, then lets the player choose the installed
program and adds it to the library. The Godot screens for this flow live in
[pc1-shell](https://github.com/MarwanSummakieh/pc1-shell); this repository owns the
backend.

MarwanOS carries a pinned copy of these files at the same paths, recorded in its
`pc1-components.json`. That is why the source lives under `os/files/...`.

## Features

- Interactive setup for ordinary EXE/MSI installers, one managed prefix per attempt.
- Optional unattended installs from recipes (`recipes.json`; currently 7-Zip) on a
  separate X server.
- Controller setup bridge (`setup_bridge.c`): a small Windows program run inside the
  prefix that exposes only the live, visible controls of a setup wizard to the shell.
- Post-install program discovery inside the prefix's `C:` drive, using Desktop and
  Start Menu shortcuts for friendly names; Wine built-ins and maintenance tools are
  excluded.
- Launch, minimize/resume, close and confirmed prefix removal for managed apps.
- `winrun`: launcher for standalone Windows games found by the library scanner.
- Icon extraction from PE resources for library artwork.

## Tech stack

Python 3 (standard library), C (Win32, built for Windows and run under Wine), Bash,
umu-launcher / Proton.

## Project layout

| Path | Purpose |
|---|---|
| `os/files/usr/lib/marwanos/windows/manager.py` | Install worker and managed application launcher |
| `os/files/usr/lib/marwanos/windows/setup_bridge.c` | Controller setup bridge |
| `os/files/usr/lib/marwanos/windows/recipes.json` | Unattended install recipes |
| `os/files/usr/lib/marwanos/winrun` | Standalone Windows game launcher |
| `tests/` | Python regression tests and a C test for the setup bridge |
| `scripts/` | One-off scripts that deployed dated builds to the development bench |
| `docs/` | [Installation contract and validation](docs/windows-installation.md) and bench reports |

## Running the tests

On Linux, with Xvfb, pefile and Pillow installed (the CI uses the Ubuntu packages
`xvfb python3-pefile python3-pil`):

```bash
python3 -m unittest discover -s tests -v
```

The tests use a fake compatibility runner. They exercise the real worker, process
lifecycle and display separation, but they are not a substitute for a real Proton
run. Full image builds and cross-component tests are done from MarwanOS.

## Status

Part of the [PC1 project](https://github.com/users/MarwanSummakieh/projects/3).
Split out of MarwanOS on 2026-10-06; the exported implementation includes the
2026-10-05 work from MarwanOS commit `a634e6ce3001f197524daa8cf357b160383890db`.
Compatibility is not guaranteed for every Windows program: kernel drivers, some
anti-cheat systems and apps that need unavailable Windows services do not work.

## License

MIT. See [LICENSE](LICENSE).
