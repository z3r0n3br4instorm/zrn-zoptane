#!/bin/sh
# Install Zoptane for the current user. No root needed.
set -eu
here=$(cd "$(dirname "$0")" && pwd)
install -Dm755 "$here/zrn-zoptane" "$HOME/.local/bin/zrn-zoptane"
for u in zrn-zoptane.service zrn-zoptane-ramdirs.service zrn-zoptane-ramdirs-sync.service zrn-zoptane-ramdirs-sync.timer; do
    install -Dm644 "$here/$u" "$HOME/.config/systemd/user/$u"
done
[ -e "$HOME/.config/zoptane/zop.conf" ] || install -Dm644 "$here/zop.conf" "$HOME/.config/zoptane/zop.conf"
systemctl --user daemon-reload
systemctl --user enable --now zrn-zoptane.service zrn-zoptane-ramdirs-sync.timer
# Takes effect at next login, or: systemctl --user stop dms; systemctl --user enable --now zrn-zoptane-ramdirs; systemctl --user start dms
systemctl --user enable zrn-zoptane-ramdirs.service
