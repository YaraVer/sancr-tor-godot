import { readdirSync } from "node:fs";
import { describe, expect, it } from "vitest";
import {
  validateCharacters,
  validateEndings,
  validateMission,
  validateMissionIndex,
} from "../src/core/mission";
import { tr } from "../src/core/ui";
import type { ChecksData, WorldData } from "../src/core/types";
import type { BattleDef, UnitDef } from "../src/core/combat";
import {
  dataDirectory,
  loadCharacters,
  loadEndings,
  loadMission,
  loadMissionIndex,
  loadUi,
  readData,
} from "./helpers";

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
      "menu.play",
      "menu.research",
      "menu.researchNote",
      "mission.choose",
      "debrief.heading",
      "debrief.letter",
      "about.body",
      "common.back",
      "menu.map",
      "map.heading",
      "mission.battle",
      "mission.check",
      "mission.checkCondition",
    ]) {
      expect(tr(ui as unknown as Record<string, unknown>, key)).not.toBe(key);
    }
  });

  it("возвращает сам ключ, если строки нет", () => {
    expect(tr(ui as unknown as Record<string, unknown>, "missing.key")).toBe("missing.key");
  });
});

describe("механики из prototype.html без PSS", () => {
  const mission = loadMission();
  const checks = readData<ChecksData>("checks.json");
  const world = readData<WorldData>("world.json");
  const combat = readData<{ version: number; units: Record<string, UnitDef>; battles: BattleDef[] }>("combat.json");

  it("проверки и бои из миссии существуют в данных", () => {
    const checkIds = new Set(checks.checks.map((check) => check.id));
    const battleIds = new Set(combat.battles.map((battle) => battle.id));
    for (const episode of mission.episodes) {
      if (episode.check) expect(checkIds.has(episode.check)).toBe(true);
      if (episode.encounter) expect(battleIds.has(episode.encounter)).toBe(true);
    }
    for (const check of checks.checks) {
      for (const effect of [check.onSuccess.effects, check.onFailure.effects]) {
        for (const key of Object.keys(effect)) expect(["faith", "cohesion", "frost"]).toContain(key);
      }
    }
  });

  it("карты имеют размер 10×20, а маркеры указывают на реальные эпизоды", () => {
    expect(world.zones).toHaveLength(3);
    const episodeIds = new Set(mission.episodes.map((episode) => episode.id));
    for (const zone of world.zones) {
      expect(zone.map).toHaveLength(10);
      for (const row of zone.map) expect(row).toHaveLength(20);
      for (const marker of zone.markers) expect(episodeIds.has(marker.episode)).toBe(true);
    }
  });

  it("бои ссылаются только на известные типы юнитов", () => {
    for (const battle of combat.battles) {
      for (const unit of [...battle.party, ...battle.enemies]) {
        expect(combat.units[unit.kind]).toBeDefined();
      }
    }
    expect(combat.battles.some((battle) => battle.objective === "capture")).toBe(true);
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
      checks: readData("checks.json"),
      world: readData("world.json"),
      combat: readData("combat.json"),
    });
    expect(raw).not.toMatch(/pss/i);
    expect(raw).not.toMatch(/опросник/i);
    expect(loadUi()).not.toHaveProperty("pss");
  });
});
