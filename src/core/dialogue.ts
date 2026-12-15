import type { DialogueCondition, DialogueNode, DialogueOption, DialogueState } from "./types";

export function conditionMet(condition: DialogueCondition | undefined, state: DialogueState): boolean {
  if (!condition) return true;
  if (condition.flags?.some((flag) => !state.flags.includes(flag))) return false;
  if (condition.notFlags?.some((flag) => state.flags.includes(flag))) return false;
  for (const [key, min] of Object.entries(condition.variables ?? {})) {
    if ((state.variables[key] ?? 0) < min) return false;
  }
  return true;
}

export function applyOption(option: DialogueOption, state: DialogueState): DialogueState {
  const flags = [...state.flags];
  for (const flag of option.set?.flags ?? []) if (!flags.includes(flag)) flags.push(flag);
  const variables = { ...state.variables };
  for (const [key, value] of Object.entries(option.set?.variables ?? {})) {
    variables[key] = (variables[key] ?? 0) + value;
  }
  const quests = [...state.quests];
  for (const quest of option.set?.quests ?? []) if (!quests.includes(quest)) quests.push(quest);
  return { flags, variables, quests };
}

export function resolveNext(node: DialogueNode, state: DialogueState): DialogueOption[] {
  return node.options.filter((option) => conditionMet(option.requires, state));
}

/** Все узлы, достижимые из старта без учёта условий (для проверки связности). */
export function reachableNodes(nodes: DialogueNode[], start: string): Set<string> {
  const byId = new Map(nodes.map((node) => [node.id, node]));
  const seen = new Set<string>();
  const queue = [start];
  while (queue.length > 0) {
    const id = queue.shift()!;
    if (seen.has(id) || !byId.has(id)) continue;
    seen.add(id);
    for (const option of byId.get(id)!.options) {
      if (option.next) queue.push(option.next);
    }
  }
  return seen;
}

export function validateDialogue(nodes: DialogueNode[], start: string): string[] {
  const issues: string[] = [];
  const ids = new Set(nodes.map((node) => node.id));
  const counts = new Map<string, number>();
  for (const node of nodes) counts.set(node.id, (counts.get(node.id) ?? 0) + 1);
  for (const node of nodes) {
    if ((counts.get(node.id) ?? 0) > 1) issues.push(`дубликат узла ${node.id}`);
    if (!node.text.length) issues.push(`пустой узел ${node.id}`);
    for (const option of node.options) {
      if (option.next && !ids.has(option.next)) issues.push(`${node.id} -> ${option.next}: нет узла`);
      if (!option.next && !option.leadsToScene) issues.push(`${node.id}/${option.id}: нет перехода`);
    }
  }
  if (!ids.has(start)) issues.push(`нет стартового узла ${start}`);
  for (const id of reachableNodes(nodes, start)) {
    if (!ids.has(id)) issues.push(`недостижимый узел ${id}`);
  }
  return issues;
}
