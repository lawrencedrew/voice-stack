#!/usr/bin/env python3
"""
voice_assistant.py - Full voice loop with OpenClaw integration
Listen → Send to OpenClaw → Speak response
"""

import sys
import os
import queue
import json
import subprocess
import sounddevice as sd
from vosk import Model, KaldiRecognizer

MODEL_PATH = "/home/void/voice-stack/models/vosk-en"
SPEAK_SCRIPT = "/home/void/voice-stack/speak.sh"
SAMPLE_RATE = 16000

# Wake word (optional) - set to None to process all speech
WAKE_WORD = None  # e.g., "hey void" or "computer"

def speak(text):
    """Convert text to speech and play it."""
    subprocess.run([SPEAK_SCRIPT, text], check=False)

def send_to_openclaw(text):
    """Send message to OpenClaw and get response."""
    try:
        result = subprocess.run(
            ["openclaw", "chat", "--message", text],
            capture_output=True,
            text=True,
            timeout=60
        )
        return result.stdout.strip()
    except subprocess.TimeoutExpired:
        return "Sorry, I took too long to respond."
    except Exception as e:
        return f"Error communicating with OpenClaw: {e}"

def main():
    print("🚀 Loading voice recognition model...", file=sys.stderr)
    model = Model(MODEL_PATH)
    recognizer = KaldiRecognizer(model, SAMPLE_RATE)
    
    q = queue.Queue()
    
    def callback(indata, frames, time, status):
        if status:
            print(status, file=sys.stderr)
        q.put(bytes(indata))
    
    speak("Voice assistant online. Ready to help.")
    print("🎤 Listening... (Ctrl+C to stop)", file=sys.stderr)
    
    try:
        with sd.RawInputStream(
            samplerate=SAMPLE_RATE,
            blocksize=8000,
            dtype="int16",
            channels=1,
            callback=callback
        ):
            while True:
                data = q.get()
                if recognizer.AcceptWaveform(data):
                    result = json.loads(recognizer.Result())
                    text = result.get("text", "").strip()
                    
                    if not text:
                        continue
                    
                    # Check wake word if set
                    if WAKE_WORD:
                        if not text.lower().startswith(WAKE_WORD.lower()):
                            continue
                        text = text[len(WAKE_WORD):].strip()
                    
                    print(f"📝 You: {text}", file=sys.stderr)
                    
                    # Get response from OpenClaw
                    response = send_to_openclaw(text)
                    print(f"🤖 Voidwalker: {response}", file=sys.stderr)
                    
                    # Speak the response
                    speak(response)
                    
    except KeyboardInterrupt:
        speak("Goodbye!")
        print("\n👋 Voice assistant stopped.", file=sys.stderr)

if __name__ == "__main__":
    main()
