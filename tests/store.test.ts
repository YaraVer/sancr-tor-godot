import { describe, expect, it } from "vitest";
import { MemoryStore, type RunSummary } from "../src/core/store";
import { createSession } from "../src/core/choices";
import { loadMission } from "./helpers";

const summary: RunSummary = {
  sessionId: "s1",
  missionId: "sancr-tor",
  startedAt: "2026-01-01T00:00:00.000Z",
  endedAt: "2026-01-02T00:00:00.000Z",
  endingId: "thaw",
  endingTitle: "Оттепель",
  reactionIndex: 3,
  dominantTone: "C",
};

describe("локальное хранилище", () => {
  it("накапливает итоги и не отдаёт внутренний массив", () => {
    const store = new MemoryStore();
    store.appendRun(summary);
    const runs = store.readRuns();
    expect(runs).toEqual([summary]);

    runs.pop();
    expect(store.readRuns()).toHaveLength(1);
    expect(store.describeLocation()).toBe("memory");
  });

  it("пишет каждую запись выбора", () => {
    const mission = loadMission();
    const session = createSession(mission);
    const store = new MemoryStore();

    for (const episode of mission.episodes) {
      const option = episode.choice.options.find((entry) => entry.tag === "G")!;
      store.appendChoice({
        t: "2026-01-01T00:00:00.000Z",
        sessionId: session.id,
        missionId: mission.id,
        episodeId: episode.id,
        episodeOrder: episode.order,
        choiceId: episode.choice.id,
        optionId: option.id,
        tag: option.tag,
        effects: option.effects ?? {},
        flags: option.flags ?? [],
      });
    }

    expect(store.choices).toHaveLength(10);
    expect(store.choices[0].tag).toBe("G");
    expect(store.choices[9].episodeOrder).toBe(10);
  });
});
