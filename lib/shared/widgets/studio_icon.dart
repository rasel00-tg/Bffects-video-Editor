import 'package:material_ui/material_ui.dart';

/// Polished, layered tool icon.
///
/// Renders a glossy gradient tile with a soft inner highlight, a drop shadow
/// and a crisp white glyph. If [spec.assetPath] is provided (custom SVG-to-PNG
/// or PNG artwork dropped into `assets/icons/`), the artwork is used instead,
/// so designers can swap in bespoke icons without touching widget code.
class StudioIcon extends StatelessWidget {
  const StudioIcon(this.spec, {super.key, this.size = 44, this.enabled = true});

  final StudioIconSpec spec;
  final double size;
  final bool enabled;

  @override
  Widget build(BuildContext context) {
    final radius = BorderRadius.circular(size * 0.3);
    Widget tile;
    final asset = spec.assetPath;
    if (asset != null) {
      tile = Image.asset(asset, width: size, height: size, filterQuality: FilterQuality.medium);
    } else {
      tile = DecoratedBox(
        decoration: BoxDecoration(
          borderRadius: radius,
          gradient: LinearGradient(
            colors: spec.colors,
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          ),
          boxShadow: [
            BoxShadow(
              color: spec.colors.last.withValues(alpha: 0.35),
              blurRadius: size * 0.25,
              offset: Offset(0, size * 0.08),
            ),
          ],
        ),
        child: SizedBox.square(
          dimension: size,
          child: Stack(
            fit: StackFit.expand,
            children: [
              // Top gloss highlight.
              ClipRRect(
                borderRadius: radius,
                child: const DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.center,
                      colors: [Color(0x55FFFFFF), Color(0x00FFFFFF)],
                    ),
                  ),
                ),
              ),
              // Inner rim.
              DecoratedBox(
                decoration: BoxDecoration(
                  borderRadius: radius,
                  border: Border.all(color: const Color(0x33FFFFFF), width: 0.8),
                ),
              ),
              Center(
                child: Icon(
                  spec.glyph,
                  size: size * 0.5,
                  color: Colors.white,
                  shadows: const [Shadow(color: Color(0x66000000), blurRadius: 4, offset: Offset(0, 1))],
                ),
              ),
            ],
          ),
        ),
      );
    }
    if (!enabled) {
      tile = Opacity(opacity: 0.4, child: tile);
    }
    return tile;
  }
}

@immutable
class StudioIconSpec {
  const StudioIconSpec(this.glyph, this.colors, {this.assetPath});

  final IconData glyph;
  final List<Color> colors;

  /// Optional custom artwork (e.g. `assets/icons/split.png`).
  final String? assetPath;
}

/// Icon registry. Each tool has a distinct, saturated colour pair so users can
/// recognise tools at a glance — swap [StudioIconSpec.assetPath] in for
/// bespoke artwork.
abstract final class AppIcons {
  static const newProject = StudioIconSpec(Icons.add_rounded, [Color(0xFF00D4FF), Color(0xFF7C4DFF)]);
  static const videos = StudioIconSpec(Icons.movie_creation_rounded, [Color(0xFFFF6A88), Color(0xFFFF2E63)]);
  static const photos = StudioIconSpec(Icons.photo_library_rounded, [Color(0xFFFFC371), Color(0xFFFF7A45)]);
  static const portrait = StudioIconSpec(Icons.stay_current_portrait_rounded, [Color(0xFF43E97B), Color(0xFF0FB58A)]);
  static const landscape = StudioIconSpec(Icons.stay_current_landscape_rounded, [Color(0xFF5EE7DF), Color(0xFF2F80ED)]);

  static const edit = StudioIconSpec(Icons.content_cut_rounded, [Color(0xFF00D4FF), Color(0xFF0091FF)]);
  static const canvas = StudioIconSpec(Icons.crop_rounded, [Color(0xFF8E7CFF), Color(0xFF5B3DF5)]);
  static const audio = StudioIconSpec(Icons.music_note_rounded, [Color(0xFFFF7EB3), Color(0xFFE5447F)]);
  static const text = StudioIconSpec(Icons.text_fields_rounded, [Color(0xFFFFD86F), Color(0xFFFC9B3A)]);
  static const filters = StudioIconSpec(Icons.auto_awesome_rounded, [Color(0xFF7BF1A8), Color(0xFF17B978)]);
  static const effects = StudioIconSpec(Icons.flare_rounded, [Color(0xFFB993FF), Color(0xFF8C52FF)]);

  static const split = StudioIconSpec(Icons.vertical_split_rounded, [Color(0xFF00D4FF), Color(0xFF0091FF)]);
  static const trim = StudioIconSpec(Icons.straighten_rounded, [Color(0xFF5EE7DF), Color(0xFF2F80ED)]);
  static const speed = StudioIconSpec(Icons.speed_rounded, [Color(0xFFFFC371), Color(0xFFFF7A45)]);
  static const volume = StudioIconSpec(Icons.volume_up_rounded, [Color(0xFF43E97B), Color(0xFF0FB58A)]);
  static const delete = StudioIconSpec(Icons.delete_rounded, [Color(0xFFFF6A88), Color(0xFFFF2E63)]);
  static const ratio = StudioIconSpec(Icons.aspect_ratio_rounded, [Color(0xFF8E7CFF), Color(0xFF5B3DF5)]);
  static const background = StudioIconSpec(Icons.blur_on_rounded, [Color(0xFFB993FF), Color(0xFF8C52FF)]);
}
