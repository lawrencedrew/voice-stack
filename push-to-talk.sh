#!/bin/bash
# push-to-talk.sh - Record while running, transcribe when done
# Run this script, speak, then press Ctrl+C (or it auto-stops after silence)

VOICE_DIR="$HOME/voice-stack"
TEMP_AUDIO="/tmp/voice_input_$$.wav"
export XDG_RUNTIME_DIR="${XDG_RUNTIME_DIR:-/run/user/$(id -u)}"

cleanup() {
    rm -f "$TEMP_AUDIO"
    exit 0
}
trap cleanup EXIT INT TERM

# Show recording indicator
notify-send -t 2000 "🎤 Listening..." "Speak now" 2>/dev/null &

# Record audio (stops after 5 seconds of silence or 30 sec max)
timeout 30 arecord -f S16_LE -r 16000 -c 1 -q "$TEMP_AUDIO" &
RECORD_PID=$!

# Wait for user to stop (Ctrl+C) or timeout
wait $RECORD_PID 2>/dev/null

# Transcribe
if [ -f "$TEMP_AUDIO" ] && [ -s "$TEMP_AUDIO" ]; then
    source "$VOICE_DIR/venv/bin/activate"
    
    TEXT=$(python3 << 'EOF'
import sys
import json
from vosk import Model, KaldiRecognizer
import wave

model = Model("/home/void/voice-stack/models/vosk-en")
wf = wave.open("/tmp/voice_input_$$.wav".replace("$$", str(__import__('os').getppid())), "rb")
rec = KaldiRecognizer(model, wf.getframerate())
rec.SetWords(True)

results = []
while True:
    data = wf.readframes(4000)
    if len(data) == 0:
        break
    if rec.AcceptWaveform(data):
        results.append(json.loads(rec.Result()).get("text", ""))

results.append(json.loads(rec.FinalResult()).get("text", ""))
print(" ".join(filter(None, results)))
EOF
    )
    
    if [ -n "$TEXT" ]; then
        # Copy to clipboard and show notification
        echo "$TEXT" | xclip -selection clipboard 2>/dev/null
        notify-send -t 3000 "📝 Heard:" "$TEXT" 2>/dev/null
        echo "$TEXT"
    else
        notify-send -t 2000 "❌ No speech detected" 2>/dev/null
    fi
fi
