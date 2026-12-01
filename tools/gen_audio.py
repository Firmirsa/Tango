"""Génère les sons placeholder (bruit filtré, synthèse simple) en WAV.
À remplacer plus tard par de vrais sons (CC0 ou enregistrés).

    python3 tools/gen_audio.py
"""
import wave
from pathlib import Path

import numpy as np

SR = 44100
OUT = Path(__file__).resolve().parent.parent / "assets" / "audio"
rng = np.random.default_rng(42)


def save(name: str, x: np.ndarray) -> None:
    x = np.clip(x, -1.0, 1.0)
    data = (x * 32767).astype(np.int16)
    OUT.mkdir(parents=True, exist_ok=True)
    with wave.open(str(OUT / f"{name}.wav"), "wb") as w:
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(SR)
        w.writeframes(data.tobytes())
    print("wrote", name)


def lowpass(x: np.ndarray, alpha: float) -> np.ndarray:
    """Filtre passe-bas simple (1 pôle). alpha petit = plus sourd."""
    y = np.zeros_like(x)
    acc = 0.0
    for i, v in enumerate(x):
        acc += alpha * (v - acc)
        y[i] = acc
    return y


def env(n: int, attack: float, decay: float) -> np.ndarray:
    t = np.arange(n) / SR
    a = np.clip(t / max(attack, 1e-4), 0, 1)
    return a * np.exp(-t / decay)


def norm(x: np.ndarray, peak: float = 0.9) -> np.ndarray:
    return x / (np.max(np.abs(x)) + 1e-9) * peak


# Vent : bruit brun filtré, amplitude qui respire lentement. Boucle sans couture (fondu croisé).
def wind_loop(seconds: float = 12.0) -> np.ndarray:
    n = int(SR * seconds)
    white = rng.standard_normal(n + SR)
    brown = np.cumsum(white)
    brown -= lowpass(brown, 0.0005)  # retire la dérive
    x = lowpass(brown, 0.05)
    t = np.arange(len(x)) / SR
    gust = 0.55 + 0.45 * np.sin(2 * np.pi * t / 6.0) * np.sin(2 * np.pi * t / 2.7 + 1.0)
    x = norm(x * gust, 0.6)
    fade = SR
    head, body = x[:fade], x[fade:]
    body[-fade:] = body[-fade:] * np.linspace(1, 0, fade) + head * np.linspace(0, 1, fade)
    return body


# Pas dans l'herbe : petit froissement court.
def step(seed: int) -> np.ndarray:
    r = np.random.default_rng(seed)
    n = int(SR * 0.16)
    x = r.standard_normal(n)
    x = lowpass(x, 0.25 + 0.1 * r.random()) - lowpass(x, 0.02)
    return norm(x * env(n, 0.004, 0.035), 0.7)


def thump(dur: float = 0.35, freq: float = 70.0) -> np.ndarray:
    n = int(SR * dur)
    t = np.arange(n) / SR
    body = np.sin(2 * np.pi * freq * t * (1 - 0.4 * t / dur)) * env(n, 0.002, 0.08)
    noise = lowpass(rng.standard_normal(n), 0.15) * env(n, 0.001, 0.03)
    return norm(body + noise * 0.8, 0.85)


def whoosh(dur: float = 0.3) -> np.ndarray:
    n = int(SR * dur)
    t = np.linspace(0, 1, n)
    x = lowpass(rng.standard_normal(n), 0.12) * np.sin(np.pi * t) ** 2
    return norm(x, 0.5)


def cloth(dur: float = 0.45) -> np.ndarray:
    n = int(SR * dur)
    x = lowpass(rng.standard_normal(n), 0.3)
    t = np.linspace(0, 1, n)
    e = np.sin(np.pi * t) * (0.6 + 0.4 * np.sin(2 * np.pi * 7 * t))
    return norm(x * e, 0.45)


def scrape(dur: float = 1.5) -> np.ndarray:
    n = int(SR * dur)
    t = np.arange(n) / SR
    x = lowpass(rng.standard_normal(n), 0.08)
    grit = (np.sin(2 * np.pi * 37 * t) > 0.6) * 0.5 + 0.5
    x = x * grit
    fade = int(SR * 0.2)
    x[:fade] *= np.linspace(0, 1, fade)
    x[-fade:] *= np.linspace(1, 0, fade)
    return norm(x, 0.5)


# Grésillement d'un lampadaire : bourdonnement 100 Hz + harmoniques.
def lamp_hum(seconds: float = 4.0) -> np.ndarray:
    n = int(SR * seconds)
    t = np.arange(n) / SR
    x = sum(np.sin(2 * np.pi * 100 * k * t) / k for k in range(1, 6))
    x += 0.15 * lowpass(rng.standard_normal(n), 0.5)
    return norm(x, 0.3)


if __name__ == "__main__":
    save("wind_loop", wind_loop())
    for i in range(4):
        save(f"step_{i}", step(i))
    save("step", step(9))
    save("land", thump())
    save("jump", whoosh())
    save("grab", cloth(0.25))
    save("climb", cloth(0.6))
    save("box_scrape", scrape())
    save("lamp_hum", lamp_hum())
