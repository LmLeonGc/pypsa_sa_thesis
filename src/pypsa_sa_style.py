"""
pypsa_sa_style.py — Identidad visual para las figuras de la tesis PyPSA-SA.

Uso:
    from pypsa_sa_style import apply_style, get_cmap, PALETTE
    apply_style()
    cmap = get_cmap("diverging")   # o "sequential"

Coloca este archivo junto a tus scripts de figuras (o en src/) e importalo.
"""
import matplotlib as mpl
import matplotlib.pyplot as plt
from matplotlib.colors import LinearSegmentedColormap
from matplotlib import font_manager

# ---- tokens de color (espejo del SKILL.md) ----
PALETTE = dict(
    # rampa espectral completa (fria -> calida), de las figuras de la autora
    spectral=["#003858", "#284878", "#605090", "#A05090", "#D05080",
              "#F85868", "#F84000", "#F87840", "#F8A000", "#F0E060"],
    # rampa calida tipo magma (oscuro -> claro)
    warm=["#400840", "#580030", "#980030", "#E03830", "#F88000", "#F8F800"],
    # divergente derivada de los extremos, centro crema
    diverging=["#003858", "#284878", "#7FA0C0", "#F2ECDF", "#F8A070", "#F84000", "#980030"],
    # categorico: subconjunto espaciado de la espectral
    categorical=["#003858", "#605090", "#D05080", "#F84000", "#F8A000", "#F0E060"],
    ink="#20242A", muted="#5F6B72",
    nodata="#E6E3DC", nodata_edge="#CFCABF",
    land_bg="#F7F5F0", line="#20242A", accent="#003858",
)

_FONT_STACK = ["Source Sans 3", "Source Sans Pro", "Inter", "DejaVu Sans"]


def _first_available_font(stack):
    installed = {f.name for f in font_manager.fontManager.ttflist}
    for name in stack:
        if name in installed:
            return name
    return "DejaVu Sans"


def apply_style():
    """Fija rcParams para la identidad PyPSA-SA. Llamar antes de crear figuras."""
    font = _first_available_font(_FONT_STACK)
    mpl.rcParams.update({
        "font.family": font,
        "font.size": 10.5,
        "text.color": PALETTE["ink"],
        "axes.edgecolor": PALETTE["muted"],
        "axes.labelcolor": PALETTE["ink"],
        "axes.linewidth": 0.8,
        "axes.spines.top": False,
        "axes.spines.right": False,
        "axes.titlesize": 15,
        "axes.titleweight": "bold",
        "axes.titlelocation": "left",
        "axes.grid": False,
        "xtick.color": PALETTE["muted"],
        "ytick.color": PALETTE["muted"],
        "xtick.labelsize": 9.5,
        "ytick.labelsize": 9.5,
        "legend.frameon": False,
        "legend.fontsize": 9,
        "figure.facecolor": "white",
        "figure.dpi": 110,
        "savefig.dpi": 300,
        "savefig.bbox": "tight",
    })
    return font


def get_cmap(kind="diverging"):
    """Devuelve un colormap continuo de la paleta PyPSA-SA.
    kind in {"diverging", "spectral", "warm"}."""
    if kind not in ("diverging", "spectral", "warm"):
        raise ValueError("kind debe ser 'diverging', 'spectral' o 'warm'")
    return LinearSegmentedColormap.from_list(f"pypsa_{kind}", PALETTE[kind])


def footer(fig, source_text, x=0.01, y=0.005):
    """Anota la fuente de datos abajo a la izquierda, estilo tesis."""
    fig.text(x, y, source_text, ha="left", va="bottom",
             fontsize=8.5, color=PALETTE["muted"])


def finish(fig, png_path, pdf_path=None):
    """Exporta en PNG 300dpi y PDF vectorial."""
    import os
    os.makedirs(os.path.dirname(png_path), exist_ok=True)
    fig.savefig(png_path, dpi=300, bbox_inches="tight")
    if pdf_path:
        fig.savefig(pdf_path, bbox_inches="tight")
    print(f"Figura exportada:\n  {png_path}" + (f"\n  {pdf_path}" if pdf_path else ""))