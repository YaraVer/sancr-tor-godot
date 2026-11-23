import { readFileSync } from "node:fs";
import { resolve } from "node:path";
import type {
  CharactersData,
  EndingsData,
  Mission,
  MissionIndex,
  UiStrings,
} from "../src/core/types";

export const dataDirectory = resolve(process.cwd(), "data");

export function readData<T>(name: string): T {
  return JSON.parse(readFileSync(resolve(dataDirectory, name), "utf8")) as T;
}

export function loadCharacters(): CharactersData {
  return readData<CharactersData>("characters.json");
}

export function loadEndings(): EndingsData {
  return readData<EndingsData>("endings.json");
}

export function loadMissionIndex(): MissionIndex {
  return readData<MissionIndex>("missions/index.json");
}

export function loadMission(): Mission {
  return readData<Mission>("missions/sancr-tor.json");
}

export function loadUi(): UiStrings {
  return readData<UiStrings>("ui.json");
}
