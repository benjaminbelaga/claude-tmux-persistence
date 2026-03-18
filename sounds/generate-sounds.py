#!/usr/bin/env python3
"""
Generate notification sounds for Claude Code tmux hooks.
Run once to pre-generate all audio files.

Usage:
    python3 generate-sounds.py [output_dir]
    Default output: ./sounds/ (or ~/.claude/sounds/ if CLAUDE_SOUNDS_DIR is set)

Generated files:
    note-{1..8}.wav     - Musical scale C4-C5 (bell timbre)
    success.wav         - Ascending chime (C-E-G)
    alert.wav           - Descending chime (G-E-C)
    error.wav           - Low descending tone
    ping.wav            - Quick high ping
"""
import wave, struct, math, os, sys, subprocess, time

SAMPLE_RATE = 44100

# C major scale frequencies
SCALE = [
    (1, "C4",  261.63),
    (2, "D4",  293.66),
    (3, "E4",  329.63),
    (4, "F4",  349.23),
    (5, "G4",  392.00),
    (6, "A4",  440.00),
    (7, "B4",  493.88),
    (8, "C5",  523.25),
]

def fm_bell(frequency, duration):
    """FM synthesis bell tone - metallic and pleasant."""
    n_samples = int(SAMPLE_RATE * duration)
    samples = []
    mod_freq = frequency * 1.4  # non-integer ratio for bell character

    for i in range(n_samples):
        t = i / SAMPLE_RATE

        # Fast attack, exponential decay
        attack = 0.002
        env = (t / attack) if t < attack else math.exp(-6.0 * (t - attack))

        # FM modulation index decays (bright attack, pure sustain)
        mod_index = 2.5 * math.exp(-8.0 * t) + 0.15
        modulator = mod_index * math.sin(2 * math.pi * mod_freq * t)
        sample = env * math.sin(2 * math.pi * frequency * t + modulator)

        # Subtle sub-octave for warmth
        sample += 0.12 * env * math.sin(2 * math.pi * frequency * 0.5 * t)

        # Anti-click fade out (last 5ms)
        fade_n = int(0.005 * SAMPLE_RATE)
        if i > n_samples - fade_n:
            sample *= (n_samples - i) / fade_n

        samples.append(sample)
    return samples

def mix_at(sequences, total_duration):
    """Mix multiple (samples, start_time) into one buffer."""
    total_n = int(SAMPLE_RATE * total_duration)
    mixed = [0.0] * total_n
    for samples, start in sequences:
        start_i = int(SAMPLE_RATE * start)
        for j, s in enumerate(samples):
            idx = start_i + j
            if idx < total_n:
                mixed[idx] += s
    return mixed

def normalize_and_write(samples, filename, volume=0.75):
    """Normalize samples to [-volume, +volume] and write WAV."""
    mx = max(abs(s) for s in samples) or 1.0
    with wave.open(filename, 'w') as w:
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(SAMPLE_RATE)
        for s in samples:
            val = int((s / mx) * volume * 32767)
            w.writeframes(struct.pack('<h', max(-32768, min(32767, val))))

def generate_speech(output_dir):
    """Pre-generate spoken numbers using macOS 'say' command (macOS only)."""
    if not _has_command("say"):
        print("  Speech generation skipped (macOS 'say' not available)")
        return

    words_en = ["one", "two", "three", "four", "five", "six", "seven", "eight"]
    words_fr = ["un", "deux", "trois", "quatre", "cinq", "six", "sept", "huit"]

    speech_dir = os.path.join(output_dir, "speech")
    os.makedirs(speech_dir, exist_ok=True)

    for i, word in enumerate(words_en, 1):
        outfile = os.path.join(speech_dir, f"en-{i}.aiff")
        subprocess.run(["say", "-v", "Samantha", "-r", "250", "-o", outfile, word],
                       capture_output=True, timeout=10)
    print(f"  Generated 8 English speech files")

    for i, word in enumerate(words_fr, 1):
        outfile = os.path.join(speech_dir, f"fr-{i}.aiff")
        subprocess.run(["say", "-v", "Thomas", "-r", "250", "-o", outfile, word],
                       capture_output=True, timeout=10)
    print(f"  Generated 8 French speech files")

def _has_command(cmd):
    """Check if a command exists on the system."""
    import shutil
    return shutil.which(cmd) is not None

def main():
    default_dir = os.environ.get("CLAUDE_SOUNDS_DIR",
                                  os.path.join(os.path.dirname(os.path.abspath(__file__))))
    output_dir = sys.argv[1] if len(sys.argv) > 1 else default_dir
    os.makedirs(output_dir, exist_ok=True)

    start = time.time()

    # --- Scale notes (bell timbre) ---
    print("Generating scale notes...")
    for num, name, freq in SCALE:
        filename = os.path.join(output_dir, f"note-{num}.wav")
        samples = fm_bell(freq, 0.35)
        normalize_and_write(samples, filename)
    print(f"  Generated 8 scale notes (C4-C5)")

    # --- Compound tones ---
    print("Generating compound tones...")

    # Success: ascending C5-E5-G5
    success = mix_at([
        (fm_bell(523.25, 0.3), 0.00),
        (fm_bell(659.25, 0.3), 0.10),
        (fm_bell(783.99, 0.4), 0.20),
    ], 0.6)
    normalize_and_write(success, os.path.join(output_dir, "success.wav"))

    # Alert: descending G5-E5-C5
    alert = mix_at([
        (fm_bell(783.99, 0.3), 0.00),
        (fm_bell(659.25, 0.3), 0.10),
        (fm_bell(523.25, 0.4), 0.20),
    ], 0.6)
    normalize_and_write(alert, os.path.join(output_dir, "alert.wav"))

    # Error: two low descending notes
    error = mix_at([
        (fm_bell(220.0, 0.25), 0.00),
        (fm_bell(196.0, 0.35), 0.15),
    ], 0.5)
    normalize_and_write(error, os.path.join(output_dir, "error.wav"))

    # Ping: quick high note
    normalize_and_write(fm_bell(880.0, 0.2), os.path.join(output_dir, "ping.wav"))

    print(f"  Generated success.wav, alert.wav, error.wav, ping.wav")

    # --- Speech files (macOS only) ---
    print("Generating speech files...")
    try:
        generate_speech(output_dir)
    except Exception as e:
        print(f"  Speech generation skipped: {e}")

    elapsed = time.time() - start
    print(f"\nDone! All files in {output_dir} ({elapsed:.1f}s)")

if __name__ == "__main__":
    main()
