#!/bin/bash
# speak.sh - Voidwalker's voice (British TTS using Piper)
# Usage: echo "Hello world" | ./speak.sh
#    or: ./speak.sh "Hello world"

export XDG_RUNTIME_DIR="${XDG_RUNTIME_DIR:-/run/user/$(id -u)}"
VOICE_DIR="$HOME/voice-stack"
PIPER="$VOICE_DIR/piper/piper/piper"
MODEL="$VOICE_DIR/models/en_GB-alan-medium.onnx"
TEMP_WAV="/tmp/voidwalker_speech_$$.wav"

# Get text from argument or stdin
if [ -n "$1" ]; then
    TEXT="$*"
else
    TEXT=$(cat)
fi

if [ -z "$TEXT" ]; then
    echo "No text provided" >&2
    exit 1
fi

# Generate speech
echo "$TEXT" | "$PIPER" --model "$MODEL" --output_file "$TEMP_WAV" 2>/dev/null

# Play it
if command -v paplay &>/dev/null; then
    paplay "$TEMP_WAV" 2>/dev/null
elif command -v aplay &>/dev/null; then
    aplay -q "$TEMP_WAV" 2>/dev/null
elif command -v ffplay &>/dev/null; then
    ffplay -nodisp -autoexit "$TEMP_WAV" 2>/dev/null
fi

# Cleanup
rm -f "$TEMP_WAV"
