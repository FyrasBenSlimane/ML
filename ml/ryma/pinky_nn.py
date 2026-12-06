"""Pinky Promise — the neural network imposed by the project, in plain NumPy (shared by Ryma's notebooks).

inputs → one hidden layer of H sigmoid neurons → 1 sigmoid output (probability of "malignant"),
binary cross-entropy loss, backpropagation, full-batch gradient descent (with momentum),
optional L2 penalty, and early stopping on a validation set (the best weights are kept).
"""
import numpy as np


def sigmoid(z):
    return 1 / (1 + np.exp(-np.clip(z, -40, 40)))


def train(X, y, H=15, lr=0.5, epochs=3000, l2=0.0, seed=0, Xv=None, yv=None, patience=200, momentum=0.9, check_every=10):
    """Returns (model, history). model = (W1, b1, W2, b2); history = validation losses every `check_every` epochs."""
    rng = np.random.default_rng(seed)
    n, d = X.shape
    W1 = rng.normal(0, 1 / np.sqrt(d), (d, H)); b1 = np.zeros(H)
    W2 = rng.normal(0, 1 / np.sqrt(H), H)
    b2 = np.array(np.log((y.mean() + 1e-6) / (1 - y.mean() + 1e-6)))   # start at the base rate
    params = [W1, b1, W2, b2]
    velocity = [np.zeros_like(p) for p in params]
    best_loss, best, wait, history = np.inf, None, 0, []
    for epoch in range(epochs):
        A = sigmoid(X @ W1 + b1)                  # hidden layer
        p = sigmoid(A @ W2 + b2)                  # output = probability
        g = (p - y) / n                           # d(BCE)/d(output pre-activation)
        dA = np.outer(g, W2) * A * (1 - A)        # backpropagation through the hidden sigmoid
        grads = [X.T @ dA + l2 * W1, dA.sum(0), A.T @ g + l2 * W2, np.array(g.sum())]
        for prm, vel, grd in zip(params, velocity, grads):
            vel *= momentum
            vel -= lr * grd
            prm += vel
        if Xv is not None and epoch % check_every == 0:
            loss = bce(yv, predict(params, Xv))
            history.append(loss)
            if loss < best_loss - 1e-6:
                best_loss, best, wait = loss, [q.copy() for q in params], 0
            else:
                wait += check_every
                if wait >= patience:
                    break
    return tuple(best if best is not None else params), history


def predict(model, X):
    W1, b1, W2, b2 = model
    return sigmoid(sigmoid(X @ W1 + b1) @ W2 + b2)


def bce(y, p):
    p = np.clip(p, 1e-9, 1 - 1e-9)
    return float(-np.mean(y * np.log(p) + (1 - y) * np.log(1 - p)))
