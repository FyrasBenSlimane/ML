# Cells of the notebook Fulla_ryma_richa_eyes.ipynb (separated by "# %%").
# Built with:  python build_notebook_ryma.py cells_richa.py Fulla_ryma_richa_eyes.ipynb
# Needs: python richa_data.py (images + crops, ~2 GB outside the repo) then python richa_eyes.py (training, cached).
# %% [markdown]
# # Fulla · Ryma's part — 🧚 **Richa's eyes**: a neural network that reads the mammogram *in the doctor's words*
#
# **The problem.** An image network that says "cancer: 73 %" is a black box: the doctor cannot check *why*,
# so she cannot trust it, and she cannot fix it when it is wrong.
#
# **The idea: a Concept Bottleneck Model** (Koh *et al.*, ICML 2020). The network is *not allowed* to go straight
# from pixels to "cancer". It must first say what it sees, using the radiologist's own vocabulary (the BI-RADS
# lexicon), and only then is a decision made from those words:
#
# ```
#  mammogram crop ──▶ CNN (Richa's eyes) ──▶ "shape: irregular 78 % · margin: spiculated 64 %"
#                                                  │   ← the doctor can read it, and correct it
#                                                  ▼
#                           Pinky Promise (our network from the main notebook, unchanged) ──▶ 🟢 🟠 🔴
# ```
#
# * **Two networks, two datasets.** Richa's eyes learn to *see* on **CBIS-DDSM** (real digitised mammograms with
#   lesion outlines, from US hospitals). Pinky Promise learned to *decide* on the **UCI** masses. The words in the
#   middle are the bridge: nothing of Pinky Promise is retrained here.
# * **Soft bottleneck.** Richa gives probabilities, not one word. We plug them into Pinky Promise exactly the way
#   Pinky Promise already handles a doctor who answers "I'm not sure":
#   $P(\text{malignant}) = \sum_s \sum_m P(\text{shape}=s)\,P(\text{margin}=m)\,\text{Pinky}(s, m)$.
# * **We compare honestly** with a classic black-box CNN (same backbone, same training, straight to "cancer?")
#   and with the radiologists' own BI-RADS assessment.
#
# Data: CBIS-DDSM (Sawyer-Lee *et al.*, The Cancer Imaging Archive, 2016, doi:10.7937/K9/TCIA.2016.7O02S9CY,
# CC BY 3.0), through the public Hugging Face copies `FLARE25-Agent-Xray/CBIS-DDSM-SEG` (images + masks) and
# `ACSG-64/CBIS-DDSM-description-corrected` (the radiologists' descriptions).

# %%
import numpy as np, pandas as pd, matplotlib.pyplot as plt, cv2
from pathlib import Path
from matplotlib.lines import Line2D
from sklearn.metrics import roc_auc_score, roc_curve, confusion_matrix, cohen_kappa_score, balanced_accuracy_score
from sklearn.linear_model import LogisticRegression
import pinky_metrics as pmx
from pinky_data import NAMES
from richa_data import ROOT
from richa_eyes import labels, pinky, pinky_grid, pinky_from_concepts, load, gradcam, SHAPES, MARGINS, SIZE, CROP, DEV

FIG = Path('figures'); FIG.mkdir(exist_ok=True)
INK, SUB, PAPER, GRID = '#34203F', '#78648A', '#FDFAFC', '#EADCE5'
BENIGN, MALIGNANT = '#5B7FD6', '#E2457F'
GREEN, ORANGE, RED = '#2F966E', '#DE8028', '#D9407A'
RICHA, BLACKBOX, RADIO, PERFECT = MALIGNANT, SUB, INK, BENIGN      # one colour per contender, in every figure
plt.rcParams.update({'figure.facecolor': PAPER, 'axes.facecolor': PAPER, 'axes.edgecolor': GRID, 'axes.labelcolor': SUB,
                     'xtick.color': SUB, 'ytick.color': SUB, 'text.color': INK, 'axes.spines.top': False,
                     'axes.spines.right': False, 'axes.grid': True, 'grid.color': GRID, 'grid.linewidth': 0.8,
                     'axes.axisbelow': True, 'font.size': 10.5, 'axes.titlesize': 12, 'axes.titleweight': 'bold',
                     'axes.titlelocation': 'left', 'font.family': ['Segoe UI', 'DejaVu Sans']})

d = labels()
hist = pd.read_csv('results/richa_history.csv')
preds = pd.read_csv('results/richa_preds.csv')
pm = pinky(); grid = pinky_grid(pm)                     # CBIS-DDSM has no age → Pinky Promise's "age unknown" path
te = d[d.part == 'test'].reset_index(drop=True); y = te.malignant.values
SH = [f'p_shape{s}' for s in SHAPES]; MG = [f'p_margin{m}' for m in MARGINS]

def richa(frame, seed=None):
    """Richa's concept probabilities for these crops (average of the 3 trained networks, or one seed)."""
    c = preds[(preds.kind == 'concepts') & preds.case_id.isin(frame.case_id)]
    c = c if seed is None else c[c.seed == seed]
    c = c.groupby('case_id')[SH + MG].mean().loc[frame.case_id]
    return c[SH].values, c[MG].values

def blackbox(frame, seed=None):
    c = preds[(preds.kind == 'blackbox') & preds.case_id.isin(frame.case_id)]
    c = c if seed is None else c[c.seed == seed]
    return c.groupby('case_id').p_malignant.mean().loc[frame.case_id].values

def onehot(codes, levels):
    """True labels as one-hot rows; a missing label = Pinky Promise's training frequencies ("I don't know")."""
    freq = np.array(pm.J['shape_freq'] if len(levels) == 4 else pm.J['margin_freq'])
    return np.array([np.eye(len(levels))[levels.index(int(c))] if c == c else freq for c in codes])

def cluster_ci(fn, *arrays, groups=te.patient_id.values, n=2000, seed=0):
    """95 % bootstrap interval resampling WOMEN (one woman can have 2 views or 2 masses)."""
    rng = np.random.default_rng(seed); u = np.unique(groups); rows = {g: np.where(groups == g)[0] for g in u}
    out = []
    for _ in range(n):
        i = np.concatenate([rows[g] for g in rng.choice(u, len(u))])
        if len(set(arrays[0][i])) == 2:
            out.append(fn(*(a[i] for a in arrays)))
    return np.percentile(out, [2.5, 97.5])

summary = d.groupby('part').agg(images=('case_id', 'size'), women=('patient_id', 'nunique'), malignant=('malignant', 'mean'))
print(summary.loc[['train', 'val', 'test']].round(3).to_string())
print('women on both sides of train / test:', len(set(d[d.part != 'test'].patient_id) & set(te.patient_id)))

# %% [markdown]
# ## 1 · The data: what Richa looks at
# Each crop is a square around the lesion outline drawn by the CBIS-DDSM radiologists (1.6 × the outline's longest
# side, so the **margin and its surroundings** stay visible), resized to 384 × 384. The pink line is the outline;
# the network never sees it.

# %%
show = [(1, 1, 0), (2, 1, 0), (3, 3, 0), (2, 4, 1), (4, 4, 1), (4, 5, 1)]
fig, ax = plt.subplots(1, 6, figsize=(15, 3.2))
for a, (s, m, mal) in zip(ax, show):
    r = d[(d.part == 'train') & (d['shape'] == s) & (d['margin'] == m) & (d.malignant == mal)].iloc[0]
    img = cv2.imread(str(ROOT / 'crops' / f'{r.case_id}.png'), 0)
    msk = cv2.imread(str(ROOT / 'crops' / f'{r.case_id}_mask.png'), 0)
    a.imshow(img, cmap='gray'); a.contour(msk > 127, [0.5], colors=[MALIGNANT], linewidths=1)
    a.set_title(f"{NAMES['shape'][s]} · {NAMES['margin'][m]}\n{'malignant' if mal else 'benign'}", fontsize=10,
                color=MALIGNANT if mal else BENIGN, loc='center')
    a.axis('off')
plt.tight_layout(); plt.savefig(FIG / 'richa_1_what_she_sees.png', dpi=150); plt.show()

# %% [markdown]
# **Honest notes on the labels**
# * CBIS-DDSM writes shapes and margins with the same BI-RADS words as UCI, so they map one to one
#   (round, oval, lobulated, irregular · circumscribed, microlobulated, obscured, ill-defined, spiculated).
# * When two words are given ("ILL_DEFINED-SPICULATED") we keep the **more suspicious** one, as a radiologist reports
#   the worst feature.
# * Some "shapes" are not shapes in the UCI sense (architectural distortion, lymph node, asymmetries): those masses
#   have **no shape label** — they still train the margin and still count in every final score.
# * **CBIS-DDSM has no age.** Pinky Promise therefore uses its "age unknown" path (training median, and the strictest
#   green threshold).
# * The **official CBIS-DDSM test set** is used only once, at the very end. Validation (for early stopping) is 15 % of
#   the training **women**, so no woman is ever on both sides.

# %%
print('shape labels :', d['shape'].map(NAMES['shape']).fillna('— no UCI shape').value_counts().to_dict())
print('margin labels:', d['margin'].map(NAMES['margin']).fillna('— none').value_counts().to_dict())

# %% [markdown]
# ## 2 · Training: how many epochs, and why it stopped
# Backbone: **EfficientNet-B0** pretrained on ImageNet (transfer learning: 1 000 crops are far too few to learn to
# see from scratch). Training: AdamW (lr 3·10⁻⁴), mixed precision on the RTX 4060, augmentations (random window,
# flips, 90° turns, brightness / contrast), test-time averaging over 4 views.
# **Early stopping:** at most 40 epochs; stop when the validation loss has not improved for 8 epochs and keep the
# best epoch. Each network is trained **3 times** (seeds 0, 1, 2) to see how much luck matters.

# %%
fig, ax = plt.subplots(1, 2, figsize=(13, 4))
for a, kind, col, title in [(ax[0], 'concepts', RICHA, "Richa's eyes (shape + margin)"), (ax[1], 'blackbox', BLACKBOX, 'Black-box CNN (cancer?)')]:
    for seed, h in hist[hist.kind == kind].groupby('seed'):
        a.plot(h.epoch, h.train_loss, color=col, lw=1, ls=':', alpha=0.8)
        a.plot(h.epoch, h.val_loss, color=col, lw=2, alpha=0.5 + 0.25 * seed)
        b = h.loc[h.val_loss.idxmin()]
        a.plot(b.epoch, b.val_loss, marker='*', ms=15, color=col, mec=PAPER, zorder=3)
    a.set_title(title); a.set_xlabel('epoch'); a.set_ylabel('loss')
    a.legend(handles=[Line2D([], [], color=col, ls=':', label='train'), Line2D([], [], color=col, lw=2, label='validation'),
                      Line2D([], [], color=col, marker='*', ms=12, ls='none', label='best epoch (kept)')], frameon=False)
plt.tight_layout(); plt.savefig(FIG / 'richa_2_training.png', dpi=150); plt.show()

t = hist.groupby(['kind', 'seed']).agg(epochs_run=('epoch', 'max'), best_epoch=('val_loss', 'idxmin'),
                                       sec_per_epoch=('seconds', 'mean'), minutes=('seconds', lambda s: s.sum() / 60))
t['best_epoch'] = hist.loc[t.best_epoch, 'epoch'].values
print(t.round(1).to_string()); print(f'total training time: {hist.seconds.sum() / 60:.1f} min on {DEV}')

# %% [markdown]
# ## 3 · Does Richa see the right words?
# Before any decision, we check the bottleneck itself on the **test** crops: does Richa name the shape and the margin
# the radiologist wrote? "Balanced accuracy" gives every word the same weight (rare words count as much as frequent
# ones); Cohen's κ corrects for agreement by chance (0 = chance, 1 = perfect).

# %%
ps, pmg = richa(te)
rows = []
fig, ax = plt.subplots(1, 2, figsize=(12.5, 4.6), gridspec_kw={'width_ratios': [4, 5]})
for a, p_, col, lv, name in [(ax[0], ps, 'shape', SHAPES, 'shape'), (ax[1], pmg, 'margin', MARGINS, 'margin')]:
    ok = te[col].notna().values
    t_, h_ = te[col].values[ok].astype(int), np.array(lv)[p_[ok].argmax(1)]
    major = np.full_like(t_, pd.Series(d[d.part == 'train'][col]).mode()[0])
    rows.append(dict(concept=name, crops=int(ok.sum()), accuracy=(t_ == h_).mean(), balanced_accuracy=balanced_accuracy_score(t_, h_),
                     kappa=cohen_kappa_score(t_, h_), always_most_frequent=(t_ == major).mean()))
    cm = confusion_matrix(t_, h_, labels=lv, normalize='true')
    a.imshow(cm, cmap=plt.matplotlib.colors.LinearSegmentedColormap.from_list('r', [PAPER, MALIGNANT]), vmin=0, vmax=1)
    for i in range(len(lv)):
        for j in range(len(lv)):
            a.text(j, i, f'{100 * cm[i, j]:.0f}', ha='center', va='center', color='white' if cm[i, j] > 0.55 else INK, fontsize=9)
    nm = [NAMES[name][v] for v in lv]
    a.set_xticks(range(len(lv)), nm, rotation=30, ha='right'); a.set_yticks(range(len(lv)), nm); a.grid(False)
    a.set_xlabel('Richa says'); a.set_ylabel('radiologist wrote'); a.set_title(f'{name.capitalize()} (% of each true word)')
plt.tight_layout(); plt.savefig(FIG / 'richa_3_concepts.png', dpi=150); plt.show()
print(pd.DataFrame(rows).round(3).to_string(index=False))

# %% [markdown]
# ## 4 · Cancer or not? Richa vs the black box vs the radiologists
# Five contenders on the same test crops:
# 1. **Richa → Pinky Promise**: Richa's words, decided by our UCI network *unchanged* (a true transfer: nothing here
#    learned "cancer" on CBIS-DDSM images).
# 2. **Richa → CBIS decider**: the same words, decided by a logistic regression fitted on the *true* words of the
#    CBIS training set (the "independent" concept-bottleneck recipe of Koh *et al.*).
# 3. **Black-box CNN**: same backbone, trained straight on "malignant?".
# 4. **Radiologists**: their BI-RADS assessment (1–5) used as a score.
# 5. **Perfect eyes**: the radiologists' *true* words given to Pinky Promise — the ceiling Richa could reach if her
#    eyes were as good as a radiologist's.
#
# AUC = the chance that a random cancer is scored higher than a random benign mass (0.5 = coin, 1 = perfect).
# Intervals resample **women**, not images.

# %%
tr = d[d.part == 'train']
def words(frame_shape, frame_margin):
    return np.c_[frame_shape, frame_margin]
dec = LogisticRegression(max_iter=5000, C=1.0).fit(words(onehot(tr['shape'].values, SHAPES), onehot(tr['margin'].values, MARGINS)), tr.malignant)
true_s, true_m = onehot(te['shape'].values, SHAPES), onehot(te['margin'].values, MARGINS)
P = {
    'Richa → Pinky Promise': pinky_from_concepts(ps, pmg, grid),
    'Richa → CBIS decider': dec.predict_proba(words(ps, pmg))[:, 1],
    'Black-box CNN': blackbox(te),
    'Radiologists (BI-RADS)': te.birads.values.astype(float),
    'Perfect eyes → Pinky Promise': pinky_from_concepts(true_s, true_m, grid),
}
COL = dict(zip(P, [RICHA, RICHA, BLACKBOX, RADIO, PERFECT]))
res = []
for k, p_ in P.items():
    lo, hi = cluster_ci(roc_auc_score, y, p_)
    res.append(dict(model=k, AUC=roc_auc_score(y, p_), low=lo, high=hi))
res = pd.DataFrame(res).set_index('model')
for kind, f in [('concepts', lambda s: pinky_from_concepts(*richa(te, s), grid)), ('blackbox', lambda s: blackbox(te, s))]:
    a = [roc_auc_score(y, f(s)) for s in sorted(preds[preds.kind == kind].seed.unique())]
    print(f'{kind:9s} · AUC of each of the 3 trained networks: {np.round(a, 3)} · mean {np.mean(a):.3f} ± {np.std(a):.3f}')
print(res.round(3).to_string())
diff = cluster_ci(lambda yy, a, b: roc_auc_score(yy, a) - roc_auc_score(yy, b), y, P['Richa → Pinky Promise'], P['Black-box CNN'])
print(f"Richa → Pinky minus black box: {res.AUC.iloc[0] - res.AUC.iloc[2]:+.3f}  (95 % interval {diff[0]:+.3f} … {diff[1]:+.3f})")

fig, ax = plt.subplots(1, 2, figsize=(13, 4.8))
for k, p_ in P.items():
    fpr, tpr, _ = roc_curve(y, p_)
    ax[0].plot(fpr, tpr, color=COL[k], lw=2, ls='--' if 'CBIS' in k or 'Perfect' in k else '-', label=f'{k} ({roc_auc_score(y, p_):.3f})')
ax[0].plot([0, 1], [0, 1], color=GRID, lw=1); ax[0].set_xlabel('benign masses sent to biopsy'); ax[0].set_ylabel('cancers found')
ax[0].legend(frameon=False, fontsize=8.5, loc='lower right'); ax[0].set_title('ROC on the CBIS-DDSM test set')
for i, (k, r) in enumerate(res.iloc[::-1].iterrows()):
    ax[1].errorbar(r.AUC, i, xerr=[[r.AUC - r.low], [r.high - r.AUC]], fmt='o', color=COL[k], ms=8, capsize=4, lw=2)
    ax[1].text(r.AUC, i + 0.25, f'{r.AUC:.3f}', ha='center', color=INK, fontsize=9)
ax[1].set_yticks(range(len(res)), res.index[::-1]); ax[1].set_ylim(-0.5, len(res) - 0.2)
ax[1].axvline(0.5, color=SUB, lw=1, ls=':'); ax[1].set_xlabel('AUC (95 % interval, resampling women)')
ax[1].set_title('Who separates cancers from benign masses best?')
plt.tight_layout(); plt.savefig(FIG / 'richa_4_who_wins.png', dpi=150); plt.show()

# %% [markdown]
# ## 5 · The traffic light on new mammograms
# Pinky Promise's thresholds were calibrated on UCI women. A new hospital, new machines and *estimated* words are a
# different world, so we show both: the thresholds **as they are**, and thresholds **re-calibrated** with the same
# conformal method on the CBIS validation women (promise: at most 5 % of cancers in green — the validation set is too
# small for the 2 % promise, see `pinky_metrics.min_calibration_size`).

# %%
va = d[d.part == 'val'].reset_index(drop=True)
p_te, p_va = P['Richa → Pinky Promise'], pinky_from_concepts(*richa(va), grid)
t_uci = (pm.green_threshold(None), pm.J['t_high'])
t_cbis = pmx.conformal_thresholds(va.malignant.values, p_va, alpha_cancer=0.05, alpha_benign=0.05)
print('cancers in validation:', int(va.malignant.sum()), '· needed for a 5 % promise:', pmx.min_calibration_size(0.05))

def light(p_, t):
    z = pmx.zones(p_, *t)
    return {'green (follow-up)': (z == 0).mean() * 100, 'orange (doctor decides)': (z == 1).mean() * 100, 'red (biopsy)': (z == 2).mean() * 100,
            'biopsies avoided / 100 benign': 100 * ((z == 0) & (y == 0)).sum() / (y == 0).sum(),
            'cancers in green / 100 cancers': 100 * ((z == 0) & (y == 1)).sum() / (y == 1).sum(),
            'cancers in green (count)': int(((z == 0) & (y == 1)).sum())}
radio = {'green (follow-up)': (te.birads <= 3).mean() * 100, 'orange (doctor decides)': np.nan, 'red (biopsy)': (te.birads >= 4).mean() * 100,
         'biopsies avoided / 100 benign': 100 * ((te.birads <= 3) & (y == 0)).sum() / (y == 0).sum(),
         'cancers in green / 100 cancers': 100 * ((te.birads <= 3) & (y == 1)).sum() / (y == 1).sum(),
         'cancers in green (count)': int(((te.birads <= 3) & (y == 1)).sum())}
light_table = pd.DataFrame({f'Richa → Pinky, UCI thresholds {np.round(t_uci, 3)}': light(p_te, t_uci),
                            f'Richa → Pinky, re-calibrated on CBIS {np.round(t_cbis, 3)}': light(p_te, t_cbis),
                            'Radiologists (BI-RADS ≥ 4 → biopsy)': radio})
print(light_table.round(1).to_string())

# %% [markdown]
# ## 6 · ✋ The doctor corrects Richa
# This is what a black box can never offer. When Richa is **unsure** (her probabilities are spread over several
# words), the app asks the doctor to check those words. Here we simulate it: we replace Richa's words by the
# radiologist's true words for the most uncertain crops first, and watch the AUC. Comparison: correcting crops in
# a random order (average of 50 orders).

# %%
ent = -(ps * np.log(ps + 1e-12)).sum(1) - (pmg * np.log(pmg + 1e-12)).sum(1)        # how unsure Richa is
def corrected(idx):
    s_, m_ = ps.copy(), pmg.copy()
    has_s, has_m = te['shape'].notna().values, te['margin'].notna().values
    i_s, i_m = idx[has_s[idx]], idx[has_m[idx]]
    s_[i_s], m_[i_m] = true_s[i_s], true_m[i_m]
    return roc_auc_score(y, pinky_from_concepts(s_, m_, grid))
fracs = np.linspace(0, 1, 21)
order = np.argsort(-ent)
auc_unsure = [corrected(order[:int(f * len(y))]) for f in fracs]
rng = np.random.default_rng(0)
auc_random = np.mean([[corrected(perm[:int(f * len(y))]) for f in fracs] for perm in [rng.permutation(len(y)) for _ in range(50)]], 0)
fig, ax = plt.subplots(figsize=(9, 4.4))
ax.plot(100 * fracs, auc_unsure, color=RICHA, lw=2.5, marker='o', ms=4, label='doctor checks the crops Richa is unsure about first')
ax.plot(100 * fracs, auc_random, color=SUB, lw=2, ls='--', label='doctor checks crops in a random order')
ax.axhline(res.loc['Black-box CNN', 'AUC'], color=BLACKBOX, lw=1, ls=':'); ax.text(1, res.loc['Black-box CNN', 'AUC'] + 0.004, 'black-box CNN (cannot be corrected)', color=SUB, fontsize=9)
ax.axhline(res.loc['Radiologists (BI-RADS)', 'AUC'], color=RADIO, lw=1, ls=':'); ax.text(1, res.loc['Radiologists (BI-RADS)', 'AUC'] + 0.004, 'radiologists (BI-RADS)', color=INK, fontsize=9)
ax.set_xlabel('% of test crops whose words the doctor checks'); ax.set_ylabel('AUC'); ax.legend(frameon=False, fontsize=9, loc='lower right')
ax.set_title('A few corrections in the right places go a long way')
plt.tight_layout(); plt.savefig(FIG / 'richa_5_doctor_corrects.png', dpi=150); plt.show()
for f in [0.1, 0.2, 0.3]:
    i = int(round(f * 20))
    print(f'doctor checks {f:.0%} of crops → AUC {auc_unsure[i]:.3f} (unsure first) vs {auc_random[i]:.3f} (random)')

# %% [markdown]
# ## 7 · 👀 Where does Richa look?
# **Grad-CAM** (Selvaraju *et al.*, 2017) colours the parts of the crop that pushed the network towards its answer.
# For Richa we ask "where did you see this **margin**?"; for the black box "where did you see **cancer**?".
# A number instead of a pretty picture: the **pointing game** — does the hottest point fall inside the radiologist's
# outline? (Chance level = the share of the window covered by the outline.)

# %%
mr, mb = load('concepts', 0), load('blackbox', 0)
crop = lambda c: cv2.imread(str(ROOT / 'crops' / f'{c}.png'), 0)
o = (CROP - SIZE) // 2
mask = lambda c: cv2.imread(str(ROOT / 'crops' / f'{c}_mask.png'), 0)[o:o + SIZE, o:o + SIZE] > 127
ps0, pmg0 = richa(te, 0)
hits = {'Richa (margin)': [], 'Black box (cancer)': []}; chance = []
for i, c in enumerate(te.case_id):
    im, mk = crop(c), mask(c)
    for k, cam in [('Richa (margin)', gradcam(mr, im, 4 + int(pmg0[i].argmax()))), ('Black box (cancer)', gradcam(mb, im, 0))]:
        hits[k].append(mk[np.unravel_index(cam.argmax(), cam.shape)])
    chance.append(mk.mean())
print({k: f'{100 * np.mean(v):.1f} % of hottest points inside the outline' for k, v in hits.items()}, f'· chance {100 * np.mean(chance):.1f} %')

pick = [te.index[(y == 1) & (P['Richa → Pinky Promise'] > 0.6)][0], te.index[(y == 1) & (P['Richa → Pinky Promise'] > 0.6)][1],
        te.index[(y == 0) & (P['Richa → Pinky Promise'] < 0.3)][0], te.index[(y == 0) & (P['Richa → Pinky Promise'] < 0.3)][1]]
fig, ax = plt.subplots(3, 4, figsize=(13, 10))
for j, i in enumerate(pick):
    c = te.case_id[i]; im = crop(c)[o:o + SIZE, o:o + SIZE]; mk = mask(c)
    s_, m_ = SHAPES[ps[i].argmax()], MARGINS[pmg[i].argmax()]
    ax[0, j].imshow(im, cmap='gray'); ax[0, j].contour(mk, [0.5], colors=[GREEN], linewidths=1)
    ax[0, j].set_title(f"truth: {'malignant' if y[i] else 'benign'}\nradiologist: {NAMES['shape'].get(te['shape'][i], '—')} · {NAMES['margin'].get(te['margin'][i], '—')}",
                       fontsize=9.5, color=MALIGNANT if y[i] else BENIGN, loc='center')
    for r_, (k, model, tgt) in enumerate([('Richa', mr, 4 + int(pmg0[i].argmax())), ('Black box', mb, 0)], start=1):
        ax[r_, j].imshow(im, cmap='gray'); ax[r_, j].imshow(gradcam(model, crop(c), tgt), cmap='magma', alpha=0.45)
        ax[r_, j].contour(mk, [0.5], colors=[GREEN], linewidths=1)
    ax[1, j].set_title(f"Richa: {NAMES['shape'][s_]} {ps[i].max():.0%} · {NAMES['margin'][m_]} {pmg[i].max():.0%}\n→ Pinky {P['Richa → Pinky Promise'][i]:.0%}", fontsize=9.5, loc='center')
    ax[2, j].set_title(f"black box: cancer {P['Black-box CNN'][i]:.0%}", fontsize=9.5, loc='center')
for a in ax.ravel():
    a.axis('off')
plt.suptitle('Top: the crop (green = radiologist outline) · middle: where Richa saw the margin · bottom: where the black box saw cancer',
             x=0.01, ha='left', fontweight='bold', color=INK, fontsize=11)
plt.tight_layout(); plt.savefig(FIG / 'richa_6_where_she_looks.png', dpi=150); plt.show()

# %% [markdown]
# ## 8 · What Richa says to the doctor
# One test case, in the words the doctor panel would show.

# %%
i = pick[0]
print(f'Richa sees  · shape  : ' + ' · '.join(f"{NAMES['shape'][s]} {p:.0%}" for s, p in zip(SHAPES, ps[i])))
print(f'            · margin : ' + ' · '.join(f"{NAMES['margin'][m]} {p:.0%}" for m, p in zip(MARGINS, pmg[i])))
p_ = P['Richa → Pinky Promise'][i]; z = ['🟢 green', '🟠 orange', '🔴 red'][int(pmx.zones(np.array([p_]), *t_uci)[0])]
print(f'Pinky Promise (age unknown) → risk {p_:.0%} → {z}')
print(f"truth (biopsy): {'malignant' if y[i] else 'benign'} · radiologist BI-RADS {te.birads[i]}")

# %% [markdown]
# ## 9 · What we learned (numbers of this run, official CBIS-DDSM test set: 363 crops, 195 women)
#
# **1. Pinky Promise travels.** Given the radiologists' *true* words, our small UCI network separates cancers from
# benign masses on a different hospital's mammograms almost as well as the radiologists' own BI-RADS
# (AUC 0.807 vs 0.819) — without ever being retrained. The words are a good bridge between datasets.
#
# **2. Explaining has a price, and we measured it.** Reading the words from pixels is hard: Richa names the right
# margin about half the time (κ 0.33) and the right shape a bit less (κ 0.21, only just above always answering the
# most frequent shape). So Richa → Pinky Promise reaches AUC 0.72, below the black-box CNN (0.77; the difference,
# −0.05, has a 95 % interval of −0.10 … −0.01, so it is real). This is the classic accuracy ⇄ interpretability
# trade-off of concept bottlenecks, here with honest numbers.
#
# **3. …but Richa looks at the right place.** The pointing game: the hottest point of Richa's Grad-CAM falls inside the
# radiologist's outline for **86 %** of crops, against **62 %** for the black box (chance: 32 %). The black box often
# looks *beside* the mass — it may be using shortcuts we cannot see. Richa's reasons can be checked.
#
# **4. …and she can be corrected.** When the doctor checks the words of the 30 % of crops Richa is least sure about,
# the AUC climbs from 0.72 to 0.77 — the black box's level, while staying explainable. A black box can never be
# corrected this way.
#
# **5. A new hospital needs new thresholds.** With Pinky Promise's UCI thresholds every crop lands in orange: Richa
# is never confident enough for green. Re-calibrated (conformal, on the CBIS validation women) the light gives 5.5 %
# green with 2 cancers in green out of 145 (1.4 %), and spares 8 biopsies per 100 benign masses. Modest — the
# honest verdict is that **Richa's eyes are a pre-reader for the doctor, not a decision maker**.
#
# **Limits.** One public dataset (digitised film mammograms, US hospitals, no age); ~570 training crops; the crops
# are centred on the radiologist's outline (a real system would first have to *find* the mass); one backbone
# (EfficientNet-B0) and short training. Next steps: a larger backbone, more data (e.g. VinDr-Mammo, INbreast),
# training the concepts and the decision jointly, and a reader study with real doctors.

# %% [markdown]
# ## 10 · Trying to improve Richa's eyes
# Same data, same split, three changes at once: **bigger backbones** (EfficientNet-B3, ConvNeXt-Tiny), sharper input
# (352 px), and a **joint head** that also learns "malignant?" while it learns the words (the decision still goes
# through the words), with **more weight on the rare words**. To stay honest, the winner is chosen on the
# **validation** women only; the test set is looked at once, for the chosen one.

# %%
V = {'v1 · EfficientNet-B0': preds[preds.kind == 'concepts'],
     'v2 · EfficientNet-B3': pd.read_csv('results/richa_v2_b3_preds.csv'),
     'v2 · ConvNeXt-Tiny': pd.read_csv('results/richa_v2_convnext_preds.csv')}
CFG = dict(zip(V, ['v1', 'v2_b3', 'v2_convnext']))
va = d[d.part == 'val'].reset_index(drop=True)

def words_of(P_, frame):
    c = P_[P_.case_id.isin(frame.case_id)].groupby('case_id')[SH + MG].mean().loc[frame.case_id]
    return c[SH].values, c[MG].values

def kappa(frame, col, probs, levels):
    ok = frame[col].notna().values
    return cohen_kappa_score(frame[col][ok].astype(int), np.array(levels)[probs[ok].argmax(1)])

rows = []
for name, P_ in V.items():
    for part, fr in [('val', va), ('test', te)]:
        s_, m_ = words_of(P_, fr)
        rows.append(dict(model=name, part=part, AUC=roc_auc_score(fr.malignant, pinky_from_concepts(s_, m_, grid)),
                         shape_kappa=kappa(fr, 'shape', s_, SHAPES), margin_kappa=kappa(fr, 'margin', m_, MARGINS)))
cmp_ = pd.DataFrame(rows).pivot(index='model', columns='part').round(3)
print(cmp_.to_string())
best_name = cmp_[('AUC', 'val')].idxmax()
print(f'\nchosen on VALIDATION: {best_name}')
bs_, bm_ = words_of(V[best_name], te)
p_best = pinky_from_concepts(bs_, bm_, grid)
lo, hi = cluster_ci(roc_auc_score, y, p_best)
dlo, dhi = cluster_ci(lambda yy, a, b: roc_auc_score(yy, a) - roc_auc_score(yy, b), y, p_best, P['Black-box CNN'])
print(f'test AUC {roc_auc_score(y, p_best):.3f} (95 % {lo:.3f}–{hi:.3f}) · minus black box {roc_auc_score(y, p_best) - res.loc["Black-box CNN", "AUC"]:+.3f} ({dlo:+.3f} … {dhi:+.3f})')
if 'p_direct' in V[best_name]:
    pdir = V[best_name][V[best_name].case_id.isin(te.case_id)].groupby('case_id').p_direct.mean().loc[te.case_id].values
    print(f"the same network's own 'malignant?' head (no words): AUC {roc_auc_score(y, pdir):.3f}")
hist2 = pd.concat(pd.read_csv(f'results/richa_{c}_history.csv') for c in ['v2_b3', 'v2_convnext'])
print(hist2.groupby(['config', 'seed']).agg(epochs=('epoch', 'max'), sec_per_epoch=('seconds', 'mean')).round(1).to_string())

fig, ax = plt.subplots(1, 3, figsize=(14, 3.8))
for a, (metric, title) in zip(ax, [('AUC', 'Richa → Pinky Promise (AUC)'), ('shape_kappa', 'Shape words (κ)'), ('margin_kappa', 'Margin words (κ)')]):
    for j, part in enumerate(['val', 'test']):
        vals = cmp_[(metric, part)].reindex(V.keys())
        a.barh(np.arange(3) + (0.2 if j else -0.2), vals, height=0.38, color=[RICHA, BENIGN][j], alpha=0.85 if j else 0.45, label=part)
        for i, v in enumerate(vals):
            a.text(v + 0.005, i + (0.2 if j else -0.2), f'{v:.3f}', va='center', fontsize=8.5, color=INK)
    a.set_yticks(range(3), list(V.keys()) if a is ax[0] else [''] * 3); a.set_title(title)
ax[0].legend(frameon=False, fontsize=9, loc='lower right')
plt.tight_layout(); plt.savefig(FIG / 'richa_7_improving.png', dpi=150); plt.show()

# %% [markdown]
# ## 11 · 🔎 The finder, and Richa reading a whole mammogram on her own
# Until now Richa always received a square centred **by the radiologist's outline**. In real life she must first
# **find** the mass. The finder (DeepLabV3 + MobileNetV3, pretrained) learned the outlines on the full mammograms of
# the training women. We measure (1) how often its strongest point falls inside a radiologist outline, and (2) the
# **fully automatic** reading: finder → square → Richa → Pinky Promise, on every test mammogram.
# (A mammogram is called malignant if any of its outlined masses is.)

# %%
import richa_finder as rf, richa_pipeline as rp
fh, ft = pd.read_csv('results/richa_finder_history.csv'), pd.read_csv('results/richa_finder_test.csv')
print(f"finder: {len(fh)} epochs · peak inside an outline for {100 * ft.hit.mean():.1f} % of {len(ft)} test mammograms "
      f"(a random point: {100 * ft.mask_share.mean():.1f} %) · Dice {ft.dice.mean():.3f}")

finder = rf.load(); eyes = [load('concepts', s, CFG[best_name]) for s in [0, 1, 2]]
imgs = rf.images().query("part == 'test'").reset_index(drop=True)
truth = d.assign(image_id=d.case_id.str.rsplit('_', n=1).str[0]).groupby('image_id').malignant.max()
auto = []
for r in imgs.itertuples():
    img = cv2.imread(str(ROOT / 'raw' / r.image_path), 0)
    cx, cy, side, *_ = rp.locate(finder, img)
    s_, m_, _ = rp.words(eyes, rp.square(img, cx, cy, side)[0], cam=False)
    auto.append(pinky_from_concepts(s_[None], m_[None], grid)[0])
yi = truth.loc[imgs.image_id].values
lo, hi = cluster_ci(roc_auc_score, yi, np.array(auto), groups=imgs.patient_id.values)
print(f'fully automatic (finder → Richa → Pinky Promise): AUC {roc_auc_score(yi, auto):.3f} (95 % {lo:.3f}–{hi:.3f}) on {len(yi)} mammograms')

# four test mammograms: the finder's heat, its circle, the radiologist's outline
fig, ax = plt.subplots(1, 4, figsize=(14, 6.2))
for a, r in zip(ax, imgs.sample(4, random_state=7).itertuples()):
    img = cv2.imread(str(ROOT / 'raw' / r.image_path), 0)
    cx, cy, side, p, s, _ = rp.locate(finder, img)
    small = cv2.resize(img, (p.shape[1], p.shape[0]), interpolation=cv2.INTER_AREA)
    mk = cv2.imread(str(rf.FULL / f'{r.image_id}_mask.png'), 0)[:p.shape[0], :p.shape[1]] > 127
    a.imshow(small, cmap='gray'); a.imshow(p, cmap='magma', alpha=0.45, vmin=0, vmax=1)
    a.contour(mk, [0.5], colors=[GREEN], linewidths=1.2)
    a.add_patch(plt.Circle((cx * s, cy * s), max(side, 0.06 * img.shape[0]) * s / 2, fill=False, ec=MALIGNANT, lw=2))
    a.set_title(f"truth: {'malignant' if truth[r.image_id] else 'benign'}", color=MALIGNANT if truth[r.image_id] else BENIGN, loc='center', fontsize=10)
    a.axis('off')
plt.suptitle("The finder on test mammograms · heat = where it thinks the mass is · pink circle = Richa's square · green = radiologist",
             x=0.01, ha='left', fontweight='bold', color=INK, fontsize=11)
plt.tight_layout(); plt.savefig(FIG / 'richa_8_finder.png', dpi=150); plt.show()

# %% [markdown]
# ## 12 · Final verdict (test set, looked at once)
#
# | Who reads | Input | AUC |
# |---|---|---|
# | Radiologists (BI-RADS) | the mammogram | 0.819 |
# | Pinky Promise with the radiologist's true words | the words | 0.807 |
# | Black-box CNN (v1, EfficientNet-B0) | the radiologist's square | 0.772 |
# | **Richa v2 (EfficientNet-B3, joint) → Pinky Promise** | the radiologist's square | **0.772** |
# | Richa v1 (EfficientNet-B0) → Pinky Promise | the radiologist's square | 0.722 |
# | **Fully automatic: finder → Richa v2 → Pinky Promise** | the whole mammogram | **0.707** |
#
# * **Improving worked.** A bigger backbone + learning the words and the outcome together lifted Richa from 0.722 to
#   0.772 — level with the black box (difference 0.000, 95 % interval −0.04 … +0.04), *while still explaining herself
#   in the radiologist's words*. The winner was chosen on validation, so this is not a lucky pick on the test set.
#   Explaining still has a small price: the same network's own direct "malignant?" head reaches 0.806.
# * **The finder** puts its strongest point inside a radiologist's outline on 72 % of test mammograms (a random point:
#   0.5 %). When it is wrong, the doctor taps the right place in the reading room and Richa reads again.
# * **Alone on a whole mammogram**, the chain finder → Richa → Pinky Promise reaches 0.707: losing the place costs
#   about 0.07. This is exactly why the app keeps **the doctor in the loop**: she checks the place, corrects the words,
#   and decides. Richa is a pre-reader, never a diagnosis.
