"""Traitement des enregistrements réels : nettoyage doux, vitesse constante, boucles.

Chaîne « propre » (étape A1 bis, après le retour « trop de grésillements ») :
- debruiter : réduction de bruit DOUCE, seulement au-dessus de ~3 kHz (là où se trouve le
  souffle du micro), gain lissé dans le temps et en fréquence (pas de « bruit musical »),
  plancher à -10 / -14 dB : le son du train reste intact sous 3 kHz.
- adoucir : passe-bas doux (2e ordre) et passe-haut à 30 Hz (pas de grondement inaudible
  qui fait « grogner » les petits haut-parleurs).
- coupe_raies : encoches étroites (sonnerie de porte enregistrée par-dessus une source).
- aplatir : rend une raie (∝ vitesse) fixe, pour une boucle « à vitesse constante ».
- partie_tonale : garde les raies stables (moteurs) et retire le souffle.
- boucler : fondu enchaîné long entre la fin et le début (aucun clic).
L'ancien « anti_voix » (écrêtage temps-fréquence, cause de grésillements) n'est plus employé
que sur un extrait déjà réduit à ses raies (freinage électrique), où il est sans effet audible.
"""
import numpy as np
from scipy import signal
from scipy.ndimage import median_filter, uniform_filter1d

from commun import FREQ, filtrer, passe_bande, produit


def extrait(x: np.ndarray, debut: float, fin: float, fs: int = FREQ) -> np.ndarray:
    return x[int(round(debut * fs)):int(round(fin * fs))].copy()


def _stft(x, fs, n):
    return signal.stft(x, fs, nperseg=n, noverlap=n * 3 // 4)


def _istft(z, fs, n, longueur):
    _, y = signal.istft(z, fs, nperseg=n, noverlap=n * 3 // 4)
    y = y[:longueur]
    return np.pad(y, (0, longueur - len(y)))


def debruiter(x: np.ndarray, fs: int = FREQ, f_debut: float = 3000.0, plancher_db: float = -12.0,
              reference: np.ndarray = None) -> np.ndarray:
    """Réduction douce du souffle (soustraction spectrale lissée, au-dessus de f_debut).

    Le profil du bruit est le 10e centile de chaque bande dans le temps (le souffle est
    toujours là, le train varie). Le gain est lissé sur ~0,1 s et sur 5 bandes.
    """
    n = 2048
    f, _, z = _stft(x, fs, n)
    mag = np.abs(z)
    ref = mag if reference is None else np.abs(_stft(reference, fs, n)[2])
    bruit = np.percentile(ref, 10, axis=1, keepdims=True) * 1.6
    gain = np.sqrt(np.clip(1.0 - (bruit / (mag + 1e-12)) ** 2, 0.0, 1.0))
    gain = uniform_filter1d(gain, 9, axis=1)                  # ≈ 0,1 s
    gain = median_filter(gain, size=(5, 1))
    gain = np.maximum(gain, 10 ** (plancher_db / 20))
    poids = np.clip((f - f_debut) / f_debut, 0.0, 1.0)[:, None]  # 0 sous f_debut, 1 au double
    gain = 1.0 - poids * (1.0 - gain)
    return _istft(z * gain, fs, n, len(x))


def adoucir(x: np.ndarray, aigu: float = 9000.0, grave: float = 30.0,
            circulaire: bool = False) -> np.ndarray:
    """Passe-bas doux (Butterworth 2e ordre, phase nulle) et passe-haut des infra-graves.

    Plus une coupure raide au-dessus de 15,5 kHz : les fichiers MP3 sources y ont des
    artefacts de codage (« gazouillis »), inaudibles sur iPhone mais inutiles.
    """
    return filtrer(x, produit(passe_bande(grave, aigu, 2), passe_bande(None, 15500, 8)),
                   circulaire)


def coupe_raies(x: np.ndarray, frequences, largeur_hz: float = 40.0, fs: int = FREQ) -> np.ndarray:
    """Encoches étroites (-40 dB) sur une liste de fréquences."""
    def g(f):
        r = np.ones_like(f)
        for fi in frequences:
            r *= 1.0 - 0.99 * np.exp(-0.5 * ((f - fi) / (largeur_hz / 2.0)) ** 2)
        return r
    return filtrer(x, g)


def suivre_raie(x: np.ndarray, f_depart: float, fs: int = FREQ, pas: float = 0.05,
                ecart: float = 0.05, interdites=()):
    """Suit une raie mobile à partir de f_depart. Renvoie (temps, fréquence lissée)."""
    n = 16384 if fs > 30000 else 8192
    saut = int(pas * fs)
    f = np.fft.rfftfreq(n, 1.0 / fs)
    masque = np.ones_like(f)
    for fi in interdites:
        masque[np.abs(f - fi) < 8.0] = 0.0
    fenetre = np.hanning(n)
    temps, freqs, courante = [], [], f_depart
    for i in range(0, len(x) - n, saut):
        s = np.abs(np.fft.rfft(x[i:i + n] * fenetre))
        s = s / (median_filter(s, size=81) + 1e-12) * masque
        zone = np.flatnonzero(np.abs(f - courante) <= ecart * courante)
        k = zone[np.argmax(s[zone])]
        courante = 0.7 * courante + 0.3 * f[k]
        temps.append((i + n / 2) / fs)
        freqs.append(courante)
    temps, freqs = np.array(temps), np.array(freqs)
    return temps, np.polyval(np.polyfit(temps, freqs, 3), temps)


def aplatir(x: np.ndarray, temps: np.ndarray, freqs: np.ndarray, fs: int = FREQ):
    """Rééchantillonne le temps pour que la raie suivie soit fixe. Renvoie (y, f_ref)."""
    sur = 2
    xs = signal.resample_poly(x, sur, 1)
    t = np.arange(len(xs)) / (fs * sur)
    f_t = np.interp(t, temps, freqs)
    f_ref = float(np.median(freqs))
    tau = np.cumsum(f_t / f_ref) / (fs * sur)            # temps « à vitesse constante »
    t_lu = np.interp(np.arange(0.0, tau[-1], 1.0 / (fs * sur)), tau, t)
    return signal.resample_poly(np.interp(t_lu, t, xs), 1, sur), f_ref


def anti_voix(x: np.ndarray, marge_db: float = 5.0, fs: int = FREQ) -> np.ndarray:
    """Ramène au fond tout ce qui émerge du fond stationnaire (à n'utiliser que sur des raies)."""
    n = 4096
    _, _, z = _stft(x, fs, n)
    mag = np.abs(z)
    plafond = np.median(mag, axis=1, keepdims=True) * 10 ** (marge_db / 20)
    gain = uniform_filter1d(np.minimum(1.0, plafond / (mag + 1e-12)), 5, axis=1)
    return _istft(z * gain, fs, n, len(x))


def partie_tonale(x: np.ndarray, fmin: float, fmax: float, seuil_db: float = 6.0,
                  fs: int = FREQ) -> np.ndarray:
    """Garde les raies stables (masque tiré du spectre moyen), retire le souffle."""
    n = 8192
    f, _, z = _stft(x, fs, n)
    moyen = np.mean(np.abs(z), axis=1)
    fond = median_filter(moyen, size=61)
    exces = 20 * np.log10(moyen / (fond + 1e-12) + 1e-12)
    masque = np.clip((exces - seuil_db) / 6.0, 0.0, 1.0) * ((f >= fmin) & (f <= fmax))
    masque = np.convolve(masque, [0.25, 0.5, 0.25], "same")
    return _istft(z * masque[:, None], fs, n, len(x))


def boucler(x: np.ndarray, duree: float, fondu: float = 1.0, fs: int = FREQ) -> np.ndarray:
    """Boucle d'environ `duree` s : la fin de l'extrait se fond dans son début.

    Accepte le mono (n,) et la stéréo (n, 2). La longueur exacte (±25 ms) est choisie là où la
    fin ressemble le plus au début. Fondu linéaire si les bouts se ressemblent (sons tonals),
    à puissance constante sinon (bruits indépendants) : pas de creux ni de bosse.
    """
    n0, m = int(round(duree * fs)), int(round(fondu * fs))
    d, k = int(0.025 * fs), int(0.05 * fs)
    assert len(x) >= n0 + d + m, "extrait trop court pour la boucle demandée"
    mono = x if x.ndim == 1 else x.mean(axis=1)
    ref = mono[:k]
    meilleur, n = -2.0, n0
    for cand in range(n0 - d, n0 + d + 1):
        seg = mono[cand:cand + k]
        c = float(np.dot(ref, seg) / (np.linalg.norm(ref) * np.linalg.norm(seg) + 1e-12))
        if c > meilleur:
            meilleur, n = c, cand
    y = x[:n].copy()
    if meilleur > 0.5:
        a = np.linspace(0.0, 1.0, m)
        entree, sortie = a, 1.0 - a
    else:
        a = np.linspace(0.0, np.pi / 2, m)
        entree, sortie = np.sin(a), np.cos(a)
    if x.ndim == 2:
        entree, sortie = entree[:, None], sortie[:, None]
    y[:m] = x[:m] * entree + x[n:n + m] * sortie
    return y - np.mean(y, axis=0)
