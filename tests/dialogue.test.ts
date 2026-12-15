import { describe, expect, it } from "vitest";
import prologue from "../data/missions/prologue.json";
import type { DialogueNode, DialogueState } from "../src/types";
import { applyOption, conditionMet, reachableNodes, resolveNext, validateDialogue } from "../src/core/dialogue";

const nodes = prologue.nodes as unknown as DialogueNode[];
const empty: DialogueState = { flags: [], variables: { ...prologue.variables }, quests: [] };

describe("диалоговый движок пролога", () => {
  it("валиден и связен", () => {
    expect(validateDialogue(nodes, prologue.start)).toEqual([]);
    expect(reachableNodes(nodes, prologue.start).size).toBe(nodes.length);
  });

  it("условия и флаги работают", () => {
    expect(conditionMet({ flags: ["pyrokar_listened"] }, empty)).toBe(false);
    const state = applyOption({ id: "x", label: "x", next: "y", set: { flags: ["pyrokar_listened"], quests: ["Квест"] } }, empty);
    expect(conditionMet({ flags: ["pyrokar_listened"] }, state)).toBe(true);
    expect(resolveNext(nodes.find((node) => node.id === "s3_ksand")!, state)).toHaveLength(1);
  });

  it("в сцене 2 не показываются [Псс-10] и [Краткие выводы]", () => {
    const room = nodes.find((node) => node.id === "s2_room")!;
    expect(room.options.some((option) => /Псс/i.test(option.label))).toBe(false);
    expect(room.options.some((option) => /выводы/i.test(option.label))).toBe(false);
    expect(room.options[0].authorNote).toContain("Псс-10");
  });

  it("авторский текст сохранён дословно", () => {
    const intro = nodes.find((node) => node.id === "s1_intro")!;
    expect(intro.text[1]).toContain("Кажется, этот удар топора точно был последним");
    const katarina = nodes.find((node) => node.id === "s3_katarina")!;
    expect(katarina.text.some((line) => line.includes("боевая сестра той милой девушки"))).toBe(true);
  });

  it("квесты присваиваются через варианты", () => {
    const kvest = nodes.find((node) => node.id === "s3_quest_elders")!;
    const next = applyOption(kvest.options[0], empty);
    expect(next.quests).toContain("Два Принципиальных Старика");
  });
});
