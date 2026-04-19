#!/bin/bash
# voice-to-claw.sh - Record voice, transcribe, send to OpenClaw
# Press hotkey to start, speak, press again to stop and send

VOICE_DIR="$HOME/voice-stack"
OPENCLAW_DIR="$HOME/agency/openclaw"
TEMP_AUDIO="/tmp/voice_to_claw_$$.wav"
LOCK_FILE="/tmp/voice_recording.lock"
export XDG_RUNTIME_DIR="${XDG_RUNTIME_DIR:-/run/user/$(id -u)}"

# --- FORCE MIC LEVELS EVERY TIME ---
wpctl set-volume 56 1.5 2>/dev/null
amixer -c 0 set 'Capture' 100% >/dev/null 2>&1
amixer -c 0 set 'Internal Mic Boost' 1 >/dev/null 2>&1

# Check if already recording (toggle off)
if [ -f "$LOCK_FILE" ]; then
    RECORD_PID=$(cat "$LOCK_FILE")
    kill "$RECORD_PID" 2>/dev/null
    rm -f "$LOCK_FILE"
    notify-send -t 1000 "⏹️ Processing..." 2>/dev/null
    exit 0
fi

cleanup() {
    rm -f "$TEMP_AUDIO" "$LOCK_FILE"
}
trap cleanup EXIT

# Start recording
notify-send -t 2000 "🎤 Listening..." "Speak, then press Super+V again" 2>/dev/null

arecord -f S16_LE -r 16000 -c 1 -q "$TEMP_AUDIO" &
RECORD_PID=$!
echo $RECORD_PID > "$LOCK_FILE"

# Wait for recording to be killed by toggle or timeout
timeout 60 tail --pid=$RECORD_PID -f /dev/null 2>/dev/null
wait $RECORD_PID 2>/dev/null

rm -f "$LOCK_FILE"

# Check file
if [ ! -f "$TEMP_AUDIO" ] || [ ! -s "$TEMP_AUDIO" ]; then
    notify-send -t 2000 "❌ No audio recorded" 2>/dev/null
    exit 1
fi

FILE_SIZE=$(stat -c%s "$TEMP_AUDIO")
if [ "$FILE_SIZE" -lt 45000 ]; then
    notify-send -t 2000 "❌ Too short" "Speak longer" 2>/dev/null
    exit 0
fi

notify-send -t 1500 "🔄 Transcribing..." 2>/dev/null

source "$VOICE_DIR/venv/bin/activate"

TEXT=$(python3 2>/dev/null << 'PYEOF'
import json, wave, os, sys, glob
os.environ['VOSK_LOG_LEVEL'] = '-1'
from vosk import Model, KaldiRecognizer, SetLogLevel
SetLogLevel(-1)

try:
    model = Model("/home/void/voice-stack/models/vosk-en")
    files = glob.glob("/tmp/voice_to_claw_*.wav")
    if not files:
        sys.exit(0)
    wav_path = max(files, key=os.path.getctime)
    
    wf = wave.open(wav_path, "rb")
    rec = KaldiRecognizer(model, wf.getframerate())
    
    results = []
    while True:
        data = wf.readframes(4000)
        if len(data) == 0:
            break
        if rec.AcceptWaveform(data):
            results.append(json.loads(rec.Result()).get("text", ""))
    results.append(json.loads(rec.FinalResult()).get("text", ""))
    print(" ".join(filter(None, results)))
except:
    print("")
PYEOF
)

if [ -z "$TEXT" ] || [ "$TEXT" = " " ]; then
    notify-send -t 2000 "❌ No speech detected" "Try speaking louder" 2>/dev/null
    exit 0
fi

notify-send -t 3000 "📝 You said:" "$TEXT" 2>/dev/null

# Send to OpenClaw agent with JSON output
cd "$OPENCLAW_DIR"
JSON_RESPONSE=$(node openclaw.mjs agent --session-id "voice" --message "$TEXT" --json 2>/dev/null)

# Extract text from JSON response
RESPONSE=$(echo "$JSON_RESPONSE" | python3 -c "
import sys, json
try:
    data = json.load(sys.stdin)
    payloads = data.get('result', {}).get('payloads', [])
    texts = [p.get('text', '') for p in payloads if p.get('text')]
    print(' '.join(texts))
except:
    print('')
" 2>/dev/null)

if [ -n "$RESPONSE" ]; then
    # Speak the response
    "$VOICE_DIR/speak.sh" "$RESPONSE"
    notify-send -t 5000 "🤖 Voidwalker:" "${RESPONSE:0:200}" 2>/dev/null
else
    notify-send -t 2000 "❌ No response from agent" 2>/dev/null
fi
