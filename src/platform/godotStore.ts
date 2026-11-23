import { FileAccess } from "godot";
import type { ChoiceRecord } from "../core/types";
import type { LocalStore, RunSummary } from "../core/store";

/**
 * Локальное хранилище настольной версии.
 * Всё лежит в user:// (папка пользователя Godot), в сеть ничего не уходит.
 */
export class GodotStore implements LocalStore {
  private readonly choicesPath = "user://choice_log.jsonl";
  private readonly runsPath = "user://runs.jsonl";

  appendChoice(record: ChoiceRecord): void {
    this.appendLine(this.choicesPath, JSON.stringify(record));
  }

  appendRun(summary: RunSummary): void {
    this.appendLine(this.runsPath, JSON.stringify(summary));
  }

  readRuns(): RunSummary[] {
    const raw = this.readText(this.runsPath);
    if (!raw) return [];
    const runs: RunSummary[] = [];
    for (const line of raw.split("\n")) {
      const trimmed = line.trim();
      if (!trimmed) continue;
      try {
        runs.push(JSON.parse(trimmed) as RunSummary);
      } catch {
        // Повреждённую строку просто пропускаем: журнал не должен ломать игру.
      }
    }
    return runs;
  }

  describeLocation(): string {
    return "user://";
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
