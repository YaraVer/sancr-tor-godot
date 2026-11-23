import { readdirSync } from "node:fs";
import { describe, expect, it } from "vitest";
import {
  validateCharacters,
  validateEndings,
  validateMission,
  validateMissionIndex,
} from "../src/core/mission";
import { tr } from "../src/core/ui";
import { dataDirectory, loadCharacters, loadEndings, loadMission, loadMissionIndex, loadUi } from "./helpers";

describe("данные миссии", () => {
  const characters = loadCharacters();
  const index = loadMissionIndex();
  const mission = loadMission();
  const endings = loadEndings();

  it("проходят валидацию схемы", () => {
    expect(validateCharacters(characters)).toEqual([]);
    expect(validateMissionIndex(index)).toEqual([]);
    expect(validateEndings(endings)).toEqual([]);
    expect(validateMission(mission, characters)).toEqual([]);
  });

  it("содержат 10 пронумерованных эпизодов", () => {
    expect(mission.episodes).toHaveLength(10);
    expect(mission.episodes.map((episode) => episode.order)).toEqual([1, 2, 3, 4, 5, 6, 7, 8, 9, 10]);
    expect(new Set(mission.episodes.map((episode) => episode.id)).size).toBe(10);
  });

  it("в каждом эпизоде три варианта с разными реакциями", () => {
    for (const episode of mission.episodes) {
      expect(episode.choice.options).toHaveLength(3);
      expect(new Set(episode.choice.options.map((option) => option.tag))).toEqual(new Set(["D", "C", "G"]));
      expect(episode.beats.length).toBeGreaterThanOrEqual(3);
      for (const beat of episode.beats) {
        expect(beat.text.trim().length).toBeGreaterThan(0);
        expect(beat.speaker).not.toBe("");
      }
    }
  });

  it("опирается только на известных персонажей", () => {
    const ids = new Set(characters.characters.map((character) => character.id));
    for (const id of mission.cast) expect(ids.has(id)).toBe(true);
    for (const episode of mission.episodes) {
      for (const beat of episode.beats) {
        if (beat.speaker !== "narrator" && beat.speaker !== "voice") {
          expect(ids.has(beat.speaker)).toBe(true);
        }
      }
    }
  });

  it("ловит дубли метки и сломанный порядок", () => {
    const broken = structuredClone(mission);
    broken.episodes[0].choice.options[1].tag = broken.episodes[0].choice.options[0].tag;
    expect(validateMission(broken, characters).some((issue) => /duplicate tag/.test(issue.message))).toBe(true);

    const reordered = structuredClone(mission);
    reordered.episodes[1].order = 1;
    expect(validateMission(reordered, characters).some((issue) => /expected order/.test(issue.message))).toBe(true);
  });

  it("индекс миссии указывает на существующий файл", () => {
    expect(index.missions).toHaveLength(1);
    expect(index.missions[0].file).toBe("sancr-tor.json");
    expect(index.missions[0].id).toBe(mission.id);
  });
});

describe("строки интерфейса", () => {
  const ui = loadUi();

  it("доставляет все нужные ключи", () => {
    for (const key of [
      "app.title",
      "app.epigraph",
      "menu.start",
      "mission.choose",
      "debrief.heading",
      "debrief.letter",
      "about.body",
      "common.back",
    ]) {
      expect(tr(ui as unknown as Record<string, unknown>, key)).not.toBe(key);
    }
  });

  it("возвращает сам ключ, если строки нет", () => {
    expect(tr(ui as unknown as Record<string, unknown>, "missing.key")).toBe("missing.key");
  });
});

describe("настольная версия без опросников", () => {
  it("в данных нет PSS-10 и полей опросника", () => {
    const files = readdirSync(dataDirectory).filter((name) => name.endsWith(".json"));
    expect(files.some((name) => /pss/i.test(name))).toBe(false);

    const raw = JSON.stringify({
      ui: loadUi(),
      mission: loadMission(),
      endings: loadEndings(),
      characters: loadCharacters(),
      index: loadMissionIndex(),
    });
    expect(raw).not.toMatch(/pss/i);
    expect(raw).not.toMatch(/опросник/i);
    expect(loadUi()).not.toHaveProperty("pss");
  });
});
