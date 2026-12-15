import { readdirSync, readFileSync, statSync } from "node:fs";
import { join } from "node:path";
import { describe, expect, it } from "vitest";
import archetypes from "../data/authoring/archetypes.json";
import codebook from "../data/psych/codebook.json";
import type { ArchetypesData, CodebookData } from "../src/types/story";
import { validateArchetypes, validateCodebook } from "../src/core/psych/validate";
import { loadMission } from "./helpers";

function tsFiles(dir: string): string[] {
  const result: string[] = [];
  for (const name of readdirSync(dir)) {
    const path = join(dir, name);
    if (statSync(path).isDirectory()) result.push(...tsFiles(path));
    else if (name.endsWith(".ts")) result.push(path.replace(/\\/g, "/"));
  }
  return result;
}

describe("кодировочная книга", () => {
  const book = codebook as unknown as CodebookData;

  it("покрывает ровно все варианты E1–E10", () => {
    expect(validateCodebook(book, loadMission())).toEqual([]);
    expect(Object.keys(book.map)).toHaveLength(30);
    expect(book.status).toBe("draft");
  });

  it("низкая уверенность не повышена", () => {
    for (const id of book.lowConfidence) expect(Object.keys(book.map)).toContain(id);
    expect(book.lowConfidence).toContain("e1-doubt");
    expect(book.lowConfidence).toContain("e10-retreat");
  });
});

describe("профили персонажей", () => {
  const data = archetypes as unknown as ArchetypesData;

  it("проходят валидацию и остаются черновиком", () => {
    expect(validateArchetypes(data)).toEqual([]);
    expect(data.status).toBe("draft");
    expect(data.archetypes.find((entry) => entry.id === "lars")?.confidence).toBe("low");
    expect(data.archetypes.find((entry) => entry.id === "hillmi")?.confidence).toBe("low");
  });

  it("игровой код не читает авторские профили", () => {
    const runtime = tsFiles("src").filter((file) => !file.includes("core/psych"));
    const offenders = runtime.filter((file) => readFileSync(file, "utf8").includes("archetypes.json"));
    expect(offenders).toEqual([]);
  });
});
