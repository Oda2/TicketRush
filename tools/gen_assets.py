#!/usr/bin/env python3
"""Gera os assets procedurais do TicketRush (ícones SVG e sons WAV).

Uso: python3 tools/gen_assets.py   (a partir da raiz do projeto Godot)
Os arquivos gerados são versionáveis; o script existe só para documentar a origem.
"""
from __future__ import annotations

import math
import os
import struct
import wave

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
ICONS = os.path.join(ROOT, "assets", "icons")
AUDIO = os.path.join(ROOT, "assets", "audio")
SAMPLE_RATE = 22050


def write_text(path: str, content: str) -> None:
    os.makedirs(os.path.dirname(path), exist_ok=True)
    with open(path, "w", encoding="utf-8") as fh:
        fh.write(content)
    print("gerado:", os.path.relpath(path, ROOT))


# ---------------------------------------------------------------------------
# Ícones SVG
# ---------------------------------------------------------------------------

def _face(cy_offset: int = 0, angry: bool = False) -> str:
    y = 48 + cy_offset
    eyes = f'<circle cx="36" cy="{y - 4}" r="5" fill="#0d1424"/>' \
           f'<circle cx="60" cy="{y - 4}" r="5" fill="#0d1424"/>'
    if angry:
        brows = f'<path d="M28 {y - 14} L43 {y - 9}" stroke="#0d1424" stroke-width="4" stroke-linecap="round"/>' \
                f'<path d="M68 {y - 14} L53 {y - 9}" stroke="#0d1424" stroke-width="4" stroke-linecap="round"/>'
    else:
        brows = ""
    smile = f'<path d="M37 {y + 9} Q48 {y + 19} 59 {y + 9}" stroke="#0d1424" stroke-width="4" ' \
            f'fill="none" stroke-linecap="round"/>'
    return eyes + brows + smile


def passenger_svg(body: str, stroke: str, extra: str = "", face_extra: str = "",
                  cy_offset: int = 0) -> str:
    return f"""<svg xmlns="http://www.w3.org/2000/svg" width="96" height="96" viewBox="0 0 96 96">
  {extra}
  <circle cx="48" cy="48" r="40" fill="{body}" stroke="{stroke}" stroke-width="5"/>
  {_face(cy_offset)}
  {face_extra}
</svg>
"""


def skill_svg(color: str, inner: str) -> str:
    return f"""<svg xmlns="http://www.w3.org/2000/svg" width="64" height="64" viewBox="0 0 64 64">
  <rect x="2" y="2" width="60" height="60" rx="14" fill="#131b2e" stroke="{color}" stroke-width="3"/>
  {inner.format(c=color)}
</svg>
"""


def generate_icons() -> None:
    write_text(os.path.join(ICONS, "passenger_comum.svg"), passenger_svg(
        "#5B9BD5", "#2F5F8F"))

    write_text(os.path.join(ICONS, "passenger_forte.svg"), passenger_svg(
        "#ED7D31", "#9A4A14",
        face_extra='<path d="M13 34 Q48 22 83 34" stroke="#7a1f1f" stroke-width="8" fill="none"/>'))

    write_text(os.path.join(ICONS, "passenger_elite.svg"), passenger_svg(
        "#9B59B6", "#5B2C6F",
        extra='<path d="M26 22 L30 6 L40 16 L48 4 L56 16 L66 6 L70 22 Z" fill="#F1C40F" '
              'stroke="#8A6D0B" stroke-width="3" stroke-linejoin="round"/>',
        cy_offset=6, face_extra=""))

    write_text(os.path.join(ICONS, "passenger_lendario.svg"), passenger_svg(
        "#F1C40F", "#9A7D0A",
        extra='<circle cx="48" cy="48" r="45" fill="#F1C40F" opacity="0.18"/>'
              '<path d="M24 22 L29 4 L39 14 L48 2 L57 14 L67 4 L72 22 Z" fill="#FFE066" '
              'stroke="#9A7D0A" stroke-width="3" stroke-linejoin="round"/>'
              '<circle cx="29" cy="12" r="2.5" fill="#E74C3C"/>'
              '<circle cx="48" cy="9" r="2.5" fill="#2ECC71"/>'
              '<circle cx="67" cy="12" r="2.5" fill="#3498DB"/>',
        cy_offset=8))

    # Categorias de habilidade (cores espelham SkillTree.CATEGORY_COLORS)
    write_text(os.path.join(ICONS, "skill_raio.svg"), skill_svg("#7DC8FF", """
  <circle cx="32" cy="32" r="16" fill="none" stroke="{c}" stroke-width="3"/>
  <circle cx="32" cy="32" r="4" fill="{c}"/>
  <path d="M32 6 L27 14 L37 14 Z" fill="{c}"/>
  <path d="M32 58 L27 50 L37 50 Z" fill="{c}"/>
  <path d="M6 32 L14 27 L14 37 Z" fill="{c}"/>
  <path d="M58 32 L50 27 L50 37 Z" fill="{c}"/>"""))

    write_text(os.path.join(ICONS, "skill_forca.svg"), skill_svg("#FF8C66", """
  <path d="M36 8 L18 36 L30 36 L26 56 L46 28 L34 28 Z" fill="{c}" stroke="{c}" stroke-width="2" stroke-linejoin="round"/>"""))

    write_text(os.path.join(ICONS, "skill_tempo.svg"), skill_svg("#FAD970", """
  <circle cx="32" cy="32" r="20" fill="none" stroke="{c}" stroke-width="4"/>
  <path d="M32 19 L32 32 L42 38" fill="none" stroke="{c}" stroke-width="4" stroke-linecap="round" stroke-linejoin="round"/>"""))

    write_text(os.path.join(ICONS, "skill_valor.svg"), skill_svg("#FFC74D", """
  <circle cx="32" cy="32" r="20" fill="{c}" opacity="0.25"/>
  <circle cx="32" cy="32" r="20" fill="none" stroke="{c}" stroke-width="4"/>
  <path d="M32 18 L41 32 L32 46 L23 32 Z" fill="{c}"/>"""))

    write_text(os.path.join(ICONS, "skill_spawn.svg"), skill_svg("#99EBA6", """
  <path d="M32 12 L32 52 M12 32 L52 32" stroke="{c}" stroke-width="7" stroke-linecap="round"/>
  <circle cx="51" cy="13" r="5" fill="{c}"/>
  <circle cx="13" cy="51" r="5" fill="{c}"/>"""))

    write_text(os.path.join(ICONS, "skill_inicio.svg"), skill_svg("#8CE8F0", """
  <circle cx="24" cy="23" r="6" fill="{c}"/>
  <circle cx="40" cy="23" r="6" fill="{c}"/>
  <path d="M13 47 C13 38 18 34 24 34 C30 34 35 38 35 47 Z" fill="{c}"/>
  <path d="M31 47 C31 38 36 34 42 34 C48 34 52 38 52 47 Z" fill="{c}" opacity="0.65"/>"""))

    write_text(os.path.join(ICONS, "skill_fluxo.svg"), skill_svg("#9EE8C8", """
  <path d="M12 22 H40 C47 22 47 12 40 12" fill="none" stroke="{c}" stroke-width="4" stroke-linecap="round"/>
  <path d="M12 32 H46 C53 32 53 42 46 42" fill="none" stroke="{c}" stroke-width="4" stroke-linecap="round"/>
  <path d="M12 52 H34 C41 52 41 42 34 42" fill="none" stroke="{c}" stroke-width="4" stroke-linecap="round"/>"""))

    write_text(os.path.join(ICONS, "skill_xp.svg"), skill_svg("#BFA0FF", """
  <path d="M32 9 L38 24 L54 25 L41.5 35.5 L46 51 L32 42 L18 51 L22.5 35.5 L10 25 L26 24 Z" fill="{c}"/>"""))

    # Ícone do projeto (ticket estilizado)
    write_text(os.path.join(ROOT, "icon.svg"), """<svg xmlns="http://www.w3.org/2000/svg" width="128" height="128" viewBox="0 0 128 128">
  <rect width="128" height="128" rx="26" fill="#101829"/>
  <path d="M20 40 H108 V56 A8 8 0 0 0 108 72 V88 H20 V72 A8 8 0 0 0 20 56 Z"
        fill="#F5C542" stroke="#8A6D0B" stroke-width="4" stroke-linejoin="round"/>
  <path d="M84 44 V84" stroke="#8A6D0B" stroke-width="4" stroke-dasharray="7 6"/>
  <circle cx="52" cy="64" r="15" fill="none" stroke="#101829" stroke-width="5"/>
  <path d="M52 56 V72 M45 64 H59" stroke="#101829" stroke-width="5" stroke-linecap="round"/>
</svg>
""")


# ---------------------------------------------------------------------------
# Sons WAV (mono, 16-bit)
# ---------------------------------------------------------------------------

def write_wav(path: str, samples: list[float]) -> None:
    os.makedirs(os.path.dirname(path), exist_ok=True)
    peak = max(1e-9, max(abs(s) for s in samples))
    scale = 0.72 / peak
    frames = b"".join(struct.pack("<h", int(max(-1.0, min(1.0, s * scale)) * 32767)) for s in samples)
    with wave.open(path, "wb") as wav:
        wav.setnchannels(1)
        wav.setsampwidth(2)
        wav.setframerate(SAMPLE_RATE)
        wav.writeframes(frames)
    print("gerado:", os.path.relpath(path, ROOT))


def tone(freq: float, duration: float, decay: float, harmonics: tuple[float, ...] = (1.0,)) -> list[float]:
    count = int(duration * SAMPLE_RATE)
    out = []
    for i in range(count):
        t = i / SAMPLE_RATE
        attack = min(1.0, t / 0.004)
        env = attack * math.exp(-t * decay)
        value = sum(amp * math.sin(2 * math.pi * freq * (k + 1) * t) for k, amp in enumerate(harmonics))
        out.append(value * env)
    return out


def mix_at(base: list[float], samples: list[float], start_sec: float) -> None:
    start = int(start_sec * SAMPLE_RATE)
    needed = start + len(samples)
    if len(base) < needed:
        base.extend([0.0] * (needed - len(base)))
    for i, s in enumerate(samples):
        base[start + i] += s


def silence(seconds: float) -> list[float]:
    return [0.0] * int(seconds * SAMPLE_RATE)


def generate_sounds() -> None:
    # Clique: blip curto e agudo.
    click = tone(1150.0, 0.055, 85.0, (1.0, 0.25))
    write_wav(os.path.join(AUDIO, "click.wav"), click)

    # Embarque: duas notas ascendentes (A5 -> E6).
    board = silence(0.24)
    mix_at(board, tone(880.0, 0.10, 20.0, (1.0, 0.2)), 0.0)
    mix_at(board, tone(1318.5, 0.16, 16.0, (1.0, 0.2)), 0.07)
    write_wav(os.path.join(AUDIO, "board.wav"), board)

    # Fim de estação: arpejo E5 -> G5 -> C6 com reforço uma oitava abaixo.
    end = silence(0.62)
    for start, freq, dur in ((0.0, 659.25, 0.30), (0.11, 783.99, 0.30), (0.22, 1046.5, 0.40)):
        mix_at(end, tone(freq, dur, 9.0, (1.0, 0.3, 0.12)), start)
        mix_at(end, tone(freq / 2.0, dur, 11.0, (1.0, 0.2)), start)
    write_wav(os.path.join(AUDIO, "station_end.wav"), end)


def main() -> None:
    generate_icons()
    generate_sounds()


if __name__ == "__main__":
    main()
