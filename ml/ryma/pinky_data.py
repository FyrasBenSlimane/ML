"""Pinky Promise — data loading, the 70/15/15 split and the preprocessing (learned on the training set only)."""
import numpy as np
import pandas as pd
from sklearn.model_selection import train_test_split

COLS = ['birads', 'age', 'shape', 'margin', 'density', 'severity']
INPUTS = ['age', 'shape', 'margin', 'density']
LEVELS = {'shape': [1, 2, 3, 4], 'margin': [1, 2, 3, 4, 5], 'density': [1, 2, 3, 4]}
NAMES = {'shape': {1: 'round', 2: 'oval', 3: 'lobular', 4: 'irregular'},
         'margin': {1: 'circumscribed', 2: 'microlobulated', 3: 'obscured', 4: 'ill-defined', 5: 'spiculated'},
         'density': {1: 'high', 2: 'iso', 3: 'low', 4: 'fat-containing'}}


def load(path='data/mammographic_masses.data'):
    """The 961 masses. BI-RADS 55 is read as 5; BI-RADS 0 and 6 (outside the 1–5 scale) become missing."""
    d = pd.read_csv(path, header=None, names=COLS, na_values='?')
    d['birads'] = d.birads.replace({55: 5}).where(d.birads.replace({55: 5}).between(1, 5))
    return d


def split(d, seed=42):
    """Stratified 70 / 15 / 15 → (train, validation, test) data frames."""
    tr, rest = train_test_split(d, test_size=0.30, stratify=d.severity, random_state=seed)
    va, te = train_test_split(rest, test_size=0.50, stratify=rest.severity, random_state=seed)
    return tr, va, te


class Prep:
    """Turns a data frame into network inputs. Everything (medians, means, std) is learned in `fit` on train only.

    age      → imputed with the train median, then standardised
    shape    → one-hot (4) ; a missing value = all zeros
    margin   → one-hot (5) ; a missing value = all zeros
    density  → 'onehot' (4), 'ordinal' (imputed + standardised) or 'drop'
    flags    → optional 0/1 "this value was missing" inputs
    """

    def __init__(self, density='onehot', flags=False, age_bands=False):
        self.density, self.flags, self.age_bands = density, flags, age_bands

    def fit(self, d):
        self.age_median = float(d.age.median())
        a = self._age(d)
        self.age_mean, self.age_std = float(a.mean()), float(a.std())
        self.dens_median = float(d.density.median())
        dn = d.density.fillna(self.dens_median)
        self.dens_mean, self.dens_std = float(dn.mean()), float(dn.std())
        return self

    def _age(self, d):
        a = d.age.fillna(self.age_median)
        return np.floor(a / 10) if self.age_bands else a   # decades, still treated as a number

    def transform(self, d):
        cols, names = [], []
        cols.append(((self._age(d) - self.age_mean) / self.age_std).values); names.append('age')
        for f in ['shape', 'margin'] + (['density'] if self.density == 'onehot' else []):
            for v in LEVELS[f]:
                cols.append((d[f] == v).astype(float).values); names.append(f'{f}={NAMES[f][v]}')
        if self.density == 'ordinal':
            cols.append(((d.density.fillna(self.dens_median) - self.dens_mean) / self.dens_std).values); names.append('density')
        if self.flags:
            for f in INPUTS:
                if f == 'density' and self.density == 'drop':
                    continue
                cols.append(d[f].isna().astype(float).values); names.append(f'{f} missing')
        self.names = names
        return np.column_stack(cols)

    def fit_transform(self, d):
        return self.fit(d).transform(d)
