"""Pinky Promise — inference exactly as the app does it (mirror of lib/parts/ryma/ryma_model.dart).

Works from the exported model dictionary (ryma_model.json), case by case, on the 3 raw answers of the doctor:
age (years or None), shape (1–4 or None), margin (1–5 or None).
"""
import itertools
import math

import numpy as np

SHAPES, MARGINS = [1, 2, 3, 4], [1, 2, 3, 4, 5]
FEATURES = ['age', 'shape', 'margin']


def sigmoid(z):
    return 1 / (1 + math.exp(-max(-40.0, min(40.0, z))))


class PinkyModel:
    def __init__(self, J):
        self.J = J
        self.W1, self.b1 = np.array(J['W1']), np.array(J['b1'])
        self.W2, self.b2 = np.array(J['W2']), float(J['b2'])

    # ---------------------------------------------------------------- prediction
    def inputs(self, age, shape, margin):
        J = self.J
        a = J['age_median'] if age is None else float(age)
        x = [(a - J['age_mean']) / J['age_std']]
        x += [1.0 if shape == s else 0.0 for s in SHAPES]
        x += [1.0 if margin == m else 0.0 for m in MARGINS]
        return np.array(x)

    def net(self, x):
        h = [sigmoid(v) for v in x @ self.W1 + self.b1]
        return sigmoid(float(np.dot(h, self.W2)) + self.b2)

    def predict(self, age=None, shape=None, margin=None):
        """Probability of malignancy. An unknown shape or margin = average over its categories,
        weighted by how often each one appears in the training set."""
        sh = [(shape, 1.0)] if shape is not None else list(zip(SHAPES, self.J['shape_freq']))
        mg = [(margin, 1.0)] if margin is not None else list(zip(MARGINS, self.J['margin_freq']))
        return sum(ws * wm * self.net(self.inputs(age, s, m)) for s, ws in sh for m, wm in mg)

    def green_threshold(self, age=None):
        """Fair traffic light: one green threshold per age group (under 50 / 50 and over).
        Unknown age → the strictest of the two (when we know less, we promise more carefully)."""
        if 't_low_age' not in self.J:
            return self.J['t_low']
        if age is None:
            return min(self.J['t_low_age'])
        return self.J['t_low_age'][0 if age < 50 else 1]

    def zone(self, p, age=None, t_low=None, t_high=None):
        """0 green (clearly benign) · 1 orange (the doctor decides) · 2 red (biopsy recommended)."""
        t_low = self.green_threshold(age) if t_low is None else t_low
        t_high = self.J['t_high'] if t_high is None else t_high
        return 0 if p < t_low else (2 if p > t_high else 1)

    # ---------------------------------------------------------------- exact SHAP
    def shap(self, age=None, shape=None, margin=None):
        """Exact interventional Shapley values (3 features → 8 coalitions, 100 training masses as background).
        Returns (base value, [phi_age, phi_shape, phi_margin]); base + sum(phi) = average prediction of x."""
        x = [age, shape, margin]
        bg = self.J['background']
        v = {}
        for S in itertools.product([0, 1], repeat=3):
            v[S] = float(np.mean([self.predict(*[x[i] if S[i] else b[i] for i in range(3)]) for b in bg]))
        phi = []
        for i in range(3):
            total = 0.0
            for S in v:
                if S[i]:
                    continue
                k = sum(S)
                weight = math.factorial(k) * math.factorial(3 - k - 1) / math.factorial(3)
                Si = tuple(1 if j == i else S[j] for j in range(3))
                total += weight * (v[Si] - v[S])
            phi.append(total)
        return v[(0, 0, 0)], phi

    # ---------------------------------------------------------------- counterfactual
    def counterfactuals(self, age=None, shape=None, margin=None):
        """For every zone other than the current one: the cheapest single change that reaches it.
        Cost: a category change = 1, an age change = |years| / 10. Returns dicts sorted by target zone."""
        z0 = self.zone(self.predict(age, shape, margin), age)
        cands = []
        for s in SHAPES:
            if s != shape:
                cands.append(('shape', shape, s, 1.0, (age, s, margin)))
        for m in MARGINS:
            if m != margin:
                cands.append(('margin', margin, m, 1.0, (age, shape, m)))
        if age is not None:
            for d in range(1, 41):
                for a in (age - d, age + d):
                    if 18 <= a <= 96:
                        cands.append(('age', age, a, d / 10, (a, shape, margin)))
        best = {}
        for feat, old, new, cost, case in cands:
            p = self.predict(*case)
            z = self.zone(p, case[0])
            if z != z0 and (z not in best or cost < best[z]['cost']):
                best[z] = dict(feature=feat, old=old, new=new, cost=cost, p=p, zone=z)
        return [best[z] for z in sorted(best)]

    # ---------------------------------------------------------------- prototypes
    def prototypes(self, age=None, shape=None, margin=None, k=3):
        """The k most similar real training masses (with their true outcome)."""
        J = self.J
        a = J['age_median'] if age is None else age
        scored = []
        for i, (ta, ts, tm, ty) in enumerate(J['train']):
            d = ((ta - a) / J['age_std']) ** 2
            if shape is not None:
                d += 2.0 * (ts != shape)
            if margin is not None:
                d += 2.0 * (tm != margin)
            scored.append((d, i))
        scored.sort()
        return [dict(zip(['age', 'shape', 'margin', 'malignant'], J['train'][i])) | {'distance': d, 'index': i}
                for d, i in scored[:k]]
