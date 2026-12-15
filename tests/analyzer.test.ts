import { describe, expect, it } from "vitest";
import codebook from "../data/psych/codebook.json";
import prologueMap from "../data/psych/prologueMap.json";
import type { CodebookData, PrologueMapData } from "../src/types/story";
import type { BufferEntry } from "../src/core/psych/sessionBuffer";
import { analyze } from "../src/core/psych/analyzer";

const book = codebook as unknown as CodebookData;
const pmap = prologueMap as unknown as PrologueMapData;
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

  it("слой Б пролога описывает поступки без долей и порогов", () => {
    const records = [
      record("prologue/s2_room", "s2-sleep"),
      record("prologue/s3_pyrokar", "pyro-listen"),
    ];
    const result = analyze({ records, labels, codebook: book, prologueMap: pmap });
    expect(result.actions).toEqual(["вы дослушали рассказ Пирокара"]);
    expect(result.text).toContain("вы дослушали рассказ Пирокара");
    expect(result.text).toContain("отсутствие действия не означает отказ");
    expect(result.text).not.toMatch(/\d+[/,]\d+/);
  });

  it("слой А пролога считает только реально показанные варианты", () => {
    const records = [
      { situation: "prologue/s2_room", optionId: "s2-sleep", order: ["s2-sleep"] },
      { situation: "prologue/s3_other", optionId: "x", order: ["s2-sleep", "pyro-listen"] },
    ];
    const result = analyze({ records, labels, codebook: book, prologueMap: pmap });
    const ss = result.patterns.find((entry) => entry.code === "SS");
    expect(ss).toBeUndefined(); // доступность 2 < минимума 4
  });
});
