import { DirAccess, FileAccess } from "godot";
import { randomFileName } from "./order";

export interface ResearchRecord {
  buildVersion: string;
  codebookVersion: number;
  pssVersion: string;
  pss: Record<number, number>;
  choices: Record<string, string>;
  order: Record<string, string[]>;
  controls: {
    likeSelf: number;
    firstRun: boolean;
    gender?: string;
    ageGroup?: string;
  };
}

/** Единственное место записи на диск; вызывается только после подтверждения. */
export function saveResearchRecord(record: ResearchRecord): string {
  const dir = "user://research";
  if (!DirAccess.dir_exists_absolute(dir)) {
    DirAccess.make_dir_recursive_absolute(dir);
  }
  const name = randomFileName();
  const file = FileAccess.open(`${dir}/${name}.json`, 2);
  if (!file) throw new Error("Не удалось сохранить запись исследования");
  file.store_string(JSON.stringify(record));
  file.close();
  return name;
}
