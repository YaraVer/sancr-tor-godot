import type { ArchetypesData, CodebookData, Mission } from "../types";

export interface ValidationIssue {
  path: string;
  message: string;
}

export function validateCodebook(codebook: CodebookData, mission: Mission): ValidationIssue[] {
  const issues: ValidationIssue[] = [];
  const codes = Object.keys(codebook.categories);
  const optionIds = mission.episodes.flatMap((episode) => episode.choice.options.map((option) => option.id));
  const mapped = Object.keys(codebook.map);

  for (const id of optionIds) {
    const code = codebook.map[id];
    if (!code) issues.push({ path: `map.${id}`, message: "нет кода" });
    else if (!codes.includes(code)) issues.push({ path: `map.${id}`, message: `неизвестный код ${code}` });
  }
  for (const id of mapped) {
    if (!optionIds.includes(id)) issues.push({ path: `map.${id}`, message: "лишний ключ" });
  }
  for (const id of codebook.lowConfidence) {
    if (!mapped.includes(id)) issues.push({ path: `lowConfidence.${id}`, message: "нет в map" });
  }

  const t = codebook.thresholds;
  if (t.minAvailability < 1) issues.push({ path: "thresholds.minAvailability", message: "должно быть ≥ 1" });
  if (t.minN < 1) issues.push({ path: "thresholds.minN", message: "должно быть ≥ 1" });
  if (t.minP <= 0 || t.minP > 1) issues.push({ path: "thresholds.minP", message: "должно быть в (0,1]" });
  if (t.maxPatterns < 1) issues.push({ path: "thresholds.maxPatterns", message: "должно быть ≥ 1" });
  if (t.minSituations < 1) issues.push({ path: "thresholds.minSituations", message: "должно быть ≥ 1" });
  if (codebook.status !== "draft" && codebook.status !== "approved") {
    issues.push({ path: "status", message: "неизвестный статус" });
  }
  for (const key of ["pattern", "varied", "insufficient", "disclaimer", "question"]) {
    if (!codebook.texts[key]) issues.push({ path: `texts.${key}`, message: "пустой текст" });
  }
  return issues;
}

export function validateArchetypes(data: ArchetypesData): ValidationIssue[] {
  const issues: ValidationIssue[] = [];
  if (data.status !== "draft" && data.status !== "approved") {
    issues.push({ path: "status", message: "неизвестный статус" });
  }
  const ids = new Set<string>();
  for (const [index, entry] of data.archetypes.entries()) {
    const path = `archetypes[${index}]`;
    if (ids.has(entry.id)) issues.push({ path: `${path}.id`, message: "дубликат" });
    ids.add(entry.id);
    for (const key of ["name", "lead", "support", "want", "fear", "shadow", "evidence", "growth"] as const) {
      if (!entry[key]) issues.push({ path: `${path}.${key}`, message: "пусто" });
    }
    if (!["high", "medium", "low"].includes(entry.confidence)) {
      issues.push({ path: `${path}.confidence`, message: "неизвестная уверенность" });
    }
  }
  return issues;
}
