import 'package:material_ui/material_ui.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/utils/haptics.dart';
import '../../../shared/widgets/buttons.dart';
import '../../../shared/widgets/studio_icon.dart';

enum PolicyTopic {
  privacy(
    title: 'Privacy Policy',
    subtitle: 'Data protection, on-device storage, and media privacy',
    icon: StudioIconSpec(
      Icons.verified_user_rounded,
      [Color(0xFF34D399), Color(0xFF0D9488)],
    ),
  ),
  creator(
    title: 'Creator Policy',
    subtitle: 'Content ownership, copyright, and export usage rights',
    icon: StudioIconSpec(
      Icons.auto_awesome_rounded,
      [Color(0xFFFF9A44), Color(0xFFE11D48)],
    ),
  ),
  community(
    title: 'Community Guidelines',
    subtitle: 'Standards for safe, respectful, and lawful content creation',
    icon: StudioIconSpec(
      Icons.groups_rounded,
      [Color(0xFF38BDF8), Color(0xFF7C3AED)],
    ),
  );

  const PolicyTopic({
    required this.title,
    required this.subtitle,
    required this.icon,
  });

  final String title;
  final String subtitle;
  final StudioIconSpec icon;
}

/// Full-screen vertical menu for Terms & Policy.
///
/// Pushes onto the root navigator (automatically hiding the bottom menu bar)
/// and opens each policy in its own dedicated tab inside [PolicyReaderScreen].
class TermsPolicyScreen extends StatelessWidget {
  const TermsPolicyScreen({super.key});

  static Future<void> open(BuildContext context) {
    return Navigator.of(context).push<void>(
      MaterialPageRoute(builder: (_) => const TermsPolicyScreen()),
    );
  }

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: const Text('Terms & Policy'),
        centerTitle: false,
      ),
      body: ListView.separated(
        padding: const EdgeInsets.fromLTRB(20, 14, 20, 32),
        physics: const BouncingScrollPhysics(parent: AlwaysScrollableScrollPhysics()),
        itemCount: PolicyTopic.values.length,
        separatorBuilder: (_, _) => const SizedBox(height: 12),
        itemBuilder: (context, index) {
          final topic = PolicyTopic.values[index];
          return RepaintBoundary(
            child: Pressable(
              onTap: () {
                Haptics.selection();
                PolicyReaderScreen.open(context, initialIndex: index);
              },
              pressedScale: 0.98,
              child: Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: AppColors.surface,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: AppColors.divider),
                  boxShadow: const [
                    BoxShadow(
                      color: Color(0x0B000000),
                      blurRadius: 10,
                      offset: Offset(0, 3),
                    ),
                  ],
                ),
                child: Row(
                  children: [
                    StudioIcon(topic.icon, size: 46),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            topic.title,
                            style: t.titleMedium?.copyWith(color: AppColors.textPrimary),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            topic.subtitle,
                            style: t.bodySmall?.copyWith(
                              color: AppColors.textSecondary,
                              fontSize: 12,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                    const Icon(
                      Icons.chevron_right_rounded,
                      size: 20,
                      color: AppColors.textMuted,
                    ),
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}

/// Dedicated 3-tab English policy reader (`Privacy Policy`, `Creator Policy`,
/// `Community Guidelines`).
class PolicyReaderScreen extends StatelessWidget {
  const PolicyReaderScreen({super.key, this.initialIndex = 0});

  final int initialIndex;

  static Future<void> open(BuildContext context, {int initialIndex = 0}) {
    return Navigator.of(context).push<void>(
      MaterialPageRoute(
        builder: (_) => PolicyReaderScreen(initialIndex: initialIndex),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return DefaultTabController(
      length: PolicyTopic.values.length,
      initialIndex: initialIndex.clamp(0, PolicyTopic.values.length - 1),
      child: Scaffold(
        backgroundColor: AppColors.background,
        appBar: AppBar(
          title: const Text('Terms & Policy'),
          bottom: TabBar(
            isScrollable: true,
            tabAlignment: TabAlignment.start,
            labelStyle: const TextStyle(
              fontSize: 13.5,
              fontWeight: FontWeight.w700,
            ),
            unselectedLabelStyle: const TextStyle(
              fontSize: 13.5,
              fontWeight: FontWeight.w500,
            ),
            tabs: [
              for (final topic in PolicyTopic.values) Tab(text: topic.title),
            ],
          ),
        ),
        body: const TabBarView(
          children: [
            _PolicyDocumentView(sections: _privacySections),
            _PolicyDocumentView(sections: _creatorSections),
            _PolicyDocumentView(sections: _communitySections),
          ],
        ),
      ),
    );
  }
}

class _PolicySection {
  const _PolicySection({required this.heading, required this.body});

  final String heading;
  final String body;
}

class _PolicyDocumentView extends StatelessWidget {
  const _PolicyDocumentView({required this.sections});

  final List<_PolicySection> sections;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    return ListView.separated(
      padding: const EdgeInsets.fromLTRB(20, 18, 20, 36),
      physics: const BouncingScrollPhysics(parent: AlwaysScrollableScrollPhysics()),
      itemCount: sections.length,
      separatorBuilder: (_, _) => const SizedBox(height: 14),
      itemBuilder: (context, index) {
        final section = sections[index];
        return Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: AppColors.surface,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: AppColors.divider),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                section.heading,
                style: t.titleMedium?.copyWith(
                  color: AppColors.textPrimary,
                  height: 1.35,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                section.body,
                style: t.bodyMedium?.copyWith(
                  color: AppColors.textSecondary,
                  fontSize: 13.5,
                  height: 1.6,
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

const _privacySections = <_PolicySection>[
  _PolicySection(
    heading: '1. On-Device Video Processing',
    body:
        'Bffects Video Editor processes and stores your selected videos, photos, and project drafts directly on your device. Personal media files are never uploaded to external servers without your explicit action.',
  ),
  _PolicySection(
    heading: '2. Gallery & Storage Permissions',
    body:
        'Media library access is requested solely to import clips into your projects and to save rendered MP4 exports to your device gallery under the Bffects album. You can manage or revoke these permissions at any time in system settings.',
  ),
  _PolicySection(
    heading: '3. Account & Sign-In Information',
    body:
        'When you choose to connect with Google, TikTok, or Facebook, Bffects only uses basic profile details such as your display name and profile picture to personalize your workspace. Signing out clears your local session immediately.',
  ),
  _PolicySection(
    heading: '4. Temporary Cache & File Hygiene',
    body:
        'Timeline filmstrip thumbnails and temporary export files are strictly size-bounded and cleaned up automatically after rendering completes to protect both your storage and your privacy.',
  ),
];

const _creatorSections = <_PolicySection>[
  _PolicySection(
    heading: '1. Full Ownership of Your Content',
    body:
        'You retain full ownership and creative rights to all videos, reels, and edits created and exported with Bffects Video Editor. Bffects claims no ownership over your original work.',
  ),
  _PolicySection(
    heading: '2. Copyright & Media Rights',
    body:
        'Creators are responsible for ensuring they hold the necessary rights or licenses for any video footage, music, images, or fonts included in their edits. Do not distribute copyrighted third-party material without permission.',
  ),
  _PolicySection(
    heading: '3. Export & Publishing Freedom',
    body:
        'Videos exported from Bffects may be published freely on YouTube, TikTok, Facebook, Instagram, or personal and commercial projects, provided they comply with applicable laws and platform terms.',
  ),
];

const _communitySections = <_PolicySection>[
  _PolicySection(
    heading: '1. Respectful & Safe Creativity',
    body:
        'Bffects is committed to a safe, welcoming creative community. Content that promotes hate speech, harassment, defamation, or targeted abuse against any individual or group is strictly unacceptable.',
  ),
  _PolicySection(
    heading: '2. No Harmful or Deceptive Content',
    body:
        'Do not create or share videos that incite violence, promote illegal activities, impersonate others through misleading manipulations, or violate another person’s privacy.',
  ),
  _PolicySection(
    heading: '3. Intellectual Respect & Responsible Sharing',
    body:
        'Respect fellow creators by crediting inspiration where appropriate and sharing lawful, authentic content that adds positive value to the creative community.',
  ),
];
