import type { ChoiceRecord, ChoiceTag } from "./types";

/**
 * Итог прохождения. Хранится локально, нужен только самой игре
 * (например, чтобы показать «поход завершён» в меню).
 */
export interface RunSummary {
  sessionId: string;
  missionId: string;
  startedAt: string;
  endedAt: string;
  endingId: string;
  endingTitle: string;
  /** Служебный индекс реакций. Игроку не показывается. */
  reactionIndex: number;
  dominantTone: ChoiceTag;
}

/**
 * Абстракция локального хранилища.
 * Реализация для Godot пишет в user://; тестовая — в память.
 * Сеть нигде не используется.
 */
export interface LocalStore {
  appendChoice(record: ChoiceRecord): void;
  appendRun(summary: RunSummary): void;
  readRuns(): RunSummary[];
  describeLocation(): string;
}

export class MemoryStore implements LocalStore {
  readonly choices: ChoiceRecord[] = [];
  readonly runs: RunSummary[] = [];

  appendChoice(record: ChoiceRecord): void {
    this.choices.push(record);
  }

  appendRun(summary: RunSummary): void {
    this.runs.push(summary);
  }

  readRuns(): RunSummary[] {
    return [...this.runs];
  }

  describeLocation(): string {
    return "memory";
  }
}
