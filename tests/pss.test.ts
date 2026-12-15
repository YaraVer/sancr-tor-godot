import { describe, expect, it } from "vitest";
import questionnaire from "../data/psych/pss10.json";
import type { PSSQuestionnaire } from "../src/types/pss";
import { pssItemIds, scorePSS } from "../src/core/psych/pss";

const q = questionnaire as unknown as PSSQuestionnaire;
const ids = pssItemIds(q);
const answers = (value: number) => Object.fromEntries(ids.map((id) => [id, value]));

describe("PSS-10 по приложению Золотаревой", () => {
  it("содержит ровно пункты 1,2,3,6,7,8,9,10,11,14", () => {
    expect(ids).toEqual([1, 2, 3, 6, 7, 8, 9, 10, 11, 14]);
    expect(q.scoring.subscales.distress.items).toEqual([1, 2, 3, 8, 11, 14]);
    expect(q.scoring.subscales.coping.items).toEqual([6, 7, 9, 10]);
  });

  it("считает крайние значения", () => {
    expect(scorePSS(q, answers(0))).toEqual({ distress: 0, coping: 0, total: 16, complete: true });
    expect(scorePSS(q, answers(4))).toEqual({ distress: 24, coping: 16, total: 24 + 0, complete: true });
  });

  it("требует все десять ответов", () => {
    const partial = { ...answers(2) };
    delete partial[14];
    expect(scorePSS(q, partial).complete).toBe(false);
  });
});
