# %% [markdown]
# # Fulla · partie de Fyras — 🩸 **Fulla Équilibre** : bilan sanguin et prévention
# **Objectif métier** : à partir d'une **prise de sang** faite par la caravane, repérer les femmes dont le profil
# métabolique ressemble à celui des patientes atteintes d'un cancer du sein, pour les inscrire au **programme de
# prévention Fulla Équilibre** (objectifs glycémie, insuline, IMC) et vérifier **à 3 mois** si leur profil s'améliore.
# Ce n'est **jamais** un diagnostic et cela ne remplace pas la mammographie.
#
# **Méthode du cours / de l'article** (Rahman *et al.* 2021) : réseau 1 couche cachée sigmoïde → 1 sigmoïde,
# entropie croisée, rétropropagation + descente de gradient, plan de Taguchi.
# **Apport de Fyras** : le **plan robuste de Taguchi** (réglages × bruit de mesure du labo) → un score **stable**,
# condition pour que le contrôle à 3 mois ait un sens.

# %%
import io, json, urllib.request, zipfile
from pathlib import Path
import numpy as np
import pandas as pd
import matplotlib.pyplot as plt
from sklearn.linear_model import LogisticRegression
from sklearn.metrics import roc_auc_score
from sklearn.model_selection import RepeatedStratifiedKFold
from sklearn.neural_network import MLPClassifier

URL = 'https://archive.ics.uci.edu/static/public/451/breast+cancer+coimbra.zip'
f = Path('data/dataR2.csv')
if f.exists():
    df = pd.read_csv(f)
else:  # Google Colab : téléchargement direct depuis l'UCI (pas de compte)
    df = pd.read_csv(zipfile.ZipFile(io.BytesIO(urllib.request.urlopen(URL).read())).open('dataR2.csv'))
df['cancer'] = (df.pop('Classification') == 2).astype(int)
print(df.shape, '· cancers :', df.cancer.sum(), '· témoins :', (df.cancer == 0).sum(), '· manquants :', df.isna().sum().sum())
assert df.shape == (116, 10) and df.cancer.sum() == 64
df.groupby('cancer').median().T.rename(columns={0: 'témoin (médiane)', 1: 'cancer (médiane)'}).round(1)

# %% [markdown]
# ## 1. Pièges du fichier
# **a. HOMA n'est pas une mesure** : HOMA = glycémie (mg/dL) × insuline / 405. On le vérifie, puis on ne le garde pas
# (glycémie + insuline contiennent déjà l'information).
#
# **b. L'âge est à l'envers** : les témoins sont plus âgés que les patientes. Dans la vraie vie le risque augmente avec
# l'âge : c'est un **biais de recrutement**. Un modèle avec l'âge apprendrait « plus jeune = plus à risque » →
# **on retire l'âge** (comparaison en section 6).

# %%
err = (df.HOMA - df.Glucose * df.Insulin / 405).abs().max()
print(f'écart max HOMA vs glycémie×insuline/405 : {err:.3f}')
assert err < 0.05
print('âge médian — témoins :', df[df.cancer == 0].Age.median(), '· patientes :', df[df.cancer == 1].Age.median())

# %% [markdown]
# ## 2. Panneaux sanguins et prétraitement
# Trois panneaux, du moins cher au plus cher (leptine, adiponectine, résistine, MCP-1 = dosages ELISA, chers).
# Les marqueurs sont asymétriques → **log**, puis standardisation apprise **sur le pli d'entraînement seulement**.

# %%
PANNEAUX = {
    'économique': ['BMI', 'Glucose', 'Insulin'],
    '+ résistine': ['BMI', 'Glucose', 'Insulin', 'Resistin'],
    'complet': ['BMI', 'Glucose', 'Insulin', 'Leptin', 'Adiponectin', 'Resistin', 'MCP.1'],
}
LOG = {'Glucose', 'Insulin', 'Leptin', 'Adiponectin', 'Resistin', 'MCP.1'}
y = df.cancer.values.astype(float)


def transforme(raw, cols):
    return np.column_stack([np.log(raw[:, j]) if c in LOG else raw[:, j] for j, c in enumerate(cols)])


def ajuste_norm(raw, cols):
    Z = transforme(raw, cols)
    return Z.mean(0), Z.std(0)


def norm(raw, cols, stats):
    return (transforme(raw, cols) - stats[0]) / stats[1]

# %% [markdown]
# ## 3. Le réseau de neurones (NumPy, codé à la main)
# * entrée : n marqueurs standardisés · couche cachée : **H neurones sigmoïde** · sortie : **1 neurone sigmoïde**
# * perte : **entropie croisée binaire pondérée** (poids n0/n1) · apprentissage : **rétropropagation + descente de gradient**
#
# Avec sigmoïde + entropie croisée, le gradient en sortie vaut simplement **p − y**.

# %%
def sig(z):
    return 1 / (1 + np.exp(-np.clip(z, -30, 30)))


class Reseau:
    def __init__(self, n_in, H=8, alpha=0.2, epochs=1000, seed=0):
        r = np.random.default_rng(seed)
        self.p = [r.normal(0, np.sqrt(1 / n_in), (n_in, H)), np.zeros(H), r.normal(0, np.sqrt(1 / H), (H, 1)), np.zeros(1)]
        self.alpha, self.epochs = alpha, epochs

    def proba(self, X):
        W1, b1, W2, b2 = self.p
        return sig(sig(X @ W1 + b1) @ W2 + b2).ravel()

    def perte_et_gradients(self, X, y, w):
        W1, b1, W2, b2 = self.p
        A1 = sig(X @ W1 + b1)
        p = sig(A1 @ W2 + b2).ravel()
        e = 1e-12
        perte = -np.sum(w * (y * np.log(p + e) + (1 - y) * np.log(1 - p + e)))
        d2 = (w * (p - y))[:, None]
        d1 = (d2 @ W2.T) * A1 * (1 - A1)
        return perte, [X.T @ d1, d1.sum(0), A1.T @ d2, d2.sum(0)]

    def fit(self, X, y):
        w = np.where(y == 1, (y == 0).sum() / y.sum(), 1.0)
        w = w / w.sum()
        self.courbe = []
        for _ in range(self.epochs):
            perte, g = self.perte_et_gradients(X, y, w)
            self.courbe.append(perte)
            for P, G in zip(self.p, g):
                P -= self.alpha * G
        return self

# %% [markdown]
# ### Test 1 : la rétropropagation est-elle juste ? (gradient analytique vs différences finies)

# %%
rng = np.random.default_rng(0)
Xg, yg = rng.normal(size=(30, 4)), (rng.random(30) < 0.5).astype(float)
net, wg = Reseau(4, H=5, seed=1), np.full(30, 1 / 30)
_, g = net.perte_et_gradients(Xg, yg, wg)
ecart = 0
for P, G in zip(net.p, g):
    for idx in np.ndindex(P.shape):
        old = P[idx]
        P[idx] = old + 1e-6; lp, _ = net.perte_et_gradients(Xg, yg, wg)
        P[idx] = old - 1e-6; lm, _ = net.perte_et_gradients(Xg, yg, wg)
        P[idx] = old
        ecart = max(ecart, abs((lp - lm) / 2e-6 - G[idx]))
print(f'écart max gradient analytique / numérique : {ecart:.2e}')
assert ecart < 1e-6

# %% [markdown]
# ## 4. Validation croisée (116 femmes → pas de simple 70/15/15)
# Un test de 15 % = 17 femmes : chaque erreur fait bouger l'exactitude de ~6 points (voir la critique de l'article
# dans le notebook de Ryma). On utilise une **validation croisée stratifiée 5 plis, répétée**.

# %%
def cv_auc(cols, H, alpha, epochs, seeds=(0, 1, 2), bruit=None, n_bruit=5):
    """AUC hors pli moyenne. bruit = fonction(raw, rng) appliquée aux valeurs de validation (matrice extérieure)."""
    raw = df[cols].values.astype(float)
    aucs, bascules = [], []
    for s in seeds:
        for tr, va in RepeatedStratifiedKFold(n_splits=5, n_repeats=1, random_state=s).split(raw, y):
            st = ajuste_norm(raw[tr], cols)
            m = Reseau(len(cols), H, alpha, epochs, seed=s).fit(norm(raw[tr], cols, st), y[tr])
            p0 = m.proba(norm(raw[va], cols, st))
            if bruit is None:
                aucs.append(roc_auc_score(y[va], p0))
                continue
            r = np.random.default_rng(s)
            for _ in range(n_bruit):
                pb = m.proba(norm(bruit(raw[va], r), cols, st))
                aucs.append(roc_auc_score(y[va], pb))
                bascules.append(np.mean((pb >= 0.5) != (p0 >= 0.5)))
    return np.mean(aucs), (np.mean(bascules) if bascules else None)

# %% [markdown]
# ## 5. Plan robuste de Taguchi : matrice intérieure L9 × matrice extérieure L4 (bruit de labo)
# **Intérieure** (ce qu'on règle) : A = H, B = α, C = époques, D = panneau.
# **Extérieure** (ce qu'on subit) : N1 = erreur glycémie/insuline, N2 = erreur adipokines, N3 = erreur IMC, 2 niveaux.
# Les CV % viennent de la littérature :
#
# | Marqueur | CV_I (biologique) | CV_A (analytique) | Source |
# |---|---|---|---|
# | Glycémie | 5,0 % | 1–2,6 % | méta-analyse EFLM, PMC10197502 · FDA 510(k) K061048 |
# | Insuline | 25,3 % (ancien 28,5 %) | 3–5 % | EuBIVAS, doi:10.1515/cclm-2020-1490 · Manley 2007 |
# | Leptine | 16,9–31 % | 2,9–7,1 % | EuBIVAS 2025 · Aziz 2019, doi:10.1186/s12865-019-0313-0 |
# | Adiponectine | 12,2–18,8 % | 3,7 % | Aziz 2019 · Shand 2006, doi:10.1515/cclm.2006.227 |
# | Résistine | 8,7 % | 2,8 % | EuBIVAS 2025 |
# | MCP-1 | non publié → ICC 0,85 | 8,7 % (kit ELISA) | Eichelmann 2017, doi:10.1038/ijo.2017.68 |
# | IMC | ~0,5 % (poids jour à jour) | 0,2–0,7 % | Khosla & Billewicz 1964 · Carsley 2019 |
# Réponse : AUC sous les 4 conditions de bruit → **S/N « plus grand = mieux »** (bon *et* stable).

# %%
# CV totaux = racine(CV_I² + CV_A²) (variabilité biologique intra-individuelle + analytique), niveaux bas / haut.
# Sources dans le tableau ci-dessous. MCP-1 : pas de CV_I publié → dérivé de l'ICC 0,85 (Eichelmann 2017) :
# CV intra ≈ CV de la population × racine(1 − 0,85), + CV analytique ELISA 8,7 %.
cv_mcp = float(df['MCP.1'].std() / df['MCP.1'].mean() * np.sqrt(0.15))
CV = {'Glucose': (0.051, 0.056), 'Insulin': (0.255, 0.289), 'Leptin': (0.171, 0.318), 'Adiponectin': (0.127, 0.208),
      'Resistin': (0.091, 0.096), 'MCP.1': (cv_mcp, float(np.hypot(cv_mcp, 0.087))), 'BMI': (0.007, 0.016)}
print({k: tuple(round(v * 100, 1) for v in vals) for k, vals in CV.items()}, '(%)')
GROUPE = {'Glucose': 0, 'Insulin': 0, 'Leptin': 1, 'Adiponectin': 1, 'Resistin': 1, 'MCP.1': 1, 'BMI': 2}
L4 = np.array([[0, 0, 0], [0, 1, 1], [1, 0, 1], [1, 1, 0]])
L9 = np.array([[0, 0, 0, 0], [0, 1, 1, 1], [0, 2, 2, 2], [1, 0, 1, 2], [1, 1, 2, 0],
               [1, 2, 0, 1], [2, 0, 2, 1], [2, 1, 0, 2], [2, 2, 1, 0]])
NIV = {'H': [3, 8, 15], 'alpha': [0.05, 0.2, 0.8], 'epochs': [300, 1000, 3000], 'panneau': list(PANNEAUX)}
assert all(len({(a, b) for a, b in L4[:, [i, j]]}) == 4 for i in range(3) for j in range(i + 1, 3))


def fabrique_bruit(cols, niveaux):
    def bruit(raw, r):
        out = raw.copy()
        for j, c in enumerate(cols):
            lvl = niveaux[GROUPE[c]]
            out[:, j] = out[:, j] * np.exp(r.normal(0, CV[c][lvl], len(out)))  # log-normal : reste positif
        return out
    return bruit


def sn_grand(v):
    v = np.asarray(v)
    return -10 * np.log10(np.mean(1 / v ** 2))


lignes = []
for i, (a, b, c, d) in enumerate(L9):
    H, al, ep, pan = NIV['H'][a], NIV['alpha'][b], NIV['epochs'][c], NIV['panneau'][d]
    cols = PANNEAUX[pan]
    auc0, _ = cv_auc(cols, H, al, ep)
    res = [cv_auc(cols, H, al, ep, bruit=fabrique_bruit(cols, n)) for n in L4]
    lignes.append(dict(essai=i + 1, H=H, alpha=al, epochs=ep, panneau=pan, auc_sans_bruit=auc0,
                       auc_bruit_moy=np.mean([r[0] for r in res]), bascule=np.mean([r[1] for r in res]),
                       SN=sn_grand([r[0] for r in res])))
plan = pd.DataFrame(lignes)
plan.round(3)

# %%
fig, ax = plt.subplots(1, 4, figsize=(14, 3), sharey=True)
choix = {}
for k, (f_, nom) in enumerate(zip(['H', 'alpha', 'epochs', 'panneau'], 'ABCD')):
    moy = plan.groupby(f_, sort=False).SN.mean().reindex(NIV[f_])
    choix[f_] = moy.idxmax()
    ax[k].plot(range(3), moy.values, 'o-'); ax[k].set_xticks(range(3), [str(v) for v in NIV[f_]], rotation=15)
    ax[k].set_title(f'{nom} · {f_}')
ax[0].set_ylabel('S/N moyen (dB)'); plt.tight_layout(); plt.show()
print('meilleur niveau par facteur :', choix)

# %% [markdown]
# ## 6. Essai de confirmation + comparaisons (sur **d'autres** répétitions de la validation croisée)
# Test 2 : réseau vs **régression logistique** et vs **glycémie seule**.
# Test 3 : réseau NumPy vs **MLP de scikit-learn** (même architecture) — notre code doit faire aussi bien.
# Test 4 : **étiquettes mélangées** → l'AUC doit tomber à 0,5 ou moins (le réseau n'apprend pas du bruit ; sur un petit
# échantillon en validation croisée, on descend souvent *sous* 0,5 : artefact connu, pas un signal).
# Test 5 : **avec l'âge** (biais de recrutement) — l'AUC monte, mais pour une mauvaise raison.

# %%
COLS = PANNEAUX[choix['panneau']]
H, AL, EP = int(choix['H']), float(choix['alpha']), int(choix['epochs'])
SEEDS_FINAL = range(10, 20)  # répétitions jamais utilisées pour le réglage


def evalue(cols, fabrique, yy=None, seeds=SEEDS_FINAL):
    yy = y if yy is None else yy
    raw = df[cols].values.astype(float)
    aucs, oof = [], np.zeros((len(seeds), len(yy)))
    for k, s in enumerate(seeds):
        for tr, va in RepeatedStratifiedKFold(n_splits=5, n_repeats=1, random_state=s).split(raw, yy):
            st = ajuste_norm(raw[tr], cols)
            m = fabrique(s).fit(norm(raw[tr], cols, st), yy[tr])
            p = m.proba(norm(raw[va], cols, st)) if hasattr(m, 'proba') else m.predict_proba(norm(raw[va], cols, st))[:, 1]
            oof[k, va] = p
            aucs.append(roc_auc_score(yy[va], p))
    return np.array(aucs), oof.mean(0)


def ic(a):
    return f'{a.mean():.3f} [{np.percentile(a, 2.5):.3f} – {np.percentile(a, 97.5):.3f}]'


reseau = lambda s: Reseau(len(COLS), H, AL, EP, seed=s)
a_net, oof = evalue(COLS, reseau)
a_lr, _ = evalue(COLS, lambda s: LogisticRegression(max_iter=1000))
a_glu, _ = evalue(['Glucose'], lambda s: LogisticRegression())
a_mlp, _ = evalue(COLS, lambda s: MLPClassifier((H,), activation='logistic', solver='adam', max_iter=3000, random_state=s))
a_mel, _ = evalue(COLS, reseau, yy=np.random.default_rng(0).permutation(y), seeds=range(10, 13))
cols_age = ['Age'] + COLS
a_age, _ = evalue(cols_age, lambda s: Reseau(len(cols_age), H, AL, EP, seed=s))
res = pd.DataFrame({'modèle': ['Réseau Fyras (NumPy)', 'Régression logistique', 'Glycémie seule', 'MLP scikit-learn',
                               'Réseau, étiquettes mélangées', 'Réseau + âge (biaisé)'],
                    'AUC [IC 95 % des plis]': [ic(a) for a in (a_net, a_lr, a_glu, a_mlp, a_mel, a_age)]})
print(f'réglage retenu : panneau {choix["panneau"]} · H={H} · α={AL} · {EP} époques')
res

# %%
assert a_mel.mean() < 0.62, 'le réseau apprend sur des étiquettes mélangées : fuite ?'
assert abs(a_net.mean() - a_mlp.mean()) < 0.08, 'écart trop grand avec scikit-learn : vérifier le code'

# %% [markdown]
# ## 7. Seuil « à surveiller », robustesse et plus petit changement détectable
# * seuil = celui qui maximise sensibilité + spécificité (Youden) sur les prédictions **hors pli** ;
# * **taux de bascule** : part des femmes qui changent de catégorie avec le seul bruit de labo (niveau haut) ;
# * **plus petit changement détectable** du score entre 2 prises de sang : MDC95 = 1,96 × √2 × écart-type du score sous bruit.

# %%
ts = np.linspace(0.05, 0.95, 181)
youden = [((oof >= t) & (y == 1)).sum() / y.sum() + ((oof < t) & (y == 0)).sum() / (y == 0).sum() - 1 for t in ts]
SEUIL = float(ts[int(np.argmax(youden))])
sens = ((oof >= SEUIL) & (y == 1)).sum() / y.sum(); spec = ((oof < SEUIL) & (y == 0)).sum() / (y == 0).sum()
print(f'seuil = {SEUIL:.3f} · sensibilité {sens:.1%} · spécificité {spec:.1%} (hors pli)')

raw = df[COLS].values.astype(float)
ST = ajuste_norm(raw, COLS)
final = Reseau(len(COLS), H, AL, EP, seed=0).fit(norm(raw, COLS, ST), y)
p_final = final.proba(norm(raw, COLS, ST))
r = np.random.default_rng(1)
bruit_haut = fabrique_bruit(COLS, (1, 1, 1))
tirages = np.array([final.proba(norm(bruit_haut(raw, r), COLS, ST)) for _ in range(200)])
bascule = np.mean((tirages >= SEUIL) != (p_final >= SEUIL))
MDC = float(1.96 * np.sqrt(2) * np.median(tirages.std(0)))
print(f'taux de bascule (bruit haut) : {bascule:.1%} · plus petit changement détectable du score : {MDC:.3f}')

fig, ax = plt.subplots(1, 2, figsize=(11, 3.5))
ax[0].plot(final.courbe); ax[0].set_title('Apprentissage du modèle final'); ax[0].set_xlabel('époque'); ax[0].set_ylabel('entropie croisée')
ax[1].hist([oof[y == 0], oof[y == 1]], bins=15, label=['témoins', 'patientes']); ax[1].axvline(SEUIL, color='k', ls='--')
ax[1].set_title('Scores hors pli'); ax[1].legend(); plt.tight_layout(); plt.show()

# %% [markdown]
# ## 8. Le parcours d'une femme : score → leviers modifiables → contrôle à 3 mois
# Leviers = **glycémie, insuline, IMC** seulement. Pour une femme « à surveiller », on cherche le plus petit changement
# d'**un** levier qui la fait passer sous le seuil, dans des limites réalistes (IMC −4 au plus, glycémie ≥ 70, insuline ≥ 2).

# %%
LEVIERS = {'Glucose': 70, 'Insulin': 2, 'BMI': None}


def score(v):
    return float(final.proba(norm(np.array([[v[c] for c in COLS]], float), COLS, ST))[0])


def leviers(v):
    out = {}
    for c, bas in LEVIERS.items():
        if c not in COLS:
            continue
        borne = v[c] - 4 if c == 'BMI' else bas
        for x in np.linspace(v[c], borne, 200):
            if score({**v, c: x}) < SEUIL:
                out[c] = round(float(x), 1)
                break
    return out


signal = np.where(p_final >= SEUIL)[0]
femme = df[COLS].iloc[signal[np.argsort(p_final[signal])[len(signal) // 2]]].to_dict()  # femme « à surveiller » médiane
s0 = score(femme)
print('bilan :', {k: round(v, 1) for k, v in femme.items()}, f'· score {s0:.3f} →', 'à surveiller' if s0 >= SEUIL else 'habituel')
print('objectifs (un seul levier suffit) :', leviers(femme))
c3 = {**femme, 'Glucose': femme['Glucose'] * 0.85, 'Insulin': femme['Insulin'] * 0.6}
s3 = score(c3)
verdict = 'amélioration réelle' if s0 - s3 > MDC else ('stable (dans le bruit de mesure)' if abs(s0 - s3) <= MDC else 'dégradation')
print(f'contrôle à 3 mois (glycémie −15 %, insuline −40 %) : score {s3:.3f} · changement {s3 - s0:+.3f} → {verdict}')

# %% [markdown]
# **Attention à l'IMC** : dans ce fichier les patientes ont un IMC un peu **plus bas** que les témoins. Le modèle
# apprend donc « IMC plus bas → score plus haut », l'inverse du message de prévention. On le montre, et l'IMC
# n'est proposé comme objectif que si le modèle va dans le bon sens.

# %%
d_bmi = score({**femme, 'BMI': femme['BMI'] - 2}) - score(femme)
print(f'IMC −2 → score {d_bmi:+.3f}', '(sens inverse : l\'IMC n\'est PAS un levier dans ce modèle)' if d_bmi > 0 else '(bon sens)')

# %% [markdown]
# ## 9. Export vers l'app

# %%
modele = dict(colonnes=COLS, log=[c in LOG for c in COLS], moyenne=ST[0].tolist(), ecart=ST[1].tolist(),
              W1=final.p[0].tolist(), b1=final.p[1].tolist(), W2=final.p[2].ravel().tolist(), b2=float(final.p[3][0]),
              seuil=SEUIL, mdc=MDC, bascule=float(bascule), auc_cv=float(a_net.mean()), auc_lr=float(a_lr.mean()),
              reglage=dict(H=H, alpha=AL, epochs=EP, panneau=choix['panneau']), cv_labo=CV)
Path('fyras_model.json').write_text(json.dumps(modele, indent=1, ensure_ascii=False))
print('fyras_model.json écrit ·', len(COLS), 'marqueurs')

# %% [markdown]
# ## 10. Limites honnêtes
# * 116 femmes au Portugal, patientes **déjà diagnostiquées** à l'hôpital : sur le terrain le score sera moins bon.
# * Association, pas causalité : un marqueur peut être une **conséquence** du cancer. Le programme vise la santé
#   métabolique ; on n'écrit jamais « baisser la glycémie évite le cancer ».
# * Les CV % du labo viennent de la littérature (IMC : mesures chez l'enfant et étude de 1964 ; MCP-1 : dérivé d'une ICC),
#   pas de nos propres mesures.
# * Le réglage Taguchi et l'évaluation utilisent des répétitions différentes de la validation croisée, mais les mêmes
#   116 femmes : un petit optimisme reste possible. Ne remplace jamais le dépistage par mammographie.
