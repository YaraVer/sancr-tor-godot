import { describe, expect, it } from "vitest";
import checksJson from "../data/checks.json";
import type { ChecksData, StoryOption } from "../src/types/story";
import { evaluateCheck } from "../src/core/checks";
import { loadMission } from "./helpers";

const checks = checksJson as unknown as ChecksData;
const mission = loadMission();

function withEffects(base: Record<string, number>, option: StoryOption): Record<string, number> {
  const next = { ...base };
  for (const [key, value] of Object.entries(option.effects ?? {})) next[key] = (next[key] ?? 0) + value;
  return next;
}

/** Все комбинации вариантов до указанного эпизода. */
function effectsBefore(episodeIndex: number): Array<Record<string, number>> {
  const states: Array<Record<string, number>> = [{}];
  for (let i = 0; i < episodeIndex; i += 1) {
    const next: Array<Record<string, number>> = [];
    for (const state of states) {
      for (const option of mission.episodes[i].choice.options) next.push(withEffects(state, option));
    }
    states.splice(0, states.length, ...next);
  }
  return states;
}

describe("проверки без случайности", () => {
  it("у всех проверок корректное условие", () => {
    expect(checks.checks).toHaveLength(4);
    for (const check of checks.checks) {
      expect(check.requires.resource).toBeTruthy();
      expect(check.requires.min).toBeGreaterThanOrEqual(0);
      expect(mission.episodes.some((episode) => episode.check === check.id)).toBe(true);
    }
  });

  it("достижимы оба исхода каждой проверки", () => {
    for (const check of checks.checks) {
      const index = mission.episodes.findIndex((episode) => episode.check === check.id);
      expect(index).toBeGreaterThanOrEqual(0);
      const results = new Set(effectsBefore(index).map((effects) => evaluateCheck(check, effects)));
      expect([...results].sort(), check.id).toEqual([false, true]);
    }
  });

  it("результат проверки детерминирован", () => {
    const check = checks.checks[0];
    expect(evaluateCheck(check, { [check.requires.resource]: check.requires.min - 1 })).toBe(false);
    expect(evaluateCheck(check, { [check.requires.resource]: check.requires.min })).toBe(true);
    expect(evaluateCheck(check, { [check.requires.resource]: check.requires.min + 5 })).toBe(true);
    expect(evaluateCheck(check, {})).toBe(false);
  });
});
