"""Outils communs de synthèse sonore (numpy seul, aucun autre module requis).

Principe des boucles sans clic : tout son en boucle est fabriqué « circulairement ».
Le bruit est filtré par FFT sur exactement la longueur de la boucle (filtrage
circulaire), les sons tonals ont un nombre entier de périodes dans la boucle,
les modulations aussi, et les événements (impulsions, pas, syllabes) qui
dépassent la fin reviennent au début. Le dernier échantillon s'enchaîne donc
naturellement avec le premier.
"""
import zlib

import numpy as np

FREQ = 44100                      # fréquence d'échantillonnage (Hz)
CRETE_MAX = 10 ** (-1.5 / 20)     # crête visée : -1,5 dBFS (marge sous -1 dBFS)
DEUX_PI = 2.0 * np.pi


def rng_pour(nom: str) -> np.random.Generator:
    """Générateur aléatoire à graine fixe, propre à chaque son (ordre indifférent)."""
    return np.random.default_rng(zlib.crc32(nom.encode("utf-8")))


def nb(duree: float) -> int:
    """Nombre d'échantillons pour une durée en secondes."""
    return int(round(duree * FREQ))


def temps(n: int) -> np.ndarray:
    return np.arange(n) / FREQ


def bruit(n: int, rng: np.random.Generator) -> np.ndarray:
    return rng.standard_normal(n)


# ---------------------------------------------------------------- filtres (FFT)

def filtrer(x: np.ndarray, gain, circulaire: bool = False) -> np.ndarray:
    """Filtre à phase nulle défini par sa courbe de gain gain(f).

    circulaire=True : pour les boucles (le filtrage « tourne » sur la boucle).
    circulaire=False : on ajoute du silence pour que la traîne ne revienne pas au début.
    """
    n = len(x)
    m = n if circulaire else n + nb(0.5)
    spectre = np.fft.rfft(x, m)
    spectre *= gain(np.fft.rfftfreq(m, 1.0 / FREQ))
    return np.fft.irfft(spectre, m)[:n]


def passe_bande(bas=None, haut=None, ordre: int = 2):
    """Courbe de type Butterworth (bas = passe-haut, haut = passe-bas)."""
    def g(f):
        fs = np.maximum(f, 1e-3)
        r = np.ones_like(fs)
        if bas:
            r = r / np.sqrt(1.0 + (bas / fs) ** (2 * ordre))
        if haut:
            r = r / np.sqrt(1.0 + (fs / haut) ** (2 * ordre))
        return r
    return g


def resonance(f0: float, q: float, gain: float = 1.0):
    """Pic de résonance (forme d'un filtre passe-bande du 2e ordre)."""
    def g(f):
        fs = np.maximum(f, 1e-3)
        return gain / np.sqrt(1.0 + q * q * (fs / f0 - f0 / fs) ** 2)
    return g


def pente(db_par_octave: float, f_ref: float = 1000.0):
    """Pente spectrale (ex. -3 dB/octave = bruit rose)."""
    def g(f):
        fs = np.maximum(f, 10.0)
        return (fs / f_ref) ** (db_par_octave / 6.0206)
    return g


def produit(*courbes):
    def g(f):
        r = np.ones_like(f)
        for c in courbes:
            r = r * c(f)
        return r
    return g


def somme(*courbes):
    def g(f):
        return sum(c(f) for c in courbes)
    return g


def bruit_lent(n: int, rng, f_coupure: float, circulaire: bool = True) -> np.ndarray:
    """Bruit très lissé (fluctuation lente), normalisé à un écart type de 1."""
    x = filtrer(bruit(n, rng), passe_bande(None, f_coupure, 2), circulaire)
    return x / (np.std(x) + 1e-12)


# ---------------------------------------------------------------- oscillateurs

def frequence_bouclable(f: float, n: int) -> float:
    """Arrondit f pour qu'un nombre entier de périodes tienne dans n échantillons."""
    k = max(1, round(f * n / FREQ))
    return k * FREQ / n


def phase_bouclable(f_inst: np.ndarray) -> np.ndarray:
    """Phase (radians) d'une fréquence instantanée, corrigée pour boucler."""
    tours = np.sum(f_inst) / FREQ
    f = f_inst * (max(1, round(tours)) / tours)
    return DEUX_PI * np.cumsum(f) / FREQ


def phase_libre(f_inst: np.ndarray) -> np.ndarray:
    return DEUX_PI * np.cumsum(f_inst) / FREQ


def modes(n: int, liste, debut: float = 0.0) -> np.ndarray:
    """Somme d'oscillations amorties [(fréquence, constante de temps s, amplitude)]."""
    t = temps(n) - debut
    actif = t >= 0
    tt = np.where(actif, t, 0.0)
    x = np.zeros(n)
    for f, tau, a in liste:
        x += a * np.exp(-tt / tau) * np.sin(DEUX_PI * f * tt)
    return x * actif


# ---------------------------------------------------------------- enveloppes

def env_ad(n: int, attaque: float, tau: float, debut: float = 0.0) -> np.ndarray:
    """Attaque linéaire puis décroissance exponentielle (constante tau)."""
    t = temps(n) - debut
    e = np.where(t < attaque, np.clip(t / max(attaque, 1e-6), 0, 1),
                 np.exp(-(t - attaque) / tau))
    return np.where(t >= 0, e, 0.0)


def env_trapeze(n: int, debut: float, montee: float, fin: float, descente: float) -> np.ndarray:
    """Montée en cosinus de debut à debut+montee, palier, descente jusqu'à fin."""
    t = temps(n)
    e = np.zeros(n)
    m = (t >= debut) & (t < debut + montee)
    e[m] = 0.5 - 0.5 * np.cos(np.pi * (t[m] - debut) / montee)
    e[(t >= debut + montee) & (t < fin - descente)] = 1.0
    d = (t >= fin - descente) & (t < fin)
    e[d] = 0.5 + 0.5 * np.cos(np.pi * (t[d] - (fin - descente)) / descente)
    return e


def fondu(x: np.ndarray, entree: float, sortie: float) -> np.ndarray:
    """Fondus en cosinus au début et à la fin (sons ponctuels)."""
    y = x.copy()
    a, b = max(1, nb(entree)), max(1, nb(sortie))
    y[:a] *= 0.5 - 0.5 * np.cos(np.linspace(0, np.pi, a))
    y[-b:] *= 0.5 + 0.5 * np.cos(np.linspace(0, np.pi, b))
    return y


def placer(dest: np.ndarray, src: np.ndarray, position: float,
           gain: float = 1.0, circulaire: bool = True) -> None:
    """Ajoute src dans dest à la position (s). En circulaire, le débordement revient au début."""
    i0 = nb(position)
    idx = i0 + np.arange(len(src))
    if circulaire:
        np.add.at(dest, idx % len(dest), gain * src)
    else:
        ok = (idx >= 0) & (idx < len(dest))
        dest[idx[ok]] += gain * src[ok]


# ---------------------------------------------------------------- niveaux, réverbération

def norm_rms(x: np.ndarray, rms: float = 1.0) -> np.ndarray:
    return x * (rms / (np.sqrt(np.mean(x * x)) + 1e-12))


def normaliser_crete(x: np.ndarray, crete: float = CRETE_MAX) -> np.ndarray:
    return x * (crete / (np.max(np.abs(x)) + 1e-12))


def reponse_impulsionnelle(rng, duree: float, tr_bas: float, tr_moyen: float,
                           tr_aigu: float, reflexions=()) -> np.ndarray:
    """Réponse impulsionnelle synthétique d'une salle.

    Le temps de réverbération (TR60) dépend de la bande : grave, médium, aigu.
    reflexions : liste [(retard s, gain)] de premières réflexions (parois, voûte).
    """
    n = nb(duree)
    t = temps(n)
    bandes = [(passe_bande(None, 300, 2), tr_bas),
              (produit(passe_bande(300, 2500, 2)), tr_moyen),
              (passe_bande(2500, None, 2), tr_aigu)]
    ri = np.zeros(n)
    for courbe, tr in bandes:
        ri += filtrer(bruit(n, rng), courbe) * np.exp(-6.91 * t / tr)
    ri *= 1.0 - np.exp(-t / 0.012)          # densité qui s'installe
    ri = norm_rms(ri) * 0.02
    for retard, g in reflexions:
        ri[nb(retard)] += g
    return ri


def convoluer_circulaire(x: np.ndarray, ri: np.ndarray) -> np.ndarray:
    """Convolution circulaire : la traîne de réverbération revient au début (boucle)."""
    n = len(x)
    return np.fft.irfft(np.fft.rfft(x) * np.fft.rfft(ri, n), n)


def convoluer(x: np.ndarray, ri: np.ndarray, longueur: int) -> np.ndarray:
    m = len(x) + len(ri)
    return np.fft.irfft(np.fft.rfft(x, m) * np.fft.rfft(ri, m), m)[:longueur]
