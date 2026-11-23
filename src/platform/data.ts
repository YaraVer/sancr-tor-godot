import { FileAccess } from "godot";
import type {
  CharactersData,
  EndingsData,
  Mission,
  MissionIndex,
  UiStrings,
} from "../core/types";
import {
  validateCharacters,
  validateEndings,
  validateMission,
  validateMissionIndex,
  type ValidationIssue,
} from "../core/mission";

export interface GameData {
  ui: UiStrings;
  characters: CharactersData;
  missionIndex: MissionIndex;
  missions: Record<string, Mission>;
  endings: EndingsData;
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

    errors.push(...formatIssues("characters", validateCharacters(characters)));
    errors.push(...formatIssues("missions/index", validateMissionIndex(missionIndex)));
    errors.push(...formatIssues("endings", validateEndings(endings)));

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
      data: { ui, characters, missionIndex, missions, endings },
    };
  } catch (error) {
    return { errors: [...errors, String(error)] };
  }
}
