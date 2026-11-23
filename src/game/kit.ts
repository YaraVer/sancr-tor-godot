import {
  Button,
  Callable,
  Color,
  ColorRect,
  Control,
  HBoxContainer,
  Label,
  MarginContainer,
  Node,
  PanelContainer,
  StyleBoxFlat,
  VBoxContainer,
  Vector2,
} from "godot";

/** Палитра интерфейса. Все цвета — в одном месте, чтобы тон игры не расползался. */
export const C = {
  ink: "#07090e",
  inkSoft: "#0d1017",
  panel: "#12141c",
  panelSoft: "#181a23",
  gold: "#d8b26a",
  goldDim: "#8d7440",
  parchment: "#e8dfcb",
  parchmentDim: "#c3b9a4",
  muted: "#8f887a",
  warm: "#c8763c",
  cold: "#7d9ab0",
  danger: "#a8503c",
};

export function hex(value: string, alpha = 1): Color {
  const clean = value.replace("#", "");
  const r = parseInt(clean.slice(0, 2), 16) / 255;
  const g = parseInt(clean.slice(2, 4), 16) / 255;
  const b = parseInt(clean.slice(4, 6), 16) / 255;
  return new Color(r, g, b, alpha);
}

export interface LabelOptions {
  size?: number;
  color?: string;
  alpha?: number;
  width?: number;
  align?: "left" | "center" | "right";
  wrap?: boolean;
  uppercase?: boolean;
}

export function makeLabel(text: string, options: LabelOptions = {}): Label {
  const label = new Label();
  label.text = options.uppercase ? text.toUpperCase() : text;
  label.add_theme_font_size_override("font_size", options.size ?? 18);
  label.add_theme_color_override("font_color", hex(options.color ?? C.parchment, options.alpha ?? 1));
  if (options.width) {
    label.custom_minimum_size = new Vector2(options.width, 0);
  }
  if (options.wrap !== false) {
    label.autowrap_mode = 3;
  }
  if (options.align === "center") label.horizontal_alignment = 1;
  if (options.align === "right") label.horizontal_alignment = 2;
  return label;
}

export function makeCaption(text: string): Label {
  const label = makeLabel(text, { size: 13, color: C.muted, uppercase: true, wrap: false });
  return label;
}

function buttonStyle(bg: string, border: string, alpha: number, radius: number, borderWidth: number): StyleBoxFlat {
  const style = new StyleBoxFlat();
  style.bg_color = hex(bg, alpha);
  style.border_color = hex(border, 0.9);
  style.set_border_width_all(borderWidth);
  style.set_corner_radius_all(radius);
  style.content_margin_left = 22;
  style.content_margin_right = 22;
  style.content_margin_top = 12;
  style.content_margin_bottom = 12;
  return style;
}

export interface ButtonOptions {
  primary?: boolean;
  width?: number;
  size?: number;
  align?: "left" | "center";
}

export function makeButton(text: string, onPress: () => void, options: ButtonOptions = {}): Button {
  const button = new Button();
  button.text = text;
  button.custom_minimum_size = new Vector2(options.width ?? 0, 46);
  button.add_theme_font_size_override("font_size", options.size ?? 18);
  button.alignment = options.align === "left" ? 0 : 1;
  button.add_theme_stylebox_override("normal", buttonStyle(C.panelSoft, options.primary ? C.gold : C.goldDim, 0.92, 6, options.primary ? 1 : 1));
  button.add_theme_stylebox_override("hover", buttonStyle("#242733", C.gold, 0.96, 6, 1));
  button.add_theme_stylebox_override("pressed", buttonStyle("#2c2a24", C.gold, 1, 6, 2));
  button.add_theme_stylebox_override("focus", buttonStyle(C.panelSoft, C.gold, 0.0, 6, 1));
  button.add_theme_stylebox_override("disabled", buttonStyle(C.inkSoft, C.muted, 0.4, 6, 1));
  button.add_theme_color_override("font_color", hex(options.primary ? C.parchment : C.parchmentDim));
  button.add_theme_color_override("font_hover_color", hex("#fff4da"));
  button.add_theme_color_override("font_pressed_color", hex("#fff4da"));
  button.pressed.connect(Callable.create(onPress));
  return button;
}

export function makePanel(bg = C.panel, alpha = 0.9, border = C.goldDim, radius = 8, margin = 26): PanelContainer {
  const panel = new PanelContainer();
  const style = new StyleBoxFlat();
  style.bg_color = hex(bg, alpha);
  style.border_color = hex(border, 0.45);
  style.set_border_width_all(1);
  style.set_corner_radius_all(radius);
  style.set_content_margin_all(margin);
  panel.add_theme_stylebox_override("panel", style);
  return panel;
}

export function vbox(separation = 10): VBoxContainer {
  const box = new VBoxContainer();
  box.add_theme_constant_override("separation", separation);
  return box;
}

export function hbox(separation = 10): HBoxContainer {
  const box = new HBoxContainer();
  box.add_theme_constant_override("separation", separation);
  return box;
}

export function margin(all: number): MarginContainer {
  return margin4(all, all, all, all);
}

export function margin4(left: number, top: number, right: number, bottom: number): MarginContainer {
  const container = new MarginContainer();
  container.set_anchors_and_offsets_preset(15);
  container.add_theme_constant_override("margin_left", left);
  container.add_theme_constant_override("margin_top", top);
  container.add_theme_constant_override("margin_right", right);
  container.add_theme_constant_override("margin_bottom", bottom);
  return container;
}

export function spacer(height: number): Control {
  const control = new Control();
  control.custom_minimum_size = new Vector2(0, height);
  control.mouse_filter = 2;
  return control;
}

export function hSpacer(width = 0): Control {
  const control = new Control();
  control.custom_minimum_size = new Vector2(width, 0);
  control.size_flags_horizontal = 3;
  control.mouse_filter = 2;
  return control;
}

export function clearChildren(node: Node): void {
  for (const child of node.get_children()) {
    child.queue_free();
    node.remove_child(child);
  }
}

export function rule(width = 0, colorHex = C.goldDim, alpha = 0.6): ColorRect {
  const rect = new ColorRect();
  rect.color = hex(colorHex, alpha);
  rect.custom_minimum_size = new Vector2(width, 1);
  rect.mouse_filter = 2;
  return rect;
}

/** Полноэкранный контейнер с одинаковыми отступами. */
export function screenMargin(left = 72, top = 52, right = 72, bottom = 48): MarginContainer {
  return margin4(left, top, right, bottom);
}
