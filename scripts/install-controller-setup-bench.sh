#!/usr/bin/env bash
# Activate a verified controller-setup export on the existing development bench.
set -euo pipefail
test "$(id -u)" = 0
test -f /var/pc1/bench-fixes-20261005/router.py
stage=/var/tmp/pc1-guided
target=/var/pc1/controller-setup-20261005
unit=/etc/systemd/system/pc1-bench-fixes.service
backup="$unit.before-controller-setup-20261005"
test -f "$unit"
test ! -e "$backup"
test ! -e "$target"
for file in manager.py setup-bridge.exe pc1-shell; do
    test -s "$stage/$file"
done
old_pid=$(pgrep -u player -f '^/usr/lib/pc1/shell/pc1-shell$')
test "$(printf '%s\n' "$old_pid" | wc -l)" = 1
install -d -m 0755 "$target/windows"
install -m 0755 "$stage/manager.py" "$target/windows/manager.py"
install -m 0644 "$stage/setup-bridge.exe" "$target/windows/setup-bridge.exe"
install -m 0644 /usr/lib/pc1/windows/recipes.json "$target/windows/recipes.json"
install -m 0755 "$stage/pc1-shell" "$target/pc1-shell"
chcon --reference=/var/pc1/bench-fixes-20261005/pc1-shell "$target/pc1-shell"
python3 -m py_compile "$target/windows/manager.py"
runuser -u player -- env PC1_BROWSER_ENGINE_ROOT=/usr/lib/pc1/browser-engine \
    LD_LIBRARY_PATH=/usr/lib/pc1/browser-engine XDG_RUNTIME_DIR=/run/user/1000 \
    "$target/pc1-shell" --headless --audio-driver Dummy --quit-after 4 \
    > "$stage/export-preflight.log" 2>&1
! grep -qE 'SCRIPT ERROR|Parse Error|Failed to load script|Failed loading resource' "$stage/export-preflight.log"
grep -q 'home rail ready' "$stage/export-preflight.log"
cp -a "$unit" "$backup"
cat > "$stage/bench-unit.new" <<'EOF'
[Unit]
Description=PC1 bench controller fixes and controller Windows setup
After=local-fs.target
Before=greetd.service pc1-windows.service
ConditionPathExists=/var/pc1/controller-setup-20261005/windows/setup-bridge.exe

[Service]
Type=oneshot
RemainAfterExit=yes
ExecStart=/usr/bin/mount --bind /var/pc1/bench-fixes-20261005/router.py /usr/lib/pc1/controller/router.py
ExecStart=/usr/bin/mount --bind /var/pc1/controller-setup-20261005/windows /usr/lib/pc1/windows
ExecStart=/usr/bin/mount --bind /var/pc1/controller-setup-20261005/pc1-shell /usr/lib/pc1/shell/pc1-shell
ExecStop=/usr/bin/umount -l /usr/lib/pc1/shell/pc1-shell
ExecStop=/usr/bin/umount /usr/lib/pc1/windows
ExecStop=/usr/bin/umount /usr/lib/pc1/controller/router.py

[Install]
WantedBy=multi-user.target
EOF
systemctl stop pc1-bench-fixes.service
install -m 0644 "$stage/bench-unit.new" "$unit"
systemctl daemon-reload
if ! systemctl start pc1-bench-fixes.service; then
    systemctl stop pc1-bench-fixes.service || true
    cp -a "$backup" "$unit"
    systemctl daemon-reload
    systemctl start pc1-bench-fixes.service
    exit 1
fi
kill -TERM "$old_pid"
for attempt in $(seq 1 30); do
    new_pid=$(pgrep -u player -f '^/usr/lib/pc1/shell/pc1-shell$' || true)
    if test -n "$new_pid" && test "$new_pid" != "$old_pid"; then
        printf 'Controller setup activated; shell PID %s.\n' "$new_pid"
        exit 0
    fi
    sleep 0.5
done
echo 'The interface is mounted, but the shell supervisor did not restart it.' >&2
exit 1
