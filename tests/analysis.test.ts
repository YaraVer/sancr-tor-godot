import { describe, expect, it } from "vitest";
import {
  cronbachAlpha,
  gaussian,
  holm,
  lcg,
  logisticFit,
  powerSimulation,
  spearman,
  standardize,
} from "../tools/analysis/stats.mjs";

describe("статистика внеигрового анализа", () => {
  it("стандартизует и считает alpha", () => {
    const z = standardize([1, 2, 3, 4]);
    expect(z[0]).toBeCloseTo(-1.1619, 3);
    expect(cronbachAlpha([[1, 1, 1], [2, 2, 2], [3, 3, 3], [4, 4, 4]])).toBeCloseTo(1, 3);
  });

  it("логистическая модель восстанавливает заложенный эффект", () => {
    const rng = lcg(42);
    const rows = Array.from({ length: 500 }, () => {
      const x = gaussian(rng);
      return { x, y: (1 / (1 + Math.exp(-1.2 * x))) > rng() ? 1 : 0 };
    });
    const fit = logisticFit(rows, "y", ["x"]);
    expect(fit.coefficients[1]).toBeGreaterThan(0.7);
    expect(fit.pValue[1]).toBeLessThan(0.05);
  });

  it("не находит эффект при нулевом", () => {
    const rng = lcg(7);
    const rows = Array.from({ length: 300 }, () => {
      const x = gaussian(rng);
      return { x, y: rng() > 0.5 ? 1 : 0 };
    });
    const fit = logisticFit(rows, "y", ["x"]);
    expect(fit.pValue[1]).toBeGreaterThan(0.05);
  });

  it("Холм и Спирмен работают", () => {
    const adjusted = holm([
      { name: "a", pValue: 0.01 },
      { name: "b", pValue: 0.04 },
    ]);
    expect(adjusted[0].adjusted).toBeCloseTo(0.02, 5);
    expect(adjusted[1].adjusted).toBeCloseTo(0.04, 5);
    expect(spearman([1, 2, 3], [3, 2, 1])).toBeCloseTo(-1, 5);
  });

  it("симуляция мощности для 240 участников больше 0.5", () => {
    expect(powerSimulation(240, 0.5, 60)).toBeGreaterThan(0.5);
  });
});
