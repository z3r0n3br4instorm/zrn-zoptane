# Zoptane

Keeps chosen applications locked in RAM, so launching them doesn't wait on a slow or stalling SSD.

You list apps by name. Zoptane finds the files they need, maps them and `mlock()`s them, so the kernel can't evict them. It can also keep write-heavy folders on tmpfs and copy them back to disk on a timer.

It is one Python script and a few systemd user units. It currently supports Arch Linux only, because it uses `pacman` to find an app's files.

## How it works

```mermaid
flowchart TD
    conf["zop.conf"] --> resolve
    pkg["pacman package files"] --> resolve
    ldd["Shared libraries from ldd"] --> resolve
    proc["/proc maps and fds of running apps"] -->|"learn pass, every 60 s"| resolve

    subgraph daemon["zrn-zoptane daemon"]
        resolve["Resolve files per app"] --> lock["mmap + mlock, in config order"]
    end

    lock --> cache["Locked page cache in RAM"]
    cache --> app["App launch, no SSD reads for locked files"]
```

The learn pass catches files that `ldd` can't see, such as GPU drivers and plugins loaded with `dlopen()`. It only records system files, never files in your home folder.

Zoptane rescans every 10 minutes, after each pacman transaction, and on `zrn-zoptane reload`. Changed files are locked again and old copies are released.

### RAM folders

Locked files only help reads. An app that writes to the SSD still blocks when the drive stalls. Folders listed under `[ramdirs]` are moved to tmpfs instead.

```mermaid
flowchart LR
    app["App"] -->|reads and writes| link["~/.cache/app (symlink)"]
    link --> ram["RAM copy on tmpfs"]
    ram -->|"rsync every 10 min and on stop"| disk["~/.cache/app.zoptane-disk"]
    disk -->|"restored after a crash"| ram
```

A crash or power cut loses the changes made since the last sync. Don't put anything there that you can't afford to lose.

## Install

Needs Python 3.9+, systemd, pacman and rsync.

Your user must be allowed to lock enough memory. Check with `ulimit -Hl`. If it isn't `unlimited`, add this line to a file in `/etc/security/limits.d/` and reboot:

```
your-username  -  memlock  unlimited
```

Then:

```sh
git clone https://github.com/z3r0n3br4instorm/zrn-zoptane
cd zrn-zoptane
./install.sh
```

The installed `zop.conf` is an example. Edit it for your own apps, then run `zrn-zoptane reload`.

## Configure

`~/.config/zoptane/zop.conf`:

```ini
[zoptane]
max_memory = 2G
keep_free  = 2G

[alacritty]

[helium]
command = helium-browser

[ramdirs]
paths =
    ~/.cache/dms
```

Apps are locked in the order listed until `max_memory` is reached. Zoptane locks nothing new while available memory is below `keep_free`. [`zop.conf`](zop.conf) documents every option.

Changes to `[ramdirs]` need the app closed, then `systemctl --user restart zrn-zoptane-ramdirs`. To remove a folder from the list, stop that unit before you edit the file.

## Commands

| Command | What it does |
|---|---|
| `zrn-zoptane status` | Show what is locked, per app |
| `zrn-zoptane resolve [APP]` | Dry run: list the files an app would lock |
| `zrn-zoptane reload` | Re-read the config and rescan |
| `zrn-zoptane ramdirs status` | Show which folders are in RAM |

## Limits

- Locked memory stays locked. `keep_free` blocks new locks but doesn't release existing ones.
- It starts at login, so the first launch right after boot can still read the disk.
- App profiles and other data in your home folder aren't locked unless you add them with `extra`.

## Similar tools

[`vmtouch`](https://github.com/hoytech/vmtouch) locks files you list by hand. [`prelockd`](https://github.com/hakavlad/prelockd) locks the binaries and libraries of running programs. [`anything-sync-daemon`](https://github.com/graysky2/anything-sync-daemon) keeps folders on tmpfs.
