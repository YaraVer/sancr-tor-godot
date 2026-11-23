import type {
  ChoiceTag,
  EndingsData,
  MissionResult,
  MissionSession,
} from "./types";
import { dominantTone, letterKeyForTone, reactionIndex, toneCounts } from "./choices";

export function selectEnding(
  index: number,
  data: EndingsData,
  flags: string[] = [],
): EndingsData["endings"][number] {
  // Провал ключевого финального противостояния всегда ведёт к «Инею».
  if (flags.includes("confrontation_failed")) {
    const frost = data.endings.find((ending) => ending.id === "frost");
    if (frost) return frost;
  }
  const match = data.endings.find((ending) => index >= ending.min && index <= ending.max);
  if (!match) {
    throw new Error(`No ending for reaction index ${index}`);
  }
  return match;
}

export function resolveLosses(
  ending: EndingsData["endings"][number],
  session: MissionSession,
): string[] {
  return ending.losses
    .filter((loss) => !loss.requiresFlag || session.flags.includes(loss.requiresFlag))
    .map((loss) => loss.text);
}

export function buildMissionResult(
  session: MissionSession,
  data: EndingsData,
): MissionResult {
  const counts = toneCounts(session.records);
  const index = reactionIndex(session.records, data.index.tags);
  const ending = selectEnding(index, data, session.flags);
  const tone = dominantTone(session.records);

  return {
    session,
    endingId: ending.id,
    endingTitle: ending.title,
    reactionIndex: index,
    toneCounts: counts,
    dominantTone: tone,
    losses: resolveLosses(ending, session),
  };
}

export function letterForResult(result: MissionResult, data: EndingsData): string {
  const key = letterKeyForTone(result.dominantTone);
  return data.letters[key] ?? data.letters.mixed ?? "";
}

export function tagLabel(tag: ChoiceTag): string {
  // Только для разработчика/логов; в интерфейс не выводится.
  if (tag === "C") return "coping";
  if (tag === "D") return "avoidant";
  return "mixed";
}
