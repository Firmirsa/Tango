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


# Jappement de Tango (aigu, court) / aboiement joyeux
def bark(pitch: float = 520.0, dur: float = 0.18, yelp: bool = False) -> np.ndarray:
    n = int(SR * dur)
    t = np.arange(n) / SR
    f = pitch * (1.0 + (0.6 if yelp else 0.25) * np.sin(np.pi * t / dur)) * (1.0 - (0.35 if yelp else 0.1) * t / dur)
    phase = 2 * np.pi * np.cumsum(f) / SR
    x = np.sin(phase) + 0.5 * np.sin(2 * phase) + 0.25 * np.sin(3 * phase)
    x += 0.35 * lowpass(rng.standard_normal(n), 0.4)
    return norm(x * env(n, 0.005, dur * (0.5 if yelp else 0.35)), 0.8)


def door_slam() -> np.ndarray:
    n = int(SR * 0.5)
    t = np.arange(n) / SR
    body = np.sin(2 * np.pi * 55 * t) * env(n, 0.001, 0.07)
    metal = sum(np.sin(2 * np.pi * f * t) for f in (310, 470, 830)) * env(n, 0.001, 0.05) * 0.3
    click = lowpass(rng.standard_normal(n), 0.6) * env(n, 0.0005, 0.012)
    return norm(body + metal + click, 0.9)


# Moteur de camionnette : grondement grave avec harmoniques et irrégularités
def engine(seconds: float = 6.0) -> np.ndarray:
    n = int(SR * seconds)
    t = np.arange(n) / SR
    rpm = 32 + 10 * np.clip((t - 0.6) / 1.2, 0, 1) + 2 * np.sin(2 * np.pi * 0.7 * t)
    phase = 2 * np.pi * np.cumsum(rpm) / SR
    x = np.sign(np.sin(phase)) * 0.3 + np.sin(phase) + 0.5 * np.sin(2 * phase) + 0.3 * np.sin(3.01 * phase)
    x = lowpass(x, 0.08) + 0.15 * lowpass(rng.standard_normal(n), 0.05)
    fade = np.ones(n)
    fade[: int(SR * 0.3)] = np.linspace(0, 1, int(SR * 0.3))
    return norm(x * fade, 0.8)


def ball_bounce() -> np.ndarray:
    n = int(SR * 0.12)
    t = np.arange(n) / SR
    x = np.sin(2 * np.pi * 180 * t * (1 - t * 2)) * env(n, 0.001, 0.025)
    x += lowpass(rng.standard_normal(n), 0.3) * env(n, 0.0005, 0.01) * 0.5
    return norm(x, 0.6)


# Clochette du collier : tintement métallique (partiels inharmoniques)
def bell() -> np.ndarray:
    n = int(SR * 1.2)
    t = np.arange(n) / SR
    x = sum(a * np.sin(2 * np.pi * f * t) * np.exp(-t / d) for f, a, d in
            ((2100, 1.0, 0.35), (3350, 0.5, 0.2), (5200, 0.3, 0.12), (1250, 0.25, 0.5)))
    return norm(x * env(n, 0.001, 10.0), 0.5)


# Radio des Rabatteurs : grésillement + bips, bande étroite
def radio() -> np.ndarray:
    n = int(SR * 0.9)
    t = np.arange(n) / SR
    noise = rng.standard_normal(n)
    band = lowpass(noise, 0.35) - lowpass(noise, 0.08)
    gate = (np.sin(2 * np.pi * 11 * t) > -0.2).astype(float) * 0.7 + 0.3
    chirp = np.sin(2 * np.pi * 1400 * t) * ((t > 0.05) & (t < 0.12)) * 0.5
    x = band * gate * env(n, 0.01, 0.45) + chirp
    return norm(x, 0.6)


# Pas de botte lourde (grave + crissement)
def boot_step() -> np.ndarray:
    n = int(SR * 0.25)
    t = np.arange(n) / SR
    thud = np.sin(2 * np.pi * 60 * t) * env(n, 0.002, 0.05)
    grit = lowpass(rng.standard_normal(n), 0.4) * env(n, 0.001, 0.03)
    return norm(thud + 0.6 * grit, 0.8)


# Pluie : bruit doux + gouttes, boucle
def rain_loop(seconds: float = 8.0) -> np.ndarray:
    n = int(SR * seconds)
    x = lowpass(rng.standard_normal(n), 0.25) * 0.35
    drops = np.zeros(n)
    for _ in range(int(seconds * 90)):
        i = rng.integers(0, n - 2000)
        k = np.arange(800)
        drops[i:i + 800] += np.sin(2 * np.pi * rng.uniform(1500, 4000) * k / SR) * np.exp(-k / 120.0) * rng.uniform(0.05, 0.25)
    x = norm(x + drops, 0.5)
    fade = SR
    x[-fade:] = x[-fade:] * np.linspace(1, 0, fade) + x[:fade] * np.linspace(0, 1, fade)
    return x[fade:] if False else x


if __name__ == "__main__":
    save("rain_loop", rain_loop())
    save("radio", radio())
    save("boot_step", boot_step())
    save("bark", bark())
    save("yelp", bark(760.0, 0.32, True))
    save("door_slam", door_slam())
    save("engine", engine())
    save("ball_bounce", ball_bounce())
    save("bell", bell())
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
