import { FileAccess } from "godot";
import type { BattleDef, UnitDef } from "../core/combat";
import type {
  CharactersData,
  ChecksData,
  CodebookData,
  EndingsData,
  Mission,
  MissionIndex,
  UiStrings,
  WorldData,
} from "../core/types";
import type { PSSQuestionnaire } from "../core/types/pss";
import type { DialogueNode, PrologueMapData } from "../core/types";
import {
  validateCharacters,
  validateEndings,
  validateMission,
  validateMissionIndex,
  type ValidationIssue,
} from "../core/mission";

export interface CombatData {
  version: number;
  units: Record<string, UnitDef>;
  battles: BattleDef[];
}

export interface GameData {
  ui: UiStrings;
  characters: CharactersData;
  missionIndex: MissionIndex;
  missions: Record<string, Mission>;
  endings: EndingsData;
  checks: ChecksData;
  world: WorldData;
  combat: CombatData;
  pss: PSSQuestionnaire;
  codebook: CodebookData;
  prologueMap: PrologueMapData;
}

export interface LoadResult {
  data?: GameData;
  errors: string[];
}

export function loadJson<T>(path: string): T {
  const file = FileAccess.open(path, 1);
  if (!file) {
    throw new Error(`Не удалось открыть ${path}`);
  }
  const text = file.get_as_text();
  file.close();
  try {
    return JSON.parse(text) as T;
  } catch (error) {
    throw new Error(`Некорректный JSON: ${path} (${String(error)})`);
  }
}

function formatIssues(source: string, issues: ValidationIssue[]): string[] {
  return issues.map((issue) => `${source}:${issue.path} — ${issue.message}`);
}

export function loadGameData(): LoadResult {
  const errors: string[] = [];
  try {
    const ui = loadJson<UiStrings>("res://data/ui.json");
    const characters = loadJson<CharactersData>("res://data/characters.json");
    const missionIndex = loadJson<MissionIndex>("res://data/missions/index.json");
    const endings = loadJson<EndingsData>("res://data/endings.json");
    const checks = loadJson<ChecksData>("res://data/checks.json");
    const world = loadJson<WorldData>("res://data/world.json");
    const combat = loadJson<CombatData>("res://data/combat.json");
    const pss = loadJson<PSSQuestionnaire>("res://data/psych/pss10.json");
    const codebook = loadJson<CodebookData>("res://data/psych/codebook.json");
    const prologue = loadJson<GameData["prologue"]>("res://data/missions/prologue.json");
    const prologueMap = loadJson<PrologueMapData>("res://data/psych/prologueMap.json");

    errors.push(...formatIssues("characters", validateCharacters(characters)));
    errors.push(...formatIssues("missions/index", validateMissionIndex(missionIndex)));
    errors.push(...formatIssues("endings", validateEndings(endings)));

    if (!Array.isArray(checks.checks)) errors.push("checks: проверки должны быть массивом");
    if (!Array.isArray(world.zones) || world.zones.length === 0) errors.push("world: нет зон");
    if (!Array.isArray(combat.battles) || combat.battles.length === 0) errors.push("combat: нет боёв");
    if (!combat.units || typeof combat.units !== "object") errors.push("combat: нет таблицы юнитов");
    if (!Array.isArray(pss.items) || pss.items.length !== 10) errors.push("pss10: ожидается 10 пунктов");
    if (!codebook.map || Object.keys(codebook.map).length === 0) errors.push("codebook: пустая книга");
    if (!Array.isArray(prologue.nodes) || prologue.nodes.length === 0) errors.push("prologue: нет узлов");
    if (!prologueMap.layerA || !prologueMap.layerB) errors.push("prologueMap: нет слоёв");

    const missions: Record<string, Mission> = {};
    for (const entry of missionIndex.missions) {
      if (!entry.available) continue;
      try {
        const mission = loadJson<Mission>(`res://data/missions/${entry.file}`);
        missions[mission.id] = mission;
        errors.push(...formatIssues(`mission:${mission.id}`, validateMission(mission, characters)));
        if (mission.id !== entry.id) {
          errors.push(`missions/index:${entry.id} — id не совпадает с файлом (${mission.id})`);
        }
      } catch (error) {
        errors.push(`mission:${entry.id} — ${String(error)}`);
      }
    }

    if (errors.length > 0) return { errors };
    return {
      errors: [],
      data: { ui, characters, missionIndex, missions, endings, checks, world, combat, pss, codebook, prologue, prologueMap },
    };
  } catch (error) {
    return { errors: [...errors, String(error)] };
  }
}
