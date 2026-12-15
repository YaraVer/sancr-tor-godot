import type { BufferEntry } from "./sessionBuffer";
import type { CodebookData } from "../types";

export interface AnalysisInput {
  records: BufferEntry[];
  available: Record<string, string[]>;
  labels: Record<string, string>;
  codebook: CodebookData;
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
  text: string;
}

export function analyze(input: AnalysisInput): AnalysisResult {
  const { codebook } = input;
  const t = codebook.thresholds;
  const totals = new Map<string, { n: number; m: number; examples: string[] }>();

  for (const code of Object.keys(codebook.categories)) {
    const situations = Object.keys(input.available).filter((situation) =>
      input.available[situation].some((optionId) => codebook.map[optionId] === code),
    );
    const m = situations.length;
    const chosen = input.records.filter((record) => codebook.map[record.optionId] === code && situations.includes(record.situation));
    totals.set(code, { n: chosen.length, m, examples: chosen.map((record) => input.labels[record.situation] ?? record.situation) });
  }

  const insufficient = Object.values(input.available).length < t.minSituations;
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
  let text: string;
  if (insufficient) text = codebook.texts.insufficient;
  else if (varied) text = codebook.texts.varied;
  else text = patterns.map((entry) => codebook.texts.pattern.replace("{examples}", entry.examples.join(", "))).join(" ");

  text += ` ${codebook.texts.disclaimer} ${codebook.texts.question}`;
  if (codebook.texts.supportContacts) text += ` ${codebook.texts.supportContacts}`;
  return { insufficient, varied, patterns, text };
}
