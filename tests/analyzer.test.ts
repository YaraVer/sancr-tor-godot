import { describe, expect, it } from "vitest";
import codebook from "../data/psych/codebook.json";
import type { CodebookData } from "../src/types/story";
import type { BufferEntry } from "../src/core/psych/sessionBuffer";
import { analyze } from "../src/core/psych/analyzer";

const book = codebook as unknown as CodebookData;
const available: Record<string, string[]> = {
  E1: ["e1-crypt", "e1-fire", "e1-doubt"],
  E2: ["e2-storm", "e2-pray", "e2-scout"],
  E3: ["e3-freeze", "e3-replan", "e3-laugh"],
  E4: ["e4-all", "e4-one", "e4-cover"],
  E5: ["e5-nojoy", "e5-consolidate", "e5-rush"],
  E6: ["e6-break", "e6-wall", "e6-split"],
};
const labels = Object.fromEntries(Object.keys(available).map((id) => [id, `Эпизод ${id}`]));
const record = (situation: string, optionId: string): BufferEntry => ({ situation, optionId, order: [] });

describe("анализ поступков", () => {
  it("сообщает о недостатке наблюдений", () => {
    const result = analyze({ records: [], available: { E1: available.E1 }, labels, codebook: book });
    expect(result.insufficient).toBe(true);
    expect(result.text).toContain("Недостаточно");
  });

  it("находит заметный паттерн без кодов и чисел в тексте", () => {
    const records = [
      record("E1", "e1-crypt"),
      record("E2", "e2-scout"),
      record("E3", "e3-replan"),
      record("E6", "e6-wall"),
    ];
    const result = analyze({ records, available, labels, codebook: book });
    expect(result.patterns.map((p) => p.code)).toEqual(["PS"]);
    expect(result.text).toContain("Эпизод E1");
    expect(result.text).not.toContain("Планомерное решение");
    expect(result.text).not.toContain("0,6");
    expect(result.text).not.toContain("PS");
    expect(result.text).toContain("ЗАПОЛНИТЬ");
  });

  it("не интерпретирует категорию с доступностью меньше четырёх", () => {
    const small = { E1: available.E1 };
    const result = analyze({ records: [record("E1", "e1-doubt")], available: small, labels, codebook: book });
    expect(result.patterns).toEqual([]);
  });

  it("возвращает не больше двух паттернов", () => {
    const records = [
      record("E1", "e1-crypt"), record("E2", "e2-scout"), record("E3", "e3-replan"), record("E6", "e6-wall"),
      record("E2", "e2-pray"), record("E3", "e3-laugh"), record("E5", "e5-consolidate"),
    ];
    const result = analyze({ records, available, labels, codebook: book });
    expect(result.patterns.length).toBeLessThanOrEqual(2);
  });
});
