"""Pinky Promise — scores: clinical, business ("per 100 women"), Toyota (per million), confidence intervals,
conformal traffic-light thresholds, decision curves and statistical tests."""
import numpy as np
from scipy import stats
from sklearn.metrics import roc_auc_score, brier_score_loss


def confusion(y, biopsy):
    y, b = np.asarray(y).astype(bool), np.asarray(biopsy).astype(bool)
    return dict(tp=int((b & y).sum()), fn=int((~b & y).sum()), fp=int((b & ~y).sum()), tn=int((~b & ~y).sum()))


def scores(y, p, t):
    """All decision scores for "biopsy if p ≥ t" (y = 1 malignant)."""
    c = confusion(y, p >= t)
    tp, fn, fp, tn = c['tp'], c['fn'], c['fp'], c['tn']
    sens, spec = tp / max(tp + fn, 1), tn / max(tn + fp, 1)
    ppv, npv = tp / max(tp + fp, 1), tn / max(tn + fn, 1)
    n = tp + fn + fp + tn
    return {
        'AUC': roc_auc_score(y, p) if len(set(y)) == 2 else np.nan,
        'accuracy': (tp + tn) / n, 'balanced accuracy': (sens + spec) / 2,
        'sensitivity': sens, 'specificity': spec, 'PPV': ppv, 'NPV': npv,
        'F1': 2 * tp / max(2 * tp + fp + fn, 1), 'Brier': brier_score_loss(y, p),
        'biopsies avoided / 100 benign': 100 * spec,
        'cancers missed / 100 cancers': 100 * (1 - sens),
        'cancers missed / 1000 women': 1000 * fn / n,
        'biopsies per cancer found': (tp + fp) / max(tp, 1),
    }


def toyota(missed, women):
    """Defects per million opportunities and six-sigma level (usual 1.5 shift), plus an honest version:
    the exact one-sided 95 % upper bound of the defect rate and the sigma level we can at least claim.
    Returns (dpmo, sigma, dpmo_upper, sigma_at_least)."""
    sigma_of = lambda d: stats.norm.ppf(1 - d / 1e6) + 1.5 if 0 < d < 1e6 else (np.inf if d == 0 else -np.inf)
    dpmo = 1e6 * missed / women
    upper = 1e6 * stats.beta.ppf(0.95, missed + 1, women - missed)     # Clopper–Pearson
    return dpmo, sigma_of(dpmo), upper, sigma_of(upper)


def bootstrap(fn, y, *arrays, n=2000, seed=0):
    """95 % percentile bootstrap interval of fn(y, *arrays), resampling patients (stratified by class)."""
    rng = np.random.default_rng(seed)
    y = np.asarray(y)
    pos, neg = np.where(y == 1)[0], np.where(y == 0)[0]
    out = []
    for _ in range(n):
        i = np.r_[rng.choice(pos, len(pos)), rng.choice(neg, len(neg))]
        out.append(fn(y[i], *(np.asarray(a)[i] for a in arrays)))
    return np.percentile(out, [2.5, 97.5])


def conformal_thresholds(y_cal, p_cal, alpha_cancer=0.02, alpha_benign=0.05):
    """Class-conditional (Mondrian) split-conformal thresholds on a calibration set.

    green  (p < t_low)  : "benign" alone is plausible — guarantee: on average ≥ 1 − alpha_cancer of cancers stay out of green
    red    (p > t_high) : "malignant" alone is plausible — guarantee: ≥ 1 − alpha_benign of benign masses stay out of red
    orange (otherwise)  : both answers plausible → "I'm not sure, I ask the doctor"
    """
    y_cal, p_cal = np.asarray(y_cal), np.asarray(p_cal)
    def q(scores, alpha):
        """Conformal quantile; +inf when the calibration set is too small to keep the promise."""
        n = len(scores)
        k = int(np.ceil((n + 1) * (1 - alpha)))
        return np.inf if k > n else np.sort(scores)[k - 1]
    t_low = max(0.0, 1 - q(1 - p_cal[y_cal == 1], alpha_cancer))   # too few cancers → no green at all
    t_high = min(1.0, q(p_cal[y_cal == 0], alpha_benign))          # too few benign → no red at all
    return float(t_low), float(t_high)


def min_calibration_size(alpha):
    """Smallest number of calibration cases for which a (1 − alpha) conformal promise is possible."""
    return int(np.ceil((1 - alpha) / alpha))


def zones(p, t_low, t_high):
    """0 = green (clearly benign, follow-up), 1 = orange (doubt, the doctor decides), 2 = red (biopsy recommended)."""
    return np.where(p < t_low, 0, np.where(p > t_high, 2, 1))


def net_benefit(y, decide, pt):
    """Decision-curve net benefit at threshold probability pt (Vickers & Elkin, 2006)."""
    y, d = np.asarray(y).astype(bool), np.asarray(decide).astype(bool)
    n = len(y)
    return (d & y).sum() / n - (d & ~y).sum() / n * pt / (1 - pt)


def corrected_ttest(a, b, n_train, n_test):
    """Nadeau & Bengio corrected resampled t-test for repeated CV scores a vs b (same folds)."""
    d = np.asarray(a) - np.asarray(b)
    k = len(d)
    var = d.var(ddof=1) * (1 / k + n_test / n_train)
    t = d.mean() / np.sqrt(var) if var > 0 else 0.0
    return float(t), float(2 * stats.t.sf(abs(t), k - 1))


def mcnemar(y, pred_a, pred_b):
    """Exact McNemar test on the patients where exactly one of the two decisions is wrong."""
    y = np.asarray(y).astype(bool)
    ea, eb = np.asarray(pred_a).astype(bool) != y, np.asarray(pred_b).astype(bool) != y
    b, c = int((ea & ~eb).sum()), int((~ea & eb).sum())
    p = stats.binomtest(min(b, c), b + c, 0.5).pvalue if b + c else 1.0
    return b, c, float(p)
