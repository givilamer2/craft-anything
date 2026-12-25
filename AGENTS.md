# AGENTS — craft-anything

- **What this repo is:** Linux install wrapper for upstream Craft Anything releases ([`storytold/craft-anything`](https://github.com/storytold/craft-anything)). It is not a fork; no upstream source or brand assets live here.
- **Files:** `install.sh` (pinned version, checksum + GPG verification, `.deb`/tarball install), `README.md` (usage and layout), `.gitignore`.
- **Updating:** bump `PINNED_VERSION` in `install.sh` and the version mentions in `README.md`; keep `SIGNING_KEY_FPR` in sync with upstream's `release-signing-key.asc`.
- **Checks:** `bash -n install.sh`, `./install.sh --help`. Full installs: `./install.sh --method deb` on Debian/Ubuntu, or `./install.sh --method tarball --prefix /tmp/craft-prefix-test` for the tarball path.
- **Fleet context:** host installs and fleet rules live in `givilamer2/platform` (`HOSTS.md`, `REPOS.md`). Do not put host names, private IPs or personal paths into this public repo.
