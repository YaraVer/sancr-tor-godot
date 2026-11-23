import { Control, DisplayServer, Label, ScrollContainer, VBoxContainer, Vector2 } from "godot";
import type {
  CharactersData,
  ChecksData,
  ChoiceOption,
  EndingsData,
  Mission,
  MissionSession,
  UiStrings,
  WorldData,
} from "../core/types";
import type { BattleDef, BattleState, UnitDef } from "../core/combat";
import { d20Check } from "../core/dice";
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
import { buildMissionResult, letterForResult } from "../core/endings";
import type { LocalStore } from "../core/store";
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
  store: LocalStore;
  backdrop: BackdropHandle;
  firstMissionId: string;
  showMenu(): void;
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
  buttons.add_child(makeButton(t(ctx, "menu.start"), () => ctx.showMission(ctx.firstMissionId), { primary: true, align: "left" }));
  buttons.add_child(makeButton(t(ctx, "menu.map"), () => ctx.showMap(), { align: "left" }));
  buttons.add_child(makeButton(t(ctx, "menu.about"), () => ctx.showAbout(), { align: "left" }));
  buttons.add_child(makeButton(t(ctx, "menu.quit"), () => ctx.quit(), { align: "left" }));

  column.add_child(spacer(30));

  const runs = ctx.store.readRuns();
  const stats = vbox(4);
  column.add_child(stats);
  stats.add_child(makeCaption(`${t(ctx, "menu.runs")}: ${runs.length}`));
  if (runs.length > 0) {
    const last = runs[runs.length - 1];
    stats.add_child(makeLabel(`${t(ctx, "menu.lastRun")}: ${last.endingTitle}`, { size: 14, color: C.muted }));
  }

  row.add_child(hSpacer());

  return {
    node,
    advance: () => ctx.showMission(ctx.firstMissionId),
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

  let session: MissionSession = { ...createSession(mission), episodeIndex: startIndex };
  let index = startIndex;
  let beatIndex = 0;
  let phase: MissionPhase = "beats";
  let fullText = "";
  let revealed = 0;
  let typing = false;
  let checkResult: ReturnType<typeof d20Check> | null = null;
  let battle: BattleState | null = null;
  let battleSelected = "";
  let battleMessage = "";
  let battleDone = false;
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
    const unity = clamp(session.effects.unity ?? 0, 6);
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

  function logEvent(event: string, detail?: Record<string, unknown>): void {
    ctx.store.appendEvent({
      t: new Date().toISOString(),
      sessionId: session.id,
      event,
      detail: { episode: currentEpisode().id, ...(detail ?? {}) },
    });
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
    box.add_child(makeLabel(`d20 + ${check.mod} против ${check.dc}`, { size: 13, color: C.muted }));

    if (!checkResult) {
      box.add_child(spacer(8));
      box.add_child(makeButton(t(ctx, "mission.roll"), () => advance(), { primary: true }));
      return;
    }

    const success = checkResult.success;
    const outcome = success ? check.onSuccess : check.onFailure;
    box.add_child(makeLabel(
      `${t(ctx, success ? "mission.checkSuccess" : "mission.checkFail")} — ${checkResult.total} (${checkResult.rolls.join(", ")})`,
      { size: 18, color: success ? C.gold : C.danger },
    ));
    box.add_child(makeLabel(t(ctx, "mission.continue"), { size: 13, color: C.muted, uppercase: true }));
    // Результат применяется один раз — при броске, а не при отрисовке.
    void outcome;
  }

  function rollCheck(): void {
    const check = currentCheck()!;
    checkResult = d20Check({ label: check.label, mod: check.mod, dc: check.dc });
    const branch = checkResult.success ? check.onSuccess : check.onFailure;
    applyEffects(branch.effects, branch.flags);
    logEvent("check", {
      check: check.id,
      roll: checkResult.rolls,
      total: checkResult.total,
      dc: check.dc,
      success: checkResult.success,
    });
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

    for (const option of choice.options) {
      const button = makeButton(option.label, () => choose(option), { align: "left", size: 17 });
      if (option.hint) button.tooltip_text = option.hint;
      options.add_child(button);
    }
  }

  function choose(option: ChoiceOption): void {
    const result = applyChoice(session, mission, currentEpisode(), option);
    session = result.session;
    ctx.store.appendChoice(result.record);
    updateHud();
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

  const root = screenMargin(64, 44, 64, 40);
  node.add_child(root);
  const box = vbox(12);
  root.add_child(box);

  let zoneIndex = 0;
  let player = { ...ctx.world.zones[0].spawn };
  const trail: Array<{ x: number; y: number }> = [];

  function zone() {
    return ctx.world.zones[zoneIndex];
  }

  function reachedMarker() {
    return zone().markers.find((marker) => marker.x === player.x && marker.y === player.y);
  }

  function mapText(): string {
    return zone().map
      .map((row, y) =>
        [...row]
          .map((cell, x) => {
            if (player.x === x && player.y === y) return " @";
            if (trail.some((point) => point.x === x && point.y === y)) return " +";
            return ` ${cell}`;
          })
          .join(""),
      )
      .join("\n");
  }

  function render(): void {
    clearChildren(box);
    box.add_child(makeCaption(t(ctx, "map.heading")));
    box.add_child(makeLabel(`${t(ctx, "map.zone")}: ${zone().name}`, { size: 22, color: C.parchment, wrap: false }));

    const zones = hbox(8);
    box.add_child(zones);
    ctx.world.zones.forEach((item, index) => {
      zones.add_child(makeButton(item.name, () => {
        zoneIndex = index;
        player = { ...item.spawn };
        trail.length = 0;
        render();
      }, { size: 13, width: 220, primary: index === zoneIndex }));
    });

    box.add_child(spacer(6));
    box.add_child(makeLabel(mapText(), { size: 15, color: C.parchmentDim, wrap: false }));
    box.add_child(makeLabel(t(ctx, "map.moveHint"), { size: 12, color: C.muted }));

    const marker = reachedMarker();
    if (marker) {
      const mission = ctx.missions[ctx.firstMissionId];
      const episodeIndex = mission.episodes.findIndex((episode) => episode.id === marker.episode);
      box.add_child(makeButton(`${t(ctx, "map.enter")}: ${marker.episode}`, () => {
        if (episodeIndex >= 0) ctx.showMission(mission.id, episodeIndex);
      }, { primary: true, width: 300 }));
    } else {
      box.add_child(makeButton("→ " + t(ctx, "map.marker"), () => {
        const target = zone().markers[0];
        if (!target) return;
        const path = bfsPath(parseMap(zone().map), player, { x: target.x, y: target.y });
        if (!path || path.length < 2) return;
        trail.push({ ...player });
        if (trail.length > 6) trail.shift();
        player = { x: path[1].x, y: path[1].y };
        render();
      }, { width: 300 }));
    }

    box.add_child(makeButton(t(ctx, "common.back"), () => ctx.showMenu(), { size: 13, width: 180 }));
  }

  function step(dx: number, dy: number): void {
    const next = { x: player.x + dx, y: player.y + dy };
    if (!parseMap(zone().map).walkable.has(`${next.x},${next.y}`)) return;
    trail.push({ ...player });
    if (trail.length > 6) trail.shift();
    player = next;
    render();
  }

  render();

  return {
    node,
    advance: () => {
      const target = zone().markers[0];
      if (!target) return;
      const path = bfsPath(parseMap(zone().map), player, { x: target.x, y: target.y });
      if (path && path.length > 1) step(path[1].x - player.x, path[1].y - player.y);
    },
    back: () => ctx.showMenu(),
    input: (event: unknown) => {
      const key = (event as { keycode?: number; pressed?: boolean });
      if (!key.pressed || !key.keycode) return;
      const KEY_UP = 4194320;
      const KEY_DOWN = 4194322;
      const KEY_LEFT = 4194319;
      const KEY_RIGHT = 4194321;
      if (key.keycode === KEY_UP) step(0, -1);
      if (key.keycode === KEY_DOWN) step(0, 1);
      if (key.keycode === KEY_LEFT) step(-1, 0);
      if (key.keycode === KEY_RIGHT) step(1, 0);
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
  box.add_child(makeLabel(letterForResult(result, ctx.endings), { size: 17, color: C.parchmentDim }));
  box.add_child(spacer(8));
  box.add_child(makeLabel(ctx.endings.disclaimer, { size: 12, color: C.muted }));

  box.add_child(spacer(18));
  const actions = hbox(10);
  box.add_child(actions);
  actions.add_child(makeButton(t(ctx, "debrief.replay"), () => ctx.showMission(session.missionId), { primary: true }));
  actions.add_child(makeButton(t(ctx, "debrief.menu"), () => ctx.showMenu()));
  actions.add_child(makeButton(t(ctx, "debrief.exportLog"), () => {
    try {
      DisplayServer.clipboard_set(ctx.store.exportLog());
      box.add_child(makeLabel(t(ctx, "debrief.logSaved"), { size: 12, color: C.muted }));
    } catch (error) {
      box.add_child(makeLabel(`Логи остались в ${ctx.store.describeLocation()} (${String(error)})`, { size: 12, color: C.muted }));
    }
  }, { size: 13 }));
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
