# Cells of the notebook Fulla_ryma_paper_trial.ipynb (separated by "# %%").
# Built with:  python build_notebook_ryma.py cells_ryma_trial.py Fulla_ryma_paper_trial.ipynb
# %% [markdown]
# # Fulla · Ryma's part — ⚖️ **The paper on trial** (« Le Tribunal du Jardin »)
#
# **The accused:** Rahman *et al.* (2021), *Artificial neural network with Taguchi method for robust classification
# model to improve classification accuracy of breast cancer*, PeerJ Computer Science 7:e344 (DOI 10.7717/peerj-cs.344).
# **Claim:** a one-hidden-layer network whose 15 neurons were "chosen by the Taguchi method" reaches **98.8 %** test
# accuracy on WDBC (98.7 % in 10-fold CV), beating 20 classifiers and 7 published papers (previous best 98.24 %).
#
# **How we judge:** every charge is checked against the paper's own text and tables (full text from Europe PMC,
# PMC7924699), then re-run in code with the same network imposed by our project (`pinky_nn.py`), on **many** random
# splits instead of one. The verdict is about the *method*, not the people.

# %%
import numpy as np, pandas as pd, matplotlib.pyplot as plt
from pathlib import Path
from sklearn.model_selection import train_test_split, StratifiedKFold
from sklearn.preprocessing import StandardScaler
from sklearn.linear_model import LogisticRegression
from sklearn.metrics import roc_auc_score
from pinky_nn import train, predict

FIG = Path('figures'); FIG.mkdir(exist_ok=True)
INK, SUB, PAPER, GRID = '#34203F', '#78648A', '#FDFAFC', '#EADCE5'
OURS, THEIRS = '#5B7FD6', '#E2457F'          # validated pair (also used for benign / malignant elsewhere)
plt.rcParams.update({'figure.facecolor': PAPER, 'axes.facecolor': PAPER, 'axes.edgecolor': GRID, 'axes.labelcolor': SUB,
                     'xtick.color': SUB, 'ytick.color': SUB, 'text.color': INK, 'axes.spines.top': False,
                     'axes.spines.right': False, 'axes.grid': True, 'grid.color': GRID, 'grid.linewidth': 0.8,
                     'axes.axisbelow': True, 'font.size': 10.5, 'axes.titlesize': 12, 'axes.titleweight': 'bold',
                     'axes.titlelocation': 'left', 'font.family': ['Segoe UI', 'DejaVu Sans']})

wdbc = pd.read_csv('data/wdbc/wdbc.data', header=None)
ids = wdbc[0].values.astype(float)
y = (wdbc[1] == 'M').astype(float).values            # 1 = malignant
X = wdbc.iloc[:, 2:].values                           # the 30 real-valued features
print('patients:', len(y), '· malignant:', int(y.sum()), '· benign:', int((1 - y).sum()), '· features:', X.shape[1])

# the paper's network, trained the way our project imposes (fair settings checked on 30 splits beforehand)
NET = dict(H=15, lr=0.1, patience=800, l2=1e-3)

def split(seed, train_frac=0.70):
    """Stratified train / validation / test split; preprocessing learned on train only."""
    rest = 1 - train_frac
    Xtr, Xtmp, ytr, ytmp, itr, itmp = train_test_split(X, y, ids, test_size=rest, stratify=y, random_state=seed)
    Xva, Xte, yva, yte, iva, ite = train_test_split(Xtmp, ytmp, itmp, test_size=0.5, stratify=ytmp, random_state=seed)
    return (Xtr, ytr, itr), (Xva, yva, iva), (Xte, yte, ite)

def run_ann(seed, train_frac=0.70, H=15, with_id=False):
    (Xtr, ytr, itr), (Xva, yva, iva), (Xte, yte, ite) = split(seed, train_frac)
    if with_id:                                           # the hypothetical 31st input: the patient ID
        Xtr, Xva, Xte = (np.c_[a, i] for a, i in [(Xtr, itr), (Xva, iva), (Xte, ite)])
    sc = StandardScaler().fit(Xtr)
    m, _ = train(sc.transform(Xtr), ytr, seed=seed, Xv=sc.transform(Xva), yv=yva, **{**NET, 'H': H})
    p = predict(m, sc.transform(Xte))
    lr = LogisticRegression(max_iter=5000).fit(sc.transform(Xtr), ytr)
    return yte, p, lr.predict_proba(sc.transform(Xte))[:, 1]

# %% [markdown]
# ## Charge 1 — "Taguchi" was not Taguchi
# The paper's **Table 1** is called a two-level orthogonal array *L21(2^20)*. Here it is, cell by cell
# (row 13 even has an empty cell in the original):

# %%
oa = np.eye(21, 20, dtype=int); oa[20] = oa[18]          # rows 1–20 = identity, row 21 = copy of row 19
balanced = [(oa[:, j] == 1).sum() for j in range(20)]
print('ones per column:', balanced, '→ a real orthogonal array has the same number of each level in every column')
print('duplicated rows:', [(i + 1, j + 1) for i in range(21) for j in range(i + 1, 21) if (oa[i] == oa[j]).all()])

L9 = np.array([[0,0,0,0],[0,1,1,1],[0,2,2,2],[1,0,1,2],[1,1,2,0],[1,2,0,1],[2,0,2,1],[2,1,0,2],[2,2,1,0]])
fig, ax = plt.subplots(1, 2, figsize=(12, 4.6), gridspec_kw={'width_ratios': [2.3, 1]})
ax[0].imshow(oa, cmap=plt.matplotlib.colors.ListedColormap([PAPER, THEIRS]), aspect='auto')
ax[0].add_patch(plt.Rectangle((-0.5, 19.5), 20, 1, fill=False, ec=INK, lw=2))
ax[0].add_patch(plt.Rectangle((-0.5, 17.5), 20, 1, fill=False, ec=INK, lw=2, ls='--'))
ax[0].annotate('row 21 repeats row 19', xy=(17.5, 19.6), xytext=(6, 15.5), color=INK, fontweight='bold',
               arrowprops=dict(arrowstyle='->', color=INK, lw=1.2))
ax[0].set_title("Their 'orthogonal array' (Table 1): one change per row"); ax[0].grid(False)
ax[0].set_xticks(range(0, 20, 2), [f'F{j + 1}' for j in range(0, 20, 2)]); ax[0].set_yticks(range(0, 21, 2), range(1, 22, 2))
ax[1].imshow(L9, cmap=plt.matplotlib.colors.ListedColormap(['#DCE4F7', '#9DB2EA', OURS]), aspect='auto')
for i in range(9):
    for j in range(4):
        ax[1].text(j, i, L9[i, j] + 1, ha='center', va='center', color=INK if L9[i, j] < 2 else 'white', fontweight='bold')
ax[1].set_title('A real one: L9(3^4), balanced'); ax[1].grid(False)
ax[1].set_xticks(range(4), ['A', 'B', 'C', 'D']); ax[1].set_yticks(range(9), range(1, 10))
plt.tight_layout(); plt.savefig(FIG / 'trial_1_fake_orthogonal_array.png', dpi=150); plt.show()

# %% [markdown]
# * An identity matrix changes **one factor at a time** — the very thing Taguchi's arrays were invented to avoid.
#   Columns are not balanced (one "1" and twenty "0"s each), row 21 repeats row 19, and the 20 "factors" do not match
#   the 11 neuron counts actually tried (10 → 20).
# * The **signal-to-noise ratio** — Taguchi's second pillar — is named in the text but **never computed**.
# * The paper itself says the neurons were *"selected randomly and repeatedly until excellent accuracy was obtained for
#   the validation set"* — that is trial and error on the validation set.
# * An independent reviewer already wrote, in PeerJ's public review history, that the work *"does not demonstrate the
#   power of Taguchi in the design of ANN"*.
#
# ## Charge 2 — "15 neurons" is not special
# Their Table 2 shows a smooth peak at exactly 15 neurons for every data partition, each from a single run. We train
# every size from 10 to 20 on **40 random splits** each:

# %%
paper_val_70 = dict(zip(range(10, 21), [93.1, 94.3, 94.9, 96.8, 97.5, 98.3, 98.2, 97.6, 97.1, 96.3, 96.3]))
neur = []
for H in range(10, 21):
    accs = [((p >= 0.5) == yt).mean() for yt, p, _ in (run_ann(s, H=H) for s in range(40))]
    neur.append({'neurons': H, 'mean %': 100 * np.mean(accs), 'std %': 100 * np.std(accs)})
neur = pd.DataFrame(neur).set_index('neurons')
fig, ax = plt.subplots(figsize=(9.5, 3.8))
ax.errorbar(neur.index, neur['mean %'], yerr=neur['std %'], color=OURS, lw=2, marker='o', ms=6, capsize=3,
            label='our replication: mean ± std over 40 splits (test)')
ax.plot(list(paper_val_70), list(paper_val_70.values()), color=THEIRS, lw=2, marker='s', ms=6,
        label='paper, Table 2 (70/15/15, validation, one run)')
ax.set_xticks(range(10, 21)); ax.set_xlabel('hidden neurons'); ax.set_ylabel('accuracy (%)'); ax.set_ylim(90, 100)
ax.legend(frameon=False, loc='lower right'); ax.set_title('Every size from 10 to 20 does the same job')
plt.tight_layout(); plt.savefig(FIG / 'trial_2_neurons.png', dpi=150); plt.show()
neur.round(2).T

# %% [markdown]
# ## Charge 3 — 98.8 % is one lucky draw, and the reported numbers do not add up
# ### 3a. Re-running the paper's set-up on 100 random splits

# %%
rows = []
for s in range(100):
    yt, p, plr = run_ann(s)
    rows.append({'ann': ((p >= 0.5) == yt).mean(), 'lr': ((plr >= 0.5) == yt).mean(), 'n_test': len(yt)})
rep = pd.DataFrame(rows)
for c, lab in [('ann', 'network (15 neurons)'), ('lr', 'logistic regression')]:
    a = 100 * rep[c]
    print(f'{lab:22s}: {a.mean():.2f} % ± {a.std():.2f} · min {a.min():.1f} · max {a.max():.1f} · '
          f'splits ≥ 98.8 %: {(a >= 98.8 - 1e-9).mean() * 100:.0f} %')
n_test = int(rep.n_test.iloc[0])
print(f'test set = {n_test} patients → one patient = {100 / n_test:.2f} accuracy points')

fig, ax = plt.subplots(figsize=(9.5, 3.6))
vals, counts = np.unique(np.round(100 * rep.ann, 2), return_counts=True)
ax.bar(vals, counts, width=0.8, color=OURS, edgecolor=PAPER, linewidth=2)
for v, c in zip(vals, counts):
    ax.text(v, c + 0.6, f'{v:.1f}', ha='center', fontsize=8.5, color=SUB)
top = max(counts) * 1.3; ax.set_ylim(0, top * 1.08)
ax.axvline(98.8, color=THEIRS, lw=2, zorder=0.5); ax.text(98.9, top, 'paper: 98.8 %', color=INK, fontweight='bold')
ax.axvline(98.24, color=SUB, lw=1, ls='--', zorder=0.5); ax.text(98.15, top, 'previous best 98.24 %', ha='right', color=SUB, fontsize=9)
ax.set_xlabel(f'test accuracy (%) — only these values exist with {n_test} test patients'); ax.set_ylabel('splits (of 100)')
ax.set_title('Same network, 100 different random splits')
plt.tight_layout(); plt.savefig(FIG / 'trial_3_lucky_split.png', dpi=150); plt.show()

# %% [markdown]
# The same network lands on 98.8 % (85/86) or better in **about one split out of three**, purely by luck of the draw —
# and plain logistic regression does it even more often. A single split proves nothing.
#
# ### 3b. Numbers that a test set of that size cannot produce
# With *n* test patients, accuracy can only be *k / n*. We check every value the paper reports as a test accuracy.

# %%
table3 = [98.7, 98.8, 99.2, 98.5, 98.6, 98.8, 99.2, 98.4, 99.2, 98.8, 98.8, 99.2, 98.6, 98.8, 98.7, 98.9, 99.2, 99.2, 98.8,
          98.9, 98.5, 98.7, 98.8, 98.3, 98.8, 99.0, 99.1, 98.4, 98.9, 98.6]          # 30 runs, "testing accuracy"
table7 = [97.9, 100, 100, 98.2, 98.5, 98.2, 98.5, 98.6, 98.8, 98.2]                # 10 folds, "test accuracy"
possible = lambda v, n: any(round(100 * k / n, 1) == v for k in range(n + 1))
checks = []
for name, vals, sizes in [('Table 3 · 30 runs', table3, [60, 85, 86, 170, 171]), ('Table 7 · 10 folds', table7, [56, 57])]:
    for n in sizes:
        checks.append({'table': name, 'test size n': n, 'values possible': f'{sum(possible(v, n) for v in vals)}/{len(vals)}'})
    smallest = min(n for n in range(1, 3000) if all(possible(v, n) for v in vals))
    checks.append({'table': name, 'test size n': f'≥ {smallest} needed', 'values possible': 'all'})
pd.DataFrame(checks)

# %% [markdown]
# Table 3 would need a test set of **at least 915 patients** — the whole dataset has 569. The 10-fold values would need
# folds of 652+ patients instead of 56–57. Maybe another metric was used, but the paper calls it accuracy and does not
# say. **These results cannot be reproduced as described.**
#
# ## Charge 4 — the comparison with other classifiers is broken

# %%
print(f'"Boosted Tree" and "RUSBoosted Tree" in Table 5: 62.70 %  ·  benign share of WDBC: 357 / 569 = {100 * 357 / 569:.2f} %')
print('→ exactly the score of answering "benign" for everyone (a model that learned nothing).')

# %% [markdown]
# Two of their 20 competitors score exactly the "everyone is benign" rate — they were broken, not beaten. "Fine KNN"
# (79.8 %) and "Fine Gaussian SVM" (80.7 %) also look like un-scaled defaults. And the 7 papers of Table 6 used
# different splits and protocols, so ranking them by one number compares apples and oranges.
#
# ## Charge 5 — the "improvement" is smaller than one patient

# %%
gain = 98.8 - 98.24
print(f'gain over the previous best: {gain:.2f} points = {gain / (100 / n_test):.2f} of a patient on a {n_test}-patient test set')
from statsmodels.stats.proportion import proportion_confint
lo, hi = proportion_confint(85, 86, method='wilson')
print(f'98.8 % ≈ 85/86 correct → 95 % confidence interval {100 * lo:.1f} % – {100 * hi:.1f} % (contains 98.24 % easily)')

# %% [markdown]
# ## Charge 6 — "robust" was never tested, and the data split hides a contradiction
# * Their Table 2 says **more training data made the network worse** (80 % training: 94.7 % vs 70 %: 98.5 %).
#   We test it on 100 splits each:

# %%
r80 = [((p >= 0.5) == yt).mean() for yt, p, _ in (run_ann(s, train_frac=0.80) for s in range(100))]
print(f'70 % training: {100 * rep.ann.mean():.2f} ± {100 * rep.ann.std():.2f}   |   80 % training: '
      f'{100 * np.mean(r80):.2f} ± {100 * np.std(r80):.2f}  → the paper\'s 4-point drop is noise from single runs')
skf = [((p >= 0.5) == yt).mean() for yt, p, _ in (run_ann(s) for s in range(100, 130))]
print(f'network on 30 fresh splits: {100 * np.mean(skf):.2f} ± {100 * np.std(skf):.2f} — the spread is what "robustness" should report')

# %% [markdown]
# * The paper describes its split twice, differently: *70/15/15* and *"399 (70 %) for training and 170 (30 %) for
#   testing … out of 399 samples 279 (70 %) for training and 60 (15 %) each for testing and validation"*.
# * Nothing is varied to test robustness (noise, missing values, other hospitals); "robust" only appears as a word.
#
# ## Charge 7 (hypothesis) — was the patient ID used as an input?
# The paper says *"31 input neurons"* for 30 features, describes the data as *"32 features, namely ID, diagnosis and 30
# real-valued input features"*, and counts *"18,208 data points"* = 569 × 32 — i.e. the ID column counted as data.
# What would an ID input do?

# %%
print(f'AUC of the patient ID ALONE for predicting cancer: {roc_auc_score(y, ids):.3f}  (0.5 = useless)')
with_id = [((p >= 0.5) == yt).mean() for yt, p, _ in (run_ann(s, with_id=True) for s in range(50))]
without = [((p >= 0.5) == yt).mean() for yt, p, _ in (run_ann(s) for s in range(50))]
print(f'network with ID: {100 * np.mean(with_id):.2f} ± {100 * np.std(with_id):.2f} · without: {100 * np.mean(without):.2f} ± {100 * np.std(without):.2f}')

# %% [markdown]
# Here the ID carries almost no signal and adding it changes nothing, so **even if it was used, it does not explain
# 98.8 %**. It remains a reporting error (an identifier is never a medical input), not the source of the score.

# %% [markdown]
# ## Charge 8 — words that mislead
# The paper calls benign tumours **"normal"** (*"357 are normal and 212 are cancerous"*). A benign tumour is not normal
# tissue, and the paper never states which class is "positive" for its sensitivity (99.1 %) and specificity (98.4 %) —
# so those two numbers cannot be interpreted safely.
#
# ## ⚖️ Verdict of the Garden Court
# | Charge | Evidence | Verdict |
# |---|---|---|
# | 1. Taguchi in name only | Table 1 = identity + duplicate row; no S/N; "selected randomly and repeatedly" | **proven** |
# | 2. 15 neurons is special | 10–20 neurons give the same accuracy within noise | **proven** |
# | 3. 98.8 % is reliable | ~1 split in 3 reaches it by luck; reported values impossible for the stated test sizes | **proven** |
# | 4. beats 20 classifiers | two "competitors" = everyone-is-benign (62.7 %) | **proven** |
# | 5. beats the literature | +0.56 points = half a patient, different protocols | **proven** |
# | 6. "robust" | no robustness test; contradictory split; 80 % < 70 % is noise | **proven** |
# | 7. ID used as input | 31 inputs, 32 "features" incl. ID, 18,208 data points | **plausible, but harmless here** (same accuracy with or without) |
# | 8. clear metrics | benign called "normal", positive class never defined | **proven** |
#
# **What Pinky Promise does instead:** a real L9 orthogonal array with S/N over several seeds, a full-grid check of
# Taguchi's answer, repeated cross-validation with confidence intervals and statistical tests, a fair comparison
# including a "Dummy" model and the radiologists, and explicit robustness tests.
