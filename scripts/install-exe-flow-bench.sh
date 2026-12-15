#!/usr/bin/env bash
# Install the Files-to-Windows-installer handoff beside the current bench bundle.
set -euo pipefail

test "$(id -u)" = 0
staging=/var/tmp/pc1-exe-flow-20260905
previous=/var/pc1/dev-shell/pc1-browser-icon-20260905
target=/var/pc1/dev-shell/pc1-exe-flow-20260905
override=/var/pc1/dev-shell/pc1-shell
backup="$override.before-exe-flow-20260905"

test -f /var/pc1/devmode
command -v python3 >/dev/null
command -v umu-run >/dev/null
test -d "$previous/browser-engine"
test ! -e "$target"
test ! -e "$backup"
grep -q "^exec $previous/pc1-shell.bin" "$override"

cd "$staging"
sha256sum -c SHA256SUMS
old_pid=$(pgrep -u player -f "^$previous/pc1-shell.bin$")
test "$(printf '%s\n' "$old_pid" | wc -l)" = 1

cp -a --reflink=auto "$previous" "$target"
install -m 0755 pc1-shell.bin "$target/pc1-shell.bin"
install -d -m 0755 "$target/windows"
install -m 0755 manager.py "$target/windows/manager.py"
python3 "$target/windows/manager.py" --help > "$staging/helper-preflight.log"
test "$(stat -c '%U:%G %a' "$target/browser-engine/chrome-sandbox")" = "root:root 4755"

export PC1_BROWSER_ENGINE_ROOT="$target/browser-engine"
export LD_LIBRARY_PATH="$PC1_BROWSER_ENGINE_ROOT"
ldd "$target/libbrowser_engine.so" > "$staging/dependencies.log"
! grep -q 'not found' "$staging/dependencies.log"
runuser -u player -- env \
    PC1_BROWSER_ENGINE_ROOT="$PC1_BROWSER_ENGINE_ROOT" \
    LD_LIBRARY_PATH="$LD_LIBRARY_PATH" \
    PC1_WINDOWS_HELPER="$target/windows/manager.py" \
    XDG_RUNTIME_DIR=/run/user/1000 \
    "$target/pc1-shell.bin" --headless --audio-driver Dummy --quit-after 4 \
    > "$staging/preflight.log" 2>&1
! grep -qE 'SCRIPT ERROR|Parse Error|Failed to load script|Failed loading resource|GDExtension dynamic library not found' "$staging/preflight.log"
grep -q 'home rail ready' "$staging/preflight.log"

cp -a "$override" "$backup"
printf '%s\n' \
    '#!/usr/bin/env bash' \
    "export PC1_BROWSER_ENGINE_ROOT=$target/browser-engine" \
    "export PC1_WINDOWS_HELPER=$target/windows/manager.py" \
    'export LD_LIBRARY_PATH="$PC1_BROWSER_ENGINE_ROOT${LD_LIBRARY_PATH:+:$LD_LIBRARY_PATH}"' \
    "exec $target/pc1-shell.bin \"\$@\"" \
    > "$override.new"
chmod 0755 "$override.new"
mv "$override.new" "$override"
kill -TERM "$old_pid"

for attempt in $(seq 1 10); do
    if ! kill -0 "$old_pid" 2>/dev/null; then
        break
    fi
    sleep 0.5
done
if kill -0 "$old_pid" 2>/dev/null; then
    kill -KILL "$old_pid"
fi

for attempt in $(seq 1 30); do
    new_pid=$(pgrep -u player -f "^$target/pc1-shell.bin$" || true)
    if test -n "$new_pid"; then
        printf 'EXE installation flow activated; shell restarted as PID %s.\n' "$new_pid"
        exit 0
    fi
    sleep 0.5
done

printf 'The wrapper was installed, but the session did not start the updated shell.\n' >&2
exit 1
