import type {
  CharactersData,
  ChoiceOption,
  EndingsData,
  Mission,
  MissionIndex,
} from "./types";

export interface ValidationIssue {
  path: string;
  message: string;
}

function isText(value: unknown): value is string {
  return typeof value === "string" && value.trim().length > 0;
}

export function validateCharacters(data: CharactersData): ValidationIssue[] {
  const issues: ValidationIssue[] = [];
  if (!Array.isArray(data.characters) || data.characters.length === 0) {
    issues.push({ path: "characters", message: "no characters" });
    return issues;
  }
  const ids = new Set<string>();
  data.characters.forEach((character, index) => {
    const path = `characters[${index}]`;
    if (!isText(character.id)) issues.push({ path: `${path}.id`, message: "empty id" });
    if (ids.has(character.id)) issues.push({ path: `${path}.id`, message: `duplicate id ${character.id}` });
    ids.add(character.id);
    for (const key of ["name", "shortName", "role", "figure"] as const) {
      if (!isText(character[key])) issues.push({ path: `${path}.${key}`, message: "empty value" });
    }
    const palette = character.palette;
    if (!palette || typeof palette !== "object") {
      issues.push({ path: `${path}.palette`, message: "missing palette" });
    } else {
      for (const key of ["cloak", "cloth", "skin", "hair", "accent", "metal"] as const) {
        if (!isText(palette[key])) issues.push({ path: `${path}.palette.${key}`, message: "empty color" });
      }
    }
  });
  return issues;
}

export function validateMissionIndex(data: MissionIndex): ValidationIssue[] {
  const issues: ValidationIssue[] = [];
  if (!Array.isArray(data.missions) || data.missions.length === 0) {
    issues.push({ path: "missions", message: "no missions" });
    return issues;
  }
  const ids = new Set<string>();
  data.missions.forEach((mission, index) => {
    const path = `missions[${index}]`;
    if (!isText(mission.id)) issues.push({ path: `${path}.id`, message: "empty id" });
    if (ids.has(mission.id)) issues.push({ path: `${path}.id`, message: `duplicate id ${mission.id}` });
    ids.add(mission.id);
    if (!isText(mission.file)) issues.push({ path: `${path}.file`, message: "empty file" });
    if (!isText(mission.title)) issues.push({ path: `${path}.title`, message: "empty title" });
  });
  return issues;
}

export function resolveOutcome(option: ChoiceOption, flags: string[]): string {
  for (const conditional of option.outcomeIf ?? []) {
    if (flags.includes(conditional.hasFlag)) return conditional.outcome;
  }
  return option.outcome;
}

export function validateMission(mission: Mission, characters: CharactersData): ValidationIssue[] {
  const issues: ValidationIssue[] = [];
  const characterIds = new Set(characters.characters.map((character) => character.id));

  for (const key of ["id", "title", "subtitle", "zone", "summary"] as const) {
    if (!isText(mission[key])) issues.push({ path: key, message: "empty value" });
  }
  if (!Array.isArray(mission.episodes) || mission.episodes.length === 0) {
    issues.push({ path: "episodes", message: "no episodes" });
    return issues;
  }

  for (const castId of mission.cast) {
    if (!characterIds.has(castId)) issues.push({ path: "cast", message: `unknown character ${castId}` });
  }

  const episodeIds = new Set<string>();
  const orders = new Set<number>();

  mission.episodes.forEach((episode, episodeIndex) => {
    const path = `episodes[${episodeIndex}]`;
    for (const key of ["id", "title", "location"] as const) {
      if (!isText(episode[key])) issues.push({ path: `${path}.${key}`, message: "empty value" });
    }
    if (episodeIds.has(episode.id)) issues.push({ path: `${path}.id`, message: `duplicate ${episode.id}` });
    episodeIds.add(episode.id);

    if (!Number.isInteger(episode.order) || episode.order < 1) {
      issues.push({ path: `${path}.order`, message: `invalid order ${episode.order}` });
    } else if (orders.has(episode.order)) {
      issues.push({ path: `${path}.order`, message: `duplicate order ${episode.order}` });
    }
    orders.add(episode.order);
    if (episode.order !== episodeIndex + 1) {
      issues.push({ path: `${path}.order`, message: `expected order ${episodeIndex + 1}` });
    }

    if (!Array.isArray(episode.beats) || episode.beats.length === 0) {
      issues.push({ path: `${path}.beats`, message: "no beats" });
    } else {
      episode.beats.forEach((beat, beatIndex) => {
        if (!isText(beat.text)) issues.push({ path: `${path}.beats[${beatIndex}].text`, message: "empty text" });
        if (!isText(beat.speaker)) issues.push({ path: `${path}.beats[${beatIndex}].speaker`, message: "empty speaker" });
        if (beat.speaker !== "narrator" && beat.speaker !== "voice" && !characterIds.has(beat.speaker)) {
          issues.push({ path: `${path}.beats[${beatIndex}].speaker`, message: `unknown speaker ${beat.speaker}` });
        }
      });
    }

    const choice = episode.choice;
    if (!choice || !isText(choice.id) || !isText(choice.prompt)) {
      issues.push({ path: `${path}.choice`, message: "invalid choice" });
      return;
    }
    if (!Array.isArray(choice.options) || choice.options.length !== 3) {
      issues.push({ path: `${path}.choice.options`, message: "exactly 3 options required" });
      return;
    }
    const tags = new Set<string>();
    const optionIds = new Set<string>();
    choice.options.forEach((option, optionIndex) => {
      const optionPath = `${path}.choice.options[${optionIndex}]`;
      for (const key of ["id", "label", "outcome"] as const) {
        if (!isText(option[key])) issues.push({ path: `${optionPath}.${key}`, message: "empty value" });
      }
      (option.outcomeIf ?? []).forEach((conditional, conditionalIndex) => {
        if (!isText(conditional.hasFlag)) {
          issues.push({ path: `${optionPath}.outcomeIf[${conditionalIndex}].hasFlag`, message: "empty flag" });
        }
        if (!isText(conditional.outcome)) {
          issues.push({ path: `${optionPath}.outcomeIf[${conditionalIndex}].outcome`, message: "empty outcome" });
        }
      });
      if (optionIds.has(option.id)) issues.push({ path: `${optionPath}.id`, message: `duplicate ${option.id}` });
      optionIds.add(option.id);
      if (!["D", "C", "G"].includes(option.tag)) {
        issues.push({ path: `${optionPath}.tag`, message: `invalid tag ${option.tag}` });
      } else if (tags.has(option.tag)) {
        issues.push({ path: `${optionPath}.tag`, message: `duplicate tag ${option.tag}` });
      }
      tags.add(option.tag);
    });
    for (const tag of ["D", "C", "G"]) {
      if (!tags.has(tag)) issues.push({ path: `${path}.choice.options`, message: `missing tag ${tag}` });
    }
  });

  return issues;
}

export function validateEndings(data: EndingsData): ValidationIssue[] {
  const issues: ValidationIssue[] = [];
  if (!Array.isArray(data.endings) || data.endings.length === 0) {
    issues.push({ path: "endings", message: "no endings" });
    return issues;
  }
  const ids = new Set<string>();
  const sorted = [...data.endings].sort((a, b) => a.min - b.min);
  let expectedMin = data.index.range[0];
  for (const ending of sorted) {
    if (!isText(ending.id) || !isText(ending.title) || !isText(ending.text)) {
      issues.push({ path: `endings.${ending.id || "?"}`, message: "empty required field" });
    }
    if (ids.has(ending.id)) issues.push({ path: `endings.${ending.id}`, message: "duplicate id" });
    ids.add(ending.id);
    if (ending.min !== expectedMin) {
      issues.push({ path: `endings.${ending.id}`, message: `range gap: expected min ${expectedMin}, got ${ending.min}` });
    }
    if (ending.max < ending.min) {
      issues.push({ path: `endings.${ending.id}`, message: "max < min" });
    }
    expectedMin = ending.max + 1;
  }
  if (expectedMin !== data.index.range[1] + 1) {
    issues.push({ path: "endings", message: `ranges must cover ${data.index.range[0]}..${data.index.range[1]}` });
  }
  for (const key of ["coping", "mixed", "avoidant"]) {
    if (!isText(data.letters[key])) issues.push({ path: `letters.${key}`, message: "empty letter" });
  }
  if (!isText(data.disclaimer)) issues.push({ path: "disclaimer", message: "empty disclaimer" });
  return issues;
}
