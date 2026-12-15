import { Callable, Color, ColorRect, Control, Label, ScrollContainer, VBoxContainer, Vector2 } from "godot";
import type {
  CharactersData,
  ChecksData,
  ChoiceOption,
  CodebookData,
  DialogueNode,
  EndingsData,
  Mission,
  MissionSession,
  PrologueMapData,
  UiStrings,
  WorldData,
} from "../core/types";
import type { PSSQuestionnaire } from "../core/types/pss";
import type { AnalysisResult } from "../core/psych/analyzer";
import type { SessionBuffer } from "../core/psych/sessionBuffer";
import type { BattleDef, BattleState, UnitDef } from "../core/combat";
import { evaluateCheck, conditionText } from "../core/checks";
import { balancedOrder } from "../platform/order";
import { applyOption, resolveNext } from "../core/dialogue";
import { bfsPath, parseMap } from "../core/world";
import {
  attack,
  battleOutcome,
  createBattle,
  endPartyTurn,
  enemyTurn,
  moveUnit,
  reachable,
  setGuard,
} from "../core/combat";
import { applyChoice, createSession } from "../core/choices";
import { resolveOutcome } from "../core/mission";
import { buildMissionResult } from "../core/endings";
import type { GameMode } from "../core/session/mode";
import { tr } from "../core/ui";
import type { BackdropHandle } from "./backdrop";
import {
  C,
  clearChildren,
  hSpacer,
  hbox,
  hex,
  makeButton,
  makeCaption,
  makeLabel,
  makePanel,
  rule,
  screenMargin,
  spacer,
  vbox,
} from "./kit";

export interface AppContext {
  ui: UiStrings;
  characters: CharactersData;
  endings: EndingsData;
  missions: Record<string, Mission>;
  checks: ChecksData;
  world: WorldData;
  combat: { units: Record<string, UnitDef>; battles: BattleDef[] };
  pss: PSSQuestionnaire;
  codebook: CodebookData;
  prologue: { id: string; version: number; start: string; variables: Record<string, number>; nodes: DialogueNode[] };
  prologueMap: PrologueMapData;
  buffer: SessionBuffer;
  pssAnswers: Record<number, number>;
  researchOrder: Record<string, string[]>;
  controls: { likeSelf: number; firstRun: boolean; gender?: string; ageGroup?: string };
  analysis: AnalysisResult | null;
  mode: GameMode;
  backdrop: BackdropHandle;
  firstMissionId: string;
  showMenu(): void;
  startPlay(): void;
  startResearch(): void;
  showConsent(): void;
  showPss(): void;
  showPrologue(): void;
  showControls(): void;
  showConfirm(): void;
  showReport(): void;
  confirmSave(): void;
  clearResearch(): void;
  showMission(missionId: string, episodeIndex?: number): void;
  showDebrief(session: MissionSession): void;
  showAbout(): void;
  showMap(): void;
  quit(): void;
}

/**
 * Экран — это обычный Control плюс необязательные обработчики.
 * Такой форме не нужен класс, наследующий Godot-тип, а значит нет
 * ограничений GodotJS на default-экспорт и один класс на файл.
 */
export interface ScreenHandle {
  node: Control;
  advance?(): void;
  back?(): void;
  tick?(delta: number): void;
  input?(event: unknown): void;
  /** Только для smoke-проверки полного прохождения. */
  debugPhase?(): string;
  debugChooseFirst?(): void;
}

function t(ctx: AppContext, key: string): string {
  return tr(ctx.ui as unknown as Record<string, unknown>, key);
}

function speakerName(ctx: AppContext, id: string): string {
  if (id === "narrator") return t(ctx, "mission.narrator");
  if (id === "voice") return "Голос";
  const character = ctx.characters.characters.find((entry) => entry.id === id);
  return character ? character.shortName : id;
}

function setMood(ctx: AppContext, mood: string, speaker?: string): void {
  ctx.backdrop.setMood(mood);
  const figureId = !speaker || speaker === "narrator" ? "celestina" : speaker === "voice" ? "" : speaker;
  const character = figureId ? ctx.characters.characters.find((entry) => entry.id === figureId) : undefined;
  ctx.backdrop.setFigure(character ? character.figure : null, character ? character.palette : null);
}

/* ------------------------------------------------------------------ */
/* Главное меню                                                        */
/* ------------------------------------------------------------------ */

export function buildMenu(ctx: AppContext): ScreenHandle {
  const node = new Control();
  node.set_anchors_and_offsets_preset(15);
  node.mouse_filter = 2;
  setMood(ctx, "menu", "celestina");

  const root = screenMargin(76, 64, 76, 52);
  node.add_child(root);

  const row = hbox(0);
  root.add_child(row);

  const column = vbox(0);
  column.custom_minimum_size = new Vector2(560, 0);
  row.add_child(column);

  column.add_child(makeCaption("Санкр-Тор · настольная хроника"));
  column.add_child(spacer(14));
  column.add_child(makeLabel(ctx.ui.app.title, { size: 54, color: C.parchment, wrap: false }));
  column.add_child(spacer(10));
  column.add_child(rule(320, C.gold, 0.7));
  column.add_child(spacer(14));
  column.add_child(makeLabel(ctx.ui.app.subtitle, { size: 20, color: C.muted, wrap: false }));
  column.add_child(spacer(26));
  column.add_child(makeLabel(ctx.ui.app.epigraph, { size: 17, color: C.parchmentDim, width: 470 }));

  column.add_child(spacer(38));

  const buttons = vbox(10);
  buttons.custom_minimum_size = new Vector2(300, 0);
  column.add_child(buttons);
  buttons.add_child(makeButton(t(ctx, "menu.play"), () => ctx.startPlay(), { primary: true, align: "left" }));
  buttons.add_child(makeButton(t(ctx, "menu.research"), () => ctx.startResearch(), { align: "left" }));
  if (ctx.mode === 'play') {
    buttons.add_child(makeButton(t(ctx, "menu.map"), () => ctx.showMap(), { align: "left" }));
  }
  buttons.add_child(makeButton(t(ctx, "menu.about"), () => ctx.showAbout(), { align: "left" }));
  buttons.add_child(makeButton(t(ctx, "menu.quit"), () => ctx.quit(), { align: "left" }));

  column.add_child(spacer(18));
  column.add_child(makeLabel(t(ctx, "menu.researchNote"), { size: 12, color: C.muted, width: 470 }));

  row.add_child(hSpacer());

  return {
    node,
    advance: () => ctx.startPlay(),
    back: () => undefined,
  };
}

/* ------------------------------------------------------------------ */
/* Миссия                                                              */
/* ------------------------------------------------------------------ */

type MissionPhase = "beats" | "choice" | "outcome" | "check" | "battle";

export function buildMission(ctx: AppContext, missionId: string, startIndex = 0): ScreenHandle {
  const mission = ctx.missions[missionId];
  const node = new Control();
  node.set_anchors_and_offsets_preset(15);
  node.mouse_filter = 2;

  let session: MissionSession = { ...createSession(mission, ctx.mode), episodeIndex: startIndex };
  let index = startIndex;
  let beatIndex = 0;
  let phase: MissionPhase = "beats";
  let fullText = "";
  let revealed = 0;
  let typing = false;
  let checkResult: { success: boolean } | null = null;
  let battle: BattleState | null = null;
  let battleSelected = "";
  let battleMessage = "";
  let battleDone = false;
  let displayOrder: string[] | null = null;
  let outcomeText = "";

  const root = screenMargin(64, 40, 64, 40);
  node.add_child(root);

  const column = vbox(0);
  root.add_child(column);

  const top = hbox(16);
  column.add_child(top);

  const left = vbox(4);
  left.size_flags_horizontal = 3;
  top.add_child(left);
  const episodeLabel = makeCaption("");
  const locationLabel = makeLabel("", { size: 14, color: C.parchmentDim, wrap: false });
  const hudLabel = makeLabel("", { size: 12, color: C.muted, wrap: false });
  hudLabel.visible = ctx.mode === "play";
  left.add_child(episodeLabel);
  left.add_child(locationLabel);
  left.add_child(hudLabel);

  top.add_child(hSpacer());
  const exitButton = makeButton(t(ctx, "mission.menu"), () => ctx.showMenu(), { size: 14 });
  exitButton.custom_minimum_size = new Vector2(0, 34);
  exitButton.size_flags_vertical = 4;
  top.add_child(exitButton);

  const flex = new Control();
  flex.size_flags_vertical = 3;
  flex.mouse_filter = 2;
  column.add_child(flex);

  const panel = makePanel(C.panel, 0.93, C.goldDim, 10, 30);
  column.add_child(panel);

  const box = vbox(12);
  panel.add_child(box);

  function currentEpisode() {
    return mission.episodes[index];
  }

  function textLabel(): Label | null {
    for (const child of box.get_children()) {
      if (child.name === "Body") return child as Label;
    }
    return null;
  }

  function updateTypedText(): void {
    const label = textLabel();
    if (!label) return;
    label.text = fullText.slice(0, Math.floor(revealed));
  }

  function startTyping(text: string): void {
    fullText = text;
    revealed = 0;
    typing = true;
    updateTypedText();
  }

  function clearBox(): void {
    clearChildren(box);
  }

  function updateHud(): void {
    const clamp = (value: number, max: number) => Math.max(0, Math.min(max, value));
    const faith = clamp(session.effects.faith ?? 0, 6);
    const unity = clamp(session.effects.cohesion ?? 0, 6);
    const frost = clamp(session.effects.frost ?? 0, 10);
    hudLabel.text = `${t(ctx, "mission.hud")}: ${faith} / ${unity} / ${frost}`;
  }

  function applyEffects(effects: Record<string, number>, flags: string[]): void {
    const nextEffects = { ...session.effects };
    for (const [key, value] of Object.entries(effects)) {
      nextEffects[key] = (nextEffects[key] ?? 0) + value;
    }
    const nextFlags = [...session.flags];
    for (const flag of flags) {
      if (!nextFlags.includes(flag)) nextFlags.push(flag);
    }
    session = { ...session, effects: nextEffects, flags: nextFlags };
    updateHud();
  }

  /** События в обычной игре не сохраняются; в research буфер появится в P3. */
  function logEvent(_event: string, _detail?: Record<string, unknown>): void {
    // намеренно пусто
  }

  function currentCheck() {
    const id = currentEpisode().check;
    return id ? ctx.checks.checks.find((entry) => entry.id === id) : undefined;
  }

  function currentBattleDef(): BattleDef | undefined {
    const id = currentEpisode().encounter;
    return id ? ctx.combat.battles.find((entry) => entry.id === id) : undefined;
  }

  function renderBeat(): void {
    const beat = currentEpisode().beats[beatIndex];
    if (!beat) return;
    phase = "beats";
    setMood(ctx, currentEpisode().mood ?? "mission", beat.speaker);

    clearBox();
    const name = makeCaption(speakerName(ctx, beat.speaker));
    name.add_theme_color_override("font_color", hex(C.gold, 0.9));
    box.add_child(name);

    const body = makeLabel("", { size: 20, color: C.parchment });
    body.name = "Body";
    box.add_child(body);
    startTyping(beat.text);

    box.add_child(spacer(4));
    box.add_child(makeLabel(t(ctx, "mission.hint"), { size: 12, color: C.muted }));
  }

  function loadEpisode(nextIndex: number): void {
    index = nextIndex;
    beatIndex = 0;
    phase = "beats";

    const episode = currentEpisode();
    episodeLabel.text = `${t(ctx, "mission.episode")} ${episode.order} ${t(ctx, "mission.of")} ${mission.episodes.length} · ${episode.title}`;
    locationLabel.text = `${t(ctx, "mission.location")}: ${episode.location}`;
    setMood(ctx, episode.mood ?? "mission", episode.beats[0]?.speaker);
    updateHud();

    checkResult = null;
    displayOrder = null;
    if (currentCheck()) {
      renderCheck();
      return;
    }
    renderBeat();
  }

  function renderCheck(): void {
    phase = "check";
    const check = currentCheck()!;
    setMood(ctx, "dark", "celestina");
    clearBox();
    const caption = makeCaption(t(ctx, "mission.check"));
    caption.add_theme_color_override("font_color", hex(C.gold, 0.9));
    box.add_child(caption);
    box.add_child(makeLabel(check.label, { size: 20, color: C.parchment }));
    const labels = { faith: "Вера", cohesion: "Сплочённость", frost: "Холод" };
    box.add_child(makeLabel(`${t(ctx, "mission.checkCondition")}: ${conditionText(check, labels)}`, { size: 13, color: C.muted }));

    if (!checkResult) {
      box.add_child(spacer(8));
      box.add_child(makeButton(t(ctx, "mission.continue"), () => rollCheck(), { primary: true }));
      return;
    }

    const success = checkResult.success;
    box.add_child(makeLabel(
      t(ctx, success ? "mission.checkPass" : "mission.checkFail"),
      { size: 18, color: success ? C.gold : C.danger },
    ));
    box.add_child(makeLabel(t(ctx, "mission.continue"), { size: 13, color: C.muted, uppercase: true }));
  }

  function rollCheck(): void {
    const check = currentCheck()!;
    const success = evaluateCheck(check, session.effects);
    checkResult = { success };
    const branch = success ? check.onSuccess : check.onFailure;
    applyEffects(branch.effects, branch.flags);
    logEvent("check", { check: check.id, success });
    renderCheck();
  }

  function renderChoice(): void {
    phase = "choice";
    const choice = currentEpisode().choice;

    clearBox();
    const caption = makeCaption(t(ctx, "mission.choose"));
    caption.add_theme_color_override("font_color", hex(C.gold, 0.9));
    box.add_child(caption);
    box.add_child(makeLabel(choice.prompt, { size: 21, color: C.parchment }));

    const options = vbox(8);
    box.add_child(options);

    if (ctx.mode === "research" && !displayOrder) {
      displayOrder = balancedOrder(choice.options.map((option) => option.id));
      ctx.researchOrder[currentEpisode().id] = [...displayOrder];
    }
    const ordered = displayOrder
      ? displayOrder.map((id) => choice.options.find((option) => option.id === id)!).filter(Boolean)
      : choice.options;

    for (const option of ordered) {
      const button = makeButton(option.label, () => choose(option), { align: "left", size: 17 });
      if (option.hint && ctx.mode === "play") button.tooltip_text = option.hint;
      options.add_child(button);
    }
  }

  function choose(option: ChoiceOption): void {
    const result = applyChoice(session, mission, currentEpisode(), option);
    session = result.session;
    updateHud();
    if (ctx.mode === "research") {
      ctx.buffer.add(
        currentEpisode().id,
        option.id,
        ctx.researchOrder[currentEpisode().id] ?? currentEpisode().choice.options.map((entry) => entry.id),
      );
    }
    logEvent("choice", {
      option: option.id,
      tag: option.tag,
      effects: option.effects ?? {},
    });
    renderOutcome(resolveOutcome(option, session.flags));
  }

  function renderOutcome(text: string): void {
    phase = "outcome";
    clearBox();
    const caption = makeCaption(t(ctx, "mission.outcome"));
    caption.add_theme_color_override("font_color", hex(C.gold, 0.9));
    box.add_child(caption);

    const body = makeLabel("", { size: 19, color: C.parchmentDim });
    body.name = "Body";
    box.add_child(body);
    startTyping(text);

    box.add_child(spacer(4));
    const last = index === mission.episodes.length - 1;
    box.add_child(makeLabel(last ? t(ctx, "mission.finish") : t(ctx, "mission.continue"), { size: 13, color: C.gold, uppercase: true }));
  }

  function afterOutcome(): void {
    const def = currentBattleDef();
    if (def) {
      battle = createBattle(def, ctx.combat.units);
      battleSelected = battle.units.find((unit) => unit.team === "party")?.id ?? "";
      battleMessage = t(ctx, "mission.battleStart");
      battleDone = false;
      phase = "battle";
      setMood(ctx, "dark", "celestina");
      logEvent("battle_start", { battle: def.id });
      renderBattle();
      return;
    }
    nextEpisode();
  }

  function selectedUnit() {
    return battle?.units.find((unit) => unit.id === battleSelected && unit.team === "party" && unit.hp > 0);
  }

  function battleGridText(): string {
    if (!battle) return "";
    const lines: string[] = [];
    for (let y = 0; y < battle.def.grid.h; y += 1) {
      let row = "";
      for (let x = 0; x < battle.def.grid.w; x += 1) {
        const unit = battle.units.find((candidate) => candidate.hp > 0 && candidate.x === x && candidate.y === y);
        row += unit ? (unit.team === "party" ? " С" : " В") : " ·";
      }
      lines.push(row);
    }
    return lines.join("\n");
  }

  function finishBattleIfDone(): void {
    if (!battle || battleDone) return;
    const outcome = battleOutcome(battle);
    if (outcome === "ongoing") return;
    battleDone = true;
    const branch = outcome === "victory" ? battle.def.onVictory : battle.def.onDefeat;
    applyEffects(branch.effects, branch.flags);
    battleMessage = t(ctx, outcome === "victory" ? "mission.battleVictory" : "mission.battleDefeat");
    logEvent("battle_result", { battle: battle.def.id, outcome, round: battle.round });
    setMood(ctx, outcome === "victory" ? "dawn" : "dark", "celestina");
  }

  function selectNextUnit(): void {
    if (!battle) return;
    const party = battle.units.filter((unit) => unit.team === "party" && unit.hp > 0);
    if (party.length === 0) return;
    const current = party.findIndex((unit) => unit.id === battleSelected);
    battleSelected = party[(current + 1) % party.length].id;
    renderBattle();
  }

  function moveTowardEnemy(): void {
    if (!battle) return;
    const unit = selectedUnit();
    if (!unit) return;
    const foes = battle.units.filter((candidate) => candidate.team === "enemy" && candidate.hp > 0);
    if (foes.length === 0) return;
    const distance = (a: { x: number; y: number }, b: { x: number; y: number }) => Math.abs(a.x - b.x) + Math.abs(a.y - b.y);
    const target = foes.reduce((best, candidate) => (distance(unit, candidate) < distance(unit, best) ? candidate : best), foes[0]);
    const cells = reachable(battle, unit.id)
      .filter((cell) => !(cell.x === unit.x && cell.y === unit.y))
      .sort((a, b) => distance(a, target) - distance(b, target));
    if (cells.length > 0 && distance(cells[0], target) < distance(unit, target)) {
      moveUnit(battle, unit.id, cells[0]);
      battleMessage = `${unit.kind}: шаг к цели`;
    } else {
      battleMessage = `${unit.kind}: уже в пределах досягаемости`;
    }
    finishBattleIfDone();
    renderBattle();
  }

  function attackNearest(): void {
    if (!battle) return;
    const unit = selectedUnit();
    if (!unit) return;
    const distance = (a: { x: number; y: number }, b: { x: number; y: number }) => Math.abs(a.x - b.x) + Math.abs(a.y - b.y);
    const foes = battle.units
      .filter((candidate) => candidate.team === "enemy" && candidate.hp > 0 && distance(unit, candidate) <= unit.rng)
      .sort((a, b) => distance(unit, a) - distance(unit, b));
    if (foes.length === 0) {
      battleMessage = "Цель вне зоны поражения — сначала подойдите.";
    } else {
      const result = attack(battle, unit.id, foes[0].id);
      battleMessage = result ? `${unit.kind} → ${foes[0].kind}: ${result.damage} урона` : "Атака не удалась";
    }
    finishBattleIfDone();
    renderBattle();
  }

  function endBattleTurn(): void {
    if (!battle || battleDone) return;
    endPartyTurn(battle);
    const actions = enemyTurn(battle);
    battleMessage = actions.length > 0
      ? actions.map((action) => `${action.attacker} → ${action.target}: ${action.damage}`).join("; ")
      : "Противник выжидает.";
    finishBattleIfDone();
    renderBattle();
  }

  function autoBattleTurn(): void {
    if (!battle || battleDone) return;
    for (const unit of battle.units.filter((candidate) => candidate.team === "party" && candidate.hp > 0)) {
      battleSelected = unit.id;
      moveTowardEnemy();
      attackNearest();
    }
    endBattleTurn();
  }

  function renderBattle(): void {
    phase = "battle";
    clearBox();
    const def = battle?.def;
    const caption = makeCaption(t(ctx, "mission.battle"));
    caption.add_theme_color_override("font_color", hex(C.gold, 0.9));
    box.add_child(caption);
    box.add_child(makeLabel(def?.name ?? "", { size: 18, color: C.parchment, wrap: false }));
    box.add_child(makeLabel(battleMessage, { size: 13, color: C.parchmentDim, width: 900 }));

    if (!battleDone) {
      box.add_child(makeLabel(battleGridText(), { size: 12, color: C.muted, wrap: false }));
      const selected = selectedUnit();
      box.add_child(makeLabel(selected ? `Юнит: ${selected.kind} · HP ${selected.hp}/${selected.maxHp}` : "Юнит не выбран", { size: 12, color: C.gold }));
      const first = hbox(8);
      first.add_child(makeButton("Следующий", () => selectNextUnit(), { size: 13, width: 170 }));
      first.add_child(makeButton("Двигаться", () => moveTowardEnemy(), { size: 13, width: 170 }));
      first.add_child(makeButton(t(ctx, "mission.attack"), () => attackNearest(), { size: 13, width: 210 }));
      box.add_child(first);
      const second = hbox(8);
      second.add_child(makeButton(t(ctx, "mission.guard"), () => {
        const unit = selectedUnit();
        if (!unit || !battle) return;
        setGuard(battle, unit.id);
        battleMessage = `${unit.kind} прикрывается.`;
        finishBattleIfDone();
        renderBattle();
      }, { size: 13, width: 170 }));
      second.add_child(makeButton(t(ctx, "mission.endTurn"), () => endBattleTurn(), { size: 13, width: 190 }));
      second.add_child(makeButton(t(ctx, "mission.autoTurn"), () => autoBattleTurn(), { size: 13, width: 190 }));
      box.add_child(second);
      return;
    }

    box.add_child(makeLabel(battleMessage, { size: 20, color: C.gold }));
    box.add_child(makeLabel(t(ctx, "mission.continue"), { size: 13, color: C.muted, uppercase: true }));
  }

  function nextEpisode(): void {
    if (index + 1 < mission.episodes.length) {
      loadEpisode(index + 1);
      return;
    }
    if (ctx.mode === "research") {
      ctx.showControls();
      return;
    }
    ctx.showDebrief(session);
  }

  function advance(): void {
    if (typing) {
      revealed = fullText.length;
      typing = false;
      updateTypedText();
      return;
    }
    if (phase === "check") {
      if (!checkResult) rollCheck();
      else {
        checkResult = null;
        beatIndex = 0;
        renderBeat();
      }
      return;
    }
    if (phase === "battle") {
      if (battleDone) nextEpisode();
      else endBattleTurn();
      return;
    }
    if (phase === "beats") {
      if (beatIndex + 1 < currentEpisode().beats.length) {
        beatIndex += 1;
        renderBeat();
      } else {
        renderChoice();
      }
      return;
    }
    if (phase === "outcome") {
      afterOutcome();
    }
  }

  function tick(delta: number): void {
    if (!typing) return;
    revealed += delta * 62;
    if (revealed >= fullText.length) {
      revealed = fullText.length;
      typing = false;
    }
    updateTypedText();
  }

  loadEpisode(0);

  return {
    node,
    advance,
    back: () => ctx.showMenu(),
    tick,
    debugPhase: () => phase,
    debugChooseFirst: () => {
      if (phase === "choice") choose(currentEpisode().choice.options[0]);
    },
  };
}

/* ------------------------------------------------------------------ */
/* Карта похода (исследование из prototype.html)                       */
/* ------------------------------------------------------------------ */

export function buildMapScreen(ctx: AppContext): ScreenHandle {
  const node = new Control();
  node.set_anchors_and_offsets_preset(15);
  node.mouse_filter = 2;
  setMood(ctx, "mission", "celestina");

  const root = screenMargin(52, 32, 52, 32);
  node.add_child(root);
  const box = vbox(10);
  root.add_child(box);

  let zoneIndex = 0;
  let player = { ...ctx.world.zones[0].spawn };
  let path: Array<{ x: number; y: number }> = [];
  const trail: Array<{ x: number; y: number }> = [];
  const tileSize = 32;
  const followIds = ["tan", "bronn", "pyrok", "lars", "hirdmen"];
  let canvas: Control;
  let statusLabel: Label;
  let tick = 0;

  function zone() {
    return ctx.world.zones[zoneIndex];
  }

  function reachedMarker() {
    return zone().markers.find((marker) => marker.x === player.x && marker.y === player.y);
  }

  function parsedForCurrentZone() {
    return parseMap(zone().map);
  }

  function step(dx: number, dy: number): boolean {
    const next = { x: player.x + dx, y: player.y + dy };
    if (!parseMap(zone().map).walkable.has(`${next.x},${next.y}`)) return false;
    trail.push({ ...player });
    if (trail.length > 8) trail.shift();
    player = next;
    return true;
  }

  function paintTile(parent: Control, x: number, y: number, color: string, inset = 0): void {
    const tile = new ColorRect();
    tile.position = new Vector2(x * tileSize + inset, y * tileSize + inset);
    tile.custom_minimum_size = new Vector2(tileSize - inset * 2, tileSize - inset * 2);
    tile.color = hex(color);
    tile.mouse_filter = 2;
    parent.add_child(tile);
  }

  function pixel(parent: Control, x: number, y: number, color: string, width: number, height: number): void {
    const block = new ColorRect();
    block.position = new Vector2(x, y);
    block.custom_minimum_size = new Vector2(width, height);
    block.color = hex(color);
    block.mouse_filter = 2;
    parent.add_child(block);
  }

  function hash(x: number, y: number): number {
    let value = (Math.imul(x, 374761393) + Math.imul(y, 668265263)) ^ 0x5bd1e995;
    value = Math.imul(value ^ (value >>> 13), 1274126177);
    return ((value ^ (value >>> 16)) >>> 0) % 100;
  }

  function drawTile(x: number, y: number, cell: string): void {
    const palette = zone().palette;
    const variation = hash(x, y);
    const px = x * tileSize;
    const py = y * tileSize;
    if (cell === "#") {
      pixel(canvas, px, py, palette.wall, tileSize, tileSize);
      pixel(canvas, px + 3, py + 3, zoneIndex === 0 ? "#2a3a34" : "#3a4455", 10, 11);
      pixel(canvas, px + 17, py + 15, zoneIndex === 0 ? "#2a3a34" : "#3a4455", 12, 13);
      if (zoneIndex === 0) pixel(canvas, px + 11, py + 2, "#1a221f", 9, 28);
      return;
    }
    if (cell === "X") {
      pixel(canvas, px, py, zoneIndex === 2 ? "#050608" : "#3b5a66", tileSize, tileSize);
      pixel(canvas, px + (variation % 19), py + (variation % 15), zoneIndex === 2 ? "#0b0d12" : "#4a6f8a", 9, 2);
      return;
    }

    pixel(canvas, px, py, variation % 3 ? palette.floor : (zoneIndex === 0 ? "#454d57" : palette.floor), tileSize, tileSize);
    pixel(canvas, px + (variation % 24), py + (variation % 26), zoneIndex === 0 ? "#454d57" : "#3a4455", 6, 2);
    if (cell === "~") {
      pixel(canvas, px, py, "#3b5a66", tileSize, tileSize);
      pixel(canvas, px + (variation % 20), py + 8, "#5a7a86", 8, 2);
    } else if (cell === "b") {
      pixel(canvas, px, py + 6, "#6b7480", tileSize, 20);
      pixel(canvas, px, py + 6, "#8d97a6", tileSize, 3);
    } else if (cell === "C") {
      pixel(canvas, px + 2, py + 6, "#14161c", 28, 24);
      pixel(canvas, px + 6, py + 4, "#7fd6c2", 20, 5);
      pixel(canvas, px + 10 + (tick >> 3) % 6, py - 4, "#9ff0dc", 6, 6);
    } else if (cell === "D") {
      pixel(canvas, px, py, "#14161c", tileSize, tileSize);
      pixel(canvas, px + 4, py + 2, "#8a6a3a", 24, 28);
      pixel(canvas, px + 10, py + 10, "#7fd6c2", 4, 10);
      pixel(canvas, px + 18, py + 8, "#7fd6c2", 4, 12);
    }
    if (zoneIndex === 1 && y === 5 && x >= 12) {
      pixel(canvas, px, py, "#8fa6bf", tileSize, tileSize);
      pixel(canvas, px + 3, py + 3, "#cfe3f0", 26, 4);
    }
    if (zoneIndex === 0 && cell === "." && variation < 4) pixel(canvas, px + 8, py + 8, "#2a3a34", 6, 6);
    if (zoneIndex === 1 && cell === "." && variation > 92) pixel(canvas, px + 10, py + 12, "#e6e0cc", 10, 3);
    if (zoneIndex === 2 && cell === "." && variation < 6) pixel(canvas, px + 6, py + 22, "#9fd0f0", 8, 2);
  }

  function drawSprite(parent: Control, kind: string, x: number, y: number, scale = 1): void {
    const data = ctx.characters.characters.find((character) => character.id === kind);
    const px = x * tileSize;
    const py = y * tileSize;
    if (kind === "pale-guard" || kind === "skeleton" || kind === "shadow") {
      if (kind === "skeleton") {
        pixel(parent, px + 11, py + 4, "#e6e0cc", 10, 9);
        pixel(parent, px + 13, py + 7, "#14161c", 2, 3);
        pixel(parent, px + 18, py + 7, "#14161c", 2, 3);
        pixel(parent, px + 13, py + 14, "#e6e0cc", 6, 10);
        pixel(parent, px + 11, py + 24, "#e6e0cc", 3, 6);
        pixel(parent, px + 18, py + 24, "#e6e0cc", 3, 6);
        pixel(parent, px + 24, py + 8, "#9fa8b5", 2, 16);
      } else if (kind === "shadow") {
        pixel(parent, px + 7, py + 7, "#3b4a66", 18, 23);
        pixel(parent, px + 12, py + 11, "#9fd0f0", 3, 3);
        pixel(parent, px + 19, py + 11, "#9fd0f0", 3, 3);
      } else {
        pixel(parent, px + 8, py + 3, "#9fd0f0", 16, 26);
        pixel(parent, px + 10, py + 5, "#6b95b5", 12, 12);
        pixel(parent, px + 11, py + 8, "#14161c", 10, 5);
        pixel(parent, px + 12, py + 9, "#6fb4ff", 3, 3);
        pixel(parent, px + 18, py + 9, "#6fb4ff", 3, 3);
        pixel(parent, px + 6, py + 16, "#e6f3ff", 3, 10);
        pixel(parent, px + 23, py + 16, "#e6f3ff", 3, 10);
      }
      return;
    }

    const palette = data?.palette;
    const hair = palette?.hair ?? "#3a4455";
    const skin = palette?.skin ?? "#98a2b3";
    const armor = palette?.metal ?? "#8d97a6";
    const cloak = palette?.cloak ?? "#2c3646";
    const offsetY = kind === "tan" || kind === "hirdmen" ? 3 : 0;
    const sy = py + offsetY;
    // Prototype sprite proportions: 30px tall, sharp 2px pixel grid.
    pixel(parent, px + 8, sy + 29, "#07090e", 16, 2);
    pixel(parent, px + 11, sy + 25, armor, 4, 5);
    pixel(parent, px + 17, sy + 25, armor, 4, 5);
    pixel(parent, px + 7, sy + 14, cloak, 3, 11);
    pixel(parent, px + 22, sy + 14, cloak, 3, 11);
    pixel(parent, px + 9, sy + 14, armor, 14, 12);
    pixel(parent, px + 12, sy + 15, cloak, 8, 3);
    pixel(parent, px + 11, sy + 4, skin, 10, 10);
    pixel(parent, px + 10, sy + 3, hair, 12, 4);
    pixel(parent, px + 10, sy + 3, hair, 2, 8);
    pixel(parent, px + 20, sy + 3, hair, 2, 8);
    pixel(parent, px + 13, sy + 8, "#222222", 2, 2);
    pixel(parent, px + 18, sy + 8, "#222222", 2, 2);

    if (kind === "celestina") {
      pixel(parent, px + 25, sy + 6, "#e8c65a", 2, 9);
      pixel(parent, px + 25, sy + 2, "#fff3b0", 2, 5);
      pixel(parent, px + 23, sy + 15, "#e8c65a", 6, 2);
      pixel(parent, px + 19, sy + 1, hair, 4, 4);
    } else if (kind === "tan" || kind === "hirdmen") {
      pixel(parent, px + 10, sy + 1, "#cfd5de", 12, 4);
      if (kind === "tan") {
        pixel(parent, px + 8, sy, "#e6e0cc", 3, 4);
        pixel(parent, px + 21, sy, "#e6e0cc", 3, 4);
      }
      pixel(parent, px + 11, sy + 11, hair, 10, 6);
      pixel(parent, px + 25, sy + 12, "#9fa8b5", 5, 9);
    } else if (kind === "bronn") {
      pixel(parent, px + 9, sy + 22, "#e6e9ee", 14, 8);
      pixel(parent, px + 26, sy + 6, "#8a6a3a", 2, 22);
      pixel(parent, px + 24, sy + 2, "#9fd0f0", 6, 5);
    } else if (kind === "pyrok") {
      pixel(parent, px + 10, sy, "#b8532e", 12, 4);
      pixel(parent, px + 13, sy - 3, "#b8532e", 6, 4);
      pixel(parent, px + 9, sy + 22, "#e8c65a", 14, 2);
      pixel(parent, px + 25, sy + 6, "#ff9a3c", 4, 4);
    } else if (kind === "lars") {
      pixel(parent, px + 22, sy + 16, "#2a2f38", 9, 3);
      pixel(parent, px + 26, sy + 13, "#8a6a3a", 2, 8);
    } else if (kind === "helga") {
      pixel(parent, px + 12, sy + 6, "#8a6fb0", 3, 1);
      pixel(parent, px + 25, sy + 8, "#6b7480", 6, 3);
      pixel(parent, px + 27, sy + 3, "#8a6fb0", 2, 10);
    } else if (kind === "zereks") {
      pixel(parent, px + 22, sy + 18, "#6b3a3a", 3, 3);
      pixel(parent, px + 10, sy + 1, "#14161c", 12, 3);
      pixel(parent, px + 13, sy + 6, "#e6e0cc", 2, 3);
      pixel(parent, px + 18, sy + 6, "#e6e0cc", 2, 3);
      pixel(parent, px + 24, sy + 10, "#5a2a3a", 2, 16);
    } else if (data?.figure === "hooded") {
      pixel(parent, px + 9, sy + 3, cloak, 14, 11);
      pixel(parent, px + 11, sy + 7, skin, 10, 8);
      pixel(parent, px + 12, sy + 22, palette?.accent ?? "#9fd0f0", 8, 2);
    } else if (data?.figure === "armored") {
      pixel(parent, px + 9, sy + 12, armor, 14, 4);
      pixel(parent, px + 10, sy + 20, palette?.accent ?? "#9fd0f0", 12, 2);
    }
    // Make the scale parameter useful for future marker-sized/enemy sprites.
    if (scale !== 1) pixel(parent, px, sy, cloak, Math.max(1, Math.round(2 * scale)), Math.max(1, Math.round(2 * scale)));
  }

  function drawMap(): void {
    clearChildren(canvas);
    tick += 1;
    const data = zone();
    const parsed = parseMap(data.map);
    const trailKeys = new Set(trail.map((point) => `${point.x},${point.y}`));
    const markerByPosition = new Map(data.markers.map((entry) => [`${entry.x},${entry.y}`, entry]));
    for (let y = 0; y < parsed.height; y += 1) {
      for (let x = 0; x < parsed.width; x += 1) {
        const cell = data.map[y][x];
        const marker = markerByPosition.get(`${x},${y}`);
        drawTile(x, y, cell);
        if (marker) {
          const pulse = tick % 18 < 9 ? 5 : 8;
          pixel(canvas, x * tileSize + pulse, y * tileSize + pulse, C.gold, tileSize - pulse * 2, tileSize - pulse * 2);
        }
        if (trailKeys.has(`${x},${y}`)) pixel(canvas, x * tileSize + 9, y * tileSize + 9, "#c8763c", 14, 14);
      }
    }
    if (path.length > 1) {
      for (const point of path.slice(1)) pixel(canvas, point.x * tileSize + 13, point.y * tileSize + 13, "#e8c65a", 6, 6);
    }

    // The prototype's followers occupy the trail; map data lists companions separately from the active marker.
    for (let index = Math.min(followIds.length, trail.length) - 1; index >= 0; index -= 1) {
      const point = trail[Math.max(0, trail.length - index - 1)];
      const id = followIds[index];
      if (point) drawSprite(canvas, id, point.x, point.y);
    }
    drawSprite(canvas, "celestina", player.x, player.y);

    statusLabel.text = reachedMarker()
      ? `${t(ctx, "map.enter")}: ${reachedMarker()!.episode}`
      : `${t(ctx, "map.position")}: ${player.x + 1}, ${player.y + 1}  ·  ${t(ctx, "map.moveHint")}`;
  }

  function moveAlongPath(): void {
    if (path.length < 2) return;
    const next = path[1];
    if (step(next.x - player.x, next.y - player.y)) path.shift();
    else path = [];
    drawMap();
  }

  function render(): void {
    clearChildren(box);
    box.add_child(makeCaption(t(ctx, "map.heading")));
    const heading = hbox(12);
    box.add_child(heading);
    const zoneTitle = makeLabel(zone().name, { size: 22, color: C.parchment, wrap: false });
    zoneTitle.size_flags_horizontal = 3;
    heading.add_child(zoneTitle);
    heading.add_child(hSpacer());
    heading.add_child(makeButton(t(ctx, "mission.menu"), () => ctx.showMenu(), { size: 12 }));

    const zones = hbox(8);
    box.add_child(zones);
    ctx.world.zones.forEach((item, index) => {
      zones.add_child(makeButton(`${String(index + 1).padStart(2, "0")}  ${item.name}`, () => {
        zoneIndex = index;
        player = { ...item.spawn };
        path = [];
        trail.length = 0;
        render();
      }, { size: 12, width: 0, primary: index === zoneIndex }));
    });

    const board = hbox(12);
    box.add_child(board);
    canvas = new Control();
    canvas.custom_minimum_size = new Vector2(zone().map[0].length * tileSize, zone().map.length * tileSize);
    canvas.size_flags_horizontal = 3;
    canvas.mouse_filter = 0;
    const mapCanvas = canvas;
    mapCanvas.gui_input.connect(Callable.create((event: unknown) => {
      const pointer = event as { position?: { x: number; y: number }; pressed?: boolean; button_index?: number };
      if (!pointer.pressed || pointer.button_index !== 1 || !pointer.position) return;
      const target = { x: Math.floor(pointer.position.x / tileSize), y: Math.floor(pointer.position.y / tileSize) };
      path = bfsPath(parsedForCurrentZone(), player, target) ?? [];
      if (path.length > 1) moveAlongPath();
    }));
    board.add_child(canvas);
    const side = vbox(8);
    side.custom_minimum_size = new Vector2(230, 0);
    board.add_child(side);
    side.add_child(makeCaption(t(ctx, "map.legend")));
    side.add_child(makeLabel(`●  ${t(ctx, "map.player")}`, { size: 14, color: C.parchment }));
    side.add_child(makeLabel(`◆  ${t(ctx, "map.event")}`, { size: 14, color: C.gold }));
    side.add_child(makeLabel(`■  ${t(ctx, "map.path")}`, { size: 14, color: C.warm }));
    side.add_child(spacer(4));
    side.add_child(makeLabel(t(ctx, "map.moveHint"), { size: 12, color: C.muted }));
    statusLabel = makeLabel("", { size: 13, color: C.cold });
    side.add_child(statusLabel);
    side.add_child(makeButton(t(ctx, "map.autoMove"), () => {
      const target = zone().markers[0];
      if (!target) return;
      path = bfsPath(parseMap(zone().map), player, target) ?? [];
      moveAlongPath();
    }, { primary: true, width: 0 }));

    const marker = reachedMarker();
    if (marker) {
      const mission = ctx.missions[ctx.firstMissionId];
      const episodeIndex = mission.episodes.findIndex((episode) => episode.id === marker.episode);
      side.add_child(makeButton(`${t(ctx, "map.enter")}: ${marker.episode}`, () => {
        if (episodeIndex >= 0) ctx.showMission(mission.id, episodeIndex);
      }, { primary: true, width: 0 }));
    }
    box.add_child(makeLabel(t(ctx, "map.clickHint"), { size: 12, color: C.muted }));
    drawMap();
  }

  render();

  return {
    node,
    advance: moveAlongPath,
    back: () => ctx.showMenu(),
    input: (event: unknown) => {
      const key = event as { keycode?: number; pressed?: boolean };
      if (!key.pressed || !key.keycode) return;
      const directions: Record<number, [number, number]> = {
        4194320: [0, -1], 4194322: [0, 1], 4194319: [-1, 0], 4194321: [1, 0],
      };
      const direction = directions[key.keycode];
      if (direction) {
        path = [];
        if (step(direction[0], direction[1])) drawMap();
      }
    },
  };
}

/* ------------------------------------------------------------------ */
/* Итоги похода                                                        */
/* ------------------------------------------------------------------ */

export function buildDebrief(ctx: AppContext, session: MissionSession): ScreenHandle {
  const node = new Control();
  node.set_anchors_and_offsets_preset(15);
  node.mouse_filter = 2;
  setMood(ctx, "dawn", "bronn");

  const root = screenMargin(84, 48, 84, 40);
  node.add_child(root);

  const scroll = new ScrollContainer();
  scroll.size_flags_horizontal = 3;
  scroll.size_flags_vertical = 3;
  root.add_child(scroll);

  const panel = makePanel(C.panel, 0.94, C.goldDim, 10, 34);
  panel.size_flags_horizontal = 3;
  scroll.add_child(panel);

  const box = vbox(12);
  panel.add_child(box);

  const result = buildMissionResult(session, ctx.endings);
  const mission = ctx.missions[session.missionId];
  const ending = ctx.endings.endings.find((entry) => entry.id === result.endingId);

  box.add_child(makeCaption(t(ctx, "debrief.heading")));
  box.add_child(makeLabel(result.endingTitle, { size: 40, color: C.gold, wrap: false }));
  box.add_child(makeLabel(`${mission?.title ?? ""} · ${t(ctx, "debrief.ending")}`, { size: 14, color: C.muted }));
  box.add_child(spacer(6));
  box.add_child(rule(0, C.goldDim, 0.5));
  box.add_child(spacer(6));

  box.add_child(makeLabel(ending?.text ?? "", { size: 18, color: C.parchment }));

  box.add_child(spacer(10));
  box.add_child(makeCaption(t(ctx, "debrief.losses")));
  if (result.losses.length === 0) {
    box.add_child(makeLabel(t(ctx, "debrief.noLosses"), { size: 16, color: C.parchmentDim }));
  } else {
    for (const loss of result.losses) {
      box.add_child(makeLabel(`— ${loss}`, { size: 16, color: C.parchmentDim }));
    }
  }

  box.add_child(spacer(12));
  box.add_child(rule(0, C.goldDim, 0.35));
  box.add_child(spacer(12));
  box.add_child(makeCaption(t(ctx, "debrief.letter")));
  box.add_child(makeLabel(ctx.endings.letters.mixed ?? "", { size: 17, color: C.parchmentDim }));
  box.add_child(spacer(8));
  box.add_child(makeLabel(ctx.endings.disclaimer, { size: 12, color: C.muted }));

  box.add_child(spacer(18));
  const actions = hbox(10);
  box.add_child(actions);
  if (ctx.mode === 'play') {
    actions.add_child(makeButton(t(ctx, "debrief.replay"), () => ctx.showMission(session.missionId), { primary: true }));
  }
  actions.add_child(makeButton(t(ctx, "debrief.menu"), () => ctx.showMenu()));
  actions.add_child(hSpacer());

  return {
    node,
    advance: () => undefined,
    back: () => ctx.showMenu(),
  };
}

/* ------------------------------------------------------------------ */
/* Об игре                                                             */
/* ------------------------------------------------------------------ */

export function buildAbout(ctx: AppContext): ScreenHandle {
  const node = new Control();
  node.set_anchors_and_offsets_preset(15);
  node.mouse_filter = 2;
  setMood(ctx, "menu", "bronn");

  const root = screenMargin(96, 56, 96, 48);
  node.add_child(root);

  const panel = makePanel(C.panel, 0.94, C.goldDim, 10, 34);
  root.add_child(panel);

  const box = vbox(14);
  panel.add_child(box);

  box.add_child(makeCaption("Санкр-Тор"));
  box.add_child(makeLabel(t(ctx, "about.heading"), { size: 38, color: C.parchment, wrap: false }));
  box.add_child(rule(0, C.goldDim, 0.5));
  box.add_child(makeLabel(t(ctx, "about.body"), { size: 17, color: C.parchmentDim }));
  box.add_child(spacer(6));
  box.add_child(makeLabel(t(ctx, "about.controls"), { size: 14, color: C.muted }));
  box.add_child(makeLabel(t(ctx, "about.data"), { size: 14, color: C.muted }));
  box.add_child(spacer(10));
  box.add_child(makeLabel(ctx.ui.app.footnote, { size: 12, color: C.muted }));
  box.add_child(spacer(6));
  const actions = hbox(10);
  box.add_child(actions);
  actions.add_child(makeButton(t(ctx, "about.back"), () => ctx.showMenu(), { primary: true }));
  actions.add_child(hSpacer());

  return {
    node,
    advance: () => ctx.showMenu(),
    back: () => ctx.showMenu(),
  };
}

/* ------------------------------------------------------------------ */
/* Пролог: диалоговый движок с авторской разметкой                    */
/* ------------------------------------------------------------------ */

export function buildPrologueScreen(ctx: AppContext): ScreenHandle {
  const { node, box } = researchScreen();
  setMood(ctx, "mission", "charles");

  const nodes = ctx.prologue.nodes;
  const byId = new Map(nodes.map((entry) => [entry.id, entry]));
  let currentId = ctx.prologue.start;
  let dialogue = {
    flags: [] as string[],
    variables: { ...ctx.prologue.variables },
    quests: [] as string[],
  };

  function select(option: { id: string; next?: string; leadsToScene?: number; set?: any }): void {
    dialogue = applyOption(option as any, dialogue);
    if (ctx.mode === "research") {
      const current = byId.get(currentId);
      ctx.buffer.add(
        `prologue/${currentId}`,
        option.id,
        current ? current.options.map((entry) => entry.id) : [option.id],
      );
    }
    if (option.next) {
      currentId = option.next;
      render();
      return;
    }
    if (option.leadsToScene) ctx.showMission(ctx.firstMissionId, 0);
  }

  function render(): void {
    clearChildren(box);
    const current = byId.get(currentId);
    if (!current) return;
    box.add_child(makeCaption(`Пролог · сцена ${current.scene}`));
    if (current.speaker) box.add_child(makeLabel(current.speaker, { size: 15, color: C.gold, wrap: false }));
    current.text.forEach((line) => box.add_child(makeLabel(line, { size: 14, color: C.parchment, width: 1040 })));
    box.add_child(spacer(6));

    for (const option of resolveNext(current, dialogue)) {
      box.add_child(makeButton(option.label, () => select(option), { size: 14, align: "left", width: 1040 }));
    }
  }

  render();
  return {
    node,
    back: () => ctx.showMenu(),
    debugPhase: () => `prologue/${currentId}`,
    debugChooseFirst: () => {
      const current = byId.get(currentId);
      if (!current) return;
      const option = resolveNext(current, dialogue)[0];
      if (option) select(option);
    },
  };
}

/* ------------------------------------------------------------------ */
/* Исследовательский режим: согласие, PSS-10, вопросы, отчёт          */
/* ------------------------------------------------------------------ */

function researchScreen(): { node: Control; box: VBoxContainer } {
  const node = new Control();
  node.set_anchors_and_offsets_preset(15);
  node.mouse_filter = 2;
  const root = screenMargin(80, 48, 80, 48);
  node.add_child(root);
  const panel = makePanel(C.panel, 0.95, C.goldDim, 10, 30);
  root.add_child(panel);
  const box = vbox(12);
  panel.add_child(box);
  return { node, box };
}

function researchText(box: VBoxContainer, text: string, size = 14, color = C.parchmentDim, width = 1040): void {
  box.add_child(makeLabel(text, { size, color, width }));
}

export function buildConsentScreen(ctx: AppContext): ScreenHandle {
  const { node, box } = researchScreen();
  setMood(ctx, "dark", "celestina");
  let adult = false;

  box.add_child(makeCaption(t(ctx, "research.consentTitle")));
  researchText(box, t(ctx, "research.consentText"), 13, C.parchmentDim, 1020);

  const check = makeButton(t(ctx, "research.adult"), () => {
    adult = !adult;
    check.text = `${adult ? "[x]" : "[ ]"} ${t(ctx, "research.adult")}`;
  }, { size: 14, color: C.muted, width: 340 });
  check.text = `[ ] ${t(ctx, "research.adult")}`;
  box.add_child(check);

  const actions = hbox(10);
  box.add_child(actions);
  actions.add_child(makeButton(t(ctx, "research.agree"), () => {
    if (!adult) return;
    ctx.showPss();
  }, { primary: true, width: 180 }));
  actions.add_child(makeButton(t(ctx, "research.back"), () => ctx.showMenu(), { width: 160, color: C.muted }));

  return { node, back: () => ctx.showMenu() };
}

export function buildPssScreen(ctx: AppContext): ScreenHandle {
  const { node, box } = researchScreen();
  setMood(ctx, "menu", "celestina");
  const q = ctx.pss;
  let index = 0;
  let errorLabel: Label | null = null;

  function render(): void {
    clearChildren(box);
    const item = q.items[index];
    box.add_child(makeCaption(t(ctx, "research.pssIntro")));
    researchText(box, q.instruction, 12, C.muted, 1020);
    box.add_child(spacer(4));
    researchText(box, `${q.prompt} ${item.text}`, 17, C.parchment, 1020);
    box.add_child(spacer(6));

    const options = hbox(6);
    box.add_child(options);
    for (const option of q.scale.options) {
      const selected = ctx.pssAnswers[item.id] === option.value;
      options.add_child(makeButton(`${option.value} — ${option.label}`, () => {
        ctx.pssAnswers[item.id] = option.value;
        if (errorLabel) errorLabel.text = "";
        render();
      }, { size: 13, width: 170, color: selected ? C.gold : C.parchmentDim }));
    }

    errorLabel = makeLabel("", { size: 12, color: C.danger });
    box.add_child(errorLabel);

    const actions = hbox(10);
    box.add_child(actions);
    if (index > 0) actions.add_child(makeButton(t(ctx, "research.prev"), () => {
      index -= 1;
      render();
    }, { width: 150, color: C.muted }));
    actions.add_child(makeButton(index < q.items.length - 1 ? t(ctx, "research.next") : t(ctx, "research.continue"), () => {
      const current = q.items[index];
      if (ctx.pssAnswers[current.id] === undefined) {
        if (errorLabel) errorLabel.text = t(ctx, "research.required");
        return;
      }
      if (index < q.items.length - 1) {
        index += 1;
        render();
        return;
      }
      ctx.showPrologue();
    }, { primary: true, width: 170 }));
  }

  render();
  return { node, back: () => ctx.showMenu() };
}

export function buildControlsScreen(ctx: AppContext): ScreenHandle {
  const { node, box } = researchScreen();
  setMood(ctx, "dawn", "bronn");

  function render(): void {
    clearChildren(box);
    box.add_child(makeCaption(t(ctx, "research.controlsTitle")));
    researchText(box, t(ctx, "research.likeSelf"), 14);
    const selfRow = hbox(6);
    box.add_child(selfRow);
    for (let value = 1; value <= 5; value += 1) {
      selfRow.add_child(makeButton(String(value), () => {
        ctx.controls.likeSelf = value;
        render();
      }, {
        size: 14,
        width: 80,
        color: ctx.controls.likeSelf === value ? C.gold : C.parchmentDim,
      }));
    }

    researchText(box, t(ctx, "research.firstRun"), 14);
    const runRow = hbox(8);
    box.add_child(runRow);
    runRow.add_child(makeButton(t(ctx, "research.yes"), () => {
      ctx.controls.firstRun = true;
      render();
    }, { width: 120, color: ctx.controls.firstRun ? C.gold : C.parchmentDim }));
    runRow.add_child(makeButton(t(ctx, "research.no"), () => {
      ctx.controls.firstRun = false;
      render();
    }, { width: 120, color: !ctx.controls.firstRun ? C.gold : C.parchmentDim }));

    researchText(box, t(ctx, "research.gender"), 12, C.muted);
    const genderRow = hbox(6);
    box.add_child(genderRow);
    const genders: Array<[string, string]> = [
      ["female", t(ctx, "research.genderFemale")],
      ["male", t(ctx, "research.genderMale")],
      ["other", t(ctx, "research.genderOther")],
    ];
    for (const [value, label] of genders) {
      genderRow.add_child(makeButton(label, () => {
        ctx.controls.gender = value;
        render();
      }, { size: 12, width: 150, color: ctx.controls.gender === value ? C.gold : C.parchmentDim }));
    }

    researchText(box, t(ctx, "research.ageGroup"), 12, C.muted);
    const ageRow = hbox(6);
    box.add_child(ageRow);
    const ages: Array<[string, string]> = [
      ["18-24", t(ctx, "research.age18_24")],
      ["25-34", t(ctx, "research.age25_34")],
      ["35-44", t(ctx, "research.age35_44")],
      ["45+", t(ctx, "research.age45Plus")],
    ];
    for (const [value, label] of ages) {
      ageRow.add_child(makeButton(label, () => {
        ctx.controls.ageGroup = value;
        render();
      }, { size: 12, width: 150, color: ctx.controls.ageGroup === value ? C.gold : C.parchmentDim }));
    }

    box.add_child(makeButton(t(ctx, "research.skip"), () => {
      ctx.controls.gender = undefined;
      ctx.controls.ageGroup = undefined;
      render();
    }, { size: 12, width: 180, color: C.muted }));
    box.add_child(makeButton(t(ctx, "research.continue"), () => ctx.showConfirm(), { primary: true, width: 180 }));
  }

  render();
  return { node, back: () => ctx.showMenu() };
}

export function buildConfirmScreen(ctx: AppContext): ScreenHandle {
  const { node, box } = researchScreen();
  setMood(ctx, "dark", "bronn");
  box.add_child(makeCaption(t(ctx, "research.confirmTitle")));
  researchText(box, t(ctx, "research.confirmText"), 14, C.parchmentDim, 1020);
  const actions = hbox(10);
  box.add_child(actions);
  actions.add_child(makeButton(t(ctx, "research.save"), () => ctx.confirmSave(), { primary: true, width: 220 }));
  actions.add_child(makeButton(t(ctx, "research.cancel"), () => ctx.showMenu(), { width: 200, color: C.muted }));
  return { node, back: () => ctx.showMenu() };
}

export function buildReportScreen(ctx: AppContext): ScreenHandle {
  const { node, box } = researchScreen();
  setMood(ctx, "dawn", "bronn");
  box.add_child(makeCaption(t(ctx, "research.reportTitle")));
  researchText(box, t(ctx, "research.saved"), 13, C.muted, 1020);
  box.add_child(spacer(6));
  researchText(box, ctx.analysis?.text ?? t(ctx, "research.insufficient"), 16, C.parchment, 1020);
  box.add_child(makeButton(t(ctx, "research.menu"), () => {
    ctx.clearResearch();
    ctx.showMenu();
  }, { primary: true, width: 180 }));
  return { node, back: () => ctx.showMenu() };
}

/* ------------------------------------------------------------------ */
/* Ошибка данных                                                       */
/* ------------------------------------------------------------------ */

export function buildError(errors: string[]): ScreenHandle {
  const node = new Control();
  node.set_anchors_and_offsets_preset(15);

  const root = screenMargin(64, 56, 64, 56);
  node.add_child(root);

  const panel = makePanel("#1a1012", 0.96, C.danger, 10, 30);
  root.add_child(panel);

  const box = vbox(12);
  panel.add_child(box);
  box.add_child(makeLabel("Данные не загрузились", { size: 28, color: C.parchment, wrap: false }));
  box.add_child(
    makeLabel("Проверьте файлы в res://data. Игра не запущена, чтобы не показывать неполную историю.", {
      size: 16,
      color: C.parchmentDim,
    }),
  );
  box.add_child(spacer(8));
  for (const error of errors.slice(0, 20)) {
    box.add_child(makeLabel(`• ${error}`, { size: 13, color: C.muted }));
  }

  return { node };
}
