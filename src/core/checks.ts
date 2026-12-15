import type { CheckSpec } from "./types";

/** Детерминированная проверка по ресурсу: никаких бросков и случайности. */
export function evaluateCheck(spec: CheckSpec, effects: Record<string, number>): boolean {
  return (effects[spec.requires.resource] ?? 0) >= spec.requires.min;
}

export function conditionText(spec: CheckSpec, labels: Record<string, string>): string {
  const resource = labels[spec.requires.resource] ?? spec.requires.resource;
  return `${resource} ≥ ${spec.requires.min}`;
}
