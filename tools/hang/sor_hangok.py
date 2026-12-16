# Sörös hangok szintetizálása (saját, jogtiszta): böfögés, kupaknyitás, üvegkoccanás.
# Futtatás: python sor_hangok.py <kimeneti mappa>   (numpy + scipy kell; ogg-hoz ffmpeg)
# Kimenet: bofog.ogg, sor_nyit.ogg, sor_kivesz.ogg, uveg_koppan.ogg
import os
import subprocess
import sys
import wave

import numpy as np
from scipy import signal

SR = 44100
rng = np.random.default_rng(1926)


def ido(mp):
    return np.arange(int(SR * mp)) / SR


def savszuro(x, lo, hi, rend=2):
    sos = signal.butter(rend, [lo, hi], btype="bandpass", fs=SR, output="sos")
    return signal.sosfilt(sos, x)


def rezonator(x, f, bw):
    # kétpólusú formáns-szűrő
    r = np.exp(-np.pi * bw / SR)
    a = [1.0, -2.0 * r * np.cos(2 * np.pi * f / SR), r * r]
    return signal.lfilter([1.0 - r], a, x)


def bofog():
    hossz = 0.95
    n = int(SR * hossz)
    t = ido(hossz)
    # alapfrekvencia: 105 -> 68 Hz, erős szabálytalansággal (recsegő hang)
    f0 = np.interp(t, [0, 0.15, 0.6, hossz], [105, 92, 75, 66])
    jel = np.zeros(n)
    poz = 0.0
    while poz < n:
        i = int(poz)
        f = f0[min(i, n - 1)] * (1.0 + rng.normal(0, 0.12))
        per = SR / max(f, 30.0)
        # egy hangszalag-impulzus (lecsengő), változó erővel
        L = int(per)
        imp = np.exp(-np.arange(L) / (per * 0.18)) * (0.6 + 0.8 * rng.random())
        if rng.random() < 0.18:   # néha kimarad / alharmonikus
            imp *= 0.25
        e = min(n, i + L)
        jel[i:e] += imp[: e - i]
        poz += per
    jel += rng.normal(0, 0.05, n)          # levegő
    # a nyelőcső / száj formánsai ("ööö-a" hangzás)
    out = rezonator(jel, 470, 120) * 1.0 + rezonator(jel, 950, 180) * 0.55 + rezonator(jel, 2400, 400) * 0.18
    out += rezonator(jel, 250, 90) * 0.6
    # recsegés: 22-30 Hz-es amplitúdó-remegés
    rec = 0.75 + 0.25 * np.sin(2 * np.pi * np.cumsum(24 + 6 * rng.random(n)) / SR)
    burok = np.interp(t, [0, 0.035, 0.12, 0.55, 0.85, hossz], [0, 1.0, 0.85, 0.7, 0.25, 0])
    out *= rec * burok
    out = signal.sosfilt(signal.butter(2, 60, btype="highpass", fs=SR, output="sos"), out)
    return out


def koccanas(frekik, lecsenges, hossz=0.5, er=1.0):
    t = ido(hossz)
    x = np.zeros_like(t)
    for f, d, a in zip(frekik, lecsenges, [1.0, 0.7, 0.5, 0.35, 0.25, 0.2]):
        x += a * np.sin(2 * np.pi * f * t + rng.random() * 6) * np.exp(-t / d)
    # ütés-zaj az elején
    kl = int(SR * 0.004)
    x[:kl] += savszuro(rng.normal(0, 1, kl), 2000, 12000) * np.linspace(1, 0, kl) * 0.8
    return x * er


def keverd(hossz, *darabok):
    out = np.zeros(int(SR * hossz))
    for kezd, x in darabok:
        i = int(SR * kezd)
        e = min(len(out), i + len(x))
        out[i:e] += x[: e - i]
    return out


def sor_kivesz():
    # az üveg kihúzása: két koccanás a szomszéd üvegekkel + halk súrlódás
    a = koccanas([2350, 3870, 5510, 7420], [0.12, 0.08, 0.05, 0.03], 0.5, 1.0)
    b = koccanas([2190, 3610, 5230, 7010], [0.1, 0.07, 0.05, 0.03], 0.5, 0.55)
    surl = savszuro(rng.normal(0, 1, int(SR * 0.25)), 1500, 6000) * np.hanning(int(SR * 0.25)) * 0.08
    return keverd(0.8, (0.0, surl), (0.06, a), (0.2, b))


def sor_nyit():
    # kupak-pattanás (fém) + szisszenés + pezsgés
    kl = int(SR * 0.02)
    pop = savszuro(rng.normal(0, 1, kl), 1800, 9000, 3) * np.exp(-np.arange(kl) / (SR * 0.004)) * 1.6
    fem = koccanas([3100, 4950, 6800], [0.03, 0.02, 0.015], 0.15, 0.35)
    sz_n = int(SR * 0.45)
    sziss = savszuro(rng.normal(0, 1, sz_n), 3000, 12000, 3) * np.exp(-np.arange(sz_n) / (SR * 0.11)) * 0.9
    pz_n = int(SR * 1.1)
    pezseg = np.zeros(pz_n)
    for _ in range(140):
        i = int(rng.random() ** 1.6 * (pz_n - 400))
        L = 120 + int(rng.random() * 200)
        f = 4000 + rng.random() * 6000
        pezseg[i:i + L] += np.sin(2 * np.pi * f * np.arange(L) / SR) * np.exp(-np.arange(L) / 40) * rng.random() * 0.25
    pezseg *= np.linspace(1, 0.2, pz_n)
    return keverd(1.3, (0.0, pop), (0.0, fem), (0.008, sziss), (0.05, pezseg))


def uveg_koppan():
    # üres üveg a földön: tompa koppanás + mélyebb üvegcsengés
    t = ido(0.08)
    tomp = np.sin(2 * np.pi * 160 * t) * np.exp(-t / 0.018) * 0.9
    tomp += savszuro(rng.normal(0, 1, len(t)), 200, 2500) * np.exp(-t / 0.01) * 0.5
    cs = koccanas([1180, 2050, 3320, 4710], [0.16, 0.1, 0.06, 0.04], 0.6, 0.55)
    return keverd(0.7, (0.0, tomp), (0.0, cs))


def ment(nev, x, mappa):
    x = x / (np.max(np.abs(x)) + 1e-9) * 0.89
    wav = os.path.join(mappa, nev + ".wav")
    with wave.open(wav, "wb") as w:
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(SR)
        w.writeframes((x * 32767).astype(np.int16).tobytes())
    subprocess.run(["ffmpeg", "-y", "-loglevel", "error", "-i", wav, "-c:a", "libvorbis", "-q:a", "5",
                    os.path.join(mappa, nev + ".ogg")], check=True)
    os.remove(wav)


if __name__ == "__main__":
    mappa = sys.argv[1] if len(sys.argv) > 1 else "."
    os.makedirs(mappa, exist_ok=True)
    ment("bofog", bofog(), mappa)
    ment("sor_nyit", sor_nyit(), mappa)
    ment("sor_kivesz", sor_kivesz(), mappa)
    ment("uveg_koppan", uveg_koppan(), mappa)
    print("kész:", mappa)
