import { DirAccess, FileAccess } from "godot";

/**
 * Удаляет только устаревшие журналы предыдущих версий.
 * Папка user://research/ и всё, что в ней, не трогается.
 */
const LEGACY_FILES = [
  "user://choice_log.jsonl",
  "user://event_log.jsonl",
  "user://runs.jsonl",
];
const LEGACY_FOLDERS = ["user://logs"];

function removeLogFolder(path: string): void {
  if (!DirAccess.dir_exists_absolute(path)) return;
  const dir = DirAccess.open(path);
  if (dir) {
    dir.list_dir_begin();
    for (let i = 0; i < 500; i += 1) {
      const name = dir.get_next();
      if (!name) break;
      if (name === "." || name === ".." || dir.current_is_dir()) continue;
      try { dir.remove(name); } catch { /* best effort */ }
    }
    dir.list_dir_end();
  }
  try { DirAccess.remove_absolute(path); } catch { /* best effort */ }
}

export function cleanupLegacyLogs(): void {
  for (const path of LEGACY_FILES) {
    if (!FileAccess.file_exists(path)) continue;
    try { DirAccess.remove_absolute(path); } catch { /* best effort */ }
  }
  for (const path of LEGACY_FOLDERS) removeLogFolder(path);
}
