import 'dart:ui' show ImageFilter;
import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import '../models/app_types.dart';

enum WallpaperCategory {
  all('all', 'All Designs'),
  wellness('wellness', 'Wellness & Organic'),
  geometric('geometric', 'Abstract & Geometric'),
  fluid('fluid', 'Fluid & Waves'),
  gradients('gradients', 'Gradients & Textures');

  final String id;
  final String label;
  const WallpaperCategory(this.id, this.label);
}

const List<WallpaperCategory> kWallpaperCategories = [
  WallpaperCategory.all,
  WallpaperCategory.wellness,
  WallpaperCategory.geometric,
  WallpaperCategory.fluid,
  WallpaperCategory.gradients,
];

enum WallpaperRenderKind {
  svgTile,
  solid,
  linearGradient,
  radialGlow,
  diagonalWeave,
  minimalGrid,
  blueprintDots,
  leatherGrain,
  diamondLattice,
}

class WallpaperPresetOption {
  final String id;
  final String name;
  final String subtitle;
  final WallpaperCategory category;
  final String? badge;
  final Color backgroundColor;
  final WallpaperRenderKind renderKind;
  final String? svgData;
  final Size? tileSize;
  final Gradient? gradient;
  final Color? radialTint;

  const WallpaperPresetOption({
    required this.id,
    required this.name,
    required this.subtitle,
    required this.category,
    this.badge,
    required this.backgroundColor,
    required this.renderKind,
    this.svgData,
    this.tileSize,
    this.gradient,
    this.radialTint,
  });
}

const List<WallpaperPresetOption> kWallpaperPresets = [
  // 1. WELLNESS & ORGANIC DOODLES (9 Presets)
  WallpaperPresetOption(
    id: 'botanical',
    name: 'Botanical Leaves',
    subtitle: 'Warm leaves & wellness foliage',
    category: WallpaperCategory.wellness,
    badge: 'Popular',
    backgroundColor: Color(0xFF211B1A),
    renderKind: WallpaperRenderKind.svgTile,
    tileSize: Size(60, 60),
    radialTint: Color.fromRGBO(145, 107, 96, 0.15),
    svgData: '''<svg width='60' height='60' viewBox='0 0 60 60' xmlns='http://www.w3.org/2000/svg'><g fill='#916b60' fill-opacity='0.22' fill-rule='evenodd'><path d='M36 34v-4h-2v4h-4v2h4v4h2v-4h4v-2h-4zm0-30V0h-2v4h-4v2h4v4h2V6h4V4h-4zM6 34v-4H4v4H0v2h4v4h2v-4h4v-2H6zM6 4V0H4v4H0v2h4v4h2V6h4V4H6z'/><circle cx='18' cy='18' r='3.5'/><circle cx='48' cy='48' r='3.5'/><path d='M25 45c0-4 4-8 8-8s8 4 8 8-4 8-8 8-8-4-8-8zm4 0c0 2 2 4 4 4s4-2 4-4-2-4-4-4-4 2-4 4z'/></g></svg>''',
  ),
  WallpaperPresetOption(
    id: 'lotus_zen',
    name: 'Lotus Mind',
    subtitle: 'Sacred lotus meditation petals',
    category: WallpaperCategory.wellness,
    badge: 'Zen',
    backgroundColor: Color(0xFF1E1716),
    renderKind: WallpaperRenderKind.svgTile,
    tileSize: Size(70, 70),
    svgData: '''<svg width='70' height='70' viewBox='0 0 70 70' xmlns='http://www.w3.org/2000/svg'><g stroke='#C1A094' stroke-width='1.2' fill='none' stroke-opacity='0.22'><path d='M35 15 C30 25, 25 35, 35 48 C45 35, 40 25, 35 15 Z'/><path d='M25 22 C18 28, 18 38, 30 45 C28 35, 25 28, 25 22 Z'/><path d='M45 22 C52 28, 52 38, 40 45 C42 35, 45 28, 45 22 Z'/><circle cx='35' cy='52' r='2.5' fill='#916b60' fill-opacity='0.25'/></g></svg>''',
  ),
  WallpaperPresetOption(
    id: 'dna_wellness',
    name: 'DNA Bio-Helix',
    subtitle: 'Longevity science & cellular code',
    category: WallpaperCategory.wellness,
    backgroundColor: Color(0xFF1F1817),
    renderKind: WallpaperRenderKind.svgTile,
    tileSize: Size(80, 80),
    svgData: '''<svg width='80' height='80' viewBox='0 0 80 80' xmlns='http://www.w3.org/2000/svg'><g stroke='#916b60' stroke-width='1.2' fill='none' stroke-opacity='0.2'><path d='M10 20 Q 30 50, 50 20 T 90 20'/><path d='M10 50 Q 30 20, 50 50 T 90 50'/><line x1='20' y1='30' x2='20' y2='40' stroke-dasharray='2,2'/><line x1='40' y1='25' x2='40' y2='45' stroke-dasharray='2,2'/><line x1='60' y1='30' x2='60' y2='40' stroke-dasharray='2,2'/><circle cx='20' cy='30' r='1.5' fill='#C1A094' fill-opacity='0.3'/><circle cx='40' cy='45' r='1.5' fill='#C1A094' fill-opacity='0.3'/></g></svg>''',
  ),
  WallpaperPresetOption(
    id: 'fitness_habits',
    name: 'Fitness Glyphs',
    subtitle: 'Running, heart rate & water icons',
    category: WallpaperCategory.wellness,
    badge: 'Active',
    backgroundColor: Color(0xFF211B1A),
    renderKind: WallpaperRenderKind.svgTile,
    tileSize: Size(72, 72),
    svgData: '''<svg width='72' height='72' viewBox='0 0 72 72' xmlns='http://www.w3.org/2000/svg'><g fill='#C1A094' fill-opacity='0.18'><path d='M16 14c-1.5 0-3 1.2-3 2.8 0 1.5 1.5 2.8 3 2.8s3-1.3 3-2.8c0-1.6-1.5-2.8-3-2.8zm0 7c-2 0-4 1.5-4 3.5v2h8v-2c0-2-2-3.5-4-3.5zM52 14c0 3-4 6-4 6s-4-3-4-6a4 4 0 0 1 8 0zM18 50h4v6h-4zm-6 2h4v2h-4zm10 0h4v2h-4zM50 48c0 3-3 6-3 6s-3-3-3-6a3 3 0 0 1 6 0z'/></g></svg>''',
  ),
  WallpaperPresetOption(
    id: 'zen_stones',
    name: 'Zen Cairn Stones',
    subtitle: 'Balanced river pebble outlines',
    category: WallpaperCategory.wellness,
    backgroundColor: Color(0xFF201A19),
    renderKind: WallpaperRenderKind.svgTile,
    tileSize: Size(75, 75),
    svgData: '''<svg width='75' height='75' viewBox='0 0 75 75' xmlns='http://www.w3.org/2000/svg'><g stroke='#916b60' stroke-width='1.3' fill='none' stroke-opacity='0.22'><ellipse cx='37' cy='52' rx='14' ry='6'/><ellipse cx='37' cy='42' rx='10' ry='5'/><ellipse cx='37' cy='33' rx='7' ry='4'/><circle cx='37' cy='25' r='3' fill='#C1A094' fill-opacity='0.15'/></g></svg>''',
  ),
  WallpaperPresetOption(
    id: 'herbal_flora',
    name: 'Herbal Flora',
    subtitle: 'Chamomile & holistic botanical sprigs',
    category: WallpaperCategory.wellness,
    backgroundColor: Color(0xFF221A19),
    renderKind: WallpaperRenderKind.svgTile,
    tileSize: Size(64, 64),
    svgData: '''<svg width='64' height='64' viewBox='0 0 64 64' xmlns='http://www.w3.org/2000/svg'><g stroke='#C1A094' stroke-width='1' fill='none' stroke-opacity='0.2'><path d='M32 60 Q 32 32, 48 16'/><path d='M32 40 Q 20 34, 18 24'/><ellipse cx='48' cy='16' rx='4' ry='2' transform='rotate(-45 48 16)' fill='#916b60' fill-opacity='0.2'/><ellipse cx='18' cy='24' rx='4' ry='2' transform='rotate(30 18 24)' fill='#916b60' fill-opacity='0.2'/></g></svg>''',
  ),
  WallpaperPresetOption(
    id: 'forest_canopy',
    name: 'Forest Canopy',
    subtitle: 'Overlapping pine & cedar needles',
    category: WallpaperCategory.wellness,
    backgroundColor: Color(0xFF1E1817),
    renderKind: WallpaperRenderKind.svgTile,
    tileSize: Size(56, 56),
    svgData: '''<svg width='56' height='56' viewBox='0 0 56 56' xmlns='http://www.w3.org/2000/svg'><g stroke='#916b60' stroke-width='1.1' stroke-linecap='round' stroke-opacity='0.2'><line x1='28' y1='8' x2='28' y2='48'/><line x1='28' y1='18' x2='16' y2='10'/><line x1='28' y1='18' x2='40' y2='10'/><line x1='28' y1='28' x2='14' y2='20'/><line x1='28' y1='28' x2='42' y2='20'/><line x1='28' y1='38' x2='16' y2='30'/><line x1='28' y1='38' x2='40' y2='30'/></g></svg>''',
  ),
  WallpaperPresetOption(
    id: 'bamboo_grove',
    name: 'Bamboo Grove',
    subtitle: 'Vertical zen stalks & organic nodes',
    category: WallpaperCategory.wellness,
    backgroundColor: Color(0xFF1D1716),
    renderKind: WallpaperRenderKind.svgTile,
    tileSize: Size(60, 90),
    svgData: '''<svg width='60' height='90' viewBox='0 0 60 90' xmlns='http://www.w3.org/2000/svg'><g stroke='#916b60' stroke-width='1.4' fill='none' stroke-opacity='0.2'><line x1='18' y1='0' x2='18' y2='90'/><line x1='42' y1='0' x2='42' y2='90'/><path d='M15 30 Q 18 32, 21 30' stroke-width='2' stroke='#C1A094'/><path d='M15 65 Q 18 67, 21 65' stroke-width='2' stroke='#C1A094'/><path d='M39 45 Q 42 47, 45 45' stroke-width='2' stroke='#C1A094'/></g></svg>''',
  ),
  WallpaperPresetOption(
    id: 'vital_pulse',
    name: 'Vital Pulse',
    subtitle: 'Cardiovascular wellness rhythm',
    category: WallpaperCategory.wellness,
    backgroundColor: Color(0xFF201918),
    renderKind: WallpaperRenderKind.svgTile,
    tileSize: Size(80, 40),
    svgData: '''<svg width='80' height='40' viewBox='0 0 80 40' xmlns='http://www.w3.org/2000/svg'><path d='M0 20 L25 20 L30 10 L35 30 L40 5 L45 35 L50 20 L80 20' fill='none' stroke='#C1A094' stroke-width='1.2' stroke-opacity='0.22'/></svg>''',
  ),

  // 2. ABSTRACT & GEOMETRIC LINES (9 Presets)
  WallpaperPresetOption(
    id: 'minimal_grid',
    name: 'Minimalist Grid',
    subtitle: 'Crisp 24px discipline grid lines',
    category: WallpaperCategory.geometric,
    backgroundColor: Color(0xFF1C1615),
    renderKind: WallpaperRenderKind.minimalGrid,
  ),
  WallpaperPresetOption(
    id: 'isometric_cubes',
    name: 'Isometric Lattice',
    subtitle: '3D wireframe geometric prisms',
    category: WallpaperCategory.geometric,
    badge: '3D',
    backgroundColor: Color(0xFF1E1716),
    renderKind: WallpaperRenderKind.svgTile,
    tileSize: Size(60, 104),
    svgData: '''<svg width='60' height='104' viewBox='0 0 60 104' xmlns='http://www.w3.org/2000/svg'><path d='M30 0 L60 17.3 L60 52 L30 69.3 L0 52 L0 17.3 Z M30 69.3 L30 104 M0 52 L30 34.6 L60 52 M30 34.6 L30 0' fill='none' stroke='#916b60' stroke-width='1' stroke-opacity='0.18'/></svg>''',
  ),
  WallpaperPresetOption(
    id: 'hex_mesh',
    name: 'Honeycomb Hex',
    subtitle: 'Organic hexagonal cellular matrix',
    category: WallpaperCategory.geometric,
    backgroundColor: Color(0xFF1D1716),
    renderKind: WallpaperRenderKind.svgTile,
    tileSize: Size(56, 96),
    svgData: '''<svg width='56' height='96' viewBox='0 0 56 96' xmlns='http://www.w3.org/2000/svg'><path d='M28 0 L56 16 L56 48 L28 64 L0 48 L0 16 Z M28 64 L56 80 L56 112 L28 128 L0 112 L0 80 Z' fill='none' stroke='#C1A094' stroke-width='1' stroke-opacity='0.18'/></svg>''',
  ),
  WallpaperPresetOption(
    id: 'overlapping_arcs',
    name: 'Bauhaus Arcs',
    subtitle: 'Concentric curve radii & circles',
    category: WallpaperCategory.geometric,
    backgroundColor: Color(0xFF201918),
    renderKind: WallpaperRenderKind.svgTile,
    tileSize: Size(80, 80),
    svgData: '''<svg width='80' height='80' viewBox='0 0 80 80' xmlns='http://www.w3.org/2000/svg'><g stroke='#916b60' stroke-width='1.2' fill='none' stroke-opacity='0.2'><circle cx='0' cy='0' r='20'/><circle cx='0' cy='0' r='40'/><circle cx='0' cy='0' r='60'/><circle cx='80' cy='80' r='20'/><circle cx='80' cy='80' r='40'/><circle cx='80' cy='80' r='60'/></g></svg>''',
  ),
  WallpaperPresetOption(
    id: 'diagonal_weave',
    name: 'Diagonal Twill',
    subtitle: '45-degree micro-herringbone weave',
    category: WallpaperCategory.geometric,
    backgroundColor: Color(0xFF211B1A),
    renderKind: WallpaperRenderKind.diagonalWeave,
  ),
  WallpaperPresetOption(
    id: 'clay_trellis',
    name: 'Clay Trellis',
    subtitle: 'Moroccan fretwork & interlocking stars',
    category: WallpaperCategory.geometric,
    backgroundColor: Color(0xFF1E1716),
    renderKind: WallpaperRenderKind.svgTile,
    tileSize: Size(48, 48),
    svgData: '''<svg width='48' height='48' viewBox='0 0 48 48' xmlns='http://www.w3.org/2000/svg'><path d='M24 0 L48 24 L24 48 L0 24 Z' fill='none' stroke='#C1A094' stroke-width='1' stroke-opacity='0.16'/><circle cx='24' cy='24' r='6' fill='#916b60' fill-opacity='0.15'/></svg>''',
  ),
  WallpaperPresetOption(
    id: 'blueprint_dots',
    name: 'Blueprint Array',
    subtitle: 'Drafting grid with subtle crosses',
    category: WallpaperCategory.geometric,
    backgroundColor: Color(0xFF1A1413),
    renderKind: WallpaperRenderKind.blueprintDots,
  ),
  WallpaperPresetOption(
    id: 'chevron_stride',
    name: 'Chevron Stride',
    subtitle: 'Dynamic cadence arrow chevrons',
    category: WallpaperCategory.geometric,
    backgroundColor: Color(0xFF201918),
    renderKind: WallpaperRenderKind.svgTile,
    tileSize: Size(40, 40),
    svgData: '''<svg width='40' height='40' viewBox='0 0 40 40' xmlns='http://www.w3.org/2000/svg'><path d='M0 10 L20 25 L40 10 M0 25 L20 40 L40 25' fill='none' stroke='#916b60' stroke-width='1.2' stroke-opacity='0.18'/></svg>''',
  ),
  WallpaperPresetOption(
    id: 'diamond_lattice',
    name: 'Diamond Lattice',
    subtitle: 'Rhombic argyle geometry',
    category: WallpaperCategory.geometric,
    backgroundColor: Color(0xFF221A19),
    renderKind: WallpaperRenderKind.diamondLattice,
  ),

  // 3. FLUID & WAVES (8 Presets)
  WallpaperPresetOption(
    id: 'zen_waves',
    name: 'Zen Sand Ripples',
    subtitle: 'Organic raked sand topography',
    category: WallpaperCategory.fluid,
    badge: 'Popular',
    backgroundColor: Color(0xFF211B1A),
    renderKind: WallpaperRenderKind.svgTile,
    tileSize: Size(80, 80),
    svgData: '''<svg width='80' height='80' viewBox='0 0 80 80' xmlns='http://www.w3.org/2000/svg'><g fill='none' stroke='#916b60' stroke-width='1.3' stroke-opacity='0.22'><path d='M0 20 Q 20 10, 40 20 T 80 20'/><path d='M0 40 Q 20 30, 40 40 T 80 40'/><path d='M0 60 Q 20 50, 40 60 T 80 60'/></g></svg>''',
  ),
  WallpaperPresetOption(
    id: 'topo_contour',
    name: 'Elevation Topo',
    subtitle: 'Mountain trail topographic elevation',
    category: WallpaperCategory.fluid,
    badge: 'Trail',
    backgroundColor: Color(0xFF1E1716),
    renderKind: WallpaperRenderKind.svgTile,
    tileSize: Size(120, 120),
    svgData: '''<svg width='120' height='120' viewBox='0 0 120 120' xmlns='http://www.w3.org/2000/svg'><g fill='none' stroke='#C1A094' stroke-width='1.2' stroke-opacity='0.2'><path d='M20 60 Q 40 20, 70 35 T 110 70'/><path d='M10 80 Q 50 40, 85 55 T 115 95'/><path d='M30 40 Q 50 10, 80 25 T 100 50'/><ellipse cx='65' cy='30' rx='8' ry='4' stroke-dasharray='3,2'/></g></svg>''',
  ),
  WallpaperPresetOption(
    id: 'soft_smoke',
    name: 'Soft Smoke Veil',
    subtitle: 'Wispy atmospheric smoke ribbons',
    category: WallpaperCategory.fluid,
    backgroundColor: Color(0xFF1D1615),
    renderKind: WallpaperRenderKind.radialGlow,
    gradient: RadialGradient(
      center: Alignment(-0.4, -0.6),
      radius: 1.1,
      colors: [
        Color.fromRGBO(145, 107, 96, 0.28),
        Color.fromRGBO(96, 67, 61, 0.24),
        Color(0xFF151010),
      ],
    ),
  ),
  WallpaperPresetOption(
    id: 'liquid_clay',
    name: 'Liquid Clay Flow',
    subtitle: 'Melted organic earth ribbon sweeps',
    category: WallpaperCategory.fluid,
    backgroundColor: Color(0xFF1F1817),
    renderKind: WallpaperRenderKind.svgTile,
    tileSize: Size(100, 100),
    svgData: '''<svg width='100' height='100' viewBox='0 0 100 100' xmlns='http://www.w3.org/2000/svg'><path d='M0 50 Q 25 20, 50 50 T 100 50 Q 75 80, 50 50 T 0 50' fill='rgba(145, 107, 96, 0.12)' stroke='#916b60' stroke-width='1' stroke-opacity='0.22'/></svg>''',
  ),
  WallpaperPresetOption(
    id: 'ocean_current',
    name: 'Tidal Drift',
    subtitle: 'Harmonic deep sinus water waveforms',
    category: WallpaperCategory.fluid,
    backgroundColor: Color(0xFF1B1615),
    renderKind: WallpaperRenderKind.svgTile,
    tileSize: Size(90, 60),
    svgData: '''<svg width='90' height='60' viewBox='0 0 90 60' xmlns='http://www.w3.org/2000/svg'><g fill='none' stroke='#C1A094' stroke-width='1.2' stroke-opacity='0.18'><path d='M0 15 C 30 5, 60 25, 90 15'/><path d='M0 35 C 30 25, 60 45, 90 35'/><path d='M0 55 C 30 45, 60 65, 90 55'/></g></svg>''',
  ),
  WallpaperPresetOption(
    id: 'aurora_ripple',
    name: 'Earth Aurora',
    subtitle: 'Warm amber-clay curtain ripples',
    category: WallpaperCategory.fluid,
    backgroundColor: Color(0xFF191312),
    renderKind: WallpaperRenderKind.linearGradient,
    gradient: LinearGradient(
      begin: Alignment.topLeft,
      end: Alignment.bottomRight,
      colors: [
        Color.fromRGBO(145, 107, 96, 0.22),
        Color(0xFF191312),
        Color.fromRGBO(96, 67, 61, 0.28),
        Color(0xFF191312),
      ],
      stops: [0.0, 0.4, 0.7, 1.0],
    ),
  ),
  WallpaperPresetOption(
    id: 'sound_frequencies',
    name: 'Acoustic Waves',
    subtitle: 'Meditative frequency harmonics',
    category: WallpaperCategory.fluid,
    backgroundColor: Color(0xFF201A19),
    renderKind: WallpaperRenderKind.svgTile,
    tileSize: Size(60, 50),
    svgData: '''<svg width='60' height='50' viewBox='0 0 60 50' xmlns='http://www.w3.org/2000/svg'><g stroke='#916b60' stroke-width='1.5' stroke-linecap='round' stroke-opacity='0.22'><line x1='10' y1='20' x2='10' y2='30'/><line x1='20' y1='10' x2='20' y2='40'/><line x1='30' y1='15' x2='30' y2='35'/><line x1='40' y1='5' x2='40' y2='45'/><line x1='50' y1='18' x2='50' y2='32'/></g></svg>''',
  ),
  WallpaperPresetOption(
    id: 'marble_veins',
    name: 'Earthy Marble',
    subtitle: 'Fine fluid mineral veins in slate',
    category: WallpaperCategory.fluid,
    backgroundColor: Color(0xFF1E1716),
    renderKind: WallpaperRenderKind.svgTile,
    tileSize: Size(110, 110),
    svgData: '''<svg width='110' height='110' viewBox='0 0 110 110' xmlns='http://www.w3.org/2000/svg'><path d='M0 10 Q 30 40, 50 30 T 110 70 M20 110 Q 60 70, 70 80 T 110 20' fill='none' stroke='#C1A094' stroke-width='1.1' stroke-opacity='0.18'/></svg>''',
  ),

  // 4. GRADIENTS & TEXTURES (9 Presets)
  WallpaperPresetOption(
    id: 'espresso_mesh',
    name: 'Espresso Gradient',
    subtitle: 'Deep dark coffee & earthy tones',
    category: WallpaperCategory.gradients,
    badge: 'Classic',
    backgroundColor: Color(0xFF2A1F1E),
    renderKind: WallpaperRenderKind.linearGradient,
    gradient: LinearGradient(
      begin: Alignment(-0.4, -1.0),
      end: Alignment(0.4, 1.0),
      colors: [Color(0xFF382A28), Color(0xFF2A1F1E), Color(0xFF1A1413)],
      stops: [0.0, 0.4, 1.0],
    ),
  ),
  WallpaperPresetOption(
    id: 'terracotta_glow',
    name: 'Terracotta Glow',
    subtitle: 'Warm ambient earth glow',
    category: WallpaperCategory.gradients,
    badge: 'Warm',
    backgroundColor: Color(0xFF1E1716),
    renderKind: WallpaperRenderKind.radialGlow,
    gradient: RadialGradient(
      center: Alignment(0.6, -0.6),
      radius: 1.0,
      colors: [
        Color.fromRGBO(145, 107, 96, 0.38),
        Color(0xFF1E1716),
      ],
    ),
    radialTint: Color.fromRGBO(96, 67, 61, 0.42),
  ),
  WallpaperPresetOption(
    id: 'midnight_obsidian',
    name: 'Midnight Obsidian',
    subtitle: 'Ultra-deep dark distraction-free',
    category: WallpaperCategory.gradients,
    backgroundColor: Color(0xFF151010),
    renderKind: WallpaperRenderKind.radialGlow,
    gradient: RadialGradient(
      center: Alignment.center,
      radius: 0.9,
      colors: [Color(0xFF1A1313), Color(0xFF0E0B0B)],
    ),
  ),
  WallpaperPresetOption(
    id: 'starry_vignette',
    name: 'Starry Night',
    subtitle: 'Micro-constellations & dark corners',
    category: WallpaperCategory.gradients,
    badge: 'Night',
    backgroundColor: Color(0xFF161110),
    renderKind: WallpaperRenderKind.radialGlow,
    gradient: RadialGradient(
      center: Alignment.center,
      radius: 0.95,
      colors: [Color(0xFF201716), Color(0xFF120D0C)],
    ),
  ),
  WallpaperPresetOption(
    id: 'matte_clay',
    name: 'Raw Matte Clay',
    subtitle: 'Tactile handcrafted terracotta finish',
    category: WallpaperCategory.gradients,
    backgroundColor: Color(0xFF271E1C),
    renderKind: WallpaperRenderKind.linearGradient,
    gradient: LinearGradient(
      begin: Alignment.bottomLeft,
      end: Alignment.topRight,
      colors: [
        Color.fromRGBO(145, 107, 96, 0.3),
        Color(0xFF271E1C),
        Color.fromRGBO(96, 67, 61, 0.3),
      ],
    ),
  ),
  WallpaperPresetOption(
    id: 'leather_grain',
    name: 'Espresso Leather',
    subtitle: 'Micro-textured saddle leather finish',
    category: WallpaperCategory.gradients,
    backgroundColor: Color(0xFF1C1514),
    renderKind: WallpaperRenderKind.leatherGrain,
  ),
  WallpaperPresetOption(
    id: 'warm_hearth',
    name: 'Warm Hearth',
    subtitle: 'Deep campfire embers & smoky edges',
    category: WallpaperCategory.gradients,
    backgroundColor: Color(0xFF181211),
    renderKind: WallpaperRenderKind.radialGlow,
    gradient: RadialGradient(
      center: Alignment.bottomCenter,
      radius: 1.0,
      colors: [
        Color.fromRGBO(145, 107, 96, 0.45),
        Color.fromRGBO(96, 67, 61, 0.25),
        Color(0xFF181211),
      ],
      stops: [0.0, 0.45, 0.85],
    ),
  ),
  WallpaperPresetOption(
    id: 'roasted_radial',
    name: 'Dark Roast Radial',
    subtitle: 'Concentric warm hazelnut radial rings',
    category: WallpaperCategory.gradients,
    backgroundColor: Color(0xFF161110),
    renderKind: WallpaperRenderKind.radialGlow,
    gradient: RadialGradient(
      center: Alignment(0.0, -0.2),
      radius: 0.9,
      colors: [
        Color.fromRGBO(145, 107, 96, 0.32),
        Color.fromRGBO(56, 42, 40, 0.5),
        Color(0xFF161110),
      ],
      stops: [0.0, 0.4, 0.8],
    ),
  ),
  WallpaperPresetOption(
    id: 'default',
    name: 'Clean Dark Clay',
    subtitle: 'Classic solid SmartFit dark earth base',
    category: WallpaperCategory.gradients,
    backgroundColor: Color(0xFF211B1A),
    renderKind: WallpaperRenderKind.solid,
  ),
];

WallpaperPresetOption resolveWallpaperPreset(String? presetId) {
  return kWallpaperPresets.firstWhere(
    (p) => p.id == presetId,
    orElse: () => kWallpaperPresets.first,
  );
}

/// Reusable Flutter widget rendering any preset or custom wallpaper with dim/blur overlay,
/// equivalent to getWallpaperContainerStyle in src/utils/wallpaperStyles.ts.
class ChatWallpaperBackground extends StatelessWidget {
  final ChatWallpaperConfig wallpaper;
  final Widget child;
  final ImageProvider? customImageProvider;

  const ChatWallpaperBackground({
    super.key,
    required this.wallpaper,
    required this.child,
    this.customImageProvider,
  });

  @override
  Widget build(BuildContext context) {
    final dim = wallpaper.dimLevel.clamp(0, 100);
    final double blur = wallpaper.blur.clamp(0, 40).toDouble();
    final isCustom =
        wallpaper.type == WallpaperType.custom && customImageProvider != null;
    final preset = resolveWallpaperPreset(wallpaper.presetId);
    final overlayOpacity = isCustom ? (dim / 100.0) : ((dim * 0.4) / 100.0);

    return Container(
      color: isCustom ? const Color(0xFF211B1A) : preset.backgroundColor,
      child: Stack(
        fit: StackFit.expand,
        children: [
          if (isCustom)
            Image(
              image: customImageProvider!,
              fit: BoxFit.cover,
              errorBuilder: (_, __, ___) => const SizedBox.shrink(),
            )
          else
            _PresetPatternLayer(preset: preset),
          if (blur > 0)
            BackdropFilter(
              filter: ImageFilter.blur(sigmaX: blur, sigmaY: blur),
              child: Container(
                color: Color.fromRGBO(26, 20, 19, overlayOpacity),
              ),
            )
          else if (overlayOpacity > 0)
            Container(
              color: Color.fromRGBO(26, 20, 19, overlayOpacity),
            ),
          child,
        ],
      ),
    );
  }
}

class _PresetPatternLayer extends StatelessWidget {
  final WallpaperPresetOption preset;

  const _PresetPatternLayer({required this.preset});

  @override
  Widget build(BuildContext context) {
    switch (preset.renderKind) {
      case WallpaperRenderKind.solid:
        return ColoredBox(color: preset.backgroundColor);
      case WallpaperRenderKind.linearGradient:
      case WallpaperRenderKind.radialGlow:
        return Container(
          decoration: BoxDecoration(
            color: preset.backgroundColor,
            gradient: preset.gradient,
          ),
        );
      case WallpaperRenderKind.svgTile:
        return Stack(
          fit: StackFit.expand,
          children: [
            ColoredBox(color: preset.backgroundColor),
            if (preset.radialTint != null)
              Container(
                decoration: BoxDecoration(
                  gradient: RadialGradient(
                    colors: [preset.radialTint!, Colors.transparent],
                    radius: 1.0,
                  ),
                ),
              ),
            if (preset.svgData != null)
              LayoutBuilder(
                builder: (context, constraints) {
                  final tileW = preset.tileSize?.width ?? 64;
                  final tileH = preset.tileSize?.height ?? 64;
                  final cols = (constraints.maxWidth / tileW).ceil().clamp(1, 30);
                  final rows = (constraints.maxHeight / tileH).ceil().clamp(1, 40);
                  return ClipRect(
                    child: OverflowBox(
                      alignment: Alignment.topLeft,
                      maxWidth: cols * tileW,
                      maxHeight: rows * tileH,
                      child: Column(
                        children: List.generate(
                          rows,
                          (_) => Row(
                            children: List.generate(
                              cols,
                              (_) => SvgPicture.string(
                                preset.svgData!,
                                width: tileW,
                                height: tileH,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  );
                },
              ),
          ],
        );
      case WallpaperRenderKind.minimalGrid:
      case WallpaperRenderKind.diagonalWeave:
      case WallpaperRenderKind.blueprintDots:
      case WallpaperRenderKind.leatherGrain:
      case WallpaperRenderKind.diamondLattice:
        return CustomPaint(
          painter: _GeometricPatternPainter(preset),
        );
    }
  }
}

class _GeometricPatternPainter extends CustomPainter {
  final WallpaperPresetOption preset;

  _GeometricPatternPainter(this.preset);

  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawRect(
      Offset.zero & size,
      Paint()..color = preset.backgroundColor,
    );

    if (preset.renderKind == WallpaperRenderKind.minimalGrid) {
      final paint = Paint()
        ..color = const Color.fromRGBO(145, 107, 96, 0.16)
        ..strokeWidth = 1;
      for (double x = 0; x < size.width; x += 24) {
        canvas.drawLine(Offset(x, 0), Offset(x, size.height), paint);
      }
      for (double y = 0; y < size.height; y += 24) {
        canvas.drawLine(Offset(0, y), Offset(size.width, y), paint);
      }
    } else if (preset.renderKind == WallpaperRenderKind.blueprintDots) {
      final p1 = Paint()..color = const Color.fromRGBO(145, 107, 96, 0.28);
      final p2 = Paint()..color = const Color.fromRGBO(193, 160, 148, 0.18);
      for (double x = 0; x < size.width; x += 28) {
        for (double y = 0; y < size.height; y += 28) {
          canvas.drawCircle(Offset(x, y), 1.5, p1);
          canvas.drawCircle(Offset(x + 14, y + 14), 1.0, p2);
        }
      }
    } else if (preset.renderKind == WallpaperRenderKind.leatherGrain) {
      final p1 = Paint()..color = const Color.fromRGBO(145, 107, 96, 0.16);
      final p2 = Paint()..color = const Color.fromRGBO(96, 67, 61, 0.16);
      for (double x = 0; x < size.width; x += 8) {
        for (double y = 0; y < size.height; y += 8) {
          canvas.drawCircle(Offset(x, y), 1.0, p1);
          canvas.drawCircle(Offset(x + 4, y + 4), 1.0, p2);
        }
      }
    } else if (preset.renderKind == WallpaperRenderKind.diagonalWeave) {
      final p1 = Paint()
        ..color = const Color.fromRGBO(96, 67, 61, 0.25)
        ..strokeWidth = 1;
      final p2 = Paint()
        ..color = const Color.fromRGBO(145, 107, 96, 0.15)
        ..strokeWidth = 1;
      for (double i = -size.height; i < size.width + size.height; i += 17) {
        canvas.drawLine(Offset(i, 0), Offset(i + size.height, size.height), p1);
        canvas.drawLine(Offset(i + size.height, 0), Offset(i, size.height), p2);
      }
    } else if (preset.renderKind == WallpaperRenderKind.diamondLattice) {
      final paint = Paint()
        ..color = const Color.fromRGBO(96, 67, 61, 0.2)
        ..strokeWidth = 1;
      for (double x = -30; x < size.width + 30; x += 30) {
        for (double y = 0; y < size.height + 52; y += 52) {
          canvas.drawLine(Offset(x, y), Offset(x + 15, y + 26), paint);
          canvas.drawLine(Offset(x + 15, y + 26), Offset(x, y + 52), paint);
          canvas.drawLine(Offset(x, y), Offset(x - 15, y + 26), paint);
          canvas.drawLine(Offset(x - 15, y + 26), Offset(x, y + 52), paint);
        }
      }
    }
  }

  @override
  bool shouldRepaint(covariant _GeometricPatternPainter oldDelegate) =>
      oldDelegate.preset.id != preset.id;
}
