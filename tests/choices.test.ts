import { describe, expect, it } from "vitest";
import {
  applyChoice,
  createSession,
  dominantTone,
  letterKeyForTone,
  reactionIndex,
  serializeRecord,
  toneCounts,
} from "../src/core/choices";
import type { ChoiceRecord, Episode, Mission } from "../src/core/types";
import { loadMission } from "./helpers";

function synthetic(): { mission: Mission; episode: Episode } {
  const episode: Episode = {
    id: "T1",
    order: 1,
    title: "Тест",
    location: "Нигде",
    beats: [{ speaker: "narrator", text: "Тишина." }],
    choice: {
      id: "t1-choice",
      prompt: "Что делать?",
      options: [
        {
          id: "t1-a",
          tag: "C",
          label: "Собраться",
          outcome: "Собрались.",
          effects: { cohesion: 1 },
          flags: ["marked"],
        },
        {
          id: "t1-b",
          tag: "D",
          label: "Отступить",
          outcome: "Отступили.",
          effects: { cohesion: -1, time: 1 },
          flagsIf: [{ hasFlag: "marked", flags: ["lost"] }],
        },
        { id: "t1-c", tag: "G", label: "Пошутить", outcome: "Смех." },
      ],
    },
  };
  const mission: Mission = {
    id: "test",
    version: 1,
    title: "Тест",
    subtitle: "Тест",
    kind: "main",
    zone: "Тест",
    summary: "Тест",
    cast: [],
    episodes: [episode],
  };
  return { mission, episode };
}

describe("choices", () => {
  it("создаёт пустую сессию", () => {
    const { mission } = synthetic();
    const session = createSession(mission, "play", new Date("2026-01-01T00:00:00.000Z"));
    expect(session.missionId).toBe("test");
    expect(session.records).toHaveLength(0);
    expect(session.effects).toEqual({});
    expect(session.flags).toEqual([]);
    expect(session.episodeIndex).toBe(0);
    expect(session.startedAt).toBe("2026-01-01T00:00:00.000Z");
  });

  it("пишет выбор в лог и не мутирует исходную сессию", () => {
    const { mission, episode } = synthetic();
    const session = createSession(mission);
    const result = applyChoice(session, mission, episode, episode.choice.options[0], new Date("2026-02-02T10:00:00.000Z"));

    expect(session.records).toHaveLength(0);
    expect(result.session.records).toHaveLength(1);

    const record = result.record;
    expect(record.episodeId).toBe("T1");
    expect(record.episodeOrder).toBe(1);
    expect(record.choiceId).toBe("t1-choice");
    expect(record.optionId).toBe("t1-a");
    expect(record.tag).toBe("C");
    expect(record.t).toBe("2026-02-02T10:00:00.000Z");
    expect(record.effects).toEqual({ cohesion: 1 });
    expect(record.flags).toEqual(["marked"]);
    expect(JSON.parse(serializeRecord(record))).toEqual(record);
  });

  it("накапливает эффекты и условные флаги", () => {
    const { mission, episode } = synthetic();
    const first = applyChoice(createSession(mission), mission, episode, episode.choice.options[0]);
    const second = applyChoice(first.session, mission, episode, episode.choice.options[1]);

    expect(second.session.effects).toEqual({ cohesion: 0, time: 1 });
    expect(second.session.flags).toContain("marked");
    expect(second.session.flags).toContain("lost");
    expect(second.session.records).toHaveLength(2);
  });

  it("не дублирует флаги", () => {
    const { mission, episode } = synthetic();
    const first = applyChoice(createSession(mission), mission, episode, episode.choice.options[0]);
    const second = applyChoice(first.session, mission, episode, episode.choice.options[0]);
    expect(second.session.flags).toEqual(["marked"]);
  });

  it("отклоняет чужой миссии/эпизод/опцию", () => {
    const { mission, episode } = synthetic();
    const session = createSession(mission);
    const other = { ...mission, id: "other" };
    expect(() => applyChoice(session, other, episode, episode.choice.options[0])).toThrow(/mismatch/i);
    expect(() =>
      applyChoice(session, mission, { ...episode, id: "nope" }, episode.choice.options[0]),
    ).toThrow(/Unknown episode/);
    expect(() =>
      applyChoice(session, mission, episode, { ...episode.choice.options[0], id: "nope" }),
    ).toThrow(/Unknown option/);
  });

  it("считает тона, индекс и доминирующий тон", () => {
    const records = [
      { tag: "C" },
      { tag: "G" },
      { tag: "G" },
      { tag: "D" },
    ] as ChoiceRecord[];

    expect(toneCounts(records)).toEqual({ D: 1, C: 1, G: 2 });
    expect(reactionIndex(records)).toBe(0 + 1 + 1 + 2);
    expect(reactionIndex(records, { C: 0, G: 1, D: 2 })).toBe(4);
    expect(dominantTone(records)).toBe("G");
  });

  it("при равенстве или пустом логе даёт смешанный тон", () => {
    expect(dominantTone([])).toBe("G");
    expect(dominantTone([{ tag: "C" }, { tag: "D" }] as ChoiceRecord[])).toBe("G");
  });

  it("сопоставляет тон письму", () => {
    expect(letterKeyForTone("C")).toBe("coping");
    expect(letterKeyForTone("D")).toBe("avoidant");
    expect(letterKeyForTone("G")).toBe("mixed");
  });

  it("проходит реальную миссию и пишет по записи на эпизод", () => {
    const mission = loadMission();
    let session = createSession(mission);
    for (const episode of mission.episodes) {
      session = applyChoice(session, mission, episode, episode.choice.options[0]).session;
    }
    expect(session.records).toHaveLength(10);
    expect(session.records.map((record) => record.episodeOrder)).toEqual([1, 2, 3, 4, 5, 6, 7, 8, 9, 10]);
    expect(session.flags).toContain("gorm_lost");
  });
});
