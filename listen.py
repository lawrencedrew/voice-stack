#!/usr/bin/env python3
"""
listen.py - Voice input using Vosk (Speech-to-Text)
Listens to microphone and outputs transcribed text.
Press Ctrl+C to stop.
"""

import sys
import queue
import json
import sounddevice as sd
from vosk import Model, KaldiRecognizer

MODEL_PATH = "/home/void/voice-stack/models/vosk-en"
SAMPLE_RATE = 16000

def main():
    print("Loading voice recognition model...", file=sys.stderr)
    model = Model(MODEL_PATH)
    recognizer = KaldiRecognizer(model, SAMPLE_RATE)
    
    q = queue.Queue()
    
    def callback(indata, frames, time, status):
        if status:
            print(status, file=sys.stderr)
        q.put(bytes(indata))
    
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
                    if text:
                        print(text)
                        sys.stdout.flush()
    except KeyboardInterrupt:
        print("\n👋 Stopped listening.", file=sys.stderr)

if __name__ == "__main__":
    main()
