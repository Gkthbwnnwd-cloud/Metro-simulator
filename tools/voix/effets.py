"""Effets pré-calculés des voix (numpy/scipy, déterministes).

- « aucun »  : voix claire de guidage (passe-haut 70 Hz, compression douce).
- « rame »   : annonce dans la voiture (bande 200-6 500 Hz, petite pièce).
- « quai »   : haut-parleur de quai (bande 300-5 000 Hz, compression légère,
               réverbération courte de voûte, écho discret).
- « radio »  : radio sol-train du PCC (bande 300-3 400 Hz, compression, bip d'ouverture
               et de fin, souffle TRÈS léger seulement pendant l'émission).
- « radio_cri » : comme « radio », compression plus forte (régulateur qui hausse le ton).

Toutes les sorties sont normalisées au même niveau de parole (RMS des passages parlés,
CIBLE_RMS_DB) avec une crête sous CRETE_MAX_DB : le joueur n'a jamais à régler le volume
d'un message à l'autre.
"""
import numpy as np
from scipy.ndimage import minimum_filter1d
from scipy.signal import butter, sosfilt, sosfiltfilt, resample_poly, fftconvolve

TAUX = 32000            # Hz, taux des fichiers du jeu
CIBLE_RMS_DB = -16.0    # dBFS, niveau des passages parlés
CRETE_MAX_DB = -2.0     # dBFS, crête maximale (marge sous -1 dBFS après encodage Vorbis)
EFFETS = ("aucun", "rame", "quai", "radio", "radio_cri")


def vers_taux(x, taux_source):
    """Rééchantillonne vers TAUX (rapport rationnel exact, sans dérive)."""
    from math import gcd
    g = gcd(TAUX, taux_source)
    return resample_poly(x, TAUX // g, taux_source // g).astype(np.float64)


def _bande(x, bas, haut, ordre=4):
    sos = butter(ordre, [bas, haut], btype="bandpass", fs=TAUX, output="sos")
    return sosfiltfilt(sos, x)


def _passe_haut(x, f, ordre=2):
    return sosfiltfilt(butter(ordre, f, btype="highpass", fs=TAUX, output="sos"), x)


def _enveloppe(x, attaque_s, relache_s):
    """Enveloppe crête à attaque / relâche exponentielles (boucle simple, vectorisée par blocs)."""
    a = np.exp(-1.0 / (attaque_s * TAUX))
    r = np.exp(-1.0 / (relache_s * TAUX))
    v = np.abs(x)
    env = np.empty_like(v)
    e = 0.0
    for i, s in enumerate(v):
        c = a if s > e else r
        e = c * e + (1.0 - c) * s
        env[i] = e
    return env


def compresser(x, seuil_db, ratio, attaque_s=0.004, relache_s=0.08):
    """Compresseur à enveloppe : au-dessus du seuil, le gain baisse selon le ratio."""
    env = _enveloppe(x, attaque_s, relache_s)
    niv = 20.0 * np.log10(env + 1e-9)
    exces = np.maximum(niv - seuil_db, 0.0)
    gain_db = -exces * (1.0 - 1.0 / ratio)
    return x * 10.0 ** (gain_db / 20.0)


def _reponse_salle(duree_rt60, predelai_s, graine, brillance_hz):
    """Réponse impulsionnelle synthétique : bruit à décroissance exponentielle, filtré."""
    rng = np.random.default_rng(graine)
    n = int(duree_rt60 * 1.2 * TAUX)
    t = np.arange(n) / TAUX
    ir = rng.standard_normal(n) * np.exp(-6.91 * t / duree_rt60)
    ir = sosfilt(butter(2, brillance_hz, fs=TAUX, output="sos"), ir)
    ir = np.concatenate([np.zeros(int(predelai_s * TAUX)), ir])
    return ir / np.sqrt(np.sum(ir ** 2))


def _reverb(x, rt60, predelai, mouille, graine, brillance):
    ir = _reponse_salle(rt60, predelai, graine, brillance)
    queue = np.concatenate([x, np.zeros(len(ir))])
    humide = fftconvolve(queue, ir)[: len(queue)]
    return queue * (1.0 - mouille) + humide * mouille * 1.6


def _ton(freq, duree, niveau, fondu=0.006):
    t = np.arange(int(duree * TAUX)) / TAUX
    s = np.sin(2 * np.pi * freq * t) * niveau
    f = min(int(fondu * TAUX), len(s) // 2)
    if f > 0:
        rampe = np.sin(np.linspace(0, np.pi / 2, f)) ** 2
        s[:f] *= rampe
        s[-f:] *= rampe[::-1]
    return s


def _silence(s):
    return np.zeros(int(s * TAUX))


def rms_parole_db(x):
    """RMS (dBFS) des trames de 30 ms parlées (à moins de 30 dB de la plus forte)."""
    n = int(0.03 * TAUX)
    k = len(x) // n
    if k == 0:
        return -120.0
    trames = x[: k * n].reshape(k, n)
    r = np.sqrt(np.mean(trames ** 2, axis=1)) + 1e-12
    db = 20 * np.log10(r)
    actives = r[db > db.max() - 30.0]
    return float(20 * np.log10(np.sqrt(np.mean(actives ** 2))))


def limiter(x, crete_db):
    """Limiteur doux : enveloppe à attaque immédiate, gain lissé, aucune crête au-dessus."""
    plafond = 10 ** (crete_db / 20.0)
    besoin = np.minimum(1.0, plafond / (np.abs(x) + 1e-12))
    # anticipation de 2 ms : le gain descend avant la crête (minimum glissant vers l'avant)
    avance = int(0.002 * TAUX)
    besoin = minimum_filter1d(besoin, size=2 * avance + 1)
    r = np.exp(-1.0 / (0.06 * TAUX))
    g = np.empty_like(besoin)
    e = 1.0
    for i, b in enumerate(besoin):
        e = b if b < e else r * e + (1 - r) * b
        g[i] = e
    y = x * g
    return np.clip(y, -plafond, plafond)


def normaliser(x):
    """Même niveau de parole pour tous les fichiers, crête sous CRETE_MAX_DB."""
    for _ in range(3):
        x = x * 10 ** ((CIBLE_RMS_DB - rms_parole_db(x)) / 20.0)
        x = limiter(x, CRETE_MAX_DB)
    return x


def _fondus(x, debut=0.004, fin=0.03):
    a, b = int(debut * TAUX), int(fin * TAUX)
    x = x.copy()
    x[:a] *= np.linspace(0, 1, a)
    x[-b:] *= np.linspace(1, 0, b)
    return x


def _radio(x, graine, cri):
    v = _bande(x, 300.0, 3400.0, ordre=6)
    v = compresser(v / (np.abs(v).max() + 1e-9), -26.0 if cri else -22.0, 6.0 if cri else 4.0)
    v = np.tanh(v * (1.6 if cri else 1.2)) / np.tanh(1.6 if cri else 1.2)  # rondeur d'émetteur
    v = v / (np.abs(v).max() + 1e-9) * 0.5
    # porteuse ouverte : 120 ms avant la voix, 90 ms après
    corps = np.concatenate([_silence(0.12), v, _silence(0.09)])
    rng = np.random.default_rng(graine)
    souffle = _bande(rng.standard_normal(len(corps)), 400.0, 3200.0, ordre=2)
    souffle *= 10 ** (-52.0 / 20.0) / (np.sqrt(np.mean(souffle ** 2)) + 1e-12)
    corps = corps + souffle
    corps = _fondus(corps, 0.005, 0.012)
    bip_ouv = _ton(1750.0, 0.07, 0.22)
    bip_fin = np.concatenate([_ton(1200.0, 0.05, 0.2), _ton(900.0, 0.06, 0.2)])
    return np.concatenate([_silence(0.03), bip_ouv, _silence(0.03), corps, bip_fin, _silence(0.05)])


def rogner(x, seuil_db=-45.0, marge_s=0.02):
    """Retire le silence de tête et de queue laissé par Piper (voix plus réactive)."""
    n = int(0.01 * TAUX)
    k = max(len(x) // n, 1)
    r = np.sqrt(np.mean(x[: k * n].reshape(k, n) ** 2, axis=1)) + 1e-12
    actives = np.nonzero(20 * np.log10(r / r.max()) > seuil_db)[0]
    if len(actives) == 0:
        return x
    a = max(actives[0] * n - int(marge_s * TAUX), 0)
    b = min((actives[-1] + 1) * n + int(marge_s * TAUX), len(x))
    return x[a:b]


def appliquer(x, effet, graine=0):
    """x : voix brute au taux TAUX (float). Renvoie le signal final normalisé."""
    x = rogner(_passe_haut(np.asarray(x, dtype=np.float64), 60.0))
    x = x / (np.abs(x).max() + 1e-9)
    if effet == "aucun":
        y = compresser(x, -18.0, 2.0, 0.005, 0.12)
        y = np.concatenate([_silence(0.03), y, _silence(0.06)])
    elif effet == "rame":
        y = _bande(x, 200.0, 6500.0, ordre=3)
        y = compresser(y / (np.abs(y).max() + 1e-9), -18.0, 2.5)
        y = _reverb(y, 0.28, 0.006, 0.12, graine, 5000.0)
        y = np.concatenate([_silence(0.05), y])
    elif effet == "quai":
        y = _bande(x, 300.0, 5000.0, ordre=4)
        y = compresser(y / (np.abs(y).max() + 1e-9), -20.0, 2.5)
        eco = np.concatenate([_silence(0.11), y]) * 10 ** (-20 / 20.0)
        y = np.concatenate([y, _silence(0.11)]) + eco
        y = _reverb(y, 0.85, 0.018, 0.2, graine, 3800.0)
        y = np.concatenate([_silence(0.05), y])
    elif effet in ("radio", "radio_cri"):
        y = _radio(x, graine, effet == "radio_cri")
    else:
        raise ValueError("effet inconnu : " + effet)
    return _fondus(normaliser(_fondus(y, 0.002, 0.02)), 0.002, 0.01)
