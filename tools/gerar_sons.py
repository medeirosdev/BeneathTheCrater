#!/usr/bin/env python3
"""Sintetiza todos os sons do jogo (efeitos, ambiente e música) em WAV.

Tudo é gerado por código: ruído filtrado, osciladores, envelopes e um reverb
de caverna. A semente é fixa, então rodar de novo gera os mesmos arquivos.

    python3 tools/gerar_sons.py            # escreve em assets/audio/
"""
import os
import sys
import wave

import numpy as np
from scipy import signal

SR = 44100
RAIZ = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "assets", "audio")
rng = np.random.default_rng(1945)


# --- Blocos básicos -------------------------------------------------------------

def t_(dur):
    return np.arange(int(dur * SR)) / SR


def ruido(dur):
    return rng.uniform(-1, 1, int(dur * SR))


def rosa(dur):
    n = int(dur * SR)
    b = [0.049922035, -0.095993537, 0.050612699, -0.004408786]
    a = [1, -2.494956002, 2.017265875, -0.522189400]
    return signal.lfilter(b, a, rng.uniform(-1, 1, n)) * 3.0


def marrom(dur):
    x = np.cumsum(rng.uniform(-1, 1, int(dur * SR)))
    x = signal.lfilter([1, -1], [1, -0.995], x)
    return x / (np.max(np.abs(x)) + 1e-9)


def passa(x, tipo, freq, ordem=2):
    if isinstance(freq, (list, tuple)):
        f = [min(max(v, 20), SR / 2 - 100) for v in freq]
    else:
        f = min(max(freq, 20), SR / 2 - 100)
    sos = signal.butter(ordem, f, btype=tipo, fs=SR, output="sos")
    return signal.sosfilt(sos, x)


def varredura(x, f0, f1, tipo="lowpass", passos=48):
    """Filtro com corte variando de f0 a f1 (exponencial) ao longo do som."""
    n = len(x)
    saida = np.zeros(n)
    blocos = np.array_split(np.arange(n), passos)
    zi = None
    for i, idx in enumerate(blocos):
        k = i / max(1, passos - 1)
        f = f0 * (f1 / f0) ** k
        sos = signal.butter(2, min(max(f, 30), SR / 2 - 200), btype=tipo, fs=SR, output="sos")
        if zi is None:
            zi = signal.sosfilt_zi(sos) * 0
        saida[idx], zi = signal.sosfilt(sos, x[idx], zi=zi)
    return saida


def env(dur, ataque=0.005, queda=None, curva=4.0):
    t = t_(dur)
    queda = dur - ataque if queda is None else queda
    e = np.clip(t / max(ataque, 1e-4), 0, 1)
    d = np.exp(-curva * np.clip(t - ataque, 0, None) / max(queda, 1e-4))
    return e * d


def tom(freq, dur, forma="sin", fim=None):
    t = t_(dur)
    if fim is None:
        fase = 2 * np.pi * freq * t
    else:
        f = freq * (fim / freq) ** (t / dur)
        fase = 2 * np.pi * np.cumsum(f) / SR
    if forma == "sin":
        return np.sin(fase)
    if forma == "tri":
        return 2 / np.pi * np.arcsin(np.sin(fase))
    if forma == "saw":
        return 2 * ((fase / (2 * np.pi)) % 1.0) - 1
    if forma == "sq":
        return np.sign(np.sin(fase))
    raise ValueError(forma)


def sino(freqs, dur, decaimentos=None, amps=None):
    """Parciais inarmônicos com decaimento próprio (metal, cristal)."""
    t = t_(dur)
    x = np.zeros_like(t)
    for i, f in enumerate(freqs):
        d = decaimentos[i] if decaimentos else 3.0 + i
        a = amps[i] if amps else 1.0 / (1 + i * 0.6)
        x += a * np.sin(2 * np.pi * f * t + rng.uniform(0, 6)) * np.exp(-d * t)
    return x


def mix(*partes):
    n = max(len(p) for p in partes)
    x = np.zeros(n)
    for p in partes:
        x[: len(p)] += p
    return x


def atraso(x, seg):
    return np.concatenate([np.zeros(int(seg * SR)), x])


def reverb(x, tempo=1.6, umido=0.3, brilho=4000):
    n = int(tempo * SR)
    ir = rng.uniform(-1, 1, n) * np.exp(-6.0 * np.arange(n) / n)
    ir = passa(ir, "lowpass", brilho)
    ir[: int(0.012 * SR)] *= np.linspace(0, 1, int(0.012 * SR))
    ir /= np.sqrt(np.sum(ir ** 2)) + 1e-9
    molhado = np.zeros(len(x) + n)
    conv = signal.fftconvolve(x, ir)
    molhado[: len(conv)] = conv[: len(x) + n]
    seco = np.concatenate([x, np.zeros(n)])
    return seco * (1 - umido) + molhado * umido * 1.4


def saturar(x, k=2.0):
    return np.tanh(x * k) / np.tanh(k)


def normalizar(x, pico=0.89):
    m = np.max(np.abs(x))
    return x * (pico / m) if m > 0 else x


def cortar_silencio(x, limiar=0.0015):
    idx = np.where(np.abs(x) > limiar)[0]
    if len(idx) == 0:
        return x
    fim = min(len(x), idx[-1] + int(0.02 * SR))
    y = x[:fim].copy()
    f = min(len(y), int(0.01 * SR))
    y[-f:] *= np.linspace(1, 0, f)
    return y


def salvar(nome, x, pico=0.89, cortar=True):
    x = normalizar(np.asarray(x, dtype=np.float64), pico)
    if cortar:
        x = cortar_silencio(x)
    dados = (np.clip(x, -1, 1) * 32767).astype(np.int16)
    caminho = os.path.join(RAIZ, nome + ".wav")
    with wave.open(caminho, "wb") as w:
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(SR)
        w.writeframes(dados.tobytes())
    return caminho


def laco(x, cauda):
    """Fecha um laço sem emenda: soma a cauda (depois do fim) no começo."""
    n = len(x) - cauda
    y = x[:n].copy()
    y[:cauda] += x[n:]
    return y


# --- Combate -------------------------------------------------------------------

def whoosh(dur=0.32, f0=500, f1=2600, peso=1.0):
    x = varredura(ruido(dur), f0, f1, "bandpass" if False else "lowpass")
    x = passa(x, "highpass", 180 / peso)
    e = np.sin(np.pi * np.clip(t_(dur) / dur, 0, 1)) ** 1.6
    corpo = tom(90 * peso, dur, "sin", 60 * peso) * e * 0.25 * peso
    return (x * e + corpo)


def impacto(peso=1.0, var=0):
    dur = 0.35 + 0.25 * peso
    t = t_(dur)
    soco = tom(110 / peso + var * 7, dur, "sin", 45) * np.exp(-14 * t / peso) * 1.2
    estalo = passa(ruido(dur), "bandpass", [300, 2200]) * np.exp(-40 * t) * 0.9
    tecido = passa(ruido(dur), "lowpass", 900) * np.exp(-18 * t) * 0.6
    x = saturar(soco + estalo + tecido, 2.5)
    return reverb(x, 0.9, 0.18)


def clang(base=1800, brilho=1.0, dur=1.4):
    parciais = [base, base * 1.47, base * 2.09, base * 2.76, base * 3.41, base * 4.17]
    x = sino(parciais, dur, [5, 6, 7.5, 9, 11, 13], [1, 0.8, 0.6, 0.45, 0.35, 0.25])
    ataque = passa(ruido(0.04), "highpass", 2500) * np.exp(-90 * t_(0.04)) * 1.4 * brilho
    x = mix(x, ataque)
    return reverb(x, 1.8, 0.32, 6000)


def gerar_combate():
    for i in range(3):
        salvar(f"golpe_{i+1}", whoosh(0.34 + 0.04 * i, 380 + 90 * i, 2400 + 300 * i), 0.7)
    salvar("golpe_pesado", whoosh(0.6, 220, 1800, 1.8), 0.8)
    for i in range(3):
        salvar(f"impacto_{i+1}", impacto(1.0, i))
    salvar("impacto_pesado", mix(impacto(1.8), atraso(passa(marrom(0.8), "lowpass", 160) * env(0.8, 0.005, 0.8, 4) * 0.8, 0.0)))
    # aparar: o "tim" metálico brilhante (o som mais importante do combate)
    for i in range(3):
        salvar(f"aparar_{i+1}", mix(clang(1650 + 160 * i, 1.4), impacto(0.6) * 0.35), 0.92)
    for i in range(2):
        b = clang(700 + 80 * i, 0.6, 0.6)
        b = passa(b, "lowpass", 2600)
        salvar(f"bloqueio_{i+1}", mix(b, impacto(0.9) * 0.6))
    # postura quebrada: gongo grave + estalo
    gongo = sino([196, 293, 415, 587, 740], 2.2, [1.6, 2.2, 3, 3.6, 4.5], [1, 0.7, 0.5, 0.4, 0.3])
    estalo = passa(ruido(0.3), "bandpass", [1200, 6000]) * np.exp(-25 * t_(0.3))
    salvar("postura_quebrada", reverb(mix(gongo * 0.9, estalo, impacto(1.4) * 0.7), 2.2, 0.35))
    # golpe fatal: sucção ao contrário + pancada pesada + tom grave
    suga = varredura(ruido(0.45), 300, 5000) * np.linspace(0, 1, int(0.45 * SR)) ** 2
    fatal = mix(suga * 0.7, atraso(impacto(2.0), 0.42), atraso(tom(55, 1.6, "sin", 38) * env(1.6, 0.01, 1.6, 3) * 0.9, 0.42),
                atraso(clang(1200, 0.8, 1.2) * 0.4, 0.42))
    salvar("golpe_fatal", reverb(fatal, 2.4, 0.3))
    # jogador
    for i in range(2):
        g = tom(190 - 30 * i, 0.32, "saw", 95) * env(0.32, 0.01, 0.3, 3)
        g = passa(g, "lowpass", 1400)
        salvar(f"jogador_dano_{i+1}", mix(impacto(1.2, i) * 0.9, g * 0.5))
    morte = mix(impacto(2.0), tom(140, 2.2, "saw", 40) * env(2.2, 0.02, 2.2, 2.5) * 0.4)
    salvar("jogador_morte", reverb(passa(morte, "lowpass", 2500), 3.0, 0.45))
    salvar("esquiva", mix(whoosh(0.3, 900, 3800) * 0.8, passa(ruido(0.25), "bandpass", [2000, 7000]) * env(0.25, 0.01, 0.25, 6) * 0.3), 0.6)
    salvar("pulo", whoosh(0.25, 600, 2000) * 0.7, 0.5)
    aterra = mix(impacto(1.3) * 0.7, passa(ruido(0.4), "lowpass", 2500) * env(0.4, 0.003, 0.4, 7) * 0.6)
    salvar("aterrissagem", aterra, 0.7)
    t = t_(1.2)
    carga = (tom(110, 1.2, "saw", 440) * 0.3 + tom(220, 1.2, "sin", 880) * 0.3) * np.clip(t / 1.2, 0, 1) ** 0.6
    carga = passa(carga, "lowpass", 2400) * (1 + 0.3 * np.sin(2 * np.pi * 9 * t))
    salvar("carga", carga, 0.5)
    salvar("carga_max", reverb(sino([1320, 1980, 2640], 0.9, [5, 6, 7]), 1.2, 0.3), 0.6)
    salvar("arremesso", whoosh(0.45, 300, 3000, 1.3), 0.7)
    boom = mix(passa(marrom(1.6), "lowpass", 220) * env(1.6, 0.003, 1.6, 3) * 1.4, impacto(2.0),
               passa(ruido(1.0), "bandpass", [400, 3000]) * env(1.0, 0.002, 1.0, 5) * 0.6)
    salvar("explosao_bolsa", reverb(saturar(boom, 1.8), 2.0, 0.3))
    salvar("recolher_bolsa", mix(passa(ruido(0.2), "lowpass", 1500) * env(0.2, 0.01, 0.2, 5), sino([880, 1320], 0.5) * 0.3), 0.5)
    # bebida (cura): gole + brilho quente
    goles = np.zeros(int(0.9 * SR))
    for k in range(3):
        g = tom(320 + 40 * k, 0.12, "sin", 520) * env(0.12, 0.005, 0.12, 4)
        i0 = int((0.08 + 0.22 * k) * SR)
        goles[i0:i0 + len(g)] += g * 0.6
    brilho = atraso(sino([523, 659, 784, 1046], 1.4, [2.5, 3, 3.5, 4]) * 0.6, 0.6)
    salvar("cura", reverb(mix(passa(goles, "lowpass", 1800), brilho), 1.6, 0.3))
    salvar("frasco_vazio", passa(mix(tom(160, 0.25, "sq", 110) * env(0.25, 0.005, 0.25, 6) * 0.3, impacto(0.5) * 0.4), "lowpass", 1500), 0.5)
    salvar("guarda", mix(passa(ruido(0.18), "lowpass", 1200) * env(0.18, 0.01, 0.18, 6), sino([420, 630], 0.25) * 0.15), 0.4)


# --- Inimigos ----------------------------------------------------------------------

def gerar_inimigos():
    # aviso de ataque: um sopro curto que sobe (ouvido antes de cada golpe)
    t = t_(0.5)
    av = varredura(ruido(0.5), 400, 3000) * (t / 0.5) ** 2 * 0.7
    salvar("inimigo_aviso", av, 0.45)
    # perigo (golpe que não dá para aparar): tom áspero e dissonante
    p = (tom(740, 0.6, "saw") + tom(784, 0.6, "saw") + tom(370, 0.6, "sq") * 0.4) * env(0.6, 0.01, 0.6, 3)
    salvar("perigo", reverb(passa(p, "bandpass", [300, 3500]), 1.0, 0.25), 0.6)
    st = mix(sino([987, 1480, 2217], 0.9, [4, 5, 6]), tom(220, 0.5, "saw", 330) * env(0.5, 0.005, 0.5, 4) * 0.4)
    salvar("alerta", reverb(st, 1.2, 0.3), 0.6)
    salvar("suspeita", reverb(sino([659, 880], 0.7, [5, 6]) * 0.5, 1.0, 0.3), 0.35)
    # projéteis
    t = t_(0.45)
    zap = tom(300, 0.45, "saw", 1400) * env(0.45, 0.003, 0.45, 5)
    salvar("projetil_lanca", reverb(mix(passa(zap, "lowpass", 3500) * 0.6, whoosh(0.4, 600, 3000) * 0.5), 0.8, 0.25), 0.6)
    fogo = passa(ruido(0.6), "bandpass", [300, 2500]) * env(0.6, 0.02, 0.6, 3) * (1 + 0.6 * np.sign(rng.uniform(-1, 1, int(0.6 * SR))) * (rng.uniform(0, 1, int(0.6 * SR)) > 0.985))
    salvar("projetil_fogo", mix(fogo, tom(120, 0.6, "saw", 70) * env(0.6, 0.01, 0.6, 3) * 0.3), 0.6)
    gelo = mix(sino([2093, 2637, 3136, 3951], 0.8, [6, 7, 8, 9]) * 0.6, whoosh(0.35, 1500, 6000) * 0.5)
    salvar("projetil_gelo", reverb(gelo, 1.0, 0.3), 0.6)
    salvar("projetil_impacto", mix(impacto(0.8), passa(ruido(0.4), "bandpass", [800, 5000]) * env(0.4, 0.002, 0.4, 7) * 0.7), 0.75)
    # meteoro: assobio descendo + estrondo
    assobio = tom(2400, 1.0, "sin", 500) * np.linspace(0.1, 1, int(1.0 * SR)) * 0.35
    queda = mix(assobio, atraso(saturar(mix(passa(marrom(1.4), "lowpass", 260) * env(1.4, 0.002, 1.4, 3) * 1.5, impacto(2.0)), 1.5), 1.0))
    salvar("meteoro_cai", reverb(queda, 2.0, 0.3))
    nova = mix(sino([1567, 2093, 2794, 3520, 4186], 1.5, [3, 3.5, 4, 5, 6]), passa(ruido(1.0), "highpass", 3000) * env(1.0, 0.002, 1.0, 4) * 0.6)
    salvar("nova_gelo", reverb(nova, 1.8, 0.35), 0.8)
    salvar("teleporte", reverb(mix(tom(1800, 0.5, "sin", 200) * env(0.5, 0.005, 0.5, 4), varredura(ruido(0.5), 6000, 300) * env(0.5, 0.005, 0.5, 4) * 0.5), 1.2, 0.4), 0.6)
    # grunhidos: goblin (agudo), golem (pedra), aranha (chiado), espírito (sopro)
    for i in range(2):
        g = tom(320 + 60 * i, 0.28, "saw", 220) * env(0.28, 0.01, 0.28, 3) * (1 + 0.5 * np.sin(2 * np.pi * 30 * t_(0.28)))
        salvar(f"goblin_{i+1}", passa(g, "bandpass", [400, 2600]), 0.55)
    ronco = passa(marrom(0.9), "lowpass", 300) * env(0.9, 0.05, 0.9, 3) + tom(55, 0.9, "saw", 40) * env(0.9, 0.05, 0.9, 3) * 0.4
    salvar("golem", saturar(ronco, 2.0), 0.8)
    chiado = passa(ruido(0.35), "bandpass", [3000, 9000]) * env(0.35, 0.01, 0.35, 3) * (np.abs(np.sin(2 * np.pi * 40 * t_(0.35))))
    salvar("aranha", chiado, 0.55)
    sopro = reverb(varredura(ruido(1.0), 2000, 400, "lowpass") * np.sin(np.pi * t_(1.0)) * (1 + 0.4 * np.sin(2 * np.pi * 5 * t_(1.0))), 1.6, 0.5)
    salvar("espirito", sopro, 0.5)
    for i in range(2):
        salvar(f"golem_passo_{i+1}", mix(passa(marrom(0.5), "lowpass", 180) * env(0.5, 0.003, 0.5, 6) * 1.3, impacto(1.5, i) * 0.4), 0.7)
    # mortes
    for i, nome in enumerate(["estilhacar", "desmoronar", "desintegrar", "desmontar"]):
        if nome == "estilhacar":
            x = mix(*[atraso(sino([rng.uniform(2000, 6000) for _ in range(3)], 0.5, [12, 14, 16]) * 0.5, rng.uniform(0, 0.25)) for _ in range(14)],
                    passa(ruido(0.4), "highpass", 2500) * env(0.4, 0.002, 0.4, 6), impacto(1.0) * 0.6)
        elif nome == "desmoronar":
            x = mix(*[atraso(impacto(rng.uniform(0.8, 1.6)) * rng.uniform(0.3, 0.7), rng.uniform(0, 0.8)) for _ in range(10)],
                    passa(marrom(1.6), "lowpass", 200) * env(1.6, 0.05, 1.6, 2.5))
        elif nome == "desintegrar":
            t = t_(1.6)
            x = mix(varredura(ruido(1.6), 300, 7000) * np.sin(np.pi * t / 1.6) * 0.7,
                    sino([440, 660, 990, 1485], 1.6, [1.5, 2, 2.5, 3]) * 0.5,
                    tom(200, 1.6, "sin", 1600) * np.sin(np.pi * t / 1.6) * 0.3)
        else:
            x = mix(impacto(1.0), *[atraso(passa(tom(rng.uniform(700, 1300), 0.08, "tri") * env(0.08, 0.001, 0.08, 6), "bandpass", [500, 4000]) * 0.4, rng.uniform(0.1, 0.7)) for _ in range(9)])
        salvar(f"morte_{nome}", reverb(x, 1.6, 0.3))


# --- Elementos (camadas por cima do impacto) -------------------------------------

def gerar_elementos():
    n = int(0.7 * SR)
    estalos = np.zeros(n)
    for _ in range(40):
        i = rng.integers(0, n - 200)
        estalos[i:i + 60] += rng.uniform(-1, 1, 60) * rng.uniform(0.3, 1)
    fogo = mix(passa(ruido(0.7), "lowpass", 1800) * env(0.7, 0.01, 0.7, 3) * 0.8, passa(estalos, "highpass", 1500) * env(0.7, 0.01, 0.7, 2))
    fogo = mix(fogo, passa(marrom(0.7), "lowpass", 250) * env(0.7, 0.003, 0.7, 4))
    salvar("el_fogo", fogo, 0.7)
    salvar("el_gelo", reverb(mix(sino([2349, 3136, 3729, 4699, 5274], 1.1, [4, 5, 6, 7, 8]), passa(ruido(0.3), "highpass", 4000) * env(0.3, 0.001, 0.3, 8) * 0.8), 1.4, 0.35), 0.7)
    salvar("el_meteoro", reverb(saturar(mix(passa(marrom(1.0), "lowpass", 200) * env(1.0, 0.002, 1.0, 3) * 1.5, impacto(1.6) * 0.7), 1.6), 1.4, 0.25), 0.8)
    t = t_(1.0)
    ab = mix(varredura(ruido(1.0), 4000, 200) * env(1.0, 0.01, 1.0, 3) * 0.7, (tom(110, 1.0, "sin", 55) + tom(116.5, 1.0, "sin", 58)) * env(1.0, 0.02, 1.0, 2.5) * 0.5)
    salvar("el_abismo", reverb(ab, 2.0, 0.45), 0.7)


# --- Mundo e interface -------------------------------------------------------------

def gerar_mundo():
    for i in range(4):
        dur = 0.22
        crunch = passa(ruido(dur), "bandpass", [900 + 150 * i, 5000]) * env(dur, 0.004, dur, 5)
        grao = np.where(rng.uniform(0, 1, int(dur * SR)) > 0.97, rng.uniform(-1, 1, int(dur * SR)), 0) * env(dur, 0.002, dur, 4)
        baque = tom(90 + 10 * i, dur, "sin", 60) * env(dur, 0.002, dur, 14) * 0.5
        salvar(f"passo_{i+1}", mix(crunch * 0.6, passa(grao, "highpass", 2000) * 0.5, baque), 0.35)
    for i in range(3):
        m = sino([2637 + 200 * i, 3520 + 150 * i, 4699], 0.45, [9, 11, 13])
        salvar(f"moeda_{i+1}", mix(m, atraso(m * 0.5, 0.06)), 0.45)
    salvar("item_pegar", reverb(mix(passa(ruido(0.15), "lowpass", 1800) * env(0.15, 0.005, 0.15, 5), sino([784, 1175], 0.5, [6, 7]) * 0.4), 1.0, 0.2), 0.55)
    salvar("equipar", reverb(mix(impacto(0.5) * 0.4, clang(900, 0.5, 0.5) * 0.35, passa(ruido(0.2), "bandpass", [600, 3000]) * env(0.2, 0.005, 0.2, 5) * 0.5), 1.0, 0.2), 0.6)
    t = t_(1.0)
    rangido = passa(tom(140, 1.0, "saw", 110) * (1 + 0.8 * np.sign(np.sin(2 * np.pi * 23 * t))) * env(1.0, 0.05, 1.0, 2), "bandpass", [300, 1800])
    salvar("bau", reverb(mix(rangido * 0.6, atraso(impacto(1.0) * 0.6, 0.6), atraso(sino([523, 784, 1046, 1568], 1.5, [2.5, 3, 4, 5]) * 0.5, 0.7)), 1.6, 0.3))
    salvar("porta", reverb(mix(whoosh(0.6, 200, 900, 1.5) * 0.7, passa(marrom(0.6), "lowpass", 300) * env(0.6, 0.05, 0.6, 3) * 0.6), 1.4, 0.35), 0.6)
    desce = mix(passa(marrom(3.0), "lowpass", 140) * np.sin(np.pi * t_(3.0) / 3.0) * 1.2, tom(73, 3.0, "sin", 36) * np.sin(np.pi * t_(3.0) / 3.0) * 0.6,
                atraso(clang(500, 0.4, 2.0) * 0.4, 0.3))
    salvar("descer", reverb(desce, 3.0, 0.4))
    for i in range(3):
        f = 1400 + 450 * i
        gota = tom(f, 0.25, "sin", f * 1.8) * env(0.25, 0.001, 0.25, 9)
        salvar(f"goteira_{i+1}", reverb(gota, 2.5, 0.6, 3000), 0.35)
    # interface
    salvar("ui_mover", passa(tom(1200, 0.05, "tri") * env(0.05, 0.001, 0.05, 6), "lowpass", 4000), 0.3)
    salvar("ui_ok", reverb(sino([880, 1320], 0.35, [8, 9]) * 0.8, 0.6, 0.2), 0.45)
    salvar("ui_nao", passa(mix(tom(180, 0.22, "sq") * env(0.22, 0.003, 0.22, 5), tom(170, 0.22, "sq") * env(0.22, 0.003, 0.22, 5)), "lowpass", 1400), 0.35)
    salvar("ui_abrir", mix(passa(ruido(0.25), "lowpass", 2000) * env(0.25, 0.02, 0.25, 4) * 0.6, sino([523, 784], 0.4) * 0.3), 0.4)
    salvar("ui_fechar", mix(passa(ruido(0.2), "lowpass", 1200) * env(0.2, 0.01, 0.2, 5) * 0.6, sino([392, 523], 0.3) * 0.25), 0.4)
    salvar("comprar", reverb(mix(*[atraso(sino([2637, 3520], 0.3, [10, 12]) * 0.5, 0.05 * k) for k in range(5)], atraso(sino([523, 659, 784], 0.8) * 0.5, 0.25)), 1.0, 0.25), 0.55)
    # alma: brilho etéreo que sobe; despertar: sino grave + sopro
    t = t_(0.7)
    alma = mix(tom(660, 0.7, "sin", 1320) * env(0.7, 0.02, 0.7, 4) * 0.5, sino([1760, 2637], 0.7, [6, 8]) * 0.3)
    salvar("alma", reverb(alma, 1.2, 0.4), 0.4)
    desp = mix(sino([130.8, 196, 261.6, 392, 523], 2.5, [1.2, 1.6, 2, 2.6, 3]) * 0.8, varredura(ruido(1.2), 300, 6000) * env(1.2, 0.3, 1.0, 3) * 0.4)
    salvar("despertar", reverb(desp, 2.5, 0.45), 0.7)
    salvar("titulo", reverb(mix(passa(marrom(4.0), "lowpass", 120) * np.sin(np.pi * t_(4.0) / 4.0), sino([110, 165, 220, 330], 4.0, [0.8, 1, 1.2, 1.5]) * 0.5), 3.0, 0.5), 0.6)


# --- Passos por superfície ---------------------------------------------------------
# Cada passo = calcanhar (impacto) + rolar até a ponta (mais fraco, 40-80 ms
# depois) + a textura do chão + uma sala de pedra curta em volta.

def _graos(dur, densidade, banda, decai=5.0):
    """Estalinhos aleatórios (neve compactando, cascalho, folhas)."""
    n = int(dur * SR)
    x = np.zeros(n)
    k = int(densidade * dur)
    for pos in rng.integers(0, max(1, n - 400), k):
        tam = int(rng.uniform(0.0006, 0.003) * SR)
        x[pos:pos + tam] += rng.uniform(-1, 1, tam) * rng.uniform(0.3, 1.0) * np.exp(-np.arange(tam) / (tam / 3 + 1))
    return passa(x, "bandpass", banda) * env(dur, 0.01, dur, decai)


def _sola(peso, i):
    dur = 0.14
    t = t_(dur)
    baque = tom(78 + 6 * (i % 3), dur, "sin", 42) * np.exp(-34 * t) * peso
    pano = passa(ruido(dur), "lowpass", 520) * np.exp(-45 * t) * 0.6 * peso
    return baque + pano


def _passo_pedra(i, brilho=1.0):
    dur = 0.12
    t = t_(dur)
    estalo = passa(ruido(dur), "bandpass", [1600, 6500]) * np.exp(-140 * t) * 0.8 * brilho
    meio = passa(ruido(dur), "bandpass", [380, 1500]) * np.exp(-70 * t) * 0.7
    calc = mix(_sola(0.9, i), estalo, meio)
    raspa = passa(ruido(0.09), "bandpass", [2200, 7500]) * env(0.09, 0.015, 0.07, 4) * 0.22
    ponta = mix(_sola(0.45, i + 1), passa(ruido(0.05), "bandpass", [1200, 5000]) * np.exp(-110 * t_(0.05)) * 0.4, raspa)
    return mix(calc, atraso(ponta, rng.uniform(0.045, 0.075)))


def gerar_passos():
    sala = dict(tempo=0.55, umido=0.16, brilho=5200)
    for i in range(6):
        # pedra/concreto: estalo seco da sola, raspada de areia
        salvar(f"passo_pedra_{i+1}", reverb(_passo_pedra(i), **sala), 0.5)
        # neve: calcanhar abafado + compactação granulada
        neve = mix(_sola(0.7, i), _graos(0.24, 2600, [1400, 8000], 3.5) * 0.55,
                   atraso(_graos(0.16, 1800, [900, 5000], 4) * 0.4, 0.06))
        salvar(f"passo_neve_{i+1}", reverb(neve, 0.45, 0.1, 4000), 0.42)
        # água rasa: espirro, gotas borbulhando, a água voltando
        dur = 0.45
        espirro = passa(ruido(dur), "bandpass", [350, 3200]) * env(dur, 0.012, 0.3, 5) * 0.7
        volta = passa(ruido(dur), "lowpass", 600) * np.sin(np.pi * np.clip(t_(dur) / dur, 0, 1)) ** 2 * 0.45
        bolhas = np.zeros(int(dur * SR))
        for _ in range(rng.integers(4, 8)):
            f0 = rng.uniform(420, 1300)
            b = tom(f0, 0.03, "sin", f0 * rng.uniform(1.4, 2.2)) * env(0.03, 0.002, 0.03, 5) * rng.uniform(0.15, 0.35)
            pos = int(rng.uniform(0.04, 0.3) * SR)
            bolhas[pos:pos + len(b)] += b[: len(bolhas) - pos]
        agua = mix(_sola(0.5, i), espirro, volta, bolhas, atraso(espirro * 0.35, 0.07))
        salvar(f"passo_agua_{i+1}", reverb(agua, 0.7, 0.2, 4500), 0.5)
        # metal (passarela/grade): baque oco + chapa que vibra
        chapa = sino([310 + 25 * i, 480 + 30 * i, 760 + 20 * i, 1240], 0.5, [16, 19, 24, 30], [1, 0.7, 0.45, 0.3]) * 0.5
        chocalho = passa(ruido(0.12) * np.sign(np.sin(2 * np.pi * 38 * t_(0.12))), "bandpass", [900, 4000]) * env(0.12, 0.003, 0.12, 6) * 0.2
        metal = mix(_sola(1.0, i), chapa, chocalho, atraso(mix(_sola(0.4, i), chapa * 0.35), rng.uniform(0.05, 0.07)))
        salvar(f"passo_metal_{i+1}", reverb(metal, 0.8, 0.2, 6000), 0.5)
        # terra/musgo: abafado, folhas e raízes
        folhas = passa(ruido(0.2), "highpass", 2500) * env(0.2, 0.02, 0.18, 3) * (0.5 + 0.5 * np.abs(np.sin(2 * np.pi * 31 * t_(0.2)))) * 0.25
        terra = mix(_sola(1.0, i) * 0.9, passa(ruido(0.15), "lowpass", 1100) * env(0.15, 0.004, 0.15, 6) * 0.5,
                    folhas, atraso(_graos(0.1, 600, [600, 3000]) * 0.3, 0.05))
        salvar(f"passo_terra_{i+1}", reverb(terra, 0.4, 0.08, 3000), 0.42)
        # cristal/gelo duro: pedra + tilintar vítreo
        tilin = sino([3100 + 260 * i, 4410 + 180 * i, 5890], 0.4, [14, 18, 22]) * 0.12
        salvar(f"passo_cristal_{i+1}", reverb(mix(_passo_pedra(i, 1.3), atraso(tilin, 0.01)), 0.8, 0.22, 7000), 0.5)
        # cascalho/osso/cinza: pedra + pedrinhas rolando
        cascalho = mix(_passo_pedra(i, 0.7) * 0.8, _graos(0.22, 700, [700, 4500], 4) * 0.5)
        salvar(f"passo_cascalho_{i+1}", reverb(cascalho, **sala), 0.5)


# --- Ambiente e música (laços) -----------------------------------------------------

def nota(m):
    return 440.0 * 2 ** ((m - 69) / 12)


def pad(freqs, dur, brilho=900):
    t = t_(dur)
    x = np.zeros_like(t)
    for f in freqs:
        for d in (-0.12, 0.0, 0.13):
            x += tom(f * (1 + d / 100), dur, "saw") * 0.2
    x = passa(x, "lowpass", brilho)
    x *= np.clip(t / (dur * 0.35), 0, 1) * np.clip((dur - t) / (dur * 0.35), 0, 1)
    return x


def gerar_ambiente():
    # vento: ruído marrom/rosa com filtro que respira (laço de 24 s)
    dur, cauda = 24.0, 4.0
    total = dur + cauda
    t = t_(total)
    base = rosa(total)
    lfo = 0.5 + 0.5 * np.sin(2 * np.pi * t / 8.0) * np.sin(2 * np.pi * t / 13.0 + 1)
    vento = np.zeros_like(base)
    blocos = np.array_split(np.arange(len(base)), 400)
    zi = None
    for idx in blocos:
        f = 250 + 900 * lfo[idx[0]]
        sos = signal.butter(2, [f * 0.6, f * 1.8], btype="bandpass", fs=SR, output="sos")
        if zi is None:
            zi = signal.sosfilt_zi(sos) * 0
        vento[idx], zi = signal.sosfilt(sos, base[idx], zi=zi)
    vento = vento * (0.5 + 0.5 * lfo) + passa(marrom(total), "lowpass", 90) * 0.5
    fade = np.ones_like(t)
    fade[-int(cauda * SR):] = np.linspace(1, 0, int(cauda * SR))
    v = vento * fade
    y = v[: int(dur * SR)].copy()
    y[: int(cauda * SR)] = y[: int(cauda * SR)] * np.linspace(0, 1, int(cauda * SR)) + v[int(dur * SR):] * 1.0
    salvar("amb_vento", y, 0.5, cortar=False)

    # música de exploração: pad grave em ré menor + sinos de gelo esparsos (laço de 48 s)
    dur, cauda = 48.0, 6.0
    n = int((dur + cauda) * SR)
    m = np.zeros(n)
    acordes = [[38, 45, 50, 53], [34, 41, 46, 50], [36, 43, 48, 51], [33, 40, 45, 52]]  # Dm, Bb, Cm(add), A
    for i, ac in enumerate(acordes):
        p = pad([nota(k) for k in ac], 16.0, 700)
        i0 = int(i * 12.0 * SR)
        fim = min(n, i0 + len(p))
        m[i0:fim] += p[: fim - i0]
    # drone contínuo
    m += (tom(nota(26), dur + cauda, "sin") * 0.35 + tom(nota(38), dur + cauda, "tri") * 0.12)[:n]
    escala = [62, 65, 69, 72, 74, 77, 81, 84]
    for k in range(22):
        f = nota(escala[rng.integers(0, len(escala))])
        s = sino([f, f * 2.01, f * 3.03], 3.5, [1.2, 1.8, 2.6], [1, 0.4, 0.2]) * 0.22
        i0 = int(rng.uniform(0, dur) * SR)
        fim = min(n, i0 + len(s))
        m[i0:fim] += s[: fim - i0]
    m = reverb(m, 4.0, 0.45, 3500)[:n]
    salvar("musica_exploracao", laco(m, int(cauda * SR)), 0.55, cortar=False)

    # música de combate: tambores graves e ostinato tenso (laço de 12 s, 80 bpm)
    bpm = 80
    batida = 60.0 / bpm
    dur = batida * 16
    cauda = 3.0
    n = int((dur + cauda) * SR)
    c = np.zeros(n)

    def taiko(peso=1.0):
        d = 0.9
        tt = t_(d)
        corpo = tom(70 * peso, d, "sin", 42 * peso) * np.exp(-6 * tt)
        pele = passa(ruido(d), "lowpass", 600) * np.exp(-22 * tt) * 0.6
        return saturar(corpo + pele, 1.8)

    padrao = [0, 3, 6, 8, 10, 11, 14]
    for b in range(16):
        if b % 8 in padrao or b % 4 == 0:
            s = taiko(1.0 if b % 4 == 0 else 1.25) * (1.0 if b % 4 == 0 else 0.6)
            i0 = int(b * batida * SR)
            fim = min(n, i0 + len(s))
            c[i0:fim] += s[: fim - i0]
        # meio-tempos leves
        s = passa(ruido(0.08), "highpass", 5000) * env(0.08, 0.001, 0.08, 6) * 0.15
        i0 = int((b + 0.5) * batida * SR)
        c[i0:i0 + len(s)] += s
    ost = [50, 50, 53, 50, 49, 50, 46, 45]
    for k in range(32):
        f = nota(ost[k % len(ost)] - 12)
        s = passa(tom(f, batida * 0.5, "saw"), "lowpass", 900) * env(batida * 0.5, 0.005, batida * 0.5, 3) * 0.3
        i0 = int(k * batida * 0.5 * SR)
        fim = min(n, i0 + len(s))
        c[i0:fim] += s[: fim - i0]
    c += pad([nota(38), nota(45), nota(51)], dur + cauda, 500)[:n] * 0.5
    c = reverb(c, 2.5, 0.3)[:n]
    salvar("musica_combate", laco(c, int(cauda * SR)), 0.6, cortar=False)


# --- Arco, lascas e aniquilação ---------------------------------------------------

def rangido(dur, taxa0, taxa1, f=900, peso=1.0):
    """Madeira rangendo: grãos curtos de ruído ressonante, cada vez mais rápidos."""
    x = np.zeros(int(dur * SR))
    tpos = 0.0
    while tpos < dur - 0.03:
        k = tpos / dur
        taxa = taxa0 + (taxa1 - taxa0) * k
        g = passa(ruido(0.025), "bandpass", [f * (0.8 + 0.5 * k), f * (1.6 + 0.8 * k)]) * np.exp(-160 * t_(0.025))
        i0 = int(tpos * SR)
        x[i0:i0 + len(g)] += g[:len(x) - i0] * (0.4 + 0.6 * k) * peso
        tpos += 1.0 / taxa * rng.uniform(0.7, 1.3)
    return x


def gerar_arco():
    # puxar: rangido que acelera + corda esticando (tom que sobe)
    dur = 1.0
    t = t_(dur)
    corda = passa(tom(70, dur, "saw", 150), "lowpass", 600) * np.clip(t / dur, 0, 1) ** 1.5 * 0.35
    salvar("arco_puxar", mix(rangido(dur, 18, 70, 700), corda, passa(ruido(dur), "bandpass", [200, 900]) * 0.05), 0.6)
    # tensão: tremor da madeira no limite (tocado em loop enquanto segura)
    dur = 0.5
    t = t_(dur)
    trem = passa(tom(95, dur, "saw", 90), "lowpass", 500) * (0.6 + 0.4 * np.sin(2 * np.pi * 23 * t)) * 0.3
    salvar("arco_tensao", mix(rangido(dur, 50, 80, 1100, 0.8), trem), 0.5)
    # soltar: estalo da corda (twang grave que cai) + chiado da flecha
    dur = 0.7
    t = t_(dur)
    twang = mix(tom(220, dur, "saw", 120) * np.exp(-9 * t), tom(440, dur, "sin", 260) * np.exp(-14 * t) * 0.5)
    twang = passa(twang, "lowpass", 2200)
    estalo = passa(ruido(0.05), "highpass", 1800) * np.exp(-120 * t_(0.05)) * 1.2
    salvar("arco_soltar", reverb(mix(twang * 0.8, estalo, whoosh(0.35, 1200, 5000) * 0.6), 0.8, 0.15), 0.85)
    # soltar fraco: corda frouxa
    salvar("arco_fraco", passa(mix(tom(150, 0.3, "saw", 110) * np.exp(-16 * t_(0.3)), whoosh(0.2, 600, 1800) * 0.3), "lowpass", 1200), 0.5)
    # flecha cravando: pancada seca + madeira vibrando
    dur = 0.5
    t = t_(dur)
    thunk = mix(tom(160, dur, "sin", 70) * np.exp(-30 * t) * 1.2, passa(ruido(dur), "bandpass", [600, 3000]) * np.exp(-50 * t),
                tom(330, dur, "tri", 300) * np.exp(-12 * t) * (1 + np.sin(2 * np.pi * 38 * t)) * 0.15)
    salvar("flecha_crava", saturar(thunk, 2.0), 0.8)
    # lasca arrancada: estalo crocante (pedaço do corpo voando)
    for i in range(3):
        dur = 0.35
        t = t_(dur)
        croc = np.zeros(int(dur * SR))
        for k in range(5 + i):
            g = passa(ruido(0.02), "bandpass", [900 + 300 * i, 5000]) * np.exp(-200 * t_(0.02))
            i0 = int(rng.uniform(0, 0.09) * SR)
            croc[i0:i0 + len(g)] += g * rng.uniform(0.5, 1.0)
        salvar(f"arrancar_{i+1}", mix(croc, impacto(0.7, i) * 0.5), 0.8)
    # aniquilar: sucção curta + explosão enorme + chuva de cristais
    suga = varredura(ruido(0.18), 400, 6000) * np.linspace(0, 1, int(0.18 * SR)) ** 2 * 0.6
    boom = mix(passa(marrom(2.2), "lowpass", 180) * env(2.2, 0.002, 2.2, 2.5) * 1.6, impacto(2.4),
               passa(ruido(1.2), "bandpass", [500, 4000]) * env(1.2, 0.002, 1.2, 4) * 0.7,
               tom(48, 2.0, "sin", 30) * env(2.0, 0.005, 2.0, 2.2) * 0.9)
    cacos = np.zeros(int(1.6 * SR))
    for k in range(26):
        s = sino([rng.uniform(2500, 6000)], 0.3, [18]) * rng.uniform(0.1, 0.35)
        i0 = int(rng.uniform(0.0, 1.1) * SR)
        cacos[i0:i0 + len(s)] += s[:len(cacos) - i0]
    salvar("aniquilar", reverb(mix(suga, atraso(saturar(boom, 2.2), 0.16), atraso(cacos, 0.2)), 2.6, 0.35), 0.95)
    # sem fôlego: arfada curta
    dur = 0.45
    ar = passa(ruido(dur), "bandpass", [500, 1800]) * env(dur, 0.06, dur, 3) * (1 + 0.5 * np.sin(2 * np.pi * 6 * t_(dur)))
    salvar("sem_folego", ar, 0.45)


def main():
    os.makedirs(RAIZ, exist_ok=True)
    so = set(sys.argv[1:])
    etapas = [("combate", gerar_combate), ("inimigos", gerar_inimigos), ("elementos", gerar_elementos),
              ("mundo", gerar_mundo), ("passos", gerar_passos), ("ambiente", gerar_ambiente), ("arco", gerar_arco)]
    for nome, f in etapas:
        if so and nome not in so:
            continue
        print("gerando", nome, "...")
        f()
    arquivos = [a for a in os.listdir(RAIZ) if a.endswith(".wav")]
    print(len(arquivos), "sons em", os.path.normpath(RAIZ))


if __name__ == "__main__":
    main()
