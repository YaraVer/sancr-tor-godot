/** Доступ к строкам интерфейса из data/ui.json без падений при пропущенном ключе. */
export function tr(ui: Record<string, unknown>, path: string): string {
  const parts = path.split(".");
  let current: unknown = ui;
  for (const part of parts) {
    if (!current || typeof current !== "object") return path;
    current = (current as Record<string, unknown>)[part];
  }
  return typeof current === "string" ? current : path;
}
