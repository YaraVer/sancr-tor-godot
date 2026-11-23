import { Callable, Color, Control, PackedVector2Array, Rect2, Vector2 } from "godot";
import type { CharacterPalette, FigureKind } from "../core/types";
import { hex } from "./kit";

interface MoodPalette {
  top: string;
  bottom: string;
  glow: string;
  fog: string;
}

const MOODS: Record<string, MoodPalette> = {
  menu: { top: "#07090e", bottom: "#1c1724", glow: "#6b5738", fog: "#5c6a80" },
  mission: { top: "#05070b", bottom: "#141a23", glow: "#2f4d5e", fog: "#4d6274" },
  dark: { top: "#030409", bottom: "#0e0f17", glow: "#3a2a4a", fog: "#3f4a5c" },
  dawn: { top: "#0b0e15", bottom: "#2b2230", glow: "#a9633a", fog: "#7a6a72" },
};

export interface BackdropHandle {
  node: Control;
  setMood(mood: string): void;
  setFigure(kind: FigureKind | null, palette: CharacterPalette | null): void;
  tick(delta: number): void;
}

/**
 * Гладкий процедурный фон: градиент, своды, туман, силуэт персонажа.
 * Никакого пиксель-арта — только формы и свет.
 *
 * Реализован как фабрика: GodotJS надёжно работает только с одним
 * default-классом на файл, поэтому фон — обычный Control с draw-сигналом.
 */
export function createBackdrop(): BackdropHandle {
  const node = new Control();
  node.set_anchors_and_offsets_preset(15);
  node.mouse_filter = 2;

  let time = 0;
  let mood = "menu";
  let figure: FigureKind | null = null;
  let palette: CharacterPalette | null = null;

  let top = hex(MOODS.menu.top);
  let bottom = hex(MOODS.menu.bottom);
  let glow = hex(MOODS.menu.glow);
  let fog = hex(MOODS.menu.fog);

  const dust: Array<{ x: number; y: number; r: number; speed: number; phase: number }> = [];
  for (let i = 0; i < 34; i += 1) {
    dust.push({
      x: (i * 97) % 1280,
      y: (i * 173) % 720,
      r: 0.8 + ((i * 13) % 7) * 0.25,
      speed: 0.2 + ((i * 7) % 5) * 0.08,
      phase: i * 1.7,
    });
  }

  function ellipse(cx: number, cy: number, rx: number, ry: number, color: Color, segments = 30): void {
    const points = new PackedVector2Array();
    for (let i = 0; i < segments; i += 1) {
      const angle = (i / segments) * Math.PI * 2;
      points.push_back(new Vector2(cx + Math.cos(angle) * rx, cy + Math.sin(angle) * ry));
    }
    node.draw_colored_polygon(points, color);
  }

  function polygon(points: number[][], color: Color): void {
    const packed = new PackedVector2Array();
    for (const [x, y] of points) packed.push_back(new Vector2(x, y));
    node.draw_colored_polygon(packed, color);
  }

  function drawFigure(kind: FigureKind, colors: CharacterPalette, centerX: number, baseY: number, scale: number): void {
    const breathe = Math.sin(time * 1.1) * 2;
    const cloak = hex(colors.cloak, 0.96);
    const cloth = hex(colors.cloth, 0.92);
    const skin = hex(colors.skin, 0.95);
    const hair = hex(colors.hair, 0.95);
    const accent = hex(colors.accent, 0.9);
    const metal = hex(colors.metal, 0.9);

    const widthScale = kind === "broad" ? 1.3 : kind === "small" ? 0.8 : kind === "wraith" ? 0.85 : 1;
    const heightScale = kind === "wraith" ? 1.12 : kind === "small" ? 0.8 : kind === "tall" ? 1.05 : 1;
    const H = 300 * scale * heightScale;
    const shoulderY = baseY - 0.7 * H + breathe;
    const headY = baseY - 0.875 * H + breathe;
    const headR = 0.063 * H;
    const halfShoulder = 0.125 * H * widthScale;
    const halfHip = 0.155 * H * widthScale;

    // Тень на полу.
    ellipse(centerX, baseY + 0.012 * H, halfHip * 1.7, 0.035 * H, new Color(0, 0, 0, 0.35));

    if (kind === "wraith") {
      polygon(
        [
          [centerX - halfShoulder * 0.9, shoulderY],
          [centerX - halfHip, baseY - 0.12 * H],
          [centerX - halfHip * 0.55, baseY],
          [centerX - 0.03 * H, baseY - 0.06 * H],
          [centerX + 0.035 * H, baseY],
          [centerX + halfHip * 0.8, baseY - 0.09 * H],
          [centerX + halfShoulder * 0.95, shoulderY - 0.02 * H],
        ],
        new Color(cloak.r, cloak.g, cloak.b, 0.72),
      );
      ellipse(centerX, headY, headR * 0.95, headR * 1.15, new Color(cloak.r, cloak.g, cloak.b, 0.9));
      node.draw_circle(new Vector2(centerX - headR * 0.35, headY), headR * 0.11, accent);
      node.draw_circle(new Vector2(centerX + headR * 0.35, headY), headR * 0.11, accent);
      return;
    }

    // Плащ: узкие плечи, мягкий подол.
    polygon(
      [
        [centerX - halfShoulder, shoulderY],
        [centerX - halfShoulder * 1.12, baseY - 0.56 * H],
        [centerX - halfShoulder * 0.92, baseY - 0.4 * H],
        [centerX - halfHip, baseY - 0.02 * H],
        [centerX - halfHip * 0.92, baseY],
        [centerX, baseY - 0.012 * H],
        [centerX + halfHip * 0.92, baseY],
        [centerX + halfHip, baseY - 0.02 * H],
        [centerX + halfShoulder * 0.92, baseY - 0.4 * H],
        [centerX + halfShoulder * 1.12, baseY - 0.56 * H],
        [centerX + halfShoulder, shoulderY],
      ],
      cloak,
    );

    // Внутренняя одежда, пояс, застёжка.
    polygon(
      [
        [centerX - 0.055 * H * widthScale, shoulderY + 0.015 * H],
        [centerX - 0.075 * H * widthScale, baseY - 0.05 * H],
        [centerX + 0.075 * H * widthScale, baseY - 0.05 * H],
        [centerX + 0.055 * H * widthScale, shoulderY + 0.015 * H],
      ],
      cloth,
    );
    node.draw_rect(
      new Rect2(centerX - 0.08 * H * widthScale, baseY - 0.33 * H, 0.16 * H * widthScale, 0.018 * H),
      metal,
    );
    node.draw_rect(new Rect2(centerX - 0.012 * H, shoulderY + 0.03 * H, 0.024 * H, 0.13 * H), accent);

    // Плечи — часть силуэта, а не отдельные шары.
    ellipse(centerX - halfShoulder * 0.78, shoulderY + 0.008 * H, 0.058 * H * widthScale, 0.04 * H, cloak);
    ellipse(centerX + halfShoulder * 0.78, shoulderY + 0.008 * H, 0.058 * H * widthScale, 0.04 * H, cloak);

    if (kind === "armored") {
      ellipse(centerX - halfShoulder * 0.82, shoulderY - 0.005 * H, 0.062 * H, 0.042 * H, metal);
      ellipse(centerX + halfShoulder * 0.82, shoulderY - 0.005 * H, 0.062 * H, 0.042 * H, metal);
    }

    // Шея и голова.
    node.draw_rect(
      new Rect2(centerX - 0.015 * H, headY + headR * 0.55, 0.03 * H, shoulderY - headY - headR * 0.4),
      skin,
    );

    if (kind === "hooded") {
      ellipse(centerX, headY - 0.005 * H, headR * 1.6, headR * 1.75, new Color(cloak.r, cloak.g, cloak.b, 0.98));
      node.draw_circle(new Vector2(centerX, headY + 0.012 * H), headR * 0.82, new Color(0.02, 0.02, 0.03, 0.55));
      node.draw_circle(new Vector2(centerX, headY + 0.012 * H), headR * 0.64, skin);
    } else {
      if (kind === "tall") {
        // Длинные волосы, уходящие на плечо.
        polygon(
          [
            [centerX - headR * 0.85, headY - headR * 0.6],
            [centerX - headR * 1.55, headY + 0.2 * H],
            [centerX - headR * 0.5, headY + 0.17 * H],
            [centerX - headR * 0.3, headY + headR * 0.1],
          ],
          hair,
        );
      }
      ellipse(centerX, headY - headR * 0.3, headR * 1.06, headR * 1.0, hair);
      node.draw_circle(new Vector2(centerX, headY), headR, hair);
      node.draw_circle(new Vector2(centerX, headY + headR * 0.26), headR * 0.62, skin);
    }

    // Тёплый блик — единственный «свет» на фигуре.
    ellipse(centerX - halfShoulder * 0.5, shoulderY + 0.02 * H, 0.03 * H, 0.09 * H, new Color(1, 0.86, 0.6, 0.045));
  }

  function draw(): void {
    const size = node.size;
    if (size.x < 8 || size.y < 8) return;

    const bands = 36;
    const bandHeight = size.y / bands;
    for (let i = 0; i < bands; i += 1) {
      const t = i / (bands - 1);
      const color = top.lerp(bottom, Math.pow(t, 0.85));
      node.draw_rect(new Rect2(0, i * bandHeight, size.x, bandHeight + 1), color);
    }

    const archX = size.x * 0.7;
    const archY = size.y * 0.44;
    for (let i = 6; i >= 1; i -= 1) {
      ellipse(archX, archY, 90 + i * 46, 120 + i * 40, new Color(glow.r, glow.g, glow.b, 0.022));
    }

    const stone = new Color(fog.r * 0.55, fog.g * 0.55, fog.b * 0.6, 0.5);
    const stoneSoft = new Color(fog.r * 0.5, fog.g * 0.5, fog.b * 0.55, 0.28);
    const archLeft = archX - 120;
    const archRight = archX + 120;
    polygon(
      [
        [archLeft, size.y * 0.86],
        [archLeft, archY],
        [archLeft + 30, archY - 70],
        [archX, archY - 104],
        [archRight - 30, archY - 70],
        [archRight, archY],
        [archRight, size.y * 0.86],
        [archRight - 34, size.y * 0.86],
        [archRight - 34, archY + 26],
        [archX, archY - 44],
        [archLeft + 34, archY + 26],
        [archLeft + 34, size.y * 0.86],
      ],
      stoneSoft,
    );
    node.draw_rect(new Rect2(archLeft - 54, archY, 26, size.y * 0.86 - archY), stone);
    node.draw_rect(new Rect2(archRight + 28, archY, 26, size.y * 0.86 - archY), stone);

    const floorY = size.y * 0.86;
    node.draw_rect(new Rect2(0, floorY, size.x, size.y - floorY), new Color(0.04, 0.045, 0.06, 0.9));
    for (let i = 0; i < 7; i += 1) {
      const t = i / 6;
      const y = floorY + (size.y - floorY) * t * t;
      node.draw_line(new Vector2(0, y), new Vector2(size.x, y), new Color(fog.r, fog.g, fog.b, 0.08), 1, true);
    }
    for (let i = -4; i <= 4; i += 1) {
      const x = size.x / 2 + i * 150;
      node.draw_line(
        new Vector2(size.x / 2 + i * 44, floorY),
        new Vector2(x, size.y),
        new Color(fog.r, fog.g, fog.b, 0.06),
        1,
        true,
      );
    }

    for (let i = 0; i < 5; i += 1) {
      const drift = Math.sin(time * 0.13 + i * 1.4) * 46;
      const x = ((i * 283 + 140 + drift) % (size.x + 400)) - 200;
      const y = size.y * 0.58 + Math.sin(time * 0.19 + i) * 22 + i * 26;
      ellipse(x, y, 210 + i * 30, 74 + i * 10, new Color(fog.r, fog.g, fog.b, 0.045));
    }

    for (const mote of dust) {
      const x = mote.x % Math.max(1, size.x);
      const y = (mote.y + Math.sin(time * mote.speed + mote.phase) * 14) % Math.max(1, size.y);
      const alpha = 0.1 + Math.sin(time * 0.7 + mote.phase) * 0.05;
      node.draw_circle(new Vector2(x, y), mote.r, new Color(0.9, 0.84, 0.68, Math.max(0.02, alpha)));
    }

    if (figure && palette) {
      drawFigure(figure, palette, archX - 6, floorY + 8, Math.min(1.15, size.y / 720));
    }

    for (let i = 0; i < 12; i += 1) {
      const alpha = 0.05 - i * 0.004;
      node.draw_rect(new Rect2(i * 6, 0, 6, size.y), new Color(0, 0, 0, Math.max(0, alpha)));
      node.draw_rect(new Rect2(size.x - (i + 1) * 6, 0, 6, size.y), new Color(0, 0, 0, Math.max(0, alpha)));
    }
  }

  node.draw.connect(Callable.create(draw));

  return {
    node,
    setMood(next: string): void {
      if (MOODS[next]) mood = next;
    },
    setFigure(kind: FigureKind | null, colors: CharacterPalette | null): void {
      figure = kind;
      palette = colors;
    },
    tick(delta: number): void {
      time += delta;
      const target = MOODS[mood] ?? MOODS.menu;
      const step = Math.min(1, delta * 2.2);
      top = top.lerp(hex(target.top), step);
      bottom = bottom.lerp(hex(target.bottom), step);
      glow = glow.lerp(hex(target.glow), step);
      fog = fog.lerp(hex(target.fog), step);
      node.queue_redraw();
    },
  };
}
