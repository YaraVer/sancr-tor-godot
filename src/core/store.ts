import type { ChoiceRecord, ChoiceTag, GameEvent } from "./types";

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
  appendEvent(event: GameEvent): void;
  appendRun(summary: RunSummary): void;
  readRuns(): RunSummary[];
  readEvents(): GameEvent[];
  exportLog(): string;
  describeLocation(): string;
}

export class MemoryStore implements LocalStore {
  readonly choices: ChoiceRecord[] = [];
  readonly events: GameEvent[] = [];
  readonly runs: RunSummary[] = [];

  appendChoice(record: ChoiceRecord): void {
    this.choices.push(record);
  }

  appendEvent(event: GameEvent): void {
    this.events.push(event);
  }

  appendRun(summary: RunSummary): void {
    this.runs.push(summary);
  }

  readRuns(): RunSummary[] {
    return [...this.runs];
  }

  readEvents(): GameEvent[] {
    return [...this.events];
  }

  exportLog(): string {
    return [...this.choices, ...this.events].map((entry) => JSON.stringify(entry)).join("\n");
  }

  describeLocation(): string {
    return "memory";
  }
}
