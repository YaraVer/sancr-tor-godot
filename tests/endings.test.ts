import { describe, expect, it } from "vitest";
import {
  buildMissionResult,
  letterForResult,
  resolveLosses,
  selectEnding,
  tagLabel,
} from "../src/core/endings";
import type { ChoiceRecord, MissionSession } from "../src/core/types";
import { createSession } from "../src/core/choices";
import { loadEndings, loadMission } from "./helpers";

function recordsFor(tags: Array<"C" | "G" | "D">): ChoiceRecord[] {
  return tags.map((tag, index) => ({
    t: "2026-01-01T00:00:00.000Z",
    sessionId: "s1",
    missionId: "test",
    episodeId: `E${index + 1}`,
    episodeOrder: index + 1,
    choiceId: "c",
    optionId: "o",
    tag,
    effects: {},
    flags: [],
  }));
}

describe("endings", () => {
  const data = loadEndings();

  it("выбирает концовку по границам диапазона", () => {
    expect(selectEnding(0, data).id).toBe("thaw");
    expect(selectEnding(6, data).id).toBe("thaw");
    expect(selectEnding(7, data).id).toBe("grey-water");
    expect(selectEnding(13, data).id).toBe("grey-water");
    expect(selectEnding(14, data).id).toBe("frost");
    expect(selectEnding(20, data).id).toBe("frost");
  });

  it("провал противостояния ведёт к Инею", () => {
    expect(selectEnding(2, data, ["confrontation_failed"]).id).toBe("frost");
  });

  it("падает на индексе вне диапазона", () => {
    expect(() => selectEnding(21, data)).toThrow(/No ending/);
  });

  it("потери с requiresFlag появляются только при флаге", () => {
    const session = { flags: [] } as MissionSession;
    const frost = data.endings.find((ending) => ending.id === "frost")!;
    expect(resolveLosses(frost, session)).toEqual(["Арн, гвардеец"]);
    expect(resolveLosses(frost, { flags: ["gorm_lost"] } as MissionSession)).toEqual([
      "Горм, сын Дори",
      "Арн, гвардеец",
    ]);
  });

  it("строит итог похода из сессии", () => {
    const mission = loadMission();
    const session: MissionSession = {
      ...createSession(mission),
      records: recordsFor(["C", "C", "C", "C", "C", "C", "C", "C", "C", "C"]),
    };
    const result = buildMissionResult(session, data);
    expect(result.reactionIndex).toBe(0);
    expect(result.endingId).toBe("thaw");
    expect(result.dominantTone).toBe("C");
    expect(result.toneCounts).toEqual({ D: 0, C: 10, G: 0 });
  });

  it("письмо зависит от доминирующего тона", () => {
    const mission = loadMission();
    const makeResult = (tags: Array<"C" | "G" | "D">) =>
      buildMissionResult({ ...createSession(mission), records: recordsFor(tags) }, data);

    expect(letterForResult(makeResult(["C", "C"]), data)).toBe(data.letters.coping);
    expect(letterForResult(makeResult(["D", "D"]), data)).toBe(data.letters.avoidant);
    expect(letterForResult(makeResult(["G", "G"]), data)).toBe(data.letters.mixed);
  });

  it("служебные метки не являются игровым текстом", () => {
    expect(tagLabel("C")).toBe("coping");
    expect(tagLabel("D")).toBe("avoidant");
    expect(tagLabel("G")).toBe("mixed");
  });
});
