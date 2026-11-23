import { FileAccess } from "godot";
import type { ChoiceRecord, GameEvent } from "../core/types";
import type { LocalStore, RunSummary } from "../core/store";

/**
 * Локальное хранилище настольной версии.
 * Всё лежит в user:// (папка пользователя Godot), в сеть ничего не уходит.
 */
export class GodotStore implements LocalStore {
  private readonly choicesPath = "user://choice_log.jsonl";
  private readonly eventsPath = "user://event_log.jsonl";
  private readonly runsPath = "user://runs.jsonl";

  appendChoice(record: ChoiceRecord): void {
    this.appendLine(this.choicesPath, JSON.stringify(record));
  }

  appendEvent(event: GameEvent): void {
    this.appendLine(this.eventsPath, JSON.stringify(event));
  }

  appendRun(summary: RunSummary): void {
    this.appendLine(this.runsPath, JSON.stringify(summary));
  }

  readEvents(): GameEvent[] {
    return this.readLines<GameEvent>(this.eventsPath);
  }

  exportLog(): string {
    return [this.readText(this.choicesPath), this.readText(this.eventsPath)]
      .filter((text) => text.length > 0)
      .join("")
      .trimEnd();
  }

  readRuns(): RunSummary[] {
    return this.readLines<RunSummary>(this.runsPath);
  }

  describeLocation(): string {
    return "user://";
  }

  private readLines<T>(path: string): T[] {
    const raw = this.readText(path);
    if (!raw) return [];
    const items: T[] = [];
    for (const line of raw.split("\n")) {
      const trimmed = line.trim();
      if (!trimmed) continue;
      try {
        items.push(JSON.parse(trimmed) as T);
      } catch {
        // Повреждённую строку просто пропускаем: журнал не должен ломать игру.
      }
    }
    return items;
  }

  private readText(path: string): string {
    if (!FileAccess.file_exists(path)) return "";
    const file = FileAccess.open(path, 1);
    if (!file) return "";
    const text = file.get_as_text();
    file.close();
    return text;
  }

  private appendLine(path: string, line: string): void {
    const previous = this.readText(path);
    const file = FileAccess.open(path, 2);
    if (!file) {
      console.error(`Не удалось записать ${path}`);
      return;
    }
    file.store_string(previous + line + "\n");
    file.close();
  }
}
