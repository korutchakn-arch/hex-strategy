"""Генератор фоновой музыки главного меню: мрачный гнетущий эмбиент.

Трек целиком синтезирован этим скриптом (никаких сэмплов и чужих записей),
поэтому принадлежит проекту. Запуск из корня проекта:

    python tools/make_menu_music.py

Нужны numpy и ffmpeg (с кодеком vorbis). Результат:
    assets/music/main_menu_theme.ogg

Трек бесшовно зацикливается: все слои считаются на кольцевой временной оси
(хвосты нот и реверберации переходят в начало), поэтому стык не слышен.

Слои:
  * низкий гул (дрон на ре) с медленным «дыханием»;
  * хоровой пад: аккорды ре-минора с фригийской ступенью (Eb), формантный
    фильтр «а-а» придаёт звучание далёкого хора;
  * редкий колокол (неровные обертоны, долгое затухание);
  * скупая мелодия щипковым инструментом в низком регистре;
  * глухие удары «литавры» на смене частей;
  * ветер (окрашенный шум);
  * общая реверберация «склепа» (свёртка с синтетическим импульсом).
"""

import os
import subprocess
import sys

import numpy as np

SR = 44100
CHORD_SEC = 10.0
# Ре минор: i - VI - iv - V | i - bII - iv - V (bII = Eb, фригийская «тревога»)
CHORDS = [
    ["D2", "D3", "F3", "A3"],
    ["Bb1", "Bb2", "D3", "F3"],
    ["G1", "G2", "Bb2", "D3"],
    ["A1", "A2", "C#3", "E3"],
    ["D2", "D3", "F3", "A3", "D4"],
    ["Eb2", "Eb3", "G3", "Bb3"],
    ["G1", "G2", "Bb2", "D3", "G3"],
    ["A1", "A2", "C#3", "E3", "A3"],
]
N = int(SR * CHORD_SEC * len(CHORDS))
T = np.arange(N) / SR
rng = np.random.default_rng(1347)

NOTE_INDEX = {"C": 0, "C#": 1, "Db": 1, "D": 2, "D#": 3, "Eb": 3, "E": 4, "F": 5,
              "F#": 6, "Gb": 6, "G": 7, "G#": 8, "Ab": 8, "A": 9, "A#": 10, "Bb": 10, "B": 11}


def freq(name: str) -> float:
    pitch, octave = name[:-1], int(name[-1])
    midi = 12 * (octave + 1) + NOTE_INDEX[pitch]
    return 440.0 * 2 ** ((midi - 69) / 12)


def add_wrapped(buf: np.ndarray, start: int, sig: np.ndarray) -> None:
    """Добавляет сигнал в кольцевой буфер: хвост за концом уходит в начало."""
    idx = (start + np.arange(len(sig))) % len(buf)
    np.add.at(buf, idx, sig)


def spectral_filter(sig: np.ndarray, gain_fn) -> np.ndarray:
    """Кольцевая фильтрация через FFT: gain_fn(частоты Гц) -> множитель."""
    spec = np.fft.rfft(sig)
    f = np.fft.rfftfreq(len(sig), 1 / SR)
    return np.fft.irfft(spec * gain_fn(f), n=len(sig))


def lowpass(cut: float, order: float = 2.0):
    return lambda f: 1.0 / np.sqrt(1.0 + (f / cut) ** (2 * order))


def periodic_lfo(cycles: int, phase: float = 0.0) -> np.ndarray:
    """LFO с целым числом периодов на длину трека (для бесшовной петли)."""
    return np.sin(2 * np.pi * cycles * T / T[-1] * (N - 1) / N + phase)


# Волновая таблица «пилы» с ограниченной полосой (16 гармоник).
TABLE_LEN = 4096
_ph = np.arange(TABLE_LEN) / TABLE_LEN
SAW_TABLE = sum(np.sin(2 * np.pi * h * _ph) / h ** 1.2 for h in range(1, 17))
SAW_TABLE /= np.max(np.abs(SAW_TABLE))


def saw_voice(f0: float, length: int, detune_cents: float, vib_rate: float) -> np.ndarray:
    t = np.arange(length) / SR
    f = f0 * 2 ** (detune_cents / 1200) * (1 + 0.003 * np.sin(2 * np.pi * vib_rate * t + rng.uniform(0, 6.28)))
    phase = (np.cumsum(f) / SR + rng.uniform()) % 1.0
    return np.interp(phase * TABLE_LEN, np.arange(TABLE_LEN), SAW_TABLE, period=TABLE_LEN)


def make_pad() -> np.ndarray:
    pad = np.zeros(N)
    overlap = 3.5
    seg_len = int(SR * (CHORD_SEC + 2 * overlap))
    t = np.arange(seg_len) / SR
    # Плавный подъём и спад с перекрытием соседних аккордов.
    env = np.clip(np.minimum(t / (2 * overlap), (t[-1] - t) / (2 * overlap)), 0, 1)
    env = np.sin(env * np.pi / 2) ** 2
    for i, chord in enumerate(CHORDS):
        start = int(SR * (i * CHORD_SEC - overlap))
        seg = np.zeros(seg_len)
        for note in chord:
            f0 = freq(note)
            amp = 1.4 if f0 < 80 else 1.0
            for det in (-7.0, 0.0, 6.0):
                seg += amp * saw_voice(f0, seg_len, det, rng.uniform(4.2, 5.4))
        add_wrapped(pad, start, seg * env)
    # Формантный фильтр «а-а» (хор) + затемнение верхов.
    def choir(f):
        formants = (np.exp(-((f - 650) / 180) ** 2) * 1.0
                    + np.exp(-((f - 1080) / 220) ** 2) * 0.55
                    + np.exp(-((f - 2650) / 300) ** 2) * 0.18)
        return (0.35 + 1.6 * formants) * lowpass(2200, 2)(f)
    pad = spectral_filter(pad, choir)
    # Медленное «дыхание» громкости.
    pad *= 0.8 + 0.2 * periodic_lfo(5)
    return pad / np.max(np.abs(pad))


def loop_freq(f: float) -> float:
    """Округляет частоту до целого числа периодов на трек: стык без щелчка."""
    length = N / SR
    return round(f * length) / length


def make_drone() -> np.ndarray:
    f0 = loop_freq(freq("D1"))
    d = (np.sin(2 * np.pi * f0 * T)
         + 0.6 * np.sin(2 * np.pi * f0 * 2.0 * T + 0.3)
         + 0.35 * np.sin(2 * np.pi * f0 * 3.0 * T + 1.1)
         + 0.25 * np.sin(2 * np.pi * loop_freq(f0 * 1.5) * T + 2.0))
    # Медленные биения: частоты подобраны так, чтобы петля сходилась.
    beat = np.sin(2 * np.pi * loop_freq(f0 + 1.0 / CHORD_SEC) * T)
    d = d + 0.5 * beat
    d *= 0.75 + 0.25 * periodic_lfo(3, 1.0)
    return d / np.max(np.abs(d))


def bell(f0: float, dur: float) -> np.ndarray:
    t = np.arange(int(SR * dur)) / SR
    partials = [(0.5, 1.0, 1.0), (1.0, 0.8, 0.7), (1.19, 0.5, 0.5), (1.56, 0.45, 0.4),
                (2.0, 0.4, 0.35), (2.51, 0.3, 0.25), (2.66, 0.25, 0.2), (3.01, 0.2, 0.15), (4.1, 0.12, 0.1)]
    s = np.zeros_like(t)
    for ratio, amp, decay_scale in partials:
        s += amp * np.sin(2 * np.pi * f0 * ratio * t) * np.exp(-t / (dur * 0.35 * decay_scale))
    attack = np.minimum(t / 0.004, 1.0)
    return s * attack


def make_bells() -> np.ndarray:
    b = np.zeros(N)
    # Колокол бьёт на начале части и в середине длинного аккорда.
    for sec, note in [(0.2, "D3"), (40.2, "D3"), (52.0, "A2"), (75.0, "C#3")]:
        add_wrapped(b, int(SR * sec), bell(freq(note), 9.0))
    b = spectral_filter(b, lowpass(3500, 1.5))
    return b / np.max(np.abs(b))


def pluck(f0: float, dur: float) -> np.ndarray:
    t = np.arange(int(SR * dur)) / SR
    s = np.zeros_like(t)
    for h in range(1, 10):
        s += (0.9 ** h) / h * np.sin(2 * np.pi * f0 * h * t) * np.exp(-t * (0.9 + 0.7 * h))
    return s * np.minimum(t / 0.006, 1.0)


def make_melody() -> np.ndarray:
    m = np.zeros(N)
    # (секунда, нота): скупая фраза в низком регистре, отвечает аккордам.
    phrase = [
        (2.0, "A3"), (4.5, "F3"), (6.5, "E3"), (8.0, "D3"),
        (12.0, "D3"), (14.0, "F3"), (16.5, "Bb3"), (18.5, "A3"),
        (22.0, "G3"), (24.5, "Bb3"), (27.0, "A3"),
        (32.0, "C#4"), (34.5, "E3"), (37.0, "A3"),
        (45.0, "F3"), (47.5, "E3"), (49.0, "D3"),
        (52.5, "G3"), (55.0, "Bb3"), (57.0, "A3"), (59.0, "G3"),
        (62.5, "D4"), (65.0, "Bb3"), (68.0, "G3"),
        (72.0, "E3"), (74.0, "C#3"), (77.0, "A2"),
    ]
    for sec, note in phrase:
        add_wrapped(m, int(SR * sec), pluck(freq(note), 5.0) * rng.uniform(0.75, 1.0))
    return m / np.max(np.abs(m))


def make_drums() -> np.ndarray:
    d = np.zeros(N)
    dur = 3.0
    t = np.arange(int(SR * dur)) / SR
    f = 55 * (1 + 0.6 * np.exp(-t * 18))
    hit = np.sin(2 * np.pi * np.cumsum(f) / SR) * np.exp(-t * 1.6)
    hit += 0.15 * rng.standard_normal(len(t)) * np.exp(-t * 25)
    for sec, amp in [(0.0, 1.0), (40.0, 1.0), (50.0, 0.6), (70.0, 0.7), (71.6, 0.5)]:
        add_wrapped(d, int(SR * sec), hit * amp)
    d = spectral_filter(d, lowpass(400, 2))
    return d / np.max(np.abs(d))


def make_wind() -> np.ndarray:
    noise = rng.standard_normal(N)
    w = spectral_filter(noise, lambda f: np.exp(-((f - 420) / 260) ** 2) + 0.3 * np.exp(-((f - 900) / 400) ** 2))
    w *= 0.45 + 0.55 * (0.5 + 0.5 * periodic_lfo(4, 0.7)) * (0.6 + 0.4 * periodic_lfo(11, 2.1))
    return w / np.max(np.abs(w))


def reverb_ir(seconds: float, seed: int) -> np.ndarray:
    r = np.random.default_rng(seed)
    t = np.arange(int(SR * seconds)) / SR
    ir = r.standard_normal(len(t)) * np.exp(-t * 6.9 / seconds)
    ir[: int(SR * 0.02)] *= np.linspace(0, 1, int(SR * 0.02))
    return ir / np.sqrt(np.sum(ir ** 2))


def circular_reverb(sig: np.ndarray, ir: np.ndarray) -> np.ndarray:
    padded = np.zeros(N)
    padded[: len(ir)] = ir
    wet = np.fft.irfft(np.fft.rfft(sig) * np.fft.rfft(padded), n=N)
    return spectral_filter(wet, lowpass(3000, 1.5))


def render() -> np.ndarray:
    """Возвращает стерео-трек (N, 2) в диапазоне -1..1."""
    pad, drone, bells, melody, drums, wind = (make_pad(), make_drone(), make_bells(),
                                               make_melody(), make_drums(), make_wind())
    # Стерео: слои слегка разведены по панораме, реверберация разная слева и справа.
    dry_l = 0.55 * pad + 0.42 * drone + 0.22 * bells + 0.30 * melody + 0.38 * drums + 0.07 * wind
    dry_r = 0.55 * pad + 0.42 * drone + 0.18 * bells + 0.24 * melody + 0.38 * drums + 0.07 * np.roll(wind, SR * 7)
    pad_shift = 0.05 * np.roll(pad, int(SR * 0.013))
    dry_r += pad_shift
    wet_l = circular_reverb(dry_l, reverb_ir(5.5, 1))
    wet_r = circular_reverb(dry_r, reverb_ir(5.5, 2))
    left = 0.65 * dry_l + 0.9 * wet_l
    right = 0.65 * dry_r + 0.9 * wet_r
    stereo = np.stack([left, right], axis=1)
    stereo = np.tanh(stereo / np.max(np.abs(stereo)) * 1.2)  # мягкое ограничение
    stereo *= 0.85 / np.max(np.abs(stereo))
    return stereo


def main() -> None:
    out_path = sys.argv[1] if len(sys.argv) > 1 else os.path.join("assets", "music", "main_menu_theme.ogg")
    stereo = render()
    pcm = (stereo * 32767).astype("<i2").tobytes()
    os.makedirs(os.path.dirname(out_path) or ".", exist_ok=True)
    subprocess.run(
        ["ffmpeg", "-y", "-loglevel", "error", "-f", "s16le", "-ar", str(SR), "-ac", "2", "-i", "-",
         "-c:a", "libvorbis", "-q:a", "5", out_path],
        input=pcm, check=True)
    print(f"Готово: {out_path} ({N / SR:.0f} с, петля)")


if __name__ == "__main__":
    main()
