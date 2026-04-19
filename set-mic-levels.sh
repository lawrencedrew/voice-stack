#!/bin/bash
# Set optimal mic levels for voice recognition
export XDG_RUNTIME_DIR="${XDG_RUNTIME_DIR:-/run/user/$(id -u)}"
wpctl set-volume 56 1.0 2>/dev/null
amixer -c 0 set 'Capture' 100% >/dev/null 2>&1
amixer -c 0 set 'Internal Mic Boost' 1 >/dev/null 2>&1
