# Cellules du notebook Fulla_faycal_double_lecture.ipynb (séparées par « # %% »).
# %% [markdown]
# # Fulla · partie de Fayçal — double lecture ciblée (hérédité)
# **Objectif métier** : au moment de la mammographie de dépistage, repérer les femmes les plus à risque d'avoir un **cancer dans l'année**
# (en tenant compte du **nombre de parentes au 1er degré atteintes** : 0, 1, 2 ou plus) pour que leurs images soient **relues par un
# 2e radiologue** et qu'elles soient **rappelées en priorité** → diagnostic plus tôt, moins de cancers manqués (erreur humaine).
#
# **Données** : *BCSC Risk Estimation Dataset* (`risk.txt`) — 2 392 998 mammographies de dépistage, regroupées en lignes avec un effectif.
# Cible `cancer` = cancer invasif ou in situ diagnostiqué **dans l'année** qui suit la mammographie (vrai suivi dans le temps).
#
# **Méthode du cours** : sortie sigmoïde, entropie croisée binaire, rétropropagation + descente de gradient, plan de Taguchi L9,
# régression logistique comme référence, puis XAI (chapitre 6).

# %%
import numpy as np, pandas as pd, json, time, itertools, math
import matplotlib.pyplot as plt
from sklearn.linear_model import LogisticRegression
from sklearn.metrics import roc_auc_score, roc_curve
rng = np.random.default_rng(42)
COLS = ['menopaus', 'agegrp', 'density', 'race', 'Hispanic', 'bmi', 'agefirst', 'nrelbc', 'brstproc', 'lastmamm', 'surgmeno', 'hrt',
        'invasive', 'cancer', 'training', 'count']
raw = pd.read_csv('risk.txt', sep=r'\s+', header=None, names=COLS)
print('lignes :', len(raw), '· mammographies :', int(raw['count'].sum()), '· cancers à 1 an :', int(raw.loc[raw.cancer == 1, 'count'].sum()))
raw.head()

# %% [markdown]
# ## 1. Choix des variables
# | Variable | Gardée ? | Raison |
# |---|---|---|
# | âge, ménopause, densité, IMC, 1er enfant, **parentes atteintes (`nrelbc`)**, geste sur le sein, dernière mammographie, traitement hormonal | ✅ | connues au dossier de mammographie |
# | `race`, `Hispanic` | ❌ | éviter un biais (cf. cours XAI : justice) et non pertinent pour la population visée |
# | `surgmeno` | ❌ | redondante avec la ménopause, souvent inconnue |
# | `invasive` | ❌ | c'est une partie de la cible |
#
# Code 9 = inconnu (sauf pour l'âge, où 9 = 75–79 ans) → on garde les **cas complets**. Pour une femme non ménopausée, le traitement hormonal vaut 0.

# %%
F = ['agegrp', 'menopaus', 'density', 'bmi', 'agefirst', 'nrelbc', 'brstproc', 'lastmamm', 'hrt']
d = raw.copy()
d.loc[d.menopaus == 0, 'hrt'] = 0
for c in F:
    if c != 'agegrp':          # agegrp = 9 veut dire 75–79 ans (pas « inconnu »)
        d = d[d[c] != 9]
g = d.groupby(F + ['training', 'cancer'])['count'].sum().unstack(fill_value=0).reset_index()
g.columns = F + ['training', 'n0', 'n1']
cats = {c: sorted(int(v) for v in d[c].unique()) for c in F}
N = g.n0.sum() + g.n1.sum()
print('mammographies (cas complets) :', int(N), '· combinaisons :', len(g), '· cancers à 1 an : %.2f %%' % (100 * g.n1.sum() / N))
cats

# %% [markdown]
# ## 2. Découpage : le fichier fournit `training` (1 = entraînement, 0 = validation).
# On coupe la partie « validation » en deux, au niveau des effectifs : **validation** (réglages, seuil) et **test** (résultats finaux).

# %%
def onehot(df):
    return np.stack([(df[c].values == v).astype(float) for c in F for v in cats[c]], 1)

X = onehot(g); names = [f'{c}={v}' for c in F for v in cats[c]]
tr = g.training.values == 1
N0 = {'train': np.where(tr, g.n0, 0).astype(float), 'val': np.zeros(len(g)), 'test': np.zeros(len(g))}
N1 = {'train': np.where(tr, g.n1, 0).astype(float), 'val': np.zeros(len(g)), 'test': np.zeros(len(g))}
for i in np.where(~tr)[0]:
    a = rng.binomial(int(g.n0[i]), .5); b = rng.binomial(int(g.n1[i]), .5)
    N0['val'][i], N0['test'][i] = a, g.n0[i] - a
    N1['val'][i], N1['test'][i] = b, g.n1[i] - b
print({k: int(N0[k].sum() + N1[k].sum()) for k in N0}, '· entrées :', X.shape[1])

def auc(p, n0, n1):
    y = np.r_[np.zeros(len(p)), np.ones(len(p))]
    return roc_auc_score(y, np.r_[p, p], sample_weight=np.r_[n0, n1])

# %% [markdown]
# ## 3. Référence : régression logistique (+ odds ratios de l'hérédité)

# %%
lr = LogisticRegression(max_iter=3000)
lr.fit(np.r_[X, X], np.r_[np.zeros(len(X)), np.ones(len(X))], sample_weight=np.r_[N0['train'], N1['train']])
p_lr = lr.predict_proba(X)[:, 1]
print('Régression logistique · AUC val %.3f · test %.3f' % (auc(p_lr, N0['val'], N1['val']), auc(p_lr, N0['test'], N1['test'])))
co = dict(zip(names, lr.coef_[0]))
print('OR 1 parente atteinte vs 0 : %.2f · 2 ou plus vs 0 : %.2f' % (np.exp(co['nrelbc=1'] - co['nrelbc=0']), np.exp(co['nrelbc=2'] - co['nrelbc=0'])))

# %% [markdown]
# ## 4. Réseau de neurones (NumPy) — entrées one-hot → couche cachée sigmoïde (H) → 1 sigmoïde, entropie croisée pondérée

# %%
sig = lambda z: 1 / (1 + np.exp(-np.clip(z, -40, 40)))

def train(X, n0, n1, H=10, alpha=0.8, epochs=1000, seed=0, v0=None, v1=None, patience=200):
    r = np.random.default_rng(seed)
    W1 = r.normal(0, 1 / np.sqrt(X.shape[1]), (X.shape[1], H)); b1 = np.zeros(H)
    W2 = r.normal(0, 1 / np.sqrt(H), (H, 1)); b2 = np.array([np.log((n1.sum() + 1) / (n0.sum() + 1))])
    Nt = n0.sum() + n1.sum(); best = (np.inf, None); hist = []; wait = 0
    for e in range(epochs):
        A1 = sig(X @ W1 + b1); p = sig(A1 @ W2 + b2)[:, 0]
        dz2 = ((n0 + n1) * p - n1)[:, None] / Nt
        dW2 = A1.T @ dz2; db2 = dz2.sum(0)
        dz1 = (dz2 @ W2.T) * A1 * (1 - A1)
        W1 -= alpha * (X.T @ dz1); b1 -= alpha * dz1.sum(0); W2 -= alpha * dW2; b2 -= alpha * db2
        if v0 is not None and e % 10 == 0:
            pv = np.clip(sig(sig(X @ W1 + b1) @ W2 + b2)[:, 0], 1e-9, 1 - 1e-9)
            lv = -(v1 @ np.log(pv) + v0 @ np.log(1 - pv)) / (v0.sum() + v1.sum()); hist.append(lv)
            if lv < best[0] - 1e-7:
                best = (lv, (W1.copy(), b1.copy(), W2.copy(), b2.copy())); wait = 0
            else:
                wait += 10
                if wait >= patience: break
    return (best[1] if best[1] is not None else (W1, b1, W2, b2)), hist

def predict(m, X):
    W1, b1, W2, b2 = m
    return sig(sig(X @ W1 + b1) @ W2 + b2)[:, 0]

# %% [markdown]
# ## 5. Plan de Taguchi L9 + validation croisée 5 plis (sur l'entraînement)

# %%
L9 = [(0,0,0),(0,1,1),(0,2,2),(1,0,1),(1,1,2),(1,2,0),(2,0,2),(2,1,0),(2,2,1)]
lev = {'H': [5, 10, 15], 'alpha': [1.0, 3.0, 8.0], 'epochs': [1000, 3000, 6000]}
K = 5
f0 = np.array([rng.multinomial(int(n), [1 / K] * K) for n in N0['train']])
f1 = np.array([rng.multinomial(int(n), [1 / K] * K) for n in N1['train']])
rows = []; t0 = time.time()
for (a, b, c) in L9:
    H, al, ep = lev['H'][a], lev['alpha'][b], lev['epochs'][c]
    aucs = []
    for k in range(K):
        m, _ = train(X, (f0.sum(1) - f0[:, k]).astype(float), (f1.sum(1) - f1[:, k]).astype(float), H, al, ep, seed=k,
                     v0=f0[:, k].astype(float), v1=f1[:, k].astype(float))
        aucs.append(auc(predict(m, X), f0[:, k], f1[:, k]))
    aucs = np.array(aucs)
    rows.append(dict(H=H, alpha=al, epochs=ep, AUC_moy=aucs.mean(), AUC_ec=aucs.std(), SN=-10 * np.log10(np.mean(1 / aucs ** 2))))
tag = pd.DataFrame(rows)
eff = {f: [tag[tag[f] == v].SN.mean() for v in lev[f]] for f in lev}
best = {f: lev[f][int(np.argmax(eff[f]))] for f in lev}
print('durée %.0f s · meilleur réglage Taguchi : %s' % (time.time() - t0, best))
tag.round(4)

# %% [markdown]
# ## 6. Modèle final + seuil de double lecture
# Capacité réaliste : **10 % des mammographies** relues par un 2e radiologue → seuil = 90e percentile du risque (sur la validation).
# Indicateur métier : **part des cancers de l'année** qui tombent dans ces 10 % (sur le test).

# %%
model, hist = train(X, N0['train'], N1['train'], best['H'], best['alpha'], best['epochs'], seed=42, v0=N0['val'], v1=N1['val'])
p_nn = predict(model, X)
w_val = N0['val'] + N1['val']
o = np.argsort(-p_nn); cw = np.cumsum(w_val[o]) / w_val.sum()
tDouble = float(p_nn[o][np.searchsorted(cw, 0.10)])
m_dbl = p_nn >= tDouble
wt = N0['test'] + N1['test']
share = wt[m_dbl].sum() / wt.sum(); capture = N1['test'][m_dbl].sum() / N1['test'].sum()
prev = N1['train'].sum() / (N0['train'].sum() + N1['train'].sum())
res = dict(AUC_test_RN=auc(p_nn, N0['test'], N1['test']), AUC_test_LR=auc(p_lr, N0['test'], N1['test']),
           seuil=tDouble, part_femmes_double_lecture=share, part_cancers_captés=capture,
           taux_cancer_double=N1['test'][m_dbl].sum() / wt[m_dbl].sum(), taux_cancer_simple=N1['test'][~m_dbl].sum() / wt[~m_dbl].sum())
{k: round(float(v), 4) for k, v in res.items()}

# %% [markdown]
# ## 7. L'hérédité dans le modèle (effet « dose ») + XAI globale

# %%
def with_value(col, v):
    g2 = g.copy(); g2[col] = v; return predict(model, onehot(g2))
w = wt
for v in [0, 1, 2]:
    print('parentes atteintes = %d → risque moyen %.3f %%' % (v, 100 * (with_value('nrelbc', v) @ w) / w.sum()))
imp = {c: max(with_value(c, v) @ w / w.sum() for v in cats[c]) - min(with_value(c, v) @ w / w.sum() for v in cats[c]) for c in F}
fig, ax = plt.subplots(1, 3, figsize=(15, 4))
ax[0].plot(np.arange(len(hist)) * 10, hist); ax[0].set_title('Perte (validation)')
for p, lab in [(p_nn, 'Réseau'), (p_lr, 'Régression log.')]:
    y = np.r_[np.zeros(len(p)), np.ones(len(p))]
    fpr, tpr, _ = roc_curve(y, np.r_[p, p], sample_weight=np.r_[N0['test'], N1['test']])
    ax[1].plot(fpr, tpr, label=f'{lab} (AUC {auc(p, N0["test"], N1["test"]):.3f})')
ax[1].plot([0, 1], [0, 1], 'k--', lw=.8); ax[1].legend(); ax[1].set_title('ROC (test)')
s = pd.Series(imp).sort_values()
ax[2].barh(s.index, s.values, color='#3C82D2'); ax[2].set_title('Poids des facteurs (écart de risque moyen)')
plt.tight_layout(); plt.savefig('figures_faycal.png', dpi=110); plt.show()

# %% [markdown]
# ## 8. Export vers l'app : poids, seuil, fond SHAP (100 profils), 12 mammographies « du jour » (vrais profils du test, dont des cancers)

# %%
pw = (N0['train'] + N1['train']); BG = g[F].values[rng.choice(len(g), 100, p=pw / pw.sum())]
pc = N1['test'] / max(N1['test'].sum(), 1); pn = N0['test'] / N0['test'].sum()
ic = rng.choice(len(g), 3, replace=False, p=pc); inn = rng.choice(len(g), 9, replace=False, p=pn)
demo = [list(map(int, g[F].values[i])) + [1] for i in ic] + [list(map(int, g[F].values[i])) + [0] for i in inn]
demo = [demo[i] for i in rng.permutation(len(demo))]
W1, b1, W2, b2 = model
export = dict(features=F, cats=cats, W1=W1.round(6).tolist(), b1=b1.round(6).tolist(), W2=W2[:, 0].round(6).tolist(), b2=float(b2[0]),
              prev=float(prev), tDouble=tDouble, auc_test=float(res['AUC_test_RN']), auc_test_lr=float(res['AUC_test_LR']),
              capture=float(capture), share=float(share), background=BG.astype(int).tolist(), demo=demo, H=int(best['H']),
              alpha=best['alpha'], epochs=best['epochs'])
json.dump(export, open('faycal_model.json', 'w'))
print('exporté · seuil double lecture %.4f · %d mammographies du jour' % (tDouble, len(demo)))
