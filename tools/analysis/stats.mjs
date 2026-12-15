/**
 * Чистая статистика для внеигрового анализа. Никаких реальных данных
 * в репозитории: скрипт читает папку записей, указанную пользователем.
 */

export function lcg(seed = 12345) {
  let state = seed >>> 0;
  return () => {
    state = (Math.imul(state, 1664525) + 1013904223) >>> 0;
    return state / 4294967296;
  };
}

export function gaussian(rng = Math.random) {
  const u = Math.max(rng(), 1e-12);
  const v = rng();
  return Math.sqrt(-2 * Math.log(u)) * Math.cos(2 * Math.PI * v);
}

export function mean(values) {
  return values.length ? values.reduce((a, b) => a + b, 0) / values.length : 0;
}

export function variance(values) {
  if (values.length < 2) return 0;
  const m = mean(values);
  return values.reduce((sum, x) => sum + (x - m) ** 2, 0) / (values.length - 1);
}

export function standardize(values) {
  const m = mean(values);
  const sd = Math.sqrt(variance(values)) || 1;
  return values.map((x) => (x - m) / sd);
}

export function cronbachAlpha(rows) {
  if (rows.length < 2 || !rows[0]?.length) return 0;
  const k = rows[0].length;
  const itemVariance = Array.from({ length: k }, (_, i) => variance(rows.map((row) => row[i])));
  const total = rows.map((row) => row.reduce((a, b) => a + b, 0));
  return (k / (k - 1)) * (1 - itemVariance.reduce((a, b) => a + b, 0) / (variance(total) || 1));
}

export function sigmoid(x) {
  return 1 / (1 + Math.exp(-x));
}

function solve(matrix, rhs) {
  const n = rhs.length;
  const a = matrix.map((row, i) => [...row, rhs[i]]);
  for (let col = 0; col < n; col += 1) {
    let pivot = col;
    for (let row = col + 1; row < n; row += 1) {
      if (Math.abs(a[row][col]) > Math.abs(a[pivot][col])) pivot = row;
    }
    [a[col], a[pivot]] = [a[pivot], a[col]];
    const d = a[col][col] || 1e-10;
    for (let j = col; j <= n; j += 1) a[col][j] /= d;
    for (let row = 0; row < n; row += 1) {
      if (row === col) continue;
      const factor = a[row][col];
      for (let j = col; j <= n; j += 1) a[row][j] -= factor * a[col][j];
    }
  }
  return a.map((row) => row[n]);
}

function inverse(matrix) {
  const n = matrix.length;
  const cols = [];
  for (let j = 0; j < n; j += 1) {
    const e = Array.from({ length: n }, (_, i) => (i === j ? 1 : 0));
    cols.push(solve(matrix, e));
  }
  return Array.from({ length: n }, (_, i) => Array.from({ length: n }, (_, j) => cols[j][i]));
}

function normalCdf(x) {
  const t = 1 / (1 + 0.2316419 * Math.abs(x));
  const d = 0.3989423 * Math.exp((-x * x) / 2);
  const p = d * t * (0.3193815 + t * (-0.3565638 + t * (1.781478 + t * (-1.821256 + t * 1.330274))));
  return x >= 0 ? 1 - p : p;
}

/** Логистическая регрессия (фиксированные эффекты, IRLS). */
export function logisticFit(rows, yKey, predictors, options = {}) {
  const ridge = options.ridge ?? 1e-6;
  const p = predictors.length + 1;
  let beta = Array.from({ length: p }, () => 0);

  for (let iter = 0; iter < 40; iter += 1) {
    const X = rows.map((row) => [1, ...predictors.map((key) => row[key] ?? 0)]);
    const y = rows.map((row) => row[yKey] ?? 0);
    const mu = X.map((x) => sigmoid(x.reduce((sum, value, j) => sum + value * beta[j], 0)));
    const gradient = Array.from({ length: p }, (_, j) =>
      X.reduce((sum, x, i) => sum + x[j] * (y[i] - mu[i]), 0),
    );
    const hessian = Array.from({ length: p }, (_, a) =>
      Array.from({ length: p }, (_, b) => {
        const value = X.reduce((sum, x, i) => sum + x[a] * x[b] * mu[i] * (1 - mu[i]), 0);
        return value + (a === b ? ridge : 0);
      }),
    );
    const step = solve(hessian, gradient);
    beta = beta.map((value, j) => value + step[j]);
    if (step.every((value) => Math.abs(value) < 1e-8)) break;
  }

  const X = rows.map((row) => [1, ...predictors.map((key) => row[key] ?? 0)]);
  const y = rows.map((row) => row[yKey] ?? 0);
  const mu = X.map((x) => sigmoid(x.reduce((sum, value, j) => sum + value * beta[j], 0)));
  const hessian = Array.from({ length: p }, (_, a) =>
    Array.from({ length: p }, (_, b) => {
      const value = X.reduce((sum, x, i) => sum + x[a] * x[b] * mu[i] * (1 - mu[i]), 0);
      return value + (a === b ? ridge : 0);
    }),
  );
  const inv = inverse(hessian);
  const se = inv.map((row, i) => Math.sqrt(Math.max(0, row[i])));
  const z = beta.map((value, i) => (se[i] > 0 ? value / se[i] : 0));
  const pValue = z.map((value) => 2 * (1 - normalCdf(Math.abs(value))));
  return {
    coefficients: beta,
    se,
    z,
    pValue,
    oddsRatio: beta.map((value) => Math.exp(value)),
    ci95: beta.map((value, i) => [Math.exp(value - 1.96 * se[i]), Math.exp(value + 1.96 * se[i])]),
  };
}

export function holm(pairs) {
  const sorted = [...pairs].sort((a, b) => a.pValue - b.pValue);
  const m = sorted.length;
  let running = 0;
  return sorted.map((entry, index) => {
    running = Math.max(running, Math.min(1, (m - index) * entry.pValue));
    return { ...entry, adjusted: running };
  });
}

function rank(values) {
  const order = values.map((value, index) => ({ value, index })).sort((a, b) => a.value - b.value);
  const result = new Array(values.length);
  let i = 0;
  while (i < order.length) {
    let j = i;
    while (j + 1 < order.length && order[j + 1].value === order[i].value) j += 1;
    const average = (i + j) / 2 + 1;
    for (let k = i; k <= j; k += 1) result[order[k].index] = average;
    i = j + 1;
  }
  return result;
}

export function spearman(x, y) {
  if (x.length !== y.length || x.length < 3) return 0;
  const rx = rank(x), ry = rank(y);
  const mx = mean(rx), my = mean(ry);
  const numerator = rx.reduce((sum, value, i) => sum + (value - mx) * (ry[i] - my), 0);
  const denominator = Math.sqrt(
    rx.reduce((sum, value) => sum + (value - mx) ** 2, 0) *
      ry.reduce((sum, value) => sum + (value - my) ** 2, 0),
  );
  return denominator ? numerator / denominator : 0;
}

export function powerSimulation(n, effect, trials, rng = lcg(2026)) {
  let hits = 0;
  for (let t = 0; t < trials; t += 1) {
    const rows = Array.from({ length: n }, () => {
      const x = gaussian(rng);
      const y = sigmoid(effect * x) > rng() ? 1 : 0;
      return { x, y };
    });
    const fit = logisticFit(rows, "y", ["x"]);
    if (fit.pValue[1] < 0.05) hits += 1;
  }
  return hits / trials;
}
