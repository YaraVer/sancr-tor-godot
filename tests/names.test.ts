import { readFileSync } from "node:fs";
import { describe, expect, it } from "vitest";

const read = (name: string) => readFileSync(`data/${name}`, "utf8");

const DATA = [
  "characters.json",
  "endings.json",
  "missions/index.json",
  "missions/sancr-tor.json",
  "missions/prologue.json",
  "authoring/archetypes.json",
  "psych/codebook.json",
  "ui.json",
].map(read).join("\n");

const FORBIDDEN = [
  "Зарекс", "Бруниг", "Ксандр", "Дэлейн", "Делейн", "Делайна",
  "Аньвинтон", "Анвильтон", "Меллиокс", "Громвал", "Громовой Молот",
  "brothers",
];
const REQUIRED = ["Зерекс", "Геррик", "Ксанд", "Делайн", "Аньвильтон", "Мелиокс", "Громовая Наковальня"];

describe("единообразие имён", () => {
  it("в данных нет устаревших вариантов написания", () => {
    for (const name of FORBIDDEN) expect(DATA, name).not.toContain(name);
  });

  it("канонические формы присутствуют", () => {
    for (const name of REQUIRED) expect(DATA, name).toContain(name);
  });
});
