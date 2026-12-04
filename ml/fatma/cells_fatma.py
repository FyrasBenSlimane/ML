# Cellules du notebook Fulla_fatma_traitement.ipynb (séparées par « # %% »).
# %% [markdown]
# # Fulla · partie de Fatma — éviter la chimiothérapie inutile
# **Objectif métier** : aider le médecin à repérer les patientes atteintes d'un cancer du sein dont le **risque de décès par cancer à 5 ans**
# est élevé (traitement intensif justifié) et celles à **faible risque** (chimiothérapie probablement évitable).
#
# **Données** : METABRIC (Kaggle, `METABRIC_RNA_Mutation.csv`) — 1 904 patientes, données cliniques + suivi de survie.
#
# **Cible** (on ne prédit PAS « a reçu la chimio » : recevoir un traitement ne prouve pas qu'il était nécessaire) :
# `risque_eleve = 1` si décès **par le cancer** dans les 60 mois ; `0` si la patiente est suivie au moins 60 mois sans décès par cancer.
# Patientes exclues : décès d'une autre cause avant 60 mois, ou suivi < 60 mois (on ne connaît pas leur issue à 5 ans).
#
# **Méthode du cours** : réseau à une couche cachée, sorties sigmoïdes, entropie croisée binaire, rétropropagation + descente de gradient,
# plan de Taguchi L9, régression logistique comme référence, puis XAI (chapitre 6 : SHAP exact, contrefactuel).

# %%
import numpy as np, pandas as pd, json, itertools, math
import matplotlib.pyplot as plt
from sklearn.linear_model import LogisticRegression
from sklearn.metrics import roc_auc_score, roc_curve, confusion_matrix
from sklearn.model_selection import train_test_split
d = pd.read_csv('METABRIC_RNA_Mutation.csv', low_memory=False)
print(d.shape)
d['death_from_cancer'].value_counts(dropna=False)

# %% [markdown]
# ## 1. Variables : celles que le médecin a sur la fiche après la chirurgie
# | Variable app | Colonne METABRIC | Pourquoi |
# |---|---|---|
# | Âge | `age_at_diagnosis` | connu |
# | Taille de la tumeur (mm) | `tumor_size` | anatomo-pathologie |
# | Ganglions atteints | `lymph_nodes_examined_positive` | anatomo-pathologie |
# | Grade (1-3) | `neoplasm_histologic_grade` | anatomo-pathologie |
# | RH positifs (RE ou RP) | `er_status`, `pr_status` | immunohistochimie |
# | HER2 positif | `her2_status` | immunohistochimie |
#
# On écarte l'indice de Nottingham (calculé à partir de taille, grade et ganglions : doublon) et les gènes (pas disponibles dans un hôpital régional).

# %%
m = d['overall_survival_months']
dc = d['death_from_cancer']
y = np.where((dc == 'Died of Disease') & (m < 60), 1, np.where(m >= 60, 0, -1))
X = pd.DataFrame({
    'age': d['age_at_diagnosis'],
    'taille': d['tumor_size'],
    'ganglions': d['lymph_nodes_examined_positive'].clip(upper=20),
    'grade': d['neoplasm_histologic_grade'],
    'rh': ((d['er_status'] == 'Positive') | (d['pr_status'] == 'Positive')).astype(float),
    'her2': (d['her2_status'] == 'Positive').astype(float),
})
keep = y >= 0
X, y = X[keep].reset_index(drop=True), y[keep]
print('patientes gardées :', len(y), '· risque élevé (décès par cancer < 5 ans) : %d (%.1f %%)' % (y.sum(), 100 * y.mean()))
print('valeurs manquantes :', X.isna().sum().to_dict())

# %% [markdown]
# ## 2. Partition 70 / 15 / 15 (stratifiée), imputation et normalisation apprises sur l'entraînement seulement

# %%
F = list(X.columns)
Xtr, Xtmp, ytr, ytmp = train_test_split(X, y, test_size=0.30, stratify=y, random_state=42)
Xva, Xte, yva, yte = train_test_split(Xtmp, ytmp, test_size=0.50, stratify=ytmp, random_state=42)
med = Xtr.median()
Xtr, Xva, Xte = Xtr.fillna(med), Xva.fillna(med), Xte.fillna(med)
mu, sd = Xtr.mean(), Xtr.std().replace(0, 1)
Z = lambda A: ((A - mu) / sd).values
Ztr, Zva, Zte = Z(Xtr), Z(Xva), Z(Xte)
print('train', len(ytr), '· validation', len(yva), '· test', len(yte))

# %% [markdown]
# ## 3. Réseau de neurones (NumPy) : couche cachée sigmoïde → sortie sigmoïde, entropie croisée binaire, rétropropagation
# Le jeu est déséquilibré : on pondère la classe « risque élevé » (poids = n0/n1) pour que le réseau ne l'ignore pas.

# %%
sig = lambda z: 1 / (1 + np.exp(-np.clip(z, -30, 30)))

def train(Z, y, h, lr, epochs, l2, seed=0):
    r = np.random.default_rng(seed)
    W1 = r.normal(0, 1 / math.sqrt(Z.shape[1]), (Z.shape[1], h)); b1 = np.zeros(h)
    W2 = r.normal(0, 1 / math.sqrt(h), h); b2 = 0.0
    w = np.where(y == 1, (y == 0).sum() / (y == 1).sum(), 1.0); w = w / w.mean()
    for _ in range(epochs):
        A = sig(Z @ W1 + b1); p = sig(A @ W2 + b2)
        g = w * (p - y) / len(y)                  # dL/dz de la sortie (BCE + sigmoïde)
        gW2 = A.T @ g + l2 * W2; gb2 = g.sum()
        gA = np.outer(g, W2) * A * (1 - A)        # rétropropagation dans la couche cachée
        gW1 = Z.T @ gA + l2 * W1; gb1 = gA.sum(0)
        W1 -= lr * gW1; b1 -= lr * gb1; W2 -= lr * gW2; b2 -= lr * gb2
    return W1, b1, W2, b2

def predict(P, Z):
    W1, b1, W2, b2 = P
    return sig(sig(Z @ W1 + b1) @ W2 + b2)

# %% [markdown]
# ## 4. Plan de Taguchi L9 (4 facteurs × 3 niveaux) — réponse : AUC de validation, rapport S/N « plus grand = mieux » sur 3 graines

# %%
levels = {'h': [5, 10, 15], 'lr': [0.1, 0.3, 1.0], 'epochs': [500, 1500, 3000], 'l2': [0.0, 1e-3, 1e-2]}
L9 = [(0,0,0,0),(0,1,1,1),(0,2,2,2),(1,0,1,2),(1,1,2,0),(1,2,0,1),(2,0,2,1),(2,1,0,2),(2,2,1,0)]
rows = []
for run in L9:
    cfg = {k: levels[k][i] for k, i in zip(levels, run)}
    aucs = [roc_auc_score(yva, predict(train(Ztr, ytr, seed=s, **cfg), Zva)) for s in range(3)]
    sn = -10 * np.log10(np.mean(1 / np.square(aucs)))
    rows.append({**cfg, 'auc_moy': np.mean(aucs), 'auc_sd': np.std(aucs), 'S/N': sn})
tag = pd.DataFrame(rows)
tag.round(4)

# %%
# effet moyen de chaque niveau sur le S/N → on garde le meilleur niveau de chaque facteur
best = {}
for k in levels:
    eff = tag.groupby(k)['S/N'].mean()
    best[k] = eff.idxmax()
    print(k, eff.round(3).to_dict(), '→', best[k])
fig, ax = plt.subplots(1, 4, figsize=(13, 3))
for a, k in zip(ax, levels):
    eff = tag.groupby(k)['S/N'].mean(); a.plot(range(3), eff.values, 'o-', color='#D9407A'); a.set_xticks(range(3)); a.set_xticklabels(eff.index); a.set_title(k)
plt.suptitle('Taguchi L9 · effets principaux (S/N)'); plt.tight_layout(); plt.show()

# %% [markdown]
# ## 5. Modèle final (meilleure combinaison) vs régression logistique (référence)

# %%
P = train(np.vstack([Ztr]), ytr, seed=0, **best)
p_va, p_te = predict(P, Zva), predict(P, Zte)
lr_ = LogisticRegression(class_weight='balanced', max_iter=1000).fit(Ztr, ytr)
auc_ann, auc_lr = roc_auc_score(yte, p_te), roc_auc_score(yte, lr_.predict_proba(Zte)[:, 1])
print('AUC test · réseau Taguchi : %.3f · régression logistique : %.3f' % (auc_ann, auc_lr))
stab = [roc_auc_score(yte, predict(train(Ztr, ytr, seed=s, **best), Zte)) for s in range(5)]
print('stabilité sur 5 graines : AUC %.3f ± %.3f' % (np.mean(stab), np.std(stab)))

# %% [markdown]
# ## 6. Seuil métier : **ne priver presque aucune patiente à risque élevé** (sensibilité ≥ 90 % sur la validation)

# %%
fpr, tpr, thr = roc_curve(yva, p_va)
t90 = float(thr[np.argmax(tpr >= 0.90)])
pred = (p_te >= t90).astype(int)
tn, fp, fn, tp = confusion_matrix(yte, pred).ravel()
sens, spec = tp / (tp + fn), tn / (tn + fp)
print('seuil = %.3f · test : sensibilité %.1f %% · spécificité %.1f %% (= faibles risques identifiés)' % (t90, 100 * sens, 100 * spec))
print('matrice de confusion test : TN=%d FP=%d FN=%d TP=%d' % (tn, fp, fn, tp))
curve = []
for t in np.round(np.arange(0.05, 0.96, 0.05), 2):
    pr = p_te >= t
    curve.append(dict(t=float(t), sens=float((pr & (yte == 1)).sum() / (yte == 1).sum()), spec=float((~pr & (yte == 0)).sum() / (yte == 0).sum())))
c = pd.DataFrame(curve)
fig, ax = plt.subplots(1, 2, figsize=(11, 3.6))
f2, t2, _ = roc_curve(yte, p_te); ax[0].plot(f2, t2, color='#D9407A', label='réseau AUC %.2f' % auc_ann)
f3, t3, _ = roc_curve(yte, lr_.predict_proba(Zte)[:, 1]); ax[0].plot(f3, t3, '--', color='#8A5BC9', label='logistique AUC %.2f' % auc_lr)
ax[0].plot([0, 1], [0, 1], ':', color='grey'); ax[0].legend(); ax[0].set_title('ROC (test)')
ax[1].plot(c.t, c.sens, 'o-', color='#D9407A', label='risques élevés repérés'); ax[1].plot(c.t, c.spec, 'o-', color='#2F966E', label='faibles risques identifiés')
ax[1].axvline(t90, ls='--', color='grey'); ax[1].legend(); ax[1].set_title('choix du seuil (test)')
plt.tight_layout(); plt.show()

# %% [markdown]
# ## 7. XAI (chapitre 6) — valeurs de Shapley exactes (6 variables → 64 coalitions, fond = 100 patientes d'entraînement)

# %%
bg = Ztr[np.random.default_rng(0).choice(len(Ztr), 100, replace=False)]
def shap_exact(z):
    k = len(z); phi = np.zeros(k)
    def v(S):
        B = bg.copy(); B[:, list(S)] = z[list(S)]; return predict(P, B).mean()
    for i in range(k):
        others = [j for j in range(k) if j != i]
        for r in range(k):
            for S in itertools.combinations(others, r):
                wgt = math.factorial(r) * math.factorial(k - r - 1) / math.factorial(k)
                phi[i] += wgt * (v(S + (i,)) - v(S))
    return phi
imp = np.mean([np.abs(shap_exact(z)) for z in Zte[:150]], axis=0)
order = np.argsort(imp)
plt.figure(figsize=(6, 3)); plt.barh(np.array(F)[order], imp[order], color='#D9407A'); plt.title('importance moyenne |SHAP| (test)'); plt.tight_layout(); plt.show()
dict(zip(F, imp.round(4)))

# %% [markdown]
# ## 8. Export vers l'app (poids, normalisation, seuil, courbe seuil, fond SHAP)

# %%
W1, b1, W2, b2 = P
export = dict(features=F, mu=mu.round(6).tolist(), sd=sd.round(6).tolist(), med=med.round(4).tolist(),
              W1=W1.round(6).tolist(), b1=b1.round(6).tolist(), W2=W2.round(6).tolist(), b2=round(float(b2), 6),
              threshold=round(t90, 4), auc=round(auc_ann, 4), auc_lr=round(auc_lr, 4), sens=round(sens, 4), spec=round(spec, 4),
              n_train=int(len(ytr)), n_test=int(len(yte)), prev=round(float(y.mean()), 4), best=best,
              curve=curve, bg=bg.round(4).tolist())
json.dump(export, open('fulla_fatma_model.json', 'w'), default=float)
print('exporté · seuil %.3f · AUC %.3f' % (t90, auc_ann))
