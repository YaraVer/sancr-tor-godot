/**
 * Общие типы данных игры.
 *
 * ВАЖНО: этот модуль не должен импортировать "godot" — он используется и в
 * юнит-тестах (vitest), и в игровом рантайме.
 *
 * Настольная версия сознательно НЕ содержит PSS-10 и любых диагностических
 * опросников: психологическая линия остаётся внутри истории (выборы, реакции,
 * концовки) и не превращается в тест.
 */

import type { GameMode } from "./session/mode";

export interface DialogueCondition {
  flags?: string[];
  variables?: Record<string, number>;
  notFlags?: string[];
}

export interface DialogueOption {
  id: string;
  label: string;
  next?: string;
  requires?: DialogueCondition;
  set?: {
    flags?: string[];
    variables?: Record<string, number>;
    quests?: string[];
  };
  /** Служебная разметка автора () — игроку не показывается. */
  authorNote?: string;
  /** Сцена, к которой ведёт вариант (разметка ()). */
  leadsToScene?: number;
}

export interface DialogueNode {
  id: string;
  scene: 1 | 2 | 3;
  speaker?: string;
  text: string[];
  options: DialogueOption[];
}

export interface DialogueState {
  flags: string[];
  variables: Record<string, number>;
  quests: string[];
}

/** Скрытая служебная метка реакции на событие. Игроку не показывается. */
export type ChoiceTag = "D" | "C" | "G";

/** Тон реакции: D — избегание/напряжение, C — совладание, G — смешанный/игровой. */
export type ReactionTone = ChoiceTag;

/* ------------------------------------------------------------------ */
/* Мир и персонажи                                                     */
/* ------------------------------------------------------------------ */

export type FigureKind = "tall" | "broad" | "hooded" | "armored" | "wraith" | "small";

export interface CharacterPalette {
  cloak: string;
  cloth: string;
  skin: string;
  hair: string;
  accent: string;
  metal: string;
}

export interface CharacterDef {
  id: string;
  name: string;
  shortName: string;
  role: string;
  figure: FigureKind;
  palette: CharacterPalette;
}

export interface CharactersData {
  version: number;
  characters: CharacterDef[];
}

/* ------------------------------------------------------------------ */
/* Миссии                                                              */
/* ------------------------------------------------------------------ */

export interface MissionIndexEntry {
  id: string;
  file: string;
  title: string;
  subtitle: string;
  kind: "main" | "side";
  order: number;
  available: boolean;
}

export interface MissionIndex {
  version: number;
  missions: MissionIndexEntry[];
}

export interface Beat {
  /** id персонажа, "narrator" или "voice". */
  speaker: string;
  text: string;
  /** Необязательная ремарка о настроении/движении — для будущей режиссуры. */
  note?: string;
}

export interface ChoiceOption {
  id: string;
  /** Скрытая служебная метка реакции. Игроку не показывается. */
  tag: ChoiceTag;
  /** Короткая реплика/действие, которое видит игрок. */
  label: string;
  /** Пояснение тона выбора (необязательно). */
  hint?: string;
  /** Что происходит после выбора. */
  outcome: string;
  /** Условный вариант исхода: первый совпавший флаг побеждает. */
  outcomeIf?: Array<{ hasFlag: string; outcome: string }>;
  effects?: Record<string, number>;
  flags?: string[];
  /** Условные флаги: применяются, если в сессии уже есть hasFlag. */
  flagsIf?: Array<{ hasFlag: string; flags: string[] }>;
}

export interface Choice {
  id: string;
  prompt: string;
  options: ChoiceOption[];
}

export interface Episode {
  id: string;
  /** Порядковый номер эпизода внутри миссии (1-based). */
  order: number;
  title: string;
  location: string;
  /** Ключ настроения для фона: menu | mission | dark | dawn. */
  mood?: string;
  beats: Beat[];
  choice: Choice;
  /** Ключ проверки d20 из data/checks.json (если есть). */
  check?: string;
  /** Ключ боя из data/combat.json (если есть). */
  encounter?: string;
}

export interface Mission {
  id: string;
  version: number;
  title: string;
  subtitle: string;
  kind: "main" | "side";
  zone: string;
  summary: string;
  cast: string[];
  episodes: Episode[];
}

/* ------------------------------------------------------------------ */
/* Сессия и лог выборов                                                */
/* ------------------------------------------------------------------ */

export interface ChoiceRecord {
  t: string;
  sessionId: string;
  missionId: string;
  episodeId: string;
  episodeOrder: number;
  choiceId: string;
  optionId: string;
  tag: ChoiceTag;
  effects: Record<string, number>;
  flags: string[];
}

export interface MissionSession {
  id: string;
  missionId: string;
  mode: GameMode;
  startedAt: string;
  records: ChoiceRecord[];
  effects: Record<string, number>;
  flags: string[];
  /** Индекс текущего эпизода (0-based). */
  episodeIndex: number;
}

export interface MissionResult {
  session: MissionSession;
  endingId: string;
  endingTitle: string;
  reactionIndex: number;
  toneCounts: Record<ChoiceTag, number>;
  dominantTone: ChoiceTag;
  losses: string[];
}

/* ------------------------------------------------------------------ */
/* Концовки и письмо                                                   */
/* ------------------------------------------------------------------ */

export interface EndingLoss {
  key: string;
  text: string;
  /** Показывать потерю, только если в сессии есть этот флаг. */
  requiresFlag?: string;
}

export interface EndingDef {
  id: string;
  title: string;
  min: number;
  max: number;
  mood: string;
  text: string;
  losses: EndingLoss[];
}

export interface EndingsData {
  version: number;
  index: {
    tags: Record<ChoiceTag, number>;
    range: [number, number];
  };
  endings: EndingDef[];
  letters: Record<string, string>;
  disclaimer: string;
}

/* ------------------------------------------------------------------ */
/* Интерфейс                                                           */
/* ------------------------------------------------------------------ */

export interface UiStrings {
  version: number;
  app: {
    title: string;
    subtitle: string;
    epigraph: string;
    version: string;
    footnote: string;
  };
  menu: Record<string, string>;
  mission: Record<string, string>;
  debrief: Record<string, string>;
  about: Record<string, string>;
  common: Record<string, string>;
  [section: string]: unknown;
}

/* ------------------------------------------------------------------ */
/* Механики из prototype.html: проверки, карта, бой                    */
/* (без PSS и без опросников — в этой версии их нет)                   */
/* ------------------------------------------------------------------ */

export interface CheckSpec {
  id: string;
  episode: string;
  label: string;
  requires: { resource: string; min: number };
  onSuccess: { effects: Record<string, number>; flags: string[] };
  onFailure: { effects: Record<string, number>; flags: string[] };
}

export interface ChecksData {
  version: number;
  checks: CheckSpec[];
}

export interface WorldMarker {
  episode: string;
  x: number;
  y: number;
}

export interface WorldZone {
  id: string;
  name: string;
  order: number;
  palette: { floor: string; wall: string; marker: string };
  map: string[];
  spawn: { x: number; y: number };
  markers: WorldMarker[];
}

export interface WorldData {
  version: number;
  zones: WorldZone[];
}

export interface CodebookData {
  version: number;
  status: "draft" | "approved";
  note?: string;
  categories: Record<string, { name: string; marker: string }>;
  map: Record<string, string>;
  lowConfidence: string[];
  thresholds: {
    minAvailability: number;
    minN: number;
    minP: number;
    maxPatterns: number;
    minSituations: number;
  };
  texts: Record<string, string>;
}

export interface PrologueMapData {
  version: number;
  status: "draft" | "approved";
  note?: string;
  layerA: Record<string, string>;
  layerB: Record<string, string>;
}

export interface ArchetypesData {
  version: number;
  status: "draft" | "approved";
  note?: string;
  archetypes: Array<{
    id: string;
    name: string;
    lead: string;
    support: string;
    want: string;
    fear: string;
    shadow: string;
    evidence: string;
    confidence: "high" | "medium" | "low";
    growth: string;
  }>;
}

export interface GameEvent {
  t: string;
  sessionId: string;
  event: string;
  detail?: Record<string, unknown>;
}
