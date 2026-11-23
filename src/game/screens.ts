import { Control, Label, ScrollContainer, VBoxContainer, Vector2 } from "godot";
import type {
  CharactersData,
  ChoiceOption,
  EndingsData,
  Mission,
  MissionSession,
  UiStrings,
} from "../core/types";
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
  store: LocalStore;
  backdrop: BackdropHandle;
  firstMissionId: string;
  showMenu(): void;
  showMission(missionId: string): void;
  showDebrief(session: MissionSession): void;
  showAbout(): void;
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

type MissionPhase = "beats" | "choice" | "outcome";

export function buildMission(ctx: AppContext, missionId: string): ScreenHandle {
  const mission = ctx.missions[missionId];
  const node = new Control();
  node.set_anchors_and_offsets_preset(15);
  node.mouse_filter = 2;

  let session: MissionSession = createSession(mission);
  let index = 0;
  let beatIndex = 0;
  let phase: MissionPhase = "beats";
  let fullText = "";
  let revealed = 0;
  let typing = false;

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
  left.add_child(episodeLabel);
  left.add_child(locationLabel);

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

    renderBeat();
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
      nextEpisode();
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
