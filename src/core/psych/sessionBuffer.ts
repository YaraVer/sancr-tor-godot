/** Только память во время прохождения: без времени, идентификаторов и диска. */
export interface BufferEntry {
  situation: string;
  optionId: string;
  order: string[];
}

export class SessionBuffer {
  private readonly entries = new Map<string, BufferEntry>();

  add(situation: string, optionId: string, order: string[]): void {
    // Повторный выбор заменяет прежний для той же ситуации.
    this.entries.set(situation, { situation, optionId, order: [...order] });
  }

  all(): BufferEntry[] {
    return [...this.entries.values()].map((entry) => ({ ...entry, order: [...entry.order] }));
  }

  clear(): void {
    this.entries.clear();
  }
}
