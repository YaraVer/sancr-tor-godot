/** Два входа в игру. В research запись наблюдений создаётся отдельно (P3). */
export type GameMode = 'play' | 'research';

export interface ObservationSink {
  add(situation: string, optionId: string): void;
}

/**
 * В обычной игре наблюдателя нет вообще: данные не создаются,
 * чтобы потом их «удалить». Пустая реализация намеренно не возвращается.
 */
export function createObservation(mode: GameMode): ObservationSink | null {
  if (mode === 'play') return null;
  return { add: () => undefined };
}
