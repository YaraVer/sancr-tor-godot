import { readdirSync, readFileSync, statSync } from "node:fs";
import { join } from "node:path";
import { describe, expect, it } from "vitest";
import { createObservation } from "../src/core/session/mode";
import { createSession } from "../src/core/choices";
import { loadMission } from "./helpers";

function sources(dir: string, base = dir): string[] {
  const result: string[] = [];
  for (const name of readdirSync(dir)) {
    const path = join(dir, name);
    if (statSync(path).isDirectory()) result.push(...sources(path, base));
    else if (name.endsWith(".ts")) result.push(path.replace(/\\/g, "/").replace(/^src\//, ""));
  }
  return result;
}

const files = sources("src", "src");
const code = new Map(files.map((file) => [file, readFileSync(join("src", file), "utf8")]));

function findAll(needle: string): string[] {
  return [...code.entries()].filter(([, text]) => text.includes(needle)).map(([file]) => file);
}

describe("приватность и режимы", () => {
  it("обычная игра не создаёт наблюдателя", () => {
    expect(createObservation("play")).toBeNull();
    const session = createSession(loadMission(), "play");
    expect(session.mode).toBe("play");
    expect(session.records).toEqual([]);
  });

  it("в исследовательском режиме наблюдатель есть, но он не пишет на диск", () => {
    const sink = createObservation("research");
    expect(sink).not.toBeNull();
    expect(() => sink?.add("E1", "e1-crypt")).not.toThrow();
  });

  it("в исходниках нет сети, буфера обмена и localStorage", () => {
    expect(findAll("clipboard_set")).toEqual([]);
    expect(findAll("HTTPRequest")).toEqual([]);
    expect(findAll("HTTPClient")).toEqual([]);
    expect(findAll("localStorage")).toEqual([]);
  });

  it("запись файлов разрешена только researchStore, удаление — только privacy", () => {
    expect(findAll("store_string").every((file) => file === "platform/researchStore.ts")).toBe(true);
    const fileWrites = findAll("FileAccess.open");
    expect(fileWrites.every((file) => ["platform/privacy.ts", "platform/data.ts", "platform/researchStore.ts"].includes(file))).toBe(true);
    expect(findAll("remove_absolute").every((file) => file === "platform/privacy.ts")).toBe(true);
  });

  it("случайность запрещена вне platform/order.ts", () => {
    const offenders = findAll("Math.random").filter((file) => file !== "platform/order.ts");
    expect(offenders).toEqual([]);
  });

  it("старые журналы перечислены только в privacy.ts", () => {
    expect(files).toContain("platform/privacy.ts");
    expect(code.get("platform/privacy.ts")).toContain("user://choice_log.jsonl");
    expect(code.get("platform/privacy.ts")).toContain("user://research/");
  });
});
