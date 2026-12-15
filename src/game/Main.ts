import { Control, InputEvent, OS } from "godot";
import type { MissionSession } from "../core/types";
import type { GameMode } from "../core/session/mode";
import { SessionBuffer } from "../core/psych/sessionBuffer";
import { analyze, type AnalysisResult } from "../core/psych/analyzer";
import { saveResearchRecord } from "../platform/researchStore";
import { buildMissionResult } from "../core/endings";
import { applyChoice, createSession } from "../core/choices";
import { loadGameData, type GameData } from "../platform/data";
import { cleanupLegacyLogs } from "../platform/privacy";
import { createBackdrop, type BackdropHandle } from "./backdrop";
import {
  buildAbout,
  buildDebrief,
  buildError,
  buildMenu,
  buildMission,
  buildMapScreen,
  buildConsentScreen,
  buildPssScreen,
  buildPrologueScreen,
  buildControlsScreen,
  buildConfirmScreen,
  buildReportScreen,
  type AppContext,
  type ScreenHandle,
} from "./screens";

const KEY_ESCAPE = 4194305;
const KEY_ENTER = 4194309;
const KEY_KP_ENTER = 4194310;
const KEY_SPACE = 32;

/**
 * Корневой контроллер настольной версии.
 * Держит данные, фон, текущий экран и локальное хранилище.
 */
export default class Main extends Control {
  private data!: GameData;
  private mode: GameMode = 'play';
  private backdrop!: BackdropHandle;
  private host!: Control;
  private current: ScreenHandle | null = null;
  private pending: ScreenHandle | null = null;
  private context!: AppContext;
  private readonly buffer = new SessionBuffer();
  private pssAnswers: Record<number, number> = {};
  private researchOrder: Record<string, string[]> = {};
  private controls = { likeSelf: 3, firstRun: true, gender: undefined as string | undefined, ageGroup: undefined as string | undefined };
  private analysis: AnalysisResult | null = null;
  private shotMode = false;
  private shotStage = 0;
  private shotTimer = 0;

  _ready(): void {
    this.set_anchors_and_offsets_preset(15);
    this.mouse_filter = 2;

    this.backdrop = createBackdrop();
    this.add_child(this.backdrop.node);

    this.host = new Control();
    this.host.set_anchors_and_offsets_preset(15);
    this.host.mouse_filter = 2;
    this.add_child(this.host);

    // Старые журналы предыдущих версий удаляются при запуске; user://research/ не трогается.
    cleanupLegacyLogs();

    const result = loadGameData();
    if (!result.data) {
      this.swap(buildError(result.errors));
      console.error("Не удалось загрузить данные:", result.errors.join("; "));
      return;
    }

    this.data = result.data;
    this.context = this.buildContext();

    const rawArgs = OS.get_cmdline_user_args();
    const tourMode = rawArgs.has("--tour");
    const tourResearch = rawArgs.has("--tour-research");
    const shotMode = rawArgs.has("--shot");
    if (tourResearch) this.mode = 'research';
    if (tourMode || tourResearch) {
      this.context = this.buildContext();
      this.runTour();
      return;
    }

    this.showMenu();
    if (shotMode) {
      this.shotMode = true;
      console.log("[sancr] screenshots dir:", OS.get_user_data_dir());
    }
  }

  _process(delta: number): void {
    if (this.pending) {
      const next = this.pending;
      this.pending = null;
      this.applySwap(next);
    }
    this.backdrop.tick(delta);
    this.current?.tick?.(delta);
    if (this.shotMode) this.stepScreenshots(delta);
  }

  /** Проверка, что все экраны собираются и вся история проходима. */
  private runTour(): void {
    const missionId = this.context.firstMissionId;
    const mission = this.data.missions[missionId];
    let session = createSession(mission, this.mode);
    for (const episode of mission.episodes) {
      session = applyChoice(session, mission, episode, episode.choice.options[0]).session;
    }
    const result = buildMissionResult(session, this.data.endings);
    console.log(
      `[tour] mission=${mission.id} episodes=${mission.episodes.length} ending=${result.endingId} index=${result.reactionIndex} losses=${result.losses.length}`,
    );

    const screens: ScreenHandle[] = [
      buildMenu(this.context),
      buildMapScreen(this.context),
      buildPrologueScreen(this.context),
      buildMission(this.context, missionId),
      buildDebrief(this.context, session),
      buildAbout(this.context),
      buildError(["tour"]),
    ];
    if (this.mode === 'research') {
      screens.push(
        buildConsentScreen(this.context),
        buildPssScreen(this.context),
        buildControlsScreen(this.context),
        buildConfirmScreen(this.context),
        buildReportScreen(this.context),
      );
    }
    for (const screen of screens) {
      this.host.add_child(screen.node);
      const children = screen.node.get_child_count();
      console.log(`[tour] screen built: children=${children}`);
      this.host.remove_child(screen.node);
      screen.node.queue_free();
    }

    this.runPrologueFlow();
    this.runMissionFlow(missionId);
    console.log("[tour] TOUR OK");
    this.get_tree().quit();
  }

  /** Автопроход пролога до перехода в E1. */
  private runPrologueFlow(): void {
    const handle = buildPrologueScreen(this.context);
    this.host.add_child(handle.node);
    this.current = handle;

    let steps = 0;
    while (steps < 300) {
      steps += 1;
      if (this.pending) {
        const next = this.pending;
        this.pending = null;
        this.applySwap(next);
        break;
      }
      if (!handle.debugPhase?.().startsWith("prologue/")) break;
      handle.debugChooseFirst?.();
    }
    console.log(`[tour] prologue steps=${steps}`);
  }

  /** Полное прохождение миссии через те же обработчики, что и у игрока. */
  private runMissionFlow(missionId: string): void {
    const handle = buildMission(this.context, missionId);
    this.host.add_child(handle.node);
    this.current = handle;

    let steps = 0;
    let choices = 0;
    while (steps < 2000) {
      steps += 1;
      if (this.pending) {
        const next = this.pending;
        this.pending = null;
        this.applySwap(next);
        break;
      }
      if (handle.debugPhase?.() === "choice") {
        choices += 1;
        handle.debugChooseFirst?.();
        continue;
      }
      handle.advance?.();
    }

    console.log(`[tour] flow steps=${steps} choices=${choices}`);
  }

  private stepScreenshots(delta: number): void {
    this.shotTimer += delta;
    if (this.shotTimer < 1.2) return;
    this.shotTimer = 0;

    if (this.shotStage === 0) {
      this.saveShot("shot_menu.png");
      this.showMission(this.context.firstMissionId);
      this.shotStage = 1;
      return;
    }
    if (this.shotStage === 1) {
      this.current?.advance?.();
      this.current?.advance?.();
      this.saveShot("shot_mission.png");

      for (let step = 0; step < 300; step += 1) {
        if (this.pending) break;
        const phase = this.current?.debugPhase?.();
        if (phase === "battle") break;
        if (phase === "choice") this.current?.debugChooseFirst?.();
        else this.current?.advance?.();
      }
      this.shotStage = 5;
      this.shotTimer = 0;
      return;
    }
    if (this.shotStage === 5) {
      this.saveShot("shot_battle.png");
      this.swap(buildMapScreen(this.context));
      this.shotStage = 2;
      return;
    }
    if (this.shotStage === 2) {
      this.saveShot("shot_map.png");
      this.showDebrief(this.sampleSession());
      this.shotStage = 3;
      return;
    }
    if (this.shotStage === 3) {
      this.saveShot("shot_debrief.png");
      this.swap(buildAbout(this.context));
      this.shotStage = 4;
      return;
    }
    this.saveShot("shot_about.png");
    this.get_tree().quit();
  }

  private sampleSession(): MissionSession {
    const mission = this.data.missions[this.context.firstMissionId];
    let session = createSession(mission, this.mode);
    for (const episode of mission.episodes) {
      session = applyChoice(session, mission, episode, episode.choice.options[0]).session;
    }
    return session;
  }

  private saveShot(name: string): void {
    const image = this.get_viewport().get_texture().get_image();
    const path = `${OS.get_user_data_dir()}/${name}`;
    const error = image.save_png(path);
    console.log(`[shot] ${name} -> ${path} (err=${error})`);
  }

  private buildContext(): AppContext {
    const first = this.data.missionIndex.missions.find((entry) => entry.available && this.data.missions[entry.id]);
    return {
      ui: this.data.ui,
      characters: this.data.characters,
      endings: this.data.endings,
      missions: this.data.missions,
      checks: this.data.checks,
      world: this.data.world,
      combat: this.data.combat,
      pss: this.data.pss,
      codebook: this.data.codebook,
      prologue: this.data.prologue,
      prologueMap: this.data.prologueMap,
      buffer: this.buffer,
      pssAnswers: this.pssAnswers,
      researchOrder: this.researchOrder,
      controls: this.controls,
      analysis: this.analysis,
      mode: this.mode,
      backdrop: this.backdrop,
      firstMissionId: first ? first.id : "",
      showMenu: () => this.showMenu(),
      startPlay: () => this.startPlay(),
      startResearch: () => this.startResearch(),
      showConsent: () => this.showConsent(),
      showPss: () => this.showPss(),
      showPrologue: () => this.swap(buildPrologueScreen(this.context)),
      showControls: () => this.showControls(),
      showConfirm: () => this.showConfirm(),
      showReport: () => this.showReport(),
      confirmSave: () => this.confirmSave(),
      clearResearch: () => this.clearResearch(),
      showMission: (missionId: string, episodeIndex?: number) => this.showMission(missionId, episodeIndex),
      showDebrief: (session: MissionSession) => this.showDebrief(session),
      showAbout: () => this.swap(buildAbout(this.context)),
      showMap: () => this.showMap(),
      quit: () => this.quit(),
    };
  }

  private swap(screen: ScreenHandle): void {
    this.pending = screen;
  }

  private applySwap(screen: ScreenHandle): void {
    if (this.current) {
      this.current.node.queue_free();
    }
    this.current = screen;
    this.host.add_child(screen.node);
  }

  private showMenu(): void {
    if (!this.context) return;
    if (this.mode === 'research') this.clearResearch();
    this.swap(buildMenu(this.context));
  }

  private startPlay(): void {
    this.mode = 'play';
    this.context = this.buildContext();
    // Пролог проходят оба режима; PSS-10 и согласие — только research.
    this.swap(buildPrologueScreen(this.context));
  }

  private startResearch(): void {
    this.mode = 'research';
    this.clearResearch();
    this.context = this.buildContext();
    this.swap(buildConsentScreen(this.context));
  }

  private showConsent(): void {
    this.swap(buildConsentScreen(this.context));
  }

  private showPss(): void {
    this.pssAnswers = {};
    this.context = this.buildContext();
    this.swap(buildPssScreen(this.context));
  }

  private showControls(): void {
    this.swap(buildControlsScreen(this.context));
  }

  private showConfirm(): void {
    this.swap(buildConfirmScreen(this.context));
  }

  private confirmSave(): void {
    const available: Record<string, string[]> = {};
    const labels: Record<string, string> = {};
    for (const episode of this.data.missions[this.context.firstMissionId].episodes) {
      available[episode.id] = episode.choice.options.map((option) => option.id);
      labels[episode.id] = episode.title;
    }
    this.analysis = analyze({
      records: this.buffer.all(),
      available,
      labels,
      codebook: this.data.codebook,
      prologueMap: this.data.prologueMap,
    });
    saveResearchRecord({
      buildVersion: this.data.ui.app.version,
      codebookVersion: this.data.codebook.version,
      pssVersion: this.data.pss.version,
      pss: this.pssAnswers,
      choices: Object.fromEntries(this.buffer.all().map((entry) => [entry.situation, entry.optionId])),
      order: this.researchOrder,
      controls: this.controls,
    });
    this.context = this.buildContext();
    this.swap(buildReportScreen(this.context));
  }

  private showReport(): void {
    this.swap(buildReportScreen(this.context));
  }

  private clearResearch(): void {
    this.buffer.clear();
    this.pssAnswers = {};
    this.researchOrder = {};
    this.controls = { likeSelf: 3, firstRun: true, gender: undefined, ageGroup: undefined };
    this.analysis = null;
    if (this.context) this.context = this.buildContext();
  }

  private showMission(missionId: string, episodeIndex = 0): void {
    if (!this.context || !this.data.missions[missionId]) return;
    this.swap(buildMission(this.context, missionId, episodeIndex));
  }

  private showMap(): void {
    if (!this.context || this.mode !== 'play') return;
    this.swap(buildMapScreen(this.context));
  }

  private showDebrief(session: MissionSession): void {
    if (!this.context) return;
    this.swap(buildDebrief(this.context, session));
  }

  private quit(): void {
    this.get_tree().quit();
  }

  _unhandled_input(event: InputEvent): void {
    const key = (event as unknown as { keycode?: number }).keycode;
    const pressed = (event as unknown as { pressed?: boolean }).pressed;
    if (!key || !pressed || !this.current) return;

    if (key === KEY_ESCAPE) {
      this.current.back?.();
      return;
    }
    this.current.input?.(event);
    if (key === KEY_SPACE || key === KEY_ENTER || key === KEY_KP_ENTER) {
      this.current.advance?.();
    }
  }
}
