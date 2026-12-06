# Cells of the notebook Fulla_ryma_pinky_promise.ipynb (separated by "# %%").
# Built with:  python build_notebook_ryma.py   (then executed top to bottom)
# %% [markdown]
# # Fulla · Ryma's part — **Pinky Promise** 🎀 *« Pas d'aiguille sans raison »*
#
# **Business objective.** Most suspicious masses seen on a mammogram turn out to be **benign** — yet each one usually
# means a biopsy: a needle, fear, pain, cost and days of waiting. Pinky Promise helps the radiologist decide **when a
# biopsy is truly needed**, from what is already visible on the mammogram, and it must **never miss a cancer for the
# sake of comfort**. The model never diagnoses alone: the doctor always decides.
#
# KPIs: unnecessary biopsies avoided per 100 benign masses · missed cancers ≈ 0 (sensitivity ≥ 98–99 % chosen on
# validation) · agreement with the radiologists' BI-RADS · follow-up kept.
#
# **Data.** *UCI Mammographic Mass* (Elter, Schulz-Wendtland & Wittenberg, 2007; UCI id 161, DOI 10.24432/C53K6Z,
# licence CC BY 4.0): 961 masses on full-field digital mammograms, Erlangen 2003–2006, with the true outcome
# (`severity`: benign 0 / malignant 1) and the radiologists' BI-RADS assessment.
#
# **This notebook, stage 2 — understand the data before any model:** check the file against its documentation,
# hunt for data-quality traps, choose the variables, and measure the *human benchmark* (radiologists' BI-RADS).

# %%
import numpy as np, pandas as pd, matplotlib.pyplot as plt
from pathlib import Path

FIG = Path('figures'); FIG.mkdir(exist_ok=True)
COLS = ['birads', 'age', 'shape', 'margin', 'density', 'severity']
raw = pd.read_csv('data/mammographic_masses.data', header=None, names=COLS, na_values='?')

# Fulla look for figures: soft paper, plum ink, recessive grid; 2 validated colours (benign / malignant)
INK, SUB, PAPER, GRID = '#34203F', '#78648A', '#FDFAFC', '#EADCE5'
BENIGN, MALIGNANT = '#5B7FD6', '#E2457F'
plt.rcParams.update({'figure.facecolor': PAPER, 'axes.facecolor': PAPER, 'axes.edgecolor': GRID, 'axes.labelcolor': SUB,
                     'xtick.color': SUB, 'ytick.color': SUB, 'text.color': INK, 'axes.spines.top': False,
                     'axes.spines.right': False, 'axes.grid': True, 'grid.color': GRID, 'grid.linewidth': 0.8,
                     'axes.axisbelow': True, 'font.size': 10.5, 'axes.titlesize': 12, 'axes.titleweight': 'bold',
                     'axes.titlelocation': 'left', 'font.family': ['Segoe UI', 'DejaVu Sans']})
print('rows:', len(raw), '· columns:', list(raw.columns))
raw.head()

# %% [markdown]
# ## 1. Does the file match its documentation?
# The UCI description promises 961 masses (516 benign, 445 malignant) and lists the missing values per column.

# %%
doc_missing = {'birads': 2, 'age': 5, 'shape': 31, 'margin': 48, 'density': 76, 'severity': 0}
check = pd.DataFrame({'documented missing': doc_missing, 'found missing': raw.isna().sum()})
check['match'] = np.where(check['documented missing'] == check['found missing'], '✅', '❌')
print('benign / malignant:', (raw.severity == 0).sum(), '/', (raw.severity == 1).sum(),
      f'→ {100 * raw.severity.mean():.1f} % malignant')
inputs = ['age', 'shape', 'margin', 'density']
print('rows with at least one missing input:', raw[inputs].isna().any(axis=1).sum(),
      f'({100 * raw[inputs].isna().any(axis=1).mean():.1f} %) · complete rows:', raw[inputs].notna().all(axis=1).sum())
check

# %% [markdown]
# ## 2. Data-quality traps the documentation does not mention
# ### 2a. BI-RADS values outside the documented 1–5 scale

# %%
print(pd.crosstab(raw.birads.fillna(-1).astype(int).replace({-1: 'missing'}), raw.severity.map({0: 'benign', 1: 'malignant'}),
                  margins=True, margins_name='total'))

# %% [markdown]
# * **55** is almost certainly a typo for **5** (one malignant mass) → we read it as 5.
# * **0** means *"incomplete — needs more imaging"*: not a verdict.
# * **6** means *"biopsy-proven malignancy"* in the BI-RADS system — **yet 3 of the 11 are benign here**, so these
#   labels are noisy. Both 0 and 6 are outside the documented scale: we keep them out of the human benchmark and say so.
#
# ### 2b. Density is almost constant

# %%
names = {'shape': {1: 'round', 2: 'oval', 3: 'lobular', 4: 'irregular'},
         'margin': {1: 'circumscribed', 2: 'microlobulated', 3: 'obscured', 4: 'ill-defined', 5: 'spiculated'},
         'density': {1: 'high', 2: 'iso', 3: 'low', 4: 'fat-containing'}}
dens = raw.density.map(names['density']).value_counts()
print(dens.to_string(), f"\n→ 'low' = {100 * dens['low'] / dens.sum():.0f} % of the known densities")

# %% [markdown]
# ### 2c. Identical rows and contradictory labels
# With only 4 coarse inputs (age in years + three categories), two different women can share exactly the same profile.
# When identical profiles carry **different** outcomes, **no model using these 4 inputs can get all of them right** —
# that is a hard ceiling we must know before judging any accuracy.

# %%
comp = raw.dropna(subset=inputs)
grp = comp.groupby(inputs).severity.agg(['count', 'sum'])
grp['minority'] = np.minimum(grp['sum'], grp['count'] - grp['sum'])
print('exact duplicate rows (all 6 columns):', raw.duplicated().sum())
print('rows sharing their 4-input profile with another row:', comp.duplicated(subset=inputs, keep=False).sum(), 'of', len(comp))
print('profiles with contradictory outcomes:', (grp.minority > 0).sum())
ceiling = 1 - grp.minority.sum() / len(comp)
print(f'→ best possible accuracy on these complete rows, even for a perfect model: {100 * ceiling:.1f} %')

# %% [markdown]
# ### 2d. Is "missing" itself a clue?
# If values are missing more often for one class, a *"missing" indicator* can carry information (and must be learned on
# the training set only).

# %%
miss = raw[inputs].isna().groupby(raw.severity.map({0: 'benign', 1: 'malignant'})).mean().T * 100
miss.round(1).rename(columns=lambda c: f'% missing · {c}')

# %% [markdown]
# ## 3. Which variables do we keep?
# | Variable | Kept? | Reason |
# |---|---|---|
# | `age` | ✅ | known before any biopsy; strong risk factor |
# | `shape` (round / oval / lobular / irregular) | ✅ | read on the mammogram — the radiologist's own description |
# | `margin` (circumscribed … spiculated) | ✅ | read on the mammogram; spiculated margins are a classic warning sign |
# | `density` (high / iso / low / fat-containing) | ✅ (to test) | read on the mammogram, but ~90 % "low" → probably weak; ordinal vs one-hot will be compared |
# | `birads` | ❌ as input | **leakage**: it *is* the radiologists' final verdict (UCI itself calls it "non-predictive"). Used instead as the **human benchmark** |
# | `severity` | 🎯 target | biopsy / follow-up ground truth (benign 0 / malignant 1) |

# %% [markdown]
# ## 4. Looking at the data
# ### 4a. Class balance and missing values

# %%
fig, ax = plt.subplots(1, 2, figsize=(11, 3.2), gridspec_kw={'width_ratios': [1, 1.4]})
counts = raw.severity.value_counts().sort_index()
ax[0].barh(['benign', 'malignant'], counts.values, color=[BENIGN, MALIGNANT], height=0.55, edgecolor=PAPER, linewidth=2)
for i, v in enumerate(counts.values):
    ax[0].text(v + 8, i, f'{v}  ({100 * v / counts.sum():.0f} %)', va='center', color=INK)
ax[0].set_xlim(0, 640); ax[0].grid(axis='y', visible=False); ax[0].invert_yaxis()
ax[0].set_title('961 masses: almost balanced')
m = raw.isna().sum().drop('severity').sort_values()
ax[1].barh([c if c != 'birads' else 'BI-RADS' for c in m.index], m.values, color=SUB, height=0.55, edgecolor=PAPER, linewidth=2)
for i, v in enumerate(m.values):
    ax[1].text(v + 1.5, i, f'{v}', va='center', color=INK)
ax[1].set_title('Missing values per column'); ax[1].grid(axis='y', visible=False)
plt.tight_layout(); plt.savefig(FIG / 'eda_1_balance_missing.png', dpi=150); plt.show()

# %% [markdown]
# ### 4b. What each mammogram feature says about cancer
# One question per panel: **among masses with this feature, how many were malignant?** (the dashed line is the overall
# rate, 46 %; `n` = number of masses).

# %%
base = 100 * raw.severity.mean()
fig, ax = plt.subplots(1, 3, figsize=(14, 3.6), gridspec_kw={'width_ratios': [4, 5, 4]})
for a, col in zip(ax, ['shape', 'margin', 'density']):
    t = raw.groupby(raw[col].map(names[col])).severity.agg(['mean', 'count']).reindex(names[col].values())
    a.bar(t.index, 100 * t['mean'], color=MALIGNANT, width=0.62, edgecolor=PAPER, linewidth=2)
    a.axhline(base, ls='--', lw=1, color=SUB, zorder=1)
    for i, (r, n) in enumerate(zip(t['mean'], t['count'])):
        a.text(i, 100 * r + 2.5, f'{100 * r:.0f} %', ha='center', color=INK, fontweight='bold',
               bbox=dict(facecolor=PAPER, edgecolor='none', pad=1.2))
        a.text(i, -9, f'n={n}', ha='center', color=SUB, fontsize=9)
    a.set_ylim(-14, 105); a.set_yticks([0, 25, 50, 75, 100]); a.set_title(col.capitalize())
    a.tick_params(axis='x', labelsize=9.5); a.grid(axis='x', visible=False)
ax[0].set_ylabel('% malignant')
ax[2].text(1, base + 3, f'all masses {base:.0f} %', ha='center', color=SUB, fontsize=9)
plt.tight_layout(); plt.savefig(FIG / 'eda_2_features_vs_cancer.png', dpi=150); plt.show()

# %% [markdown]
# ### 4c. Age

# %%
fig, ax = plt.subplots(1, 2, figsize=(12, 3.4), gridspec_kw={'width_ratios': [1.6, 1]})
bins = np.arange(15, 100, 5)
for sev, col, lab in [(0, BENIGN, 'benign'), (1, MALIGNANT, 'malignant')]:
    med = raw.age[raw.severity == sev].median()
    ax[0].hist(raw.age[raw.severity == sev].dropna(), bins=bins, histtype='step', lw=2, color=col,
               label=f'{lab} (median {med:.0f} y)')
    ax[0].axvline(med, color=col, lw=1, ls=':')
ax[0].legend(frameon=False, loc='upper left'); ax[0].set_ylim(0, 100)
ax[0].set_xlabel('age (years)'); ax[0].set_ylabel('masses'); ax[0].set_title('Malignant masses come later in life')
grp_age = raw.assign(g=np.where(raw.age < 50, 'under 50', '50 and over')).dropna(subset=['age'])
t = grp_age.groupby('g').severity.agg(['mean', 'count']).reindex(['under 50', '50 and over'])
ax[1].bar(t.index, 100 * t['mean'], color=MALIGNANT, width=0.5, edgecolor=PAPER, linewidth=2)
for i, (r, n) in enumerate(zip(t['mean'], t['count'])):
    ax[1].text(i, 100 * r + 2, f'{100 * r:.0f} %  (n={n})', ha='center', color=INK, fontweight='bold')
ax[1].set_ylim(0, 80); ax[1].set_ylabel('% malignant'); ax[1].set_title('Groups for the fairness check'); ax[1].grid(axis='x', visible=False)
plt.tight_layout(); plt.savefig(FIG / 'eda_3_age.png', dpi=150); plt.show()

# %% [markdown]
# ### 4d. How strongly is each input linked to cancer? (Cramér's V: 0 = no link, 1 = perfect)

# %%
def cramers_v(x, y):
    t = pd.crosstab(x, y).values.astype(float)
    e = t.sum(1, keepdims=True) * t.sum(0, keepdims=True) / t.sum()
    chi2 = ((t - e) ** 2 / e).sum()
    return np.sqrt(chi2 / (t.sum() * (min(t.shape) - 1)))

link = {c: cramers_v(raw[c], raw.severity) for c in ['shape', 'margin', 'density']}
link['age (5 bands)'] = cramers_v(pd.qcut(raw.age, 5), raw.severity)
pd.Series(link).sort_values(ascending=False).round(3).to_frame("Cramér's V")

# %% [markdown]
# ## 5. The human benchmark: radiologists' BI-RADS
# BI-RADS is the radiologists' verdict (double-read). **Rule used in practice: BI-RADS ≥ 4 → biopsy.**
# How well does that rule sort these masses? (55 read as 5; the out-of-scale 0 and 6 and the 2 missing values are left out.)

# %%
b = raw.assign(birads=raw.birads.replace({55: 5}))
b = b[b.birads.between(1, 5)]
rows = []
for thr in [3, 4, 5]:
    biopsy = b.birads >= thr
    sens = (biopsy & (b.severity == 1)).sum() / (b.severity == 1).sum()
    spec = (~biopsy & (b.severity == 0)).sum() / (b.severity == 0).sum()
    rows.append({'rule': f'biopsy if BI-RADS ≥ {thr}', 'sensitivity %': 100 * sens, 'specificity %': 100 * spec,
                 'per 100 benign masses: biopsies avoided': 100 * spec, 'per 100 cancers: missed': 100 * (1 - sens)})
human = pd.DataFrame(rows).set_index('rule').round(1)
print('masses used:', len(b))
human

# %%
fig, ax = plt.subplots(figsize=(9.5, 3.6))
t = pd.crosstab(b.birads.astype(int), b.severity)
x = np.arange(len(t))
ax.bar(x, t[0], color=BENIGN, width=0.62, edgecolor=PAPER, linewidth=2, label='benign')
ax.bar(x, t[1], bottom=t[0], color=MALIGNANT, width=0.62, edgecolor=PAPER, linewidth=2, label='malignant')
for i, (bn, ml) in enumerate(zip(t[0], t[1])):
    ax.text(i, bn + ml + 10, f'{bn + ml} masses\n{100 * bn / (bn + ml):.0f} % benign', ha='center', color=INK, fontsize=9.5)
ax.set_xticks(x, [f'BI-RADS {v}' for v in t.index]); ax.set_ylim(0, 680); ax.grid(axis='x', visible=False)
ax.set_ylabel('masses'); ax.legend(frameon=False, loc='upper left')
ax.set_title('BI-RADS 4 is the grey zone: most of these masses go to biopsy, and most are benign')
plt.tight_layout(); plt.savefig(FIG / 'eda_4_birads_human_benchmark.png', dpi=150); plt.show()

# %% [markdown]
# ## 6. What we learned (stage 2)
# 1. The file matches its documentation exactly (961 masses, 46 % malignant, same missing values) → **nearly balanced**:
#    plain accuracy is meaningful, but the business metrics are sensitivity and biopsies avoided.
# 2. **13.5 % of masses have a missing input** — dropping them (as many papers do) would bias the data; we will
#    impute on the training set only and test a "missing" indicator.
# 3. **Shape and margin carry most of the signal**, age adds to it, density is almost constant ("low" for ~90 %).
# 4. **Identical profiles with contradictory outcomes** cap the reachable accuracy: no honest model will be perfect.
# 5. **The radiologists' rule (BI-RADS ≥ 4) catches almost every cancer but biopsies almost every benign mass.**
#    The real battleground is **BI-RADS 4**: hundreds of masses, mostly benign — exactly where Pinky Promise must help.

# %% [markdown]
# # Stage 4 — the Pinky Promise model
# ## 7. Split and preprocessing
# **70 / 15 / 15 stratified** (seed 42). Roles, so that no number is ever measured on data it was tuned on:
# * **train (672)** → everything that is *learned*: preprocessing, weights, Taguchi (by cross-validation inside train),
#   early stopping (on a 15 % slice of train);
# * **validation (144)** → only the **decision thresholds** (traffic light);
# * **test (145)** → touched **once**, at the end, for the final scores.
#
# Preprocessing (`pinky_data.Prep`, learned on train only): age imputed with the train median and standardised; shape and
# margin one-hot (a missing value = all zeros); density in three versions to compare; optional "missing" flags.

# %%
import itertools, time, warnings
from sklearn.model_selection import StratifiedKFold, RepeatedStratifiedKFold, train_test_split
from sklearn.linear_model import LogisticRegression
from sklearn.svm import SVC
from sklearn.neighbors import KNeighborsClassifier
from sklearn.ensemble import RandomForestClassifier, GradientBoostingClassifier
from sklearn.dummy import DummyClassifier
from sklearn.metrics import roc_auc_score, roc_curve, cohen_kappa_score
from sklearn.calibration import calibration_curve
from pinky_data import load, split, Prep
from pinky_nn import train, predict
import pinky_metrics as pm
warnings.filterwarnings('ignore', category=UserWarning)

RES = Path('results'); RES.mkdir(exist_ok=True)
GREEN, ORANGE, RED = '#2F966E', '#DE8028', '#D9407A'      # the Fulla traffic-light colours (same as Emna's bins)
data = load()
tr, va, te = split(data)
print({k: (len(v), int(v.severity.sum())) for k, v in {'train': tr, 'validation': va, 'test': te}.items()}, '(masses, cancers)')


def fit_ann(d, cfg, seed=0, prep=None):
    """Learn the preprocessing on d, then train the network with early stopping on a 15 % slice of d."""
    fit, es = train_test_split(d, test_size=0.15, stratify=d.severity, random_state=seed)
    P = Prep(**(prep or PREP)).fit(fit)
    m, _ = train(P.transform(fit), fit.severity.values, Xv=P.transform(es), yv=es.severity.values,
                 seed=seed, epochs=5000, **cfg)
    return m, P


def cv_auc(cfg, seed, prep=None, d=None, k=5):
    """Mean AUC of a configuration in k-fold cross-validation inside the training set."""
    d = tr if d is None else d
    aucs = []
    for f, (a, b) in enumerate(StratifiedKFold(k, shuffle=True, random_state=seed).split(d, d.severity)):
        m, P = fit_ann(d.iloc[a], cfg, seed=seed * 10 + f, prep=prep)
        aucs.append(roc_auc_score(d.severity.iloc[b], predict(m, P.transform(d.iloc[b]))))
    return float(np.mean(aucs))


def cached(name, fn):
    """Slow experiments are saved in results/ so the notebook can be rebuilt quickly (delete the file to recompute)."""
    f = RES / f'{name}.csv'
    if f.exists():
        return pd.read_csv(f)
    t0 = time.time(); out = fn(); out.to_csv(f, index=False)
    print(f'{name}: computed in {time.time() - t0:.0f} s')
    return out

# %% [markdown]
# ## 8. Which way of describing the mass works best? (feature experiments)
# Same default network (10 neurons) and the logistic regression, 5-fold CV inside train, repeated with 3 seeds.

# %%
PREP = dict(density='onehot')
BASE = dict(H=10, lr=0.1, patience=300, l2=1e-3)
variants = {'density one-hot': dict(density='onehot'), 'density ordinal': dict(density='ordinal'),
            'density dropped': dict(density='drop'), 'one-hot + missing flags': dict(density='onehot', flags=True),
            'dropped + missing flags': dict(density='drop', flags=True), 'age in decades': dict(density='onehot', age_bands=True)}


def lr_cv(prep, seed):
    aucs = []
    for a, b in StratifiedKFold(5, shuffle=True, random_state=seed).split(tr, tr.severity):
        P = Prep(**prep).fit(tr.iloc[a])
        lr = LogisticRegression(max_iter=3000).fit(P.transform(tr.iloc[a]), tr.severity.iloc[a])
        aucs.append(roc_auc_score(tr.severity.iloc[b], lr.predict_proba(P.transform(tr.iloc[b]))[:, 1]))
    return np.mean(aucs)


feat = cached('features', lambda: pd.DataFrame(
    [{'variant': n, 'seed': s, 'network AUC': cv_auc(BASE, s, prep=v), 'logistic AUC': lr_cv(v, s)}
     for n, v in variants.items() for s in range(3)]))
feat.groupby('variant', sort=False)[['network AUC', 'logistic AUC']].agg(['mean', 'std']).round(4)

# %%
fs = feat.groupby('variant')['network AUC'].agg(['mean', 'std'])
fs['inputs'] = [Prep(**variants[v]).fit(tr).transform(tr).shape[1] for v in fs.index]
top = fs['mean'].idxmax()
# one-standard-error rule: among variants within noise of the best, keep the simplest (fewest inputs)
close = fs[fs['mean'] >= fs.loc[top, 'mean'] - fs.loc[top, 'std']]
best_variant = close.sort_values(['inputs', 'mean'], ascending=[True, False]).index[0]
PREP = variants[best_variant]
print(f'best mean: {top} ({fs.loc[top, "mean"]:.4f} ± {fs.loc[top, "std"]:.4f}) · within noise: {list(close.index)}')
print('kept (simplest within noise):', best_variant, PREP, '·', int(fs.loc[best_variant, 'inputs']), 'inputs')

# %% [markdown]
# All six ways of describing the mass are **within noise of each other** (differences ≈ 0.002 AUC). Two lessons:
# density adds nothing (it is "low" for 90 % of masses), and the "missing" flags only help by a hair — and they would
# teach the model *how radiologists fill in forms* (benign masses are described less completely), not how cancers look.
# The **one-standard-error rule** keeps the simplest description within noise of the best: fewer questions for the
# doctor, no shortcut.
#
# ## 9. Reference model: logistic regression
# Interpretable by construction: each coefficient is an odds ratio. Trained on train, read on validation.

# %%
P0 = Prep(**PREP).fit(tr)
logit = LogisticRegression(max_iter=3000).fit(P0.transform(tr), tr.severity)
p_lr_va = logit.predict_proba(P0.transform(va))[:, 1]
p_lr_te = logit.predict_proba(P0.transform(te))[:, 1]
print(f'logistic regression · validation AUC {roc_auc_score(va.severity, p_lr_va):.3f}')
pd.Series(np.exp(logit.coef_[0]), index=P0.names).round(2).sort_values().to_frame('odds ratio')

# %% [markdown]
# ## 10. The network (the method imposed by the project) tuned with a **real** Taguchi design
# Four factors, three levels each, in an **L9(3⁴) orthogonal array** — 9 runs instead of 81, every level of every factor
# tried the same number of times. Response = cross-validated AUC inside train; **noise = 5 different seeds** (fold
# assignment + initial weights). Taguchi's **S/N "larger-the-better"** = −10·log10(mean(1/AUC²)) rewards configurations
# that are good **and** stable.

# %%
LEV = {'H': [5, 10, 15], 'lr': [0.03, 0.1, 0.3], 'patience': [100, 300, 1000], 'l2': [0.0, 1e-3, 1e-2]}
L9 = [(0, 0, 0, 0), (0, 1, 1, 1), (0, 2, 2, 2), (1, 0, 1, 2), (1, 1, 2, 0), (1, 2, 0, 1), (2, 0, 2, 1), (2, 1, 0, 2), (2, 2, 1, 0)]
SEEDS = range(5)
sn = lambda y: -10 * np.log10(np.mean(1 / np.asarray(y) ** 2))

# all 81 combinations are computed once (for the check in §11); Taguchi only *looks at* its own 9 runs
grid = cached('grid81', lambda: pd.DataFrame(
    [{**dict(zip(LEV, c)), 'seed': s, 'auc': cv_auc(dict(zip(LEV, c)), s)}
     for c in itertools.product(*LEV.values()) for s in SEEDS]))
g = grid.groupby(list(LEV)).auc.agg(['mean', 'std', sn]).reset_index()
g.columns = list(LEV) + ['AUC mean', 'AUC std', 'S/N']
tag = pd.DataFrame([{f: LEV[f][i] for f, i in zip(LEV, run)} for run in L9]).merge(g, on=list(LEV))
tag.index = range(1, 10)
tag.round(4)

# %%
grand = tag['S/N'].mean()
effects = {f: tag.groupby(f)['S/N'].mean() for f in LEV}
best = {f: effects[f].idxmax() for f in LEV}
ss = {f: 3 * ((effects[f] - grand) ** 2).sum() for f in LEV}
contribution = pd.Series({f: 100 * v / sum(ss.values()) for f, v in ss.items()})
predicted_sn = grand + sum(effects[f][best[f]] - grand for f in LEV)
confirm = g.set_index(list(LEV)).loc[tuple(best[f] for f in LEV)]
print('best level per factor (Taguchi):', best)
print(f'confirmation run: predicted S/N {predicted_sn:.3f} dB · observed {confirm["S/N"]:.3f} dB · '
      f'AUC {confirm["AUC mean"]:.4f} ± {confirm["AUC std"]:.4f}')
print('share of the S/N variation explained by each factor (%):', contribution.round(1).to_dict())

fig, ax = plt.subplots(1, 5, figsize=(15, 3.3), gridspec_kw={'width_ratios': [1, 1, 1, 1, 1.25]})
lo_, hi_ = min(e.min() for e in effects.values()), max(e.max() for e in effects.values())
for a in ax[:4]:
    a.set_ylim(lo_ - 0.15 * (hi_ - lo_), hi_ + 0.2 * (hi_ - lo_))    # same scale for every factor
for a, f in zip(ax, LEV):
    e = effects[f]
    a.plot(range(3), e.values, color=BENIGN, marker='o', ms=8, lw=2)
    a.axhline(grand, color=SUB, lw=1, ls='--')
    a.set_xticks(range(3), [str(v) for v in e.index]); a.set_title(f); a.grid(axis='x', visible=False)
    a.plot(list(e.index).index(best[f]), e[best[f]], marker='*', ms=16, color=MALIGNANT, zorder=3)
ax[0].set_ylabel('mean S/N (dB)')
c = contribution.sort_values()
ax[4].barh(c.index, c.values, color=SUB, height=0.55, edgecolor=PAPER, linewidth=2)
for i, v in enumerate(c.values):
    ax[4].text(v + 1, i, f'{v:.0f} %', va='center', color=INK)
ax[4].set_xlim(0, 110); ax[4].set_title('who matters (% of S/N)'); ax[4].grid(axis='y', visible=False)
plt.suptitle('Taguchi L9(3⁴): main effects (★ = best level) and factor contributions', x=0.01, ha='left', fontweight='bold', color=INK)
plt.tight_layout(); plt.savefig(FIG / 'model_1_taguchi.png', dpi=150); plt.show()

# %% [markdown]
# ## 11. Did Taguchi find the right answer? (check against all 81 combinations + a random search)

# %%
g['rank'] = g['S/N'].rank(ascending=False).astype(int)
tag_choice = g.set_index(list(LEV)).loc[tuple(best[f] for f in LEV)]
grid_best = g.sort_values('S/N', ascending=False).iloc[0]
rng = np.random.default_rng(7)


def sample_cfg():
    return {'H': int(rng.integers(3, 21)), 'lr': float(10 ** rng.uniform(-2, np.log10(0.5))),
            'patience': int(rng.integers(50, 1500)), 'l2': float(rng.choice([0.0, 10 ** rng.uniform(-5, -1.5)]))}


rand_cfgs = [sample_cfg() for _ in range(20)]
rand = cached('random20', lambda: pd.DataFrame(
    [{**c, 'cfg': i, 'seed': s, 'auc': cv_auc(c, s)} for i, c in enumerate(rand_cfgs) for s in SEEDS]))
r = rand.groupby('cfg').auc.agg(['mean', sn])
r.columns = ['mean', 'S/N']
print(f'Taguchi choice   : rank {int(tag_choice["rank"])} / 81 · S/N {tag_choice["S/N"]:.3f} · AUC {tag_choice["AUC mean"]:.4f}  (9 runs)')
print(f'best of all 81   : S/N {grid_best["S/N"]:.3f} · AUC {grid_best["AUC mean"]:.4f} · '
      f'{ {f: grid_best[f] for f in LEV} }  (81 runs)')
print(f'best random (20) : S/N {r["S/N"].max():.3f} · AUC {r["mean"].max():.4f}')
print(f'spread of all 81 : AUC from {g["AUC mean"].min():.4f} to {g["AUC mean"].max():.4f}')

fig, ax = plt.subplots(figsize=(10, 3.6))
ax.scatter(g['AUC mean'], g['S/N'], s=36, color=GRID, edgecolor=SUB, lw=0.6, label='all 81 combinations', zorder=2)
ax.scatter(tag['AUC mean'], tag['S/N'], s=60, color=BENIGN, edgecolor=PAPER, lw=1.5, label='the 9 Taguchi runs', zorder=3)
ax.scatter(r['mean'], r['S/N'], s=40, marker='D', color='none', edgecolor=SUB, lw=1, label='20 random configurations', zorder=2)
ax.scatter([tag_choice['AUC mean']], [tag_choice['S/N']], s=260, marker='*', color=MALIGNANT, edgecolor=PAPER, lw=1.5,
           label=f'Taguchi choice (rank {int(tag_choice["rank"])}/81)', zorder=4)
ax.set_xlabel('cross-validated AUC (mean of 5 seeds)'); ax.set_ylabel('S/N (dB)')
ax.legend(frameon=False, loc='lower right', fontsize=9); ax.set_title('Taguchi vs brute force: 9 runs instead of 81')
plt.tight_layout(); plt.savefig(FIG / 'model_2_taguchi_vs_grid.png', dpi=150); plt.show()

# %% [markdown]
# ## 12. Final model + stability over 30 seeds
# Trained on train with the Taguchi configuration (early stopping on a 15 % slice of train). Then the same recipe is
# re-run with 30 seeds to see how much the result depends on luck.

# %%
CFG = {k: (int(best[k]) if k in ('H', 'patience') else float(best[k])) for k in LEV}
model, P = fit_ann(tr, CFG, seed=0)
p_va, p_te = predict(model, P.transform(va)), predict(model, P.transform(te))
seeds_auc = []
for s in range(30):
    m_s, P_s = fit_ann(tr, CFG, seed=s)
    seeds_auc.append(roc_auc_score(va.severity, predict(m_s, P_s.transform(va))))
print('configuration:', CFG, '· inputs:', len(P.names))
print(f'validation AUC · this model {roc_auc_score(va.severity, p_va):.3f} · 30 seeds {np.mean(seeds_auc):.3f} ± '
      f'{np.std(seeds_auc):.3f} · logistic regression {roc_auc_score(va.severity, p_lr_va):.3f}')

# %% [markdown]
# ## 13. The business threshold → a traffic light with a guarantee
# Instead of one cut-off, **split-conformal prediction** on the validation set gives two thresholds with a statistical
# promise (Mondrian / class-conditional version):
# * 🟢 **green — "clearly benign, follow-up"**: on average **≥ 98 % of cancers stay out of green** (α = 2 %);
# * 🔴 **red — "biopsy recommended"**: on average **≥ 95 % of benign masses stay out of red** (α = 5 %);
# * 🟠 **orange — « Je ne suis pas sûre, je demande au médecin »** in between.
#
# The guarantee is an average over many future patients, and it assumes they resemble the validation patients.

# %%
t_low, t_high = pm.conformal_thresholds(va.severity.values, p_va, alpha_cancer=0.02, alpha_benign=0.05)
print(f'thresholds learned on validation: green below {t_low:.3f} · red above {t_high:.3f}')
yt = te.severity.values
z = pm.zones(p_te, t_low, t_high)
pd.crosstab(pd.Series(z, name='zone').map({0: '🟢 green', 1: '🟠 orange', 2: '🔴 red'}),
            pd.Series(yt, name='truth').map({0: 'benign', 1: 'malignant'}), margins=True, margins_name='total')

# %% [markdown]
# ## 14. Final scores on the test set (touched once) — with 95 % bootstrap confidence intervals
# Decision rule for the scores below: **"biopsy unless green"** (orange goes to the doctor, who in the worst case biopsies).

# %%
S = pm.scores(yt, p_te, t_low)
t_low_lr = pm.conformal_thresholds(va.severity.values, p_lr_va)[0]
S_lr = pm.scores(yt, p_lr_te, t_low_lr)
rows = []
for k in ['AUC', 'sensitivity', 'specificity', 'NPV', 'PPV', 'accuracy', 'balanced accuracy', 'F1', 'Brier',
          'biopsies avoided / 100 benign', 'cancers missed / 1000 women', 'biopsies per cancer found']:
    lo, hi = pm.bootstrap(lambda y_, p_, k=k: pm.scores(y_, p_, t_low)[k], yt, p_te)
    rows.append({'score': k, 'Pinky Promise': S[k], '95 % CI': f'{lo:.3f} – {hi:.3f}', 'logistic regression': S_lr[k]})
final = pd.DataFrame(rows).set_index('score')
final.round(3)

# %% [markdown]
# ### The safety ↔ comfort dial
# α = the share of cancers the doctor accepts to see in green **on average**. Each α gives a different green threshold
# (learned on validation); the test set shows what it would have meant. This becomes the doctor's dial in the app.

# %%
dial = []
for a_ in [0.02, 0.05, 0.10, 0.15]:
    t_ = pm.conformal_thresholds(va.severity.values, p_va, alpha_cancer=a_)[0]
    c = pm.confusion(yt, p_te >= t_)
    dial.append({'α (accepted share of cancers in green)': f'{100 * a_:.0f} %', 'green threshold': round(t_, 3),
                 'cancers missed (test)': f"{c['fn']} / {c['tp'] + c['fn']}",
                 'biopsies avoided / 100 benign (test)': round(100 * c['tn'] / (c['tn'] + c['fp']), 1)})
pd.DataFrame(dial).set_index('α (accepted share of cancers in green)')

# %% [markdown]
# ### 14a. Against the radiologists (same test patients)
# Radiologists' rule: **biopsy if BI-RADS ≥ 4**. We also try the realistic team-work mode
# **"radiologist + Pinky Promise"**: BI-RADS 2–3 → follow-up, BI-RADS 5 → biopsy, and **Pinky Promise only re-sorts
# BI-RADS 4** (and cases without a valid BI-RADS).

# %%
tb = te.birads.values
has = ~np.isnan(tb)
rad = np.nan_to_num(tb) >= 4
pinky = p_te >= t_low
team = np.where(~has, pinky, np.where(tb >= 5, True, np.where(tb <= 3, False, pinky)))


def policy_row(name, decide, mask):
    c = pm.confusion(yt[mask], decide[mask])
    return {'policy': name, 'masses': int(mask.sum()), 'cancers caught': f"{c['tp']}/{c['tp'] + c['fn']}",
            'sensitivity %': 100 * c['tp'] / (c['tp'] + c['fn']), 'benign spared': f"{c['tn']}/{c['tn'] + c['fp']}",
            'biopsies avoided / 100 benign': 100 * c['tn'] / (c['tn'] + c['fp'])}


policies = pd.DataFrame([policy_row('radiologists (BI-RADS ≥ 4)', rad, has), policy_row('Pinky Promise alone', pinky, has),
                         policy_row('radiologist + Pinky Promise', team, has)]).set_index('policy')
b_, c_, p_mc = pm.mcnemar(yt[has], rad[has], pinky[has])
print(f"McNemar (radiologists vs Pinky Promise): {b_} vs {c_} discordant errors · p = {p_mc:.4f}")
print(f"agreement with the radiologists' decisions (Cohen's kappa): {cohen_kappa_score(rad[has], pinky[has]):.2f}")
policies.round(1)

# %% [markdown]
# ### 14b. The grey zone: BI-RADS 4 only

# %%
g4 = tb == 4
c4 = pm.confusion(yt[g4], pinky[g4])
print(f"test masses rated BI-RADS 4: {g4.sum()} ({int(yt[g4].sum())} cancers, {int((1 - yt[g4]).sum())} benign) — "
      f"the radiologists' rule biopsies all of them")
print(f"Pinky Promise inside BI-RADS 4: spares {c4['tn']} of {c4['tn'] + c4['fp']} benign masses "
      f"({100 * c4['tn'] / (c4['tn'] + c4['fp']):.0f} %), misses {c4['fn']} of {c4['tp'] + c4['fn']} cancers")
print(f"AUC inside BI-RADS 4 (where BI-RADS itself cannot rank at all): {roc_auc_score(yt[g4], p_te[g4]):.3f}")

# %% [markdown]
# ### 14c. Toyota quality for the human body 🏭
# The body is a factory, a missed cancer is a **critical defect**, an unnecessary biopsy is **waste** — counted per
# million women with a suspicious mass, the way a Toyota plant counts per million parts. (Small test set: these are
# illustrations of scale, not precise rates.)

# %%
toy = []
for name, decide in [('radiologists (BI-RADS ≥ 4)', rad), ('Pinky Promise alone', pinky), ('radiologist + Pinky Promise', team)]:
    c = pm.confusion(yt[has], decide[has]); n = int(has.sum())
    dpmo, sig, dpmo_up, sig_low = pm.toyota(c['fn'], n)
    toy.append({'policy': name, 'missed cancers per million women (observed)': round(dpmo),
                '95 % upper bound': round(dpmo_up), 'sigma level (at least)': round(sig_low, 2),
                'unnecessary biopsies per million women': round(1e6 * c['fp'] / n)})
pd.DataFrame(toy).set_index('policy')

# %% [markdown]
# ### 14d. "Per 100 women" — the picture for the patient brochure

# %%
counts = {(zz, yy): int(((z == zz) & (yt == yy)).sum()) for zz in range(3) for yy in range(2)}
raw100 = {k: 100 * v / len(yt) for k, v in counts.items()}
n100 = {k: int(np.floor(v)) for k, v in raw100.items()}
for k in sorted(raw100, key=lambda k: raw100[k] - n100[k], reverse=True)[:100 - sum(n100.values())]:
    n100[k] += 1                                   # largest-remainder rounding → exactly 100 women
cells = [k for k in [(0, 0), (0, 1), (1, 0), (1, 1), (2, 0), (2, 1)] for _ in range(n100[k])]
fig, ax = plt.subplots(figsize=(10.5, 3.6))
for i, (zz, yy) in enumerate(cells):
    x, y_ = i % 20, 4 - i // 20
    ax.add_patch(plt.Circle((x, y_), 0.42, color=[GREEN, ORANGE, RED][zz]))
    if yy:
        ax.add_patch(plt.Circle((x, y_), 0.17, color='white'))
ax.set_xlim(-0.7, 19.7); ax.set_ylim(-0.7, 4.7); ax.set_aspect('equal'); ax.axis('off')
ax.set_title('Out of 100 women with a suspicious mass (test set)', loc='left')
from matplotlib.lines import Line2D
legend = [Line2D([], [], marker='o', ls='none', ms=11, color=c_, label=l_) for c_, l_ in
          [(GREEN, f'green · follow-up ({n100[(0, 0)] + n100[(0, 1)]})'),
           (ORANGE, f'orange · the doctor decides ({n100[(1, 0)] + n100[(1, 1)]})'),
           (RED, f'red · biopsy recommended ({n100[(2, 0)] + n100[(2, 1)]})')]]
legend.append(Line2D([], [], marker='o', ls='none', ms=11, color=SUB, markerfacecolor='white', markeredgewidth=3.5,
                     label='white centre = a real cancer'))
ax.legend(handles=legend, loc='upper center', bbox_to_anchor=(0.5, -0.02), ncol=4, frameon=False, fontsize=9.5)
plt.savefig(FIG / 'model_3_per_100_women.png', dpi=150, bbox_inches='tight'); plt.show()
print(f"green · follow-up: {n100[(0, 0)] + n100[(0, 1)]} women ({n100[(0, 1)]} cancer) · "
      f"orange · the doctor decides: {n100[(1, 0)] + n100[(1, 1)]} ({n100[(1, 1)]} cancers) · "
      f"red · biopsy: {n100[(2, 0)] + n100[(2, 1)]} ({n100[(2, 1)]} cancers)   — white dot = a real cancer")

# %% [markdown]
# ### 14e. Is it honest about its probabilities, and is it worth using? (calibration + decision curve)

# %%
fig, ax = plt.subplots(1, 2, figsize=(12, 4))
for p_, col, lab_ in [(p_te, MALIGNANT, 'Pinky Promise'), (p_lr_te, BENIGN, 'logistic regression')]:
    fr, mp = calibration_curve(yt, p_, n_bins=6, strategy='quantile')
    ax[0].plot(mp, fr, marker='o', color=col, lw=2, ms=6, label=f'{lab_} (Brier {pm.scores(yt, p_, 0.5)["Brier"]:.3f})')
ax[0].plot([0, 1], [0, 1], color=SUB, lw=1, ls='--', label='perfectly honest')
ax[0].set_xlabel('predicted probability of cancer'); ax[0].set_ylabel('observed share of cancers')
ax[0].legend(frameon=False, fontsize=9); ax[0].set_title('Calibration (test)')
pts = np.linspace(0.01, 0.6, 60)
for decide_fn, col, lab_, ls in [(lambda pt: p_te >= pt, MALIGNANT, 'Pinky Promise', '-'),
                                 (lambda pt: p_lr_te >= pt, BENIGN, 'logistic regression', '-'),
                                 (lambda pt: np.ones_like(yt, bool), SUB, 'biopsy everyone', '--'),
                                 (lambda pt: rad, INK, 'radiologists (BI-RADS ≥ 4)', ':')]:
    ax[1].plot(pts, [pm.net_benefit(yt, decide_fn(pt), pt) for pt in pts], color=col, lw=2, ls=ls, label=lab_)
ax[1].axhline(0, color=SUB, lw=1); ax[1].set_ylim(-0.05, 0.5)
ax[1].set_xlabel('risk at which a woman would accept a biopsy'); ax[1].set_ylabel('net benefit')
ax[1].legend(frameon=False, fontsize=9); ax[1].set_title('Decision curve (test): higher = more useful')
plt.tight_layout(); plt.savefig(FIG / 'model_4_calibration_decision_curve.png', dpi=150); plt.show()

# %% [markdown]
# ## 15. Fair comparison: 8 approaches × 10 repeats × 5 folds on all 961 masses
# Every fold re-learns the preprocessing on its own training part; same folds for everyone. Radiologists = BI-RADS used
# as a score (masses with a valid BI-RADS). Differences are tested with the **Nadeau–Bengio corrected t-test** (the
# plain t-test is over-confident because CV training sets overlap).

# %%
def compare():
    rows = []
    models = {'Dummy (always the majority)': lambda: DummyClassifier(strategy='prior'),
              'logistic regression': lambda: LogisticRegression(max_iter=3000),
              'SVM (RBF)': lambda: SVC(probability=True, random_state=0),
              'KNN (k=15)': lambda: KNeighborsClassifier(15),
              'random forest': lambda: RandomForestClassifier(300, min_samples_leaf=3, random_state=0),
              'gradient boosting': lambda: GradientBoostingClassifier(random_state=0)}
    for f, (a, b) in enumerate(RepeatedStratifiedKFold(n_splits=5, n_repeats=10, random_state=0).split(data, data.severity)):
        dtr, dte = data.iloc[a], data.iloc[b]
        Pf = Prep(**PREP).fit(dtr); Xa, Xb = Pf.transform(dtr), Pf.transform(dte)
        for name, mk in models.items():
            pr = mk().fit(Xa, dtr.severity).predict_proba(Xb)[:, 1]
            rows.append({'fold': f, 'model': name, 'auc': roc_auc_score(dte.severity, pr), 'acc': ((pr >= 0.5) == dte.severity).mean()})
        m_f, P_f = fit_ann(dtr, CFG, seed=f)
        pr = predict(m_f, P_f.transform(dte))
        rows.append({'fold': f, 'model': 'Pinky Promise (network)', 'auc': roc_auc_score(dte.severity, pr),
                     'acc': ((pr >= 0.5) == dte.severity).mean()})
        ok = dte.birads.notna()
        rows.append({'fold': f, 'model': 'radiologists (BI-RADS)', 'auc': roc_auc_score(dte.severity[ok], dte.birads[ok]),
                     'acc': ((dte.birads[ok] >= 4) == dte.severity[ok]).mean()})
    return pd.DataFrame(rows)


cv = cached('compare_10x5', compare)
summ = cv.groupby('model')[['auc', 'acc']].agg(['mean', 'std'])
ref = cv[cv.model == 'Pinky Promise (network)'].sort_values('fold').auc.values
n_tr, n_te = int(len(data) * 0.8), len(data) - int(len(data) * 0.8)
summ[('vs network', 'p (AUC)')] = [pm.corrected_ttest(ref, cv[cv.model == m].sort_values('fold').auc.values, n_tr, n_te)[1]
                                    if m != 'Pinky Promise (network)' else np.nan for m in summ.index]
summ = summ.sort_values(('auc', 'mean'), ascending=False)
summ.round(4)

# %%
fig, ax = plt.subplots(figsize=(9.5, 4))
order = summ.index[::-1]
for i, m in enumerate(order):
    a = cv[cv.model == m].auc
    col = MALIGNANT if m.startswith('Pinky') else (INK if m.startswith('radiolog') else BENIGN)
    ax.errorbar(a.mean(), i, xerr=a.std(), fmt='o', color=col, ms=8, capsize=4, lw=2)
    ax.text(a.mean(), i + 0.28, f'{a.mean():.3f}', ha='center', color=INK, fontsize=9)
ax.set_yticks(range(len(order)), order); ax.set_xlabel('AUC (mean ± std over 50 folds)')
ax.set_title('Who sorts the masses best? (10 × 5-fold cross-validation)'); ax.grid(axis='y', visible=False)
plt.tight_layout(); plt.savefig(FIG / 'model_5_comparison.png', dpi=150); plt.show()

# %%
fig, ax = plt.subplots(figsize=(6.2, 5.2))
for p_, col, lab_ in [(p_te, MALIGNANT, 'Pinky Promise'), (p_lr_te, BENIGN, 'logistic regression')]:
    fpr, tpr, _ = roc_curve(yt, p_)
    ax.plot(fpr, tpr, color=col, lw=2, label=f'{lab_} (AUC {roc_auc_score(yt, p_):.3f})')
for thr in [3, 4, 5]:
    c = pm.confusion(yt[has], tb[has] >= thr)
    x_, y_ = c['fp'] / (c['fp'] + c['tn']), c['tp'] / (c['tp'] + c['fn'])
    ax.plot(x_, y_, marker='s', ms=9, color=INK, ls='none', label='radiologists' if thr == 3 else None)
    ax.annotate(f'BI-RADS ≥ {thr}', (x_, y_), xytext={3: (-40, 12), 4: (-82, -16), 5: (10, -14)}[thr],
                textcoords='offset points', color=INK, fontsize=9)
c = pm.confusion(yt, pinky)
ax.plot(c['fp'] / (c['fp'] + c['tn']), c['tp'] / (c['tp'] + c['fn']), marker='*', ms=18, color=MALIGNANT, ls='none',
        label='Pinky Promise "biopsy unless green"')
ax.plot([0, 1], [0, 1], color=GRID, lw=1)
ax.set_xlabel('benign masses sent to biopsy (1 − specificity)'); ax.set_ylabel('cancers caught (sensitivity)')
ax.legend(frameon=False, fontsize=9, loc='lower right'); ax.set_title('ROC on the test set')
plt.tight_layout(); plt.savefig(FIG / 'model_6_roc_vs_radiologists.png', dpi=150); plt.show()

# %% [markdown]
# ## 16. What we learned (stage 4, part 1)
# 1. **Describing the mass:** shape, margin and age carry the signal; density adds nothing and was dropped (one-SE rule)
#    → the doctor answers **3 questions**, the network has 10 inputs.
# 2. **Real Taguchi works:** with **9 runs instead of 81**, the L9 choice lands at **rank 7/81**, within **0.0003 AUC**
#    of the brute-force best, and better than 20 random configurations. L2 regularisation explains half of the S/N
#    variation. Honest twist: all 81 settings lie within 0.006 AUC — on 4 inputs, tuning matters little.
# 3. **Network vs logistic regression: a tie** (CV AUC 0.869 vs 0.868, p = 0.90). The imposed network is as good as the
#    simplest model — and **significantly better** than gradient boosting, random forest, KNN, SVM and the radiologists'
#    BI-RADS ranking (0.819, p = 0.001).
# 4. **Safety first:** with the conformal green threshold, **0 of 67 test cancers** landed in green, while **18 of every
#    100 benign masses** (95 % CI 10–27) were spared a biopsy — the radiologists' rule spared **4** and missed 1 cancer
#    (McNemar p = 0.004).
# 5. **Inside the BI-RADS 4 grey zone** (83 test masses), Pinky Promise ranks cancers well (AUC 0.83) and spared 13 of
#    64 benign masses with no cancer missed.
# 6. **The safety ↔ comfort dial is steep:** accepting 5 % of cancers in green spares 41 % of benign biopsies, 10 % spares
#    60 %. That choice belongs to the doctor and the patient — the app will show it, never hide it.
# 7. **Honest limits:** the orange zone is large (70 of 100 women) because 4 coarse descriptors cannot separate more
#    safely; the test set is small (145 masses), so every rate has wide intervals; Toyota "per million" figures are
#    illustrations with upper bounds, not precise rates.

# %% [markdown]
# # Stage 4, part 2 — fairness, the app version, robustness, explanations, export
# ## 17. ⚖️ Fairness audit: does the safety promise hold for younger **and** older women?
# The conformal green threshold of §13 promises "≥ 98 % of cancers stay out of green" **for all women together** — not
# for each group. We audit it by age group (**under 50** / **50 and over**; a missing age counts as 50+, like the app's
# median of 57), on the development data only (train + validation, never test): 5 repeats × 5 outer folds, every
# threshold learned without the women it is applied to. Three policies:
# * **A — one threshold for all**, split-conformal on a 20 % calibration slice (= the v1 traffic light of §13);
# * **B — one threshold per age group**, split-conformal: the promise is made *inside* each group, but the young-cancer
#   calibration slice is tiny (a 98 % promise needs at least 49 calibration cancers, otherwise: no green at all);
# * **D — one threshold per age group, cross-conformal**: the model is trained on all of the fold's training part and the
#   thresholds come from its **out-of-fold** predictions — every training woman helps calibrate.

# %%
from scipy import stats
from pinky_data import NAMES
dev = pd.concat([tr, va])
group_of = lambda d: np.where(d.age < 50, 0, 1)
GROUPS = ['under 50', '50 and over']
print('calibration cancers needed for a 98 % promise:', pm.min_calibration_size(0.02))


def oof_predictions(d, seed):
    """Out-of-fold predictions on d (5 folds): each woman is scored by a model that never saw her."""
    out = np.zeros(len(d))
    for f, (a, b) in enumerate(StratifiedKFold(5, shuffle=True, random_state=seed).split(d, d.severity)):
        m_f, P_f = fit_ann(d.iloc[a], CFG, seed=seed * 10 + f)
        out[b] = predict(m_f, P_f.transform(d.iloc[b]))
    return out


def fair_thresholds(d, p_oof, alpha=0.02):
    g = group_of(d)
    return [pm.conformal_thresholds(d.severity.values[g == k], p_oof[g == k], alpha_cancer=alpha)[0] for k in (0, 1)]


def audit():
    rows = []
    for rep in range(5):
        for f, (a, b) in enumerate(StratifiedKFold(5, shuffle=True, random_state=300 + rep).split(dev, dev.severity)):
            otr, ote = dev.iloc[a], dev.iloc[b]
            s = rep * 100 + f
            fit_set, cal = train_test_split(otr, test_size=0.2, stratify=otr.severity, random_state=s)
            m_s, P_s = fit_ann(fit_set, CFG, seed=s)
            pc, pt_split = predict(m_s, P_s.transform(cal)), predict(m_s, P_s.transform(ote))
            gc = group_of(cal)
            tA = pm.conformal_thresholds(cal.severity.values, pc)[0]
            tB = [pm.conformal_thresholds(cal.severity.values[gc == k], pc[gc == k])[0] for k in (0, 1)]
            m_d, P_d = fit_ann(otr, CFG, seed=s)
            tD = fair_thresholds(otr, oof_predictions(otr, s))
            pt_full = predict(m_d, P_d.transform(ote))
            gt = group_of(ote)
            for k in (0, 1):
                yy = ote.severity.values[gt == k]
                for pol, pp, t in [('A · one threshold for all', pt_split, tA), ('B · per age group (split)', pt_split, tB[k]),
                                   ('D · per age group (cross-conformal)', pt_full, tD[k])]:
                    rows.append({'group': GROUPS[k], 'policy': pol, 'rep': rep, **pm.confusion(yy, pp[gt == k] >= t)})
    return pd.DataFrame(rows)


fa = cached('fairness_audit', audit)
pooled = fa.groupby(['policy', 'group'], sort=False)[['tp', 'fn', 'tn', 'fp']].sum()
fair = pd.DataFrame({'cancers kept out of green %': 100 * pooled.tp / (pooled.tp + pooled.fn),
                     'cancers in green / 100 cancers': 100 * pooled.fn / (pooled.tp + pooled.fn),
                     'benign biopsies avoided %': 100 * pooled.tn / (pooled.tn + pooled.fp)})
fair.round(1)

# %%
POL = list(fair.index.get_level_values(0).unique())
fig, ax = plt.subplots(1, 2, figsize=(13, 3.8))
for a, (col, title) in zip(ax, [('cancers kept out of green %', 'cancers kept out of green (%)'),
                                ('benign biopsies avoided %', 'benign biopsies avoided (%)')]):
    for k_, p_ in enumerate(POL):
        vals = [fair.loc[(p_, g_), col] for g_ in GROUPS]
        xs = np.arange(2) + (k_ - 1) * 0.27
        a.bar(xs, vals, width=0.25, color=[SUB, BENIGN, MALIGNANT][k_], edgecolor=PAPER, linewidth=2, label=p_)
        for x_, v in zip(xs, vals):
            a.text(x_, v + 1.2, f'{v:.0f}' if v < 99.95 else '100', ha='center', color=INK, fontsize=9, fontweight='bold')
    a.set_xticks(range(2), GROUPS); a.set_title(title); a.grid(axis='x', visible=False); a.set_ylim(0, 115)
ax[0].axhline(98, color=GREEN, lw=1.5, ls='--'); ax[0].text(0.5, 107, '- - the promise: 98 %', color=GREEN, ha='center', fontsize=9)
ax[1].legend(frameon=False, loc='upper right', fontsize=9)
plt.suptitle('Fairness audit by age group (development data, 5 × 5 nested folds)', x=0.01, ha='left', fontweight='bold', color=INK)
plt.tight_layout(); plt.savefig(FIG / 'fair_1_age_groups.png', dpi=150); plt.show()

# %% [markdown]
# **Verdict.** Policy **A** (our v1 traffic light) keeps its promise *on average* only because older women almost never
# reach green: for **younger women, about 1 cancer in 10 slips into green** — exactly the women who receive almost all of
# the comfort. Policy **B** is safe but gives younger women nothing (too few calibration cancers → no green). Policy
# **D** keeps the promise **in both groups** and shares the benefit. **Pinky Promise v2 uses policy D.**
#
# ## 18. Pinky Promise v2 — the model exactly as the app will run it
# The app receives the doctor's 3 answers (each may be "I don't know"). `pinky_infer.PinkyModel` re-implements the
# network from its exported numbers, case by case, exactly like the Dart code:
# * an unknown **shape or margin** = the average prediction over its categories, weighted by their frequency in train;
# * an unknown **age** = the train median (as during training) — and the **strictest** green threshold
#   (a first version used the 50+ one: the dusty-microscope test below caught 5 cancers slipping into green);
# * **green thresholds per age group** from cross-conformal out-of-fold predictions on train (policy D);
#   red threshold and safety dial learned the same way. Validation and test are now both untouched checks.

# %%
import subprocess, shutil, sys, json, math
from pinky_infer import PinkyModel, SHAPES, MARGINS, FEATURES

W1, b1, W2, b2 = model
complete = tr.dropna(subset=['age', 'shape', 'margin'])
p_oof_tr = oof_predictions(tr, 0)
J = dict(features=FEATURES, config=CFG, age_median=P.age_median, age_mean=P.age_mean, age_std=P.age_std,
         shape_freq=[float((tr['shape'] == s).sum() / tr['shape'].notna().sum()) for s in SHAPES],
         margin_freq=[float((tr.margin == m).sum() / tr.margin.notna().sum()) for m in MARGINS],
         W1=W1.tolist(), b1=b1.tolist(), W2=W2.tolist(), b2=float(b2),
         background=complete.sample(100, random_state=0)[['age', 'shape', 'margin']].astype(int).values.tolist(),
         train=complete[['age', 'shape', 'margin', 'severity']].astype(int).values.tolist(),
         t_low_age=fair_thresholds(tr, p_oof_tr),
         t_high=pm.conformal_thresholds(tr.severity.values, p_oof_tr, alpha_benign=0.05)[1],
         dial=[[a_] + fair_thresholds(tr, p_oof_tr, alpha=a_) for a_ in [0.02, 0.05, 0.10, 0.15]])
pk = PinkyModel(J)
nan2none = lambda v: None if pd.isna(v) else int(v)
cases_of = lambda d: [(nan2none(a), nan2none(s), nan2none(m)) for a, s, m in d[['age', 'shape', 'margin']].values]
base_cases = cases_of(te)

ok = te.dropna(subset=['age', 'shape', 'margin'])
diff = np.abs(np.array([pk.predict(*c) for c in cases_of(ok)]) - predict(model, P.transform(ok))).max()
print(f'complete test masses: app version vs training version, largest difference = {diff:.1e}')
print(f"green thresholds: under 50 < {J['t_low_age'][0]:.3f} · 50+ < {J['t_low_age'][1]:.3f} · red > {J['t_high']:.3f}")


def v2_report(d, name):
    cs = cases_of(d)
    pp = np.array([pk.predict(*c) for c in cs])
    zz = np.array([pk.zone(p, c[0]) for p, c in zip(pp, cs)])
    yy = d.severity.values
    g = group_of(d)
    rows = []
    for lab, mask in [('all women', np.ones(len(d), bool)), (GROUPS[0], g == 0), (GROUPS[1], g == 1)]:
        y_, z_ = yy[mask], zz[mask]
        rows.append({'set': name, 'women': lab, 'masses': int(mask.sum()), 'cancers': int(y_.sum()),
                     'cancers in green': int(((z_ == 0) & (y_ == 1)).sum()),
                     'benign spared': f"{int(((z_ == 0) & (y_ == 0)).sum())}/{int((y_ == 0).sum())}",
                     'benign spared %': 100 * ((z_ == 0) & (y_ == 0)).sum() / max((y_ == 0).sum(), 1),
                     'green / orange / red': '/'.join(str(int((z_ == k).sum())) for k in range(3))})
    return pp, zz, rows


pa_va, za_va, r_va = v2_report(va, 'validation')
pa_te, za, r_te = v2_report(te, 'test')
Sa = pm.scores(yt, pa_te, 0.5)
pd.DataFrame(r_va + r_te).set_index(['set', 'women']).round(1)

# %% [markdown]
# ## 19. 🔬 The "dusty microscope" test — what if the inputs are imperfect?
# Real life is messy: ages are mistyped, a radiologist reads "oval" where another reads "lobular", a margin cannot be
# assessed. We damage the **test** inputs on purpose (30 random draws per scenario) and watch the safety promise.

# %%
rng_d = np.random.default_rng(11)


def misread(v, levels, q):
    """With probability q, read the neighbouring category instead (one step up or down)."""
    if v is None or rng_d.random() >= q:
        return v
    i = levels.index(v) + rng_d.choice([-1, 1])
    return levels[min(max(i, 0), len(levels) - 1)]


scen = {
    'clean': lambda c: c,
    'age ± 5 years': lambda c: (None if c[0] is None else c[0] + round(rng_d.normal(0, 5)), c[1], c[2]),
    'age ± 10 years': lambda c: (None if c[0] is None else c[0] + round(rng_d.normal(0, 10)), c[1], c[2]),
    'shape misread 20 %': lambda c: (c[0], misread(c[1], SHAPES, 0.2), c[2]),
    'margin misread 20 %': lambda c: (c[0], c[1], misread(c[2], MARGINS, 0.2)),
    'shape + margin misread 20 %': lambda c: (c[0], misread(c[1], SHAPES, 0.2), misread(c[2], MARGINS, 0.2)),
    'age unknown': lambda c: (None, c[1], c[2]),
    'shape unknown': lambda c: (c[0], None, c[2]),
    'margin unknown': lambda c: (c[0], c[1], None),
}
dusty = []
for name, f in scen.items():
    reps = 1 if name in ('clean', 'age unknown', 'shape unknown', 'margin unknown') else 30
    for r_ in range(reps):
        cs = [f(c) for c in base_cases]
        pp = np.array([pk.predict(*c) for c in cs])
        zz = np.array([pk.zone(p, c[0]) for p, c in zip(pp, cs)])
        dusty.append({'scenario': name, 'AUC': roc_auc_score(yt, pp), 'cancers in green': int(((zz == 0) & (yt == 1)).sum()),
                      'benign spared / 100': 100 * ((zz == 0) & (yt == 0)).sum() / (yt == 0).sum()})
dusty = pd.DataFrame(dusty).groupby('scenario', sort=False).agg(['mean', 'max'])
zeros = {}
for name, idx in [('shape unknown', 1), ('margin unknown', 2)]:
    pp = np.array([pk.net(pk.inputs(*[None if i == idx else c[i] for i in range(3)])) for c in base_cases])
    zeros[name] = roc_auc_score(yt, pp)
print('unknown value as "all zeros" instead of averaging over categories → AUC:', {k: round(v, 3) for k, v in zeros.items()})
dusty.round(3)

# %%
fig, ax = plt.subplots(1, 2, figsize=(13, 3.9), gridspec_kw={'width_ratios': [1.25, 1]})
names_ = list(dusty.index)[::-1]
ax[0].barh(names_, [dusty.loc[n, ('AUC', 'mean')] for n in names_], color=BENIGN, height=0.6, edgecolor=PAPER, linewidth=2)
for i, n in enumerate(names_):
    ax[0].text(dusty.loc[n, ('AUC', 'mean')] - 0.004, i, f"{dusty.loc[n, ('AUC', 'mean')]:.3f}", va='center', ha='right', color='white', fontsize=9, fontweight='bold')
ax[0].axvline(dusty.loc['clean', ('AUC', 'mean')], color=SUB, ls='--', lw=1)
ax[0].set_xlim(0.6, 0.93); ax[0].set_title('Ranking quality (AUC) under damage'); ax[0].grid(axis='y', visible=False)
ax[1].barh(names_, [dusty.loc[n, ('cancers in green', 'max')] for n in names_], color=MALIGNANT, height=0.6, edgecolor=PAPER, linewidth=2)
for i, n in enumerate(names_):
    ax[1].text(dusty.loc[n, ('cancers in green', 'max')] + 0.08, i,
               f"worst {int(dusty.loc[n, ('cancers in green', 'max')])} · mean {dusty.loc[n, ('cancers in green', 'mean')]:.1f}",
               va='center', color=INK, fontsize=9)
ax[1].set_yticks([]); ax[1].set_xlim(0, max(4, dusty[('cancers in green', 'max')].max() + 2.5))
ax[1].set_title('Cancers that slip into green (of 67)'); ax[1].grid(axis='y', visible=False)
plt.tight_layout(); plt.savefig(FIG / 'robust_1_dusty_microscope.png', dpi=150); plt.show()

# %% [markdown]
# ## 20. Would more data help? (learning curve)
# The network and the logistic regression are re-trained on growing slices of train (10 random slices each) and read
# on validation. If the curve is flat at the end, **more masses of the same kind would barely help** — richer
# descriptions of each mass would.

# %%
fracs = [0.1, 0.2, 0.35, 0.5, 0.75, 1.0]
lc = []
for fr_ in fracs:
    for s in range(10):
        sub = tr if fr_ == 1.0 else train_test_split(tr, train_size=fr_, stratify=tr.severity, random_state=s)[0]
        m_s, P_s = fit_ann(sub, CFG, seed=s)
        Pl = Prep(**PREP).fit(sub)
        lr_s = LogisticRegression(max_iter=3000).fit(Pl.transform(sub), sub.severity)
        lc.append({'masses': len(sub), 'network': roc_auc_score(va.severity, predict(m_s, P_s.transform(va))),
                   'logistic': roc_auc_score(va.severity, lr_s.predict_proba(Pl.transform(va))[:, 1])})
lc = pd.DataFrame(lc).groupby('masses')[['network', 'logistic']].agg(['mean', 'std'])
fig, ax = plt.subplots(figsize=(9, 3.6))
for col, c_, lab_ in [('network', MALIGNANT, 'Pinky Promise (network)'), ('logistic', BENIGN, 'logistic regression')]:
    ax.errorbar(lc.index, lc[(col, 'mean')], yerr=lc[(col, 'std')], color=c_, marker='o', ms=6, lw=2, capsize=3, label=lab_)
ax.set_xlabel('training masses used'); ax.set_ylabel('validation AUC'); ax.legend(frameon=False, loc='lower right')
ax.set_ylim(0.8, 0.9); ax.set_title('Learning curve: 67 masses already give almost everything')
plt.tight_layout(); plt.savefig(FIG / 'robust_2_learning_curve.png', dpi=150); plt.show()
lc.round(4)

# %% [markdown]
# ## 21. Is the traffic light stable? (10 seeds, the full v2 recipe)
# Same data, 10 different random starts: each seed re-trains the network **and** re-learns its fair thresholds. Does a
# woman get the same colour whatever the seed — and does a cancer ever land in green?

# %%
zs = []
for s in range(10):
    m_s, P_s = fit_ann(tr, CFG, seed=s)
    tl = fair_thresholds(tr, oof_predictions(tr, 1000 + s))
    pp = predict(m_s, P_s.transform(te))
    tl_each = np.where(te.age.isna(), min(tl), np.where(group_of(te) == 0, tl[0], tl[1]))
    zs.append(np.where(pp < tl_each, 0, np.where(pp > J['t_high'], 2, 1)))
zs = np.array(zs)
modal_share = np.array([np.bincount(zs[:, i], minlength=3).max() / len(zs) for i in range(zs.shape[1])])
print(f'women with the same colour in all 10 seeds: {100 * (modal_share == 1).mean():.0f} % · in ≥ 80 %: {100 * (modal_share >= 0.8).mean():.0f} %')
print(f'cancers in green per seed: max {int(((zs == 0) & (yt == 1)).sum(1).max())} · mean {((zs == 0) & (yt == 1)).sum(1).mean():.2f} (of 67)')
print(f'benign spared per 100, per seed: {100 * ((zs == 0) & (yt == 0)).sum(1).mean() / (yt == 0).sum():.1f} ± '
      f'{100 * ((zs == 0) & (yt == 0)).sum(1).std() / (yt == 0).sum():.1f}')

# %% [markdown]
# ## 22. 🔍 Why does Pinky Promise say that? (explainable AI)
# ### 22a. Exact SHAP values
# With only 3 inputs, Shapley values are computed **exactly** (8 coalitions, background = 100 training masses):
# *base value + SHAP(age) + SHAP(shape) + SHAP(margin) = the prediction*, with no approximation.

# %%
shap_te = np.array([pk.shap(*c)[1] for c in base_cases])
base_value = pk.shap(*base_cases[0])[0]
check_sum = max(abs(pk.shap(*c)[0] + sum(pk.shap(*c)[1]) - pk.predict(*c)) for c in base_cases[:20])
print(f'base value (average woman in the background) = {base_value:.3f} · additivity check, max error = {check_sum:.1e}')
print('mean |SHAP| on the test set (points of probability):', pd.Series(np.abs(shap_te).mean(0), index=FEATURES).round(3).to_dict())
cat_rows = []
for fi, fname, levels in [(1, 'shape', SHAPES), (2, 'margin', MARGINS)]:
    for v in levels:
        mask = np.array([c[fi] == v for c in base_cases])
        if mask.any():
            cat_rows.append({'feature': fname, 'value': NAMES[fname][v], 'masses': int(mask.sum()),
                             'mean SHAP (points of probability)': shap_te[mask, fi].mean()})
pd.DataFrame(cat_rows).round(3)

# %% [markdown]
# ### 22b. Do the network and the logistic regression explain things the same way?
# Same exact SHAP, applied to the logistic regression (same inputs, same background).

# %%
class LogitModel(PinkyModel):
    def net(self, x):
        return 1 / (1 + math.exp(-(float(x @ logit.coef_[0]) + float(logit.intercept_[0]))))


pk_lr = LogitModel({**J, 'age_mean': P0.age_mean, 'age_std': P0.age_std, 'age_median': P0.age_median})
shap_lr = np.array([pk_lr.shap(*c)[1] for c in base_cases])
agree = {f: stats.spearmanr(shap_te[:, i], shap_lr[:, i])[0] for i, f in enumerate(FEATURES)}
top_same = (np.abs(shap_te).argmax(1) == np.abs(shap_lr).argmax(1)).mean()
print('rank agreement of SHAP values, network vs logistic regression (Spearman):', {k: round(v, 3) for k, v in agree.items()})
print(f'same "most important reason" for {100 * top_same:.0f} % of test women')

# %% [markdown]
# ### 22c. Three women, three colours — explanation, counterfactual, prototypes
# What the doctor will see in the app for one green, one orange and one red woman of the test set.

# %%
def describe(c):
    a, s, m = c
    return f"{'?' if a is None else a} y · {'?' if s is None else NAMES['shape'][s]} · {'?' if m is None else NAMES['margin'][m]}"


examples = [next(i for i, c in enumerate(base_cases) if za[i] == zw and None not in c) for zw in (0, 1, 2)]
fig, ax = plt.subplots(1, 3, figsize=(14, 3.9), sharey=True)
zone_names = ['green · follow-up', 'orange · the doctor decides', 'red · biopsy recommended']
for a, i in zip(ax, examples):
    c = base_cases[i]
    base_, phi = pk.shap(*c)
    steps = [base_] + list(np.cumsum(phi) + base_)
    for j in range(3):
        a.bar(j, phi[j], bottom=steps[j], color=MALIGNANT if phi[j] > 0 else BENIGN, width=0.6, edgecolor=PAPER, linewidth=2)
        a.text(j, max(steps[j], steps[j + 1]) + 0.02, f'{phi[j]:+.2f}', ha='center', color=INK, fontsize=9.5, fontweight='bold')
    a.axhline(base_, color=SUB, lw=1, ls=':')
    a.axhline(pk.green_threshold(c[0]), color=GREEN, lw=1.5); a.axhline(J['t_high'], color=RED, lw=1.5)
    a.set_xticks(range(3), [f'age {c[0]}', NAMES['shape'][c[1]], NAMES['margin'][c[2]]], fontsize=9)
    a.set_title(f"{zone_names[za[i]]}\np = {pa_te[i]:.2f} · truth: {'malignant' if yt[i] else 'benign'}", fontsize=10.5)
    a.set_ylim(0, 1.05); a.grid(axis='x', visible=False)
ax[0].set_ylabel('probability of cancer')
ax[2].text(2.45, J['t_high'] + 0.015, 'red line', color=RED, fontsize=8, ha='right')
ax[0].text(-0.45, pk.green_threshold(base_cases[examples[0]][0]) - 0.05, 'green line (her age group)', color=GREEN, fontsize=8, ha='left')
plt.suptitle('SHAP: from the average woman (dotted) to this woman, one reason at a time', x=0.01, ha='left', fontweight='bold', color=INK)
plt.tight_layout(); plt.savefig(FIG / 'xai_1_three_women.png', dpi=150); plt.show()

rows = []
for i in examples:
    c = base_cases[i]
    cf = '; '.join(f"{d['feature']} {d['old'] if d['feature'] == 'age' else NAMES[d['feature']].get(d['old'], '?')} → "
                   f"{d['new'] if d['feature'] == 'age' else NAMES[d['feature']][d['new']]} ⇒ {['green', 'orange', 'red'][d['zone']]}"
                   for d in pk.counterfactuals(*c)) or 'no single change moves her to another colour'
    pr = '; '.join(f"{q['age']} y · {NAMES['shape'][q['shape']]} · {NAMES['margin'][q['margin']]} → "
                   f"{'malignant' if q['malignant'] else 'benign'}" for q in pk.prototypes(*c))
    rows.append({'woman': describe(c), 'colour': ['green', 'orange', 'red'][za[i]],
                 'smallest change that would change the colour': cf, '3 most similar real cases': pr})
pd.set_option('display.max_colwidth', 200)
pd.DataFrame(rows)

# %% [markdown]
# ## 23. 📦 Export to the app: JSON → Dart weights → check that Dart = Python
# The JSON holds everything the app needs: weights, preprocessing, fair thresholds, the safety dial, the SHAP background,
# the training masses for prototypes, 12 demo cases for the doctor panel and 20 check cases. `gen_ryma_dart.py` turns
# it into `lib/parts/ryma/ryma_weights.dart`; `check_ryma_dart.dart` recomputes the 20 check cases **in Dart**.

# %%
enc = lambda v: -1 if v is None else int(v)
J['metrics'] = {'auc_test': Sa['AUC'], 'n_test': int(len(yt)), 'n_cancers_test': int(yt.sum()),
                'cancers_in_green_test': int(((za == 0) & (yt == 1)).sum()),
                'spared_per_100_test': 100 * ((za == 0) & (yt == 0)).sum() / (yt == 0).sum(),
                'auc_cv_network': float(summ.loc['Pinky Promise (network)', ('auc', 'mean')]),
                'auc_cv_logistic': float(summ.loc['logistic regression', ('auc', 'mean')]),
                'auc_cv_radiologists': float(summ.loc['radiologists (BI-RADS)', ('auc', 'mean')]),
                'radiologists_spared_per_100_test': float(policies.loc['radiologists (BI-RADS ≥ 4)', 'biopsies avoided / 100 benign'])}
demo_idx = list(np.random.default_rng(3).choice(len(te), 12, replace=False))
J['demo'] = [[enc(base_cases[i][0]), enc(base_cases[i][1]), enc(base_cases[i][2]), enc(nan2none(tb[i])), int(yt[i])] for i in demo_idx]
check_idx = list(range(16)) + [i for i, c in enumerate(base_cases) if None in c][:4]   # include unknown answers
J['check'] = []
for i in check_idx:
    c = base_cases[i]
    p = pk.predict(*c); base_, phi = pk.shap(*c)
    J['check'].append({'case': [enc(v) for v in c], 'p': p, 'zone': pk.zone(p, c[0]), 'base': base_, 'shap': phi,
                       'cf': [[FEATURES.index(d['feature']), float(d['new']), d['zone']] for d in pk.counterfactuals(*c)],
                       'protos': [q['index'] for q in pk.prototypes(*c)]})
json.dump(J, open('ryma_model.json', 'w'))
print(f"ryma_model.json: {Path('ryma_model.json').stat().st_size / 1024:.0f} KB · {len(J['check'])} check cases "
      f"({sum(-1 in c['case'] for c in J['check'])} with an unknown answer)")
print(subprocess.run([sys.executable, 'gen_ryma_dart.py', 'ryma_model.json', '../../lib/parts/ryma/ryma_weights.dart'],
                     capture_output=True, text=True).stdout.strip())

# %%
dart = shutil.which('dart')
if dart:
    out = subprocess.run([dart, 'run', 'check_ryma_dart.dart'], capture_output=True, encoding='utf-8', timeout=600)
    print(out.stdout.strip() or out.stderr.strip())
else:
    print('Dart not found on PATH — run:  dart run ml/ryma/check_ryma_dart.dart')

# %% [markdown]
# ## 24. What we learned (stage 4, part 2)
# 1. **Fairness audit → fix.** The v1 traffic light kept its 98 % promise only *on average*: for women under 50 about
#    **1 cancer in 10** slipped into green, while older women almost never reached green. **Pinky Promise v2** learns one
#    green threshold **per age group** by cross-conformal prediction: the audit keeps ~98 % in both groups (98.1 % / 98.5 %)
#    and shares the benefit (≈ 19–22 % of benign biopsies avoided in each group). Visible price of fairness: a younger
#    woman needs a lower probability than an older one to reach green.
# 2. **v2 on untouched data:** validation and test each show **2 of 67 cancers in green** (all four in women 50+) and
#    **28 of 100 benign biopsies avoided** (27 % under 50, 29 % for 50+). That is 97 % per set — within the promise's
#    chance range (4/134 vs 2 %, p ≈ 0.3), and above the formal worst case of cross-conformal (≥ 1 − 2α = 96 %).
#    Re-trained with 10 seeds, the recipe spares 19 ± 3 per 100: the exported model is on the lucky side.
# 3. **Dusty microscope:** misread shapes or margins cost little (≤ 3 cancers in green in the worst draw); ±10-year age
#    errors are the most dangerous (worst 5) because age decides the threshold. **An unknown answer never adds risk**:
#    an unknown age now takes the strictest threshold (the first version let 5 cancers through — caught by this test).
# 4. **Learning curve:** 67 masses already reach AUC 0.852, all 672 reach 0.856. More masses of the same kind would not
#    help; richer descriptions of each mass (or images) would — an honest answer to "is the dataset big enough?".
# 5. **Explanations:** exact SHAP (additivity error 7·10⁻¹⁶); shape weighs most, then margin, then age; directions match
#    radiology (irregular / spiculated ↑, round / oval / circumscribed ↓); the logistic regression gives the same reasons
#    (Spearman 0.99–1.00). Counterfactuals and prototypes are ready for the doctor panel.
# 6. **Export:** the Dart model reproduces Python on 20 cases (5 with "I don't know"): |Δp| ≤ 6·10⁻¹⁷, |ΔSHAP| ≤ 7·10⁻¹⁶,
#    identical colours, counterfactuals and prototypes.
