#!/usr/bin/env python3
"""
Background helper for slides.

LOCAL-FIRST by design (security-reworked 2026-08-26):
- No hardcoded image URLs are fetched at runtime. The script never phones home.
- It wires LOCAL images (user-supplied files) into slide CSS with a brand-colored
  overlay gradient, and — only when the user opts in — prints a stock-photo
  search URL for the user to visit in a browser (human-driven, never automated).
"""

import json
import csv
import sys
from pathlib import Path

# Project root relative to this script
PROJECT_ROOT = Path(__file__).parent.parent.parent.parent.parent
TOKENS_PATH = PROJECT_ROOT / 'planning' / 'design' / 'design-tokens.json'
BACKGROUNDS_CSV = Path(__file__).parent.parent / 'data' / 'slide-backgrounds.csv'
DEFAULT_LOCAL_BG = PROJECT_ROOT / 'planning' / 'design' / 'backgrounds'


def resolve_token_reference(ref: str, tokens: dict) -> str:
    """Resolve token reference like {primitive.color.ocean-blue.500} to hex value."""
    if not ref or not ref.startswith('{') or not ref.endswith('}'):
        return ref  # Already a value, not a reference

    # Parse reference: {primitive.color.ocean-blue.500}
    path = ref[1:-1].split('.')  # ['primitive', 'color', 'ocean-blue', '500']
    current = tokens
    for key in path:
        if isinstance(current, dict):
            current = current.get(key)
        else:
            return None  # Invalid path
    # Return $value if it's a token object
    if isinstance(current, dict) and '$value' in current:
        return current['$value']
    return current


def load_brand_colors():
    """Load colors from design/design-tokens.json for overlay gradients.

    Resolves semantic token references to actual hex values. Falls back to
    design/design-tokens.json if the tokens live elsewhere in the project.
    """
    candidates = [
        TOKENS_PATH,
        PROJECT_ROOT / 'assets' / 'design-tokens.json',   # legacy location
        PROJECT_ROOT / 'design-tokens.json',
    ]
    tokens = None
    for p in candidates:
        if p.exists():
            try:
                with open(p) as f:
                    tokens = json.load(f)
                break
            except (OSError, ValueError):
                continue

    if tokens is None:
        return {
            'primary': '#3B82F6',
            'secondary': '#F59E0B',
            'accent': '#10B981',
            'background': '#0D0D0D',
        }

    colors = tokens.get('primitive', {}).get('color', {})
    semantic = tokens.get('semantic', {}).get('color', {})

    # Try semantic tokens first (preferred) - resolve references
    if semantic:
        primary = resolve_token_reference(semantic.get('primary', {}).get('$value'), tokens)
        secondary = resolve_token_reference(semantic.get('secondary', {}).get('$value'), tokens)
        accent = resolve_token_reference(semantic.get('accent', {}).get('$value'), tokens)
        background = resolve_token_reference(semantic.get('background', {}).get('$value'), tokens)
        if primary and secondary:
            return {
                'primary': primary,
                'secondary': secondary,
                'accent': accent or primary,
                'background': background or '#0D0D0D',
            }

    # Fallback: find first color palette with 500 value (primary)
    primary_keys = ['ocean-blue', 'coral', 'blue', 'primary']
    secondary_keys = ['golden-amber', 'purple', 'amber', 'secondary']
    accent_keys = ['emerald', 'mint', 'green', 'accent']

    def _pick(keys):
        for key in keys:
            entry = colors.get(key)
            if isinstance(entry, dict):
                value = entry.get('500', {}).get('$value')
                if value:
                    return value
        return None

    background = colors.get('dark', {}).get('800', {}).get('$value', '#0D0D0D')
    return {
        'primary': _pick(primary_keys) or '#3B82F6',
        'secondary': _pick(secondary_keys) or '#F59E0B',
        'accent': _pick(accent_keys) or '#10B981',
        'background': background,
    }


def load_backgrounds_config():
    """Load background configuration from CSV (overlay style + keywords per slide type)."""
    config = {}
    try:
        with open(BACKGROUNDS_CSV, newline='') as f:
            import csv
            reader = csv.DictReader(f)
            for row in reader:
                config[row['slide_type']] = row
    except FileNotFoundError:
        print(f"Warning: {BACKGROUNDS_CSV} not found")
    return config


def get_overlay_css(style: str, brand_colors: dict) -> str:
    """Generate overlay CSS using brand colors from design-tokens.json."""
    overlays = {
        'gradient-dark': f"linear-gradient(135deg, {brand_colors['background']}E6, {brand_colors['background']}B3)",
        'gradient-brand': f"linear-gradient(135deg, {brand_colors['primary']}CC, {brand_colors['secondary']}99)",
        'gradient-accent': f"linear-gradient(135deg, {brand_colors['accent']}99, transparent)",
        'blur-dark': "rgba(13,13,13,0.8)",
        'desaturate-dark': "rgba(13,13,13,0.7)",
    }
    return overlays.get(style, overlays['gradient-dark'])


def find_local_images(slide_type: str, local_dir: Path = DEFAULT_LOCAL_BG) -> list:
    """Collect local images for the slide type from a user-supplied local folder.

    Looks for design/backgrounds/<slide_type>/ and any image named like
    the slide type (e.g. hero.jpg). Never touches the network.
    """
    if not local_dir.exists():
        return []
    candidates = []
    type_dir = local_dir / slide_type
    if type_dir.is_dir():
        candidates = [p for p in type_dir.iterdir() if p.suffix.lower() in ('.jpg', '.jpeg', '.png', '.webp')]
    if not candidates:
        globs = [f"{slide_type}.*", f"*-{slide_type}.*", f"{slide_type}-*.*"]
        for pattern in globs:
            candidates += [p for p in local_dir.glob(pattern)
                           if p.suffix.lower() in ('.jpg', '.jpeg', '.png', '.webp')]
    # De-duplicate while preserving order
    seen, out = set(), []
    for p in candidates:
        if p.name not in seen:
            seen.add(p.name)
            out.append(p)
    return out


def get_stock_search_url(keywords: str) -> str:
    """Print-only helper: the user may visit this URL in a browser to pick an image.

    This is NOT fetched by the script. It is a human-facing link, matching the
    security rule 'URLs in display strings are INFO, never executed'.
    """
    import urllib.parse
    return f"https://www.pexels.com/search/{urllib.parse.quote(keywords)}/"


def get_background(slide_type: str, local_dir: Path = None) -> dict:
    """Local-first background resolution for a slide type.

    Returns a dict with overlay CSS, the local image path (or None), and an
    opt-in search URL the user may open manually.
    """
    brand_colors = load_brand_colors()
    config = load_backgrounds_config()

    slide_config = config.get(slide_type)
    overlay_style = 'gradient-dark'
    keywords = slide_type
    if slide_config:
        keywords = slide_config.get('search_keywords', slide_config.get('image_category', slide_type))
        overlay_style = slide_config.get('overlay_style', 'gradient-dark')

    local_dir = local_dir or DEFAULT_LOCAL_BG
    images = find_local_images(slide_type, local_dir)

    return {
        'slide_type': slide_type,
        'local_images': [str(p) for p in images],
        'url': str(images[0]) if images else None,
        'overlay': get_overlay_css(overlay_style, brand_colors),
        'search_url': get_stock_search_url(keywords) if not images else None,
        'note': (
            "Add images under design/backgrounds/<slide-type>/ and re-run. "
            "No remote image is fetched by this script."
        ),
    }


def generate_css_for_background(result: dict, slide_class: str = '.slide-with-bg') -> str:
    """Generate CSS for a background slide from a local image path."""
    url = result.get('url')
    if not url:
        return (
            "/* No local image found for this slide type. */\n"
            "/* Put images in design/backgrounds/<slide-type>/ and re-run. */\n"
            f"/* Overlay ready: {result.get('overlay', 'gradient-dark')} */\n"
        )

    return f"""{slide_class} {{
    background-image: url('{url}');
    background-size: cover;
    background-position: center;
    position: relative;
}}

{slide_class}::before {{
    content: '';
    position: absolute;
    inset: 0;
    background: {result['overlay']};
}}

{slide_class} .content {{
    position: relative;
    z-index: 1;
}}
"""


def main():
    """CLI entry point."""
    import argparse

    parser = argparse.ArgumentParser(
        description='Local-first background helper for slides (no remote fetches)')
    parser.add_argument('slide_type', nargs='?', help='Slide type (hero, vision, team, etc.)')
    parser.add_argument('--local-dir', help='Directory with local background images '
                        '(default: design/backgrounds/)')
    parser.add_argument('--search', metavar='KEYWORDS',
                        help='Print a stock-photo search URL for the user to open manually (never fetched)')
    parser.add_argument('--css', action='store_true', help='Output CSS for the background')
    parser.add_argument('--json', action='store_true', help='Output JSON')
    parser.add_argument('--colors', action='store_true', help='Show brand colors')

    args = parser.parse_args()

    if args.colors:
        colors = load_brand_colors()
        print("\nBrand Colors (from design-tokens.json):")
        for name, value in colors.items():
            print(f"  {name}: {value}")
        return

    if args.search:
        print("Open in a browser (manual, not automated):")
        print(f"  {get_stock_search_url(args.search)}")
        return

    if not args.slide_type:
        parser.print_help()
        return

    local_dir = Path(args.local_dir) if args.local_dir else None
    result = get_background(args.slide_type, local_dir)

    if args.json:
        print(json.dumps(result, indent=2))
    elif args.css:
        print(generate_css_for_background(result))
    else:
        print(f"\nSlide type: {result['slide_type']}")
        if result['url']:
            print(f"Local image: {result['url']}")
        else:
            print("No local image found.")
            if result.get('search_url'):
                print(f"Opt-in (manual): {result['search_url']}")
        print(f"Overlay: {result['overlay']}")
        print("Put images in design/backgrounds/<slide-type>/ and re-run.")
