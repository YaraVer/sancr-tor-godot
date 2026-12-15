/**
 * Единственное место, где допустима случайность: уравновешивание порядка
 * кнопок в исследовательском режиме. В логику итогов она не входит.
 */
export function balancedOrder(options: string[], rng: () => number = Math.random): string[] {
  const result = [...options];
  for (let i = result.length - 1; i > 0; i -= 1) {
    const j = Math.floor(rng() * (i + 1));
    [result[i], result[j]] = [result[j], result[i]];
  }
  return result;
}

export function randomFileName(rng: () => number = Math.random): string {
  return `r${Math.floor(rng() * 1e12).toString(36)}`;
}
