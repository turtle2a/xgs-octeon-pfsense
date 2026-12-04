# Release Changelog

2026 turtle2a &lt;354865938+turtle2a@users.noreply.github.com&gt;

Newest entries first. Release-level changes only; development detail lives elsewhere.

## Unreleased

- Added `uninstall.sh` and `uninstall_readme.md` in the top folder: removes the module, its loader lines, the boot hook and the GUI pages; `--remove-all` also deletes test logs and captures. Not yet run on an appliance.

## v1.03-alpha

- Added a GUI Updates page (`xgs_repo_update.php`) showing the installed release and how far behind origin it is.
- Added `repo-update.sh`, a git fetch/merge (fast-forward only) pull-and-install script the page runs on demand.
- Any fresh `git clone` of this repo already has both, with nothing extra to set up; the archive/`fetch` install method does not support the Updates page.
