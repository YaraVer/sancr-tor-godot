import type { PSSQuestionnaire } from "../types/pss";

export interface PSSScores {
  distress: number;
  coping: number;
  total: number;
  complete: boolean;
}

export function scorePSS(questionnaire: PSSQuestionnaire, answers: Record<number, number>): PSSScores {
  const direct = questionnaire.scoring.subscales.distress.items;
  const reverse = questionnaire.scoring.subscales.coping.items;
  const all = [...direct, ...reverse];
  const complete = all.every((id) => Number.isInteger(answers[id]) && answers[id] >= 0 && answers[id] <= 4);
  const distress = direct.reduce((sum, id) => sum + (answers[id] ?? 0), 0);
  const coping = reverse.reduce((sum, id) => sum + (answers[id] ?? 0), 0);
  const total = distress + (16 - coping);
  return { distress, coping, total, complete };
}

export function pssItemIds(questionnaire: PSSQuestionnaire): number[] {
  return questionnaire.items.map((item) => item.id);
}
