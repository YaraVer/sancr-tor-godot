import type { BufferEntry } from "./sessionBuffer";
import type { CodebookData, PrologueMapData } from "../types";

export interface AnalysisInput {
  records: BufferEntry[];
  available?: Record<string, string[]>;
  labels: Record<string, string>;
  codebook: CodebookData;
  /** Разметка пролога: слой А кодируется, слой Б описывается без долей и порогов. */
  prologueMap?: PrologueMapData;
}

export interface Pattern {
  code: string;
  name: string;
  examples: string[];
  count: number;
  availability: number;
  p: number;
}

export interface AnalysisResult {
  insufficient: boolean;
  varied: boolean;
  patterns: Pattern[];
  /** Описания поступков слоя Б — без чисел, долей и оценок. */
  actions: string[];
  text: string;
}

export function analyze(input: AnalysisInput): AnalysisResult {
  const { codebook, prologueMap } = input;
  const t = codebook.thresholds;
  const codeOf = (optionId: string): string | undefined =>
    codebook.map[optionId] ?? prologueMap?.layerA[optionId];

  // Доступность берём из фактически показанного порядка кнопок,
  // а не из полного списка вариантов: закрытые условиями варианты не учитываются.
  const availability = new Map<string, string[]>();
  for (const [situation, options] of Object.entries(input.available ?? {})) {
    availability.set(situation, [...new Set(options.map(codeOf).filter(Boolean) as string[])]);
  }
  for (const record of input.records) {
    if (!record.order || record.order.length === 0) continue;
    const codes = [...new Set(record.order.map(codeOf).filter(Boolean) as string[])];
    availability.set(record.situation, codes);
  }

  const totals = new Map<string, { n: number; m: number; examples: string[] }>();
  for (const code of Object.keys(codebook.categories)) {
    const situations = [...availability.entries()]
      .filter(([, codes]) => codes.includes(code))
      .map(([situation]) => situation);
    const chosen = input.records.filter(
      (record) => codeOf(record.optionId) === code && situations.includes(record.situation),
    );
    totals.set(code, {
      n: chosen.length,
      m: situations.length,
      examples: chosen.map((record) => input.labels[record.situation] ?? record.situation),
    });
  }

  const insufficient = availability.size < t.minSituations;
  const patterns = [...totals.entries()]
    .map(([code, value]) => ({
      code,
      name: codebook.categories[code].name,
      examples: value.examples,
      count: value.n,
      availability: value.m,
      p: value.m > 0 ? value.n / value.m : 0,
    }))
    .filter((entry) => entry.availability >= t.minAvailability && entry.count >= t.minN && entry.p >= t.minP)
    .sort((a, b) => b.p - a.p || b.count - a.count)
    .slice(0, t.maxPatterns);

  const varied = patterns.length === 0;
  const actions = input.records
    .map((record) => prologueMap?.layerB[record.optionId])
    .filter((value): value is string => Boolean(value));

  let text: string;
  if (insufficient) text = codebook.texts.insufficient;
  else if (varied) text = codebook.texts.varied;
  else text = patterns.map((entry) => codebook.texts.pattern.replace("{examples}", entry.examples.join(", "))).join(" ");

  if (actions.length > 0) {
    text += ` ${actions.join(". ")}.`;
    if (codebook.texts.prologueDisclaimer) text += ` ${codebook.texts.prologueDisclaimer}`;
  }
  text += ` ${codebook.texts.disclaimer} ${codebook.texts.question}`;
  if (codebook.texts.supportContacts) text += ` ${codebook.texts.supportContacts}`;

  return { insufficient, varied, patterns, actions, text };
}
