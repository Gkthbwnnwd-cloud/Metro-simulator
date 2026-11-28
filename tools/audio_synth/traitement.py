"""Traitement des enregistrements réels : extraction, nettoyage, boucles, variantes de lieu.

- anti_voix : écrête chaque case temps-fréquence à quelques dB au-dessus de sa médiane
  dans le temps. Le bruit du train, stationnaire, passe ; une voix, une annonce ou un
  choc qui émergent du fond sont ramenés au niveau du fond (inintelligibles).
- aplatir : le roulement et les moteurs ont des raies proportionnelles à la vitesse.
  On suit l'une d'elles et on rééchantillonne le temps pour la rendre fixe : l'extrait
  devient une « vitesse constante », bouclable, dont le jeu règle la hauteur.
- partie_tonale : garde les raies fixes (moteurs, onduleurs) et retire le souffle.
- boucler : fondu enchaîné à puissance constante entre la fin et le début (sans clic).
- lieu : variantes « tunnel », « station », « air_libre » pré-calculées
  (convolution circulaire, la traîne revient au début de la boucle).
"""
import numpy as np
from scipy import signal
from scipy.ndimage import median_filter

from commun import (FREQ, convoluer_circulaire, filtrer, norm_rms, passe_bande, produit,
                    reponse_impulsionnelle, resonance, rng_pour, somme)

NFFT = 2048


def extrait(x: np.ndarray, debut: float, fin: float, fs: int = FREQ) -> np.ndarray:
    return x[int(round(debut * fs)):int(round(fin * fs))].copy()


def anti_voix(x: np.ndarray, marge_db: float = 5.0, fs: int = FREQ) -> np.ndarray:
    """Ramène tout ce qui émerge du fond stationnaire (voix, annonces, chocs) au fond."""
    _, _, z = signal.stft(x, fs, nperseg=NFFT, noverlap=NFFT * 3 // 4)
    mag = np.abs(z)
    plafond = np.median(mag, axis=1, keepdims=True) * 10 ** (marge_db / 20)
    gain = np.minimum(1.0, plafond / (mag + 1e-12))
    _, y = signal.istft(z * gain, fs, nperseg=NFFT, noverlap=NFFT * 3 // 4)
    return y[:len(x)]


def suivre_raie(x: np.ndarray, f_depart: float, fs: int = FREQ, pas: float = 0.05,
                ecart: float = 0.05, interdites=(), fin: bool = False):
    """Suit une raie mobile à partir de f_depart (au début, ou à la fin si fin=True).

    À chaque pas, on cherche le maximum à ±ecart de l'estimation précédente ; les raies
    fixes `interdites` (auxiliaires) sont masquées. Renvoie (temps, fréquence lissée).
    """
    n = 8192
    saut = int(pas * fs)
    f = np.fft.rfftfreq(n, 1.0 / fs)
    masque = np.ones_like(f)
    for fi in interdites:
        masque[np.abs(f - fi) < 8.0] = 0.0
    fenetre = np.hanning(n)
    debuts = list(range(0, len(x) - n, saut))
    if fin:
        debuts.reverse()
    temps, freqs, courante = [], [], f_depart
    for i in debuts:
        s = np.abs(np.fft.rfft(x[i:i + n] * fenetre))
        s = s / (median_filter(s, size=41) + 1e-12) * masque
        zone = np.flatnonzero(np.abs(f - courante) <= ecart * courante)
        k = zone[np.argmax(s[zone])]
        a, b, c = np.log(s[k - 1:k + 2] + 1e-12)
        decal = 0.5 * (a - c) / (a - 2 * b + c) if (a - 2 * b + c) != 0 else 0.0
        courante = 0.7 * courante + 0.3 * (k + decal) * fs / n
        temps.append((i + n / 2) / fs)
        freqs.append(courante)
    ordre = np.argsort(temps)
    temps, freqs = np.array(temps)[ordre], np.array(freqs)[ordre]
    coef = np.polyfit(temps, freqs, 3)                   # courbe de vitesse lisse
    return temps, np.polyval(coef, temps)


def aplatir(x: np.ndarray, temps: np.ndarray, freqs: np.ndarray, fs: int = FREQ):
    """Rééchantillonne le temps pour que la raie suivie soit fixe. Renvoie (y, f_ref)."""
    sur = 2
    xs = signal.resample_poly(x, sur, 1)
    t = np.arange(len(xs)) / (fs * sur)
    f_t = np.interp(t, temps, freqs)
    f_ref = float(np.median(freqs))
    tau = np.cumsum(f_t / f_ref) / (fs * sur)            # temps « à vitesse constante »
    tau_sortie = np.arange(0.0, tau[-1], 1.0 / (fs * sur))
    t_lu = np.interp(tau_sortie, tau, t)
    y = np.interp(t_lu, t, xs)
    return signal.resample_poly(y, 1, sur), f_ref


def partie_tonale(x: np.ndarray, fmin: float, fmax: float, seuil_db: float = 6.0,
                  fs: int = FREQ) -> np.ndarray:
    """Garde les raies stables (masque tiré du spectre moyen), retire le souffle."""
    _, _, z = signal.stft(x, fs, nperseg=4096, noverlap=3072)
    f = np.fft.rfftfreq(4096, 1.0 / fs)
    moyen = np.mean(np.abs(z), axis=1)
    fond = median_filter(moyen, size=31)
    exces = 20 * np.log10(moyen / (fond + 1e-12) + 1e-12)
    masque = np.clip((exces - seuil_db) / 6.0, 0.0, 1.0) * ((f >= fmin) & (f <= fmax))
    masque = np.convolve(masque, [0.25, 0.5, 0.25], "same")
    _, y = signal.istft(z * masque[:, None], fs, nperseg=4096, noverlap=3072)
    return y[:len(x)]


def raies_fixes(x: np.ndarray, fmin: float, fmax: float, seuil_db: float = 12.0,
                fs: int = FREQ):
    """Liste [(fréquence, amplitude relative)] des raies fixes d'un extrait."""
    n = len(x)
    s = np.abs(np.fft.rfft(x * np.hanning(n)))
    f = np.fft.rfftfreq(n, 1.0 / fs)
    fond = median_filter(s, size=max(31, int(40 * n / fs)))
    rapport = s / (fond + 1e-12)
    raies = []
    for k in signal.find_peaks(rapport, height=10 ** (seuil_db / 20), distance=int(20 * n / fs))[0]:
        if fmin <= f[k] <= fmax:
            raies.append((float(f[k]), float(s[k] - fond[k])))
    total = max((a for _, a in raies), default=1.0)
    return [(fr, a / total) for fr, a in raies]


def profil_spectral(x: np.ndarray, fs: int = FREQ):
    """Courbe de gain g(f) = spectre moyen lissé de l'extrait (pour du bruit « mesuré »)."""
    f, p = signal.welch(x, fs, nperseg=4096)
    amp = median_filter(np.sqrt(p), size=15)
    amp = amp / (np.max(amp) + 1e-12)
    return lambda fr: np.interp(fr, f, amp)


def boucler(x: np.ndarray, duree: float, fondu: float = 0.6, fs: int = FREQ,
            chercher: bool = True) -> np.ndarray:
    """Boucle d'environ `duree` s : la fin de l'extrait se fond dans son début.

    La longueur exacte (à ±25 ms, sauf chercher=False) est choisie là où la fin ressemble le plus au début
    (raies en phase). Fondu linéaire si les deux bouts se ressemblent (sons tonals),
    à puissance constante sinon (bruits indépendants) : pas de creux ni de bosse.
    """
    n0, m = int(round(duree * fs)), int(round(fondu * fs))
    d, k = (int(0.025 * fs) if chercher else 0), int(0.05 * fs)
    assert len(x) >= n0 + d + m, "extrait trop court pour la boucle demandée"
    ref = x[:k]
    meilleur, n = -2.0, n0
    for cand in range(n0 - d, n0 + d + 1):
        seg = x[cand:cand + k]
        c = float(np.dot(ref, seg) / (np.linalg.norm(ref) * np.linalg.norm(seg) + 1e-12))
        if c > meilleur:
            meilleur, n = c, cand
    y = x[:n].copy()
    if meilleur > 0.5:
        a = np.linspace(0.0, 1.0, m)
        y[:m] = x[:m] * a + x[n:n + m] * (1.0 - a)
    else:
        a = np.linspace(0.0, np.pi / 2, m)
        y[:m] = x[:m] * np.sin(a) + x[n:n + m] * np.cos(a)
    return y - np.mean(y)


# ------------------------------------------------------------------ variantes de lieu

VARIANTES = ("tunnel", "station", "air_libre")


def lieu(x: np.ndarray, nom: str, variante: str) -> np.ndarray:
    """Version d'une boucle pour un lieu. L'enregistrement de base est fait en tunnel.

    tunnel : réverbération courte et sombre (parois proches, aigus absorbés).
    station : résonance de voûte carrelée (traîne plus longue, médium renforcé).
    air_libre : sec et ouvert (moins de grave renvoyé, aigus plus nets, aucun écho).
    """
    rng = rng_pour(nom + "_" + variante)
    sec = norm_rms(x)
    if variante == "tunnel":
        ri = reponse_impulsionnelle(rng, 0.9, 0.9, 0.55, 0.25,
                                    [(0.0, 1.0), (0.007, 0.45), (0.013, 0.3), (0.021, 0.2)])
        mouille = filtrer(convoluer_circulaire(sec, ri), passe_bande(None, 2500, 2), True)
        y = sec + 0.55 * norm_rms(mouille)
    elif variante == "station":
        ri = reponse_impulsionnelle(rng, 2.0, 1.9, 1.5, 0.8,
                                    [(0.0, 1.0), (0.019, 0.5), (0.034, 0.35), (0.052, 0.25),
                                     (0.081, 0.15)])
        voute = somme(lambda f: 0.7 + 0 * f, resonance(320, 2.0, 0.6), resonance(1100, 2.5, 0.4))
        mouille = filtrer(convoluer_circulaire(sec, ri), voute, True)
        y = 0.8 * sec + 0.8 * norm_rms(mouille)
    elif variante == "air_libre":
        ouvert = produit(somme(lambda f: 1.0 + 0 * f, resonance(3000, 0.8, 0.35)),
                         lambda f: 1.0 / np.sqrt(1.0 + (180.0 / np.maximum(f, 1.0)) ** 2) * 0.6 + 0.4)
        y = filtrer(sec, ouvert, True)
    else:
        raise ValueError(variante)
    return norm_rms(y - np.mean(y))
