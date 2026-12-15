import type { GameMode } from "./session/mode";
import type {
  ChoiceOption,
  ChoiceRecord,
  ChoiceTag,
  Episode,
  Mission,
  MissionSession,
} from "./types";

let sessionCounter = 0;

export function createSessionId(now = Date.now()): string {
  sessionCounter += 1;
  return `s${now.toString(36)}${sessionCounter.toString(36)}`;
}

export function createSession(mission: Mission, mode: GameMode = 'play', now = new Date()): MissionSession {
  return {
    id: createSessionId(now.getTime()),
    missionId: mission.id,
    mode,
    startedAt: now.toISOString(),
    records: [],
    effects: {},
    flags: [],
    episodeIndex: 0,
  };
}

export interface ApplyChoiceResult {
  session: MissionSession;
  record: ChoiceRecord;
}

/**
 * Записывает выбор и возвращает новую сессию (исходная не мутируется).
 * Служебные метки D/C/G сохраняются только в логе, не в UI.
 */
export function applyChoice(
  session: MissionSession,
  mission: Mission,
  episode: Episode,
  option: ChoiceOption,
  now = new Date(),
): ApplyChoiceResult {
  if (mission.id !== session.missionId) {
    throw new Error("Mission/session mismatch");
  }
  if (!mission.episodes.some((e) => e.id === episode.id)) {
    throw new Error(`Unknown episode ${episode.id}`);
  }
  if (!episode.choice.options.some((o) => o.id === option.id)) {
    throw new Error(`Unknown option ${option.id} for ${episode.id}`);
  }

  const effects = { ...session.effects };
  for (const [key, value] of Object.entries(option.effects ?? {})) {
    effects[key] = (effects[key] ?? 0) + value;
  }

  const flags = [...session.flags];
  const addFlag = (flag: string) => {
    if (!flags.includes(flag)) flags.push(flag);
  };
  for (const flag of option.flags ?? []) addFlag(flag);
  for (const conditional of option.flagsIf ?? []) {
    if (flags.includes(conditional.hasFlag)) {
      for (const flag of conditional.flags) addFlag(flag);
    }
  }

  const record: ChoiceRecord = {
    t: now.toISOString(),
    sessionId: session.id,
    missionId: mission.id,
    episodeId: episode.id,
    episodeOrder: episode.order,
    choiceId: episode.choice.id,
    optionId: option.id,
    tag: option.tag,
    effects: { ...(option.effects ?? {}) },
    flags: [...(option.flags ?? [])],
  };

  return {
    record,
    session: {
      ...session,
      records: [...session.records, record],
      effects,
      flags,
      episodeIndex: Math.min(session.episodeIndex + 1, mission.episodes.length - 1),
    },
  };
}

export function toneCounts(records: ChoiceRecord[]): Record<ChoiceTag, number> {
  const counts: Record<ChoiceTag, number> = { D: 0, C: 0, G: 0 };
  for (const record of records) counts[record.tag] += 1;
  return counts;
}

/** Служебный индекс реакции: C=0, G=1, D=2. Игроку не показывается. */
export function reactionIndex(records: ChoiceRecord[], tagValues?: Record<ChoiceTag, number>): number {
  const values = tagValues ?? { C: 0, G: 1, D: 2 };
  return records.reduce((sum, record) => sum + (values[record.tag] ?? 0), 0);
}

/**
 * Доминирующий тон нужен только для выбора тона письма Бронна.
 * При равенстве или отсутствии записей — «смешанный».
 */
export function dominantTone(records: ChoiceRecord[]): ChoiceTag {
  if (records.length === 0) return "G";
  const counts = toneCounts(records);
  const max = Math.max(counts.D, counts.C, counts.G);
  const leaders = (["C", "G", "D"] as ChoiceTag[]).filter((tag) => counts[tag] === max);
  return leaders.length === 1 ? leaders[0] : "G";
}

export function letterKeyForTone(tone: ChoiceTag): "coping" | "mixed" | "avoidant" {
  if (tone === "C") return "coping";
  if (tone === "D") return "avoidant";
  return "mixed";
}

export function serializeRecord(record: ChoiceRecord): string {
  return JSON.stringify(record);
}
