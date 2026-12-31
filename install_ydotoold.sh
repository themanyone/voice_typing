#!/bin/bash
# Install ydotool/ydotoold across distros and hand the daemon socket to the user.
# The daemon keeps root (it needs /dev/uinput); the client needs no setuid bit
# and no 'input' group membership.
# Copyright (C) 2026 by Henry Kroll III, www.thenerdshow.com
#
# This is free software.  You may redistribute it under the terms
# of the Apache license and the GNU General Public License Version
# 2 or at your option any later version.

set -e

# Cleanup temp directory on exit (e.g. failed source build)
cleanup() {
    if [ -n "${TMPDIR:-}" ] && [ -d "$TMPDIR" ]; then
        rm -rf "$TMPDIR"
    fi
}
trap cleanup EXIT

# ── helpers ──────────────────────────────────────────────────────────────────
check() {
    local step="$1" msg="$2"
    if [ "$step" -eq 0 ]; then
        echo "  ✓ $msg"
    else
        echo "  ✗ $msg"
    fi
    return "$step"
}

heading() {
    echo
    echo "── $1 ──"
}

# ── root check ───────────────────────────────────────────────────────────────
heading "Root permissions"
if [ "$(id -u)" -ne 0 ]; then
    echo "This script must be run as root. Re-executing with sudo..."
    exec sudo bash "$0" "$@"
fi
echo "  ✓ Running as root"

# The desktop user will own the daemon socket. ydotoold itself stays root-only;
# it needs /dev/uinput, but the client never needs setuid root or the input group.
if [ -z "${SUDO_USER:-}" ] || [ "$SUDO_USER" = "root" ]; then
    SUDO_USER=$(logname 2>/dev/null || true)
fi
if [ -z "${SUDO_USER:-}" ] || [ "$SUDO_USER" = "root" ]; then
    echo "  ! Could not determine the desktop user (SUDO_USER and logname are empty)."
    echo "    Re-run as: sudo ./install_ydotoold.sh"
    exit 1
fi
USER_UID=$(id -u "$SUDO_USER")
USER_GID=$(id -g "$SUDO_USER")
SOCK_PATH=/tmp/.ydotool_socket
echo "  ✓ Target user: $SUDO_USER ($USER_UID:$USER_GID)"

# ── early abort (already functional) ─────────────────────────────────────────
heading "Checking if already functional"
if command -v ydotool &>/dev/null && [ -S "$SOCK_PATH" ] \
   && [ "$(stat -c '%u:%g' "$SOCK_PATH")" = "$USER_UID:$USER_GID" ] \
   && su "$SUDO_USER" -c "XDG_RUNTIME_DIR=/run/user/$USER_UID YDOTOOL_SOCKET=$SOCK_PATH ydotool key 0:0" &>/dev/null; then
    check 0 "ydotool is installed and $SUDO_USER can reach $SOCK_PATH"
    echo
    echo "  Nothing to do. If you need to troubleshoot, run:"
    echo "    sudo journalctl -u ydotoold -b | tail -n 20"
    exit 0
fi

# ── distro detection ─────────────────────────────────────────────────────────
heading "Distro detection"
if   [ -f /etc/fedora-release ] || [ -f /etc/centos-release ] || [ -f /etc/redhat-release ]; then
    DISTRO="fedora"
    PKG_INSTALL="dnf install -y"
    PKGS="sox curl lame ydotool jq"
    YDOTOOL_SVC="ydotool"
elif [ -f /etc/debian_version ]; then
    DISTRO="debian"
    PKG_INSTALL="apt install -y"
    PKGS="sox curl lame ydotool openai-whisper libsox-fmt-mp3 jq"
    YDOTOOL_SVC="ydotoold"
elif command -v pacman &>/dev/null; then
    DISTRO="arch"
    PKG_INSTALL="pacman -S --noconfirm"
    PKGS="sox curl lame ydotool jq"
    YDOTOOL_SVC="ydotoold"
else
    DISTRO="unknown"
    echo "  ! Unrecognized distro — will attempt source build"
fi
echo "  ✓ Detected: ${DISTRO^}"

# ── install via package manager (if available) ───────────────────────────────
heading "Package installation"
INSTALL_OK=1
if [ "$DISTRO" != "unknown" ]; then
    if $PKG_INSTALL $PKGS; then
        INSTALL_OK=0
        check 0 "Packages installed: $PKGS"
    else
        echo "  ! Package install failed; falling back to source build"
    fi
else
    echo "  ! No package manager match; will build from source"
fi

# ── source build (fallback or unknown distro) ────────────────────────────────
if [ "$INSTALL_OK" -ne 0 ] || ! command -v ydotool &>/dev/null; then
    heading "Source build"
    for _cmd in git cmake make; do
        if ! command -v "$_cmd" &>/dev/null; then
            echo "  ! $_cmd not found -- cannot build from source"
            echo "    Install $_cmd and re-run this script."
            check 1 "Missing dependency: $_cmd"
            exit 1
        fi
    done
    TMPDIR=$(mktemp -d)
    cd "$TMPDIR"
    git clone --depth=1 https://github.com/ReimuNotMoe/ydotool.git .
    mkdir build && cd build
    cmake -DSYSTEMD_SYSTEM_SERVICE=ON -DSYSTEMD_USER_SERVICE=OFF ..
    make -j "$(nproc)"
    cp ./ydotool /usr/local/bin/ydotool
    cp ./ydotoold /usr/local/bin/ydotoold
    cp ./ydotoold.service /etc/systemd/system/
    systemctl daemon-reload
    check 0 "Built ydotool from source -> /usr/local/bin"
fi

# ── ensure binaries exist ────────────────────────────────────────────────────
BIN_OK=1
if command -v ydotool &>/dev/null; then
    BIN_OK=0
    check 0 "ydotool found at $(which ydotool)"
else
    check 1 "ydotool not found — installation failed"
fi
if command -v ydotoold &>/dev/null; then
    check 0 "ydotoold found at $(which ydotoold)"
else
    check 1 "ydotoold not found"
fi

# ── systemd service ──────────────────────────────────────────────────────────
heading "Systemd service"
SVC_OK=1

# Determine correct service unit name
if [ -f /etc/systemd/system/ydotoold.service ]; then
    YDOTOOL_SVC="ydotoold"
elif [ -f /etc/systemd/system/ydotool.service ]; then
    YDOTOOL_SVC="ydotool"
fi

# If no service file exists, copy one from known locations
if [ ! -f "/etc/systemd/system/${YDOTOOL_SVC}.service" ]; then
    for src in \
        /usr/lib/systemd/system/ydotoold.service \
        /usr/local/lib/systemd/system/ydotoold.service \
        /usr/share/ydotool/ydotoold.service \
        /usr/lib/systemd/system/ydotool.service; do
        if [ -f "$src" ]; then
            cp "$src" "/etc/systemd/system/${YDOTOOL_SVC}.service"
            break
        fi
    done
fi

if [ -f "/etc/systemd/system/${YDOTOOL_SVC}.service" ]; then
    # A per-user unit cannot open /dev/uinput, so undo a --user enable if one exists.
    if su "$SUDO_USER" -c "XDG_RUNTIME_DIR=/run/user/$USER_UID systemctl --user is-enabled ydotool.service" &>/dev/null; then
        su "$SUDO_USER" -c "XDG_RUNTIME_DIR=/run/user/$USER_UID systemctl --user disable --now ydotool.service" || true
        echo "  ✓ Disabled the --user ydotool.service (the daemon needs root for /dev/uinput)"
    fi

    # Hand the socket to the desktop user instead of granting the client setuid root.
    if ydotoold --help 2>&1 | grep -q -- '--socket-own'; then
        DAEMON_BIN=$(command -v ydotoold)
        mkdir -p "/etc/systemd/system/${YDOTOOL_SVC}.service.d"
        cat > "/etc/systemd/system/${YDOTOOL_SVC}.service.d/override.conf" <<EOF
[Service]
ExecStart=
ExecStart=$DAEMON_BIN --socket-path=$SOCK_PATH --socket-own=$USER_UID:$USER_GID --socket-perm=0600
EOF
        check 0 "Wrote socket override: $SOCK_PATH owned by $USER_UID:$USER_GID, mode 0600"
        systemctl daemon-reload
        systemctl reset-failed "$YDOTOOL_SVC" 2>/dev/null || true
        systemctl enable "$YDOTOOL_SVC" 2>/dev/null || true
        systemctl restart "$YDOTOOL_SVC" 2>/dev/null || true
        sleep 1
    else
        echo "  ! This ydotoold build has no --socket-own option; the socket will stay root-owned."
        systemctl daemon-reload
        systemctl enable "$YDOTOOL_SVC" 2>/dev/null || true
        systemctl start "$YDOTOOL_SVC" 2>/dev/null || true
        sleep 1
    fi

    if systemctl is-active --quiet "$YDOTOOL_SVC"; then
        SVC_OK=0
        check 0 "Service ${YDOTOOL_SVC} is active (running)"
    else
        echo "  ! Service ${YDOTOOL_SVC} found but not active"
        echo "    Check: journalctl -u ${YDOTOOL_SVC} -b | tail -n 20"
    fi
else
    echo "  ! No systemd service file found for ydotool"
    echo "    You may need to start ydotoold manually"
fi

# ── hardening: no setuid, no input group ─────────────────────────────────────
heading "Hardening"
echo "  The client needs neither a setuid bit nor membership in the 'input' group."
HARDEN_OK=1
if command -v ydotool &>/dev/null; then
    YDOTOOL_BIN=$(readlink -f "$(command -v ydotool)")
    if [ -u "$YDOTOOL_BIN" ]; then
        chmod 0755 "$YDOTOOL_BIN"
        check 0 "Removed setuid bit from $YDOTOOL_BIN"
    else
        check 0 "$YDOTOOL_BIN is not setuid"
    fi
    HARDEN_OK=0
fi
if getent group input &>/dev/null; then
    if id -nG "$SUDO_USER" | tr ' ' '\n' | grep -qx input; then
        if [ "$(id -gn "$SUDO_USER")" = "input" ]; then
            echo "  ! 'input' is the login group for $SUDO_USER; it cannot be removed here."
        else
            gpasswd -d "$SUDO_USER" input && check 0 "Removed $SUDO_USER from the 'input' group"
        fi
    else
        check 0 "$SUDO_USER is not in the 'input' group"
    fi
fi

# ── socket ownership ─────────────────────────────────────────────────────────
heading "Socket"
SOCK_LINK_OK=1
socket_owned_by_user() {
    [ -S "$SOCK_PATH" ] && [ "$(stat -c '%u:%g' "$SOCK_PATH")" = "$USER_UID:$USER_GID" ]
}

if socket_owned_by_user; then
    SOCK_LINK_OK=0
    check 0 "$SOCK_PATH is owned by $SUDO_USER (mode 0600)"
else
    # A stale root-owned socket blocks the user; clear it and let the daemon redo it.
    if [ -e "$SOCK_PATH" ]; then
        rm -f "$SOCK_PATH"
        systemctl restart "$YDOTOOL_SVC" 2>/dev/null || true
        sleep 2
    fi
    if socket_owned_by_user; then
        SOCK_LINK_OK=0
        check 0 "$SOCK_PATH is owned by $SUDO_USER after restart"
    else
        FOUND_SOCK=$(find /run/user/"$USER_UID" /tmp -maxdepth 2 -name "*.ydotool_socket" -type s 2>/dev/null | head -1)
        if [ -n "$FOUND_SOCK" ] && [ "$(stat -c '%u:%g' "$FOUND_SOCK")" = "$USER_UID:$USER_GID" ]; then
            ln -sf "$FOUND_SOCK" "$SOCK_PATH"
            SOCK_LINK_OK=0
            check 0 "Symlinked $FOUND_SOCK -> $SOCK_PATH"
        else
            echo "  ✗ $SOCK_PATH is missing, or still owned by root."
            echo "    Without --socket-own the client gets 'Permission denied'. Check:"
            echo "      systemctl cat ${YDOTOOL_SVC}.service"
            echo "      journalctl -u ${YDOTOOL_SVC} -xe --no-pager"
        fi
    fi
fi

# ── ydotool socket in bashrc ─────────────────────────────────────────────────
heading "Shell config"
BASHRC_OK=1
if [ -n "$SUDO_USER" ]; then
    USER_HOME=$(getent passwd "$SUDO_USER" | cut -d: -f6)
    BASHRC="$USER_HOME/.bashrc"
    if grep -q "YDOTOOL_SOCKET" "$BASHRC" 2>/dev/null; then
        BASHRC_OK=0
        check 0 "YDOTOOL_SOCKET export found in $BASHRC"
    else
        su "$SUDO_USER" -c "echo '' >> \"$BASHRC\""
        su "$SUDO_USER" -c "echo '# Ydotool socket path (installed by install_ydotoold.sh)' >> \"$BASHRC\""
        su "$SUDO_USER" -c "echo 'export YDOTOOL_SOCKET=$SOCK_PATH' >> \"$BASHRC\""
        BASHRC_OK=0
        echo "  ✓ Added YDOTOOL_SOCKET export to $BASHRC"
    fi
else
    echo "  ! SUDO_USER not set; skipping .bashrc update"
fi

# ── test ─────────────────────────────────────────────────────────────────────
heading "Smoke test"
TEST_OK=1
if command -v ydotool &>/dev/null; then
    # Reserved keycode 0 connects to the daemon without typing anything.
    if su "$SUDO_USER" -c "XDG_RUNTIME_DIR=/run/user/$USER_UID YDOTOOL_SOCKET=$SOCK_PATH ydotool key 0:0" &>/dev/null; then
        TEST_OK=0
        check 0 "$SUDO_USER connected to $SOCK_PATH"
    else
        echo "  ✗ Connection test failed — check journalctl -u ${YDOTOOL_SVC}"
    fi
else
    check 1 "ydotool not installed — cannot test"
fi

# ── summary ──────────────────────────────────────────────────────────────────
heading "Success checklist"
echo "  Step                     Status"
echo "  ───────────────────────────────────────────────────"
echo "  1. Root permissions      $([ "$(id -u)" -eq 0 ] && echo "✓" || echo "✗")"
echo "  2. Distro detection      $([ -n "$DISTRO" ] && echo "✓" || echo "✗")"
echo "  3. Package installation  $([ "$INSTALL_OK" -eq 0 ] && echo "✓" || echo "✗")"
echo "  4. Binary installed      $([ "$BIN_OK" -eq 0 ] && echo "✓" || echo "✗")"
echo "  5. Systemd service       $([ "$SVC_OK" -eq 0 ] && echo "✓" || echo "✗")"
echo "  6. No setuid/input group $([ "$HARDEN_OK" -eq 0 ] && echo "✓" || echo "✗")"
echo "  7. Socket owned by user  $([ "$SOCK_LINK_OK" -eq 0 ] && echo "✓" || echo "✗")"
echo "  8. Shell config updated  $([ "$BASHRC_OK" -eq 0 ] && echo "✓" || echo "✗")"
echo "  9. Smoke test passed     $([ "$TEST_OK" -eq 0 ] && echo "✓" || echo "✗")"
echo
echo "No setuid bit and no 'input' group membership were set."
if id -nG "$SUDO_USER" | tr ' ' '\n' | grep -qx input; then
    echo "Log out and back in to drop the 'input' group membership."
fi
echo "Then load the socket variable and test:"
echo "  source ~/.bashrc"
echo "  ydotool type 'hello world'"
echo "  ./voice_typing"