import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:oro_drip_irrigation/models/special_day_wish_model.dart';
import 'package:oro_drip_irrigation/providers/special_day_wish_provider.dart';
import 'package:oro_drip_irrigation/providers/user_provider.dart';
import 'package:oro_drip_irrigation/views/common/widgets/special_day_artworks.dart';

class SpecialDayWishBanner extends StatelessWidget {
  const SpecialDayWishBanner({super.key});

  @override
  Widget build(BuildContext context) {
    return Consumer2<SpecialDayWishProvider, UserProvider>(
      builder: (context, wishProvider, userProvider, child) {
        final event = wishProvider.currentDashboardEvent;
        if (event == null) {
          return const SizedBox.shrink();
        }

        final userId = userProvider.loggedInUser.id;

        return FestivalDashboardBanner(
          event: event,
          onDismiss: () {
            wishProvider.dismissDashboardEvent(userId);
          },
        );
      },
    );
  }
}

class FestivalDashboardBanner extends StatefulWidget {
  final SpecialDayEvent event;
  final VoidCallback onDismiss;

  const FestivalDashboardBanner({
    super.key,
    required this.event,
    required this.onDismiss,
  });

  @override
  State<FestivalDashboardBanner> createState() => _FestivalDashboardBannerState();
}

class _FestivalDashboardBannerState extends State<FestivalDashboardBanner>
    with SingleTickerProviderStateMixin, WidgetsBindingObserver {
  late AnimationController _controller;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 4000),
    )..repeat();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused || state == AppLifecycleState.inactive) {
      if (_controller.isAnimating) _controller.stop();
    } else if (state == AppLifecycleState.resumed) {
      if (!_controller.isAnimating) _controller.repeat();
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _controller.dispose();
    super.dispose();
  }

  Color _getHighContrastTitleColor(Color color, bool isDark) {
    if (isDark) return Colors.white;
    final hsl = HSLColor.fromColor(color);
    if (hsl.lightness > 0.35) {
      return hsl.withLightness(0.25).toColor();
    }
    return color;
  }

  Color _getMessageColor(bool isDark) {
    return isDark ? const Color(0xFFF1F5F9) : const Color(0xFF0F172A);
  }

  @override
  Widget build(BuildContext context) {
    final disableAnimations = MediaQuery.of(context).disableAnimations;
    final lang = Localizations.localeOf(context).languageCode;
    final title = widget.event.getTitle(lang);
    final message = widget.event.getMessage(lang);
    final isDark = Theme.of(context).brightness == Brightness.dark;

    Color bannerThemeColor;
    try {
      bannerThemeColor = widget.event.themeColor != null
          ? Color(int.parse(widget.event.themeColor!.replaceFirst('#', '0xFF')))
          : Theme.of(context).primaryColor;
    } catch (_) {
      bannerThemeColor = Theme.of(context).primaryColor;
    }

    final titleColor = _getHighContrastTitleColor(bannerThemeColor, isDark);
    final messageColor = _getMessageColor(isDark);

    return Container(
      width: double.infinity,
      margin: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(16),
        gradient: LinearGradient(
          begin: Alignment.bottomLeft,
          end: Alignment.topRight,
          colors: isDark
              ? [
                  Color.lerp(bannerThemeColor, const Color(0xFF0F172A), 0.50)!,
                  Color.lerp(bannerThemeColor, const Color(0xFF1E293B), 0.75)!,
                  const Color(0xFF1E293B),
                ]
              : [
                  Color.lerp(bannerThemeColor, Colors.white, 0.65)!,
                  Color.lerp(bannerThemeColor, Colors.white, 0.85)!,
                  Color.lerp(bannerThemeColor, Colors.white, 0.96)!,
                ],
        ),
        border: Border.all(
          color: bannerThemeColor.withValues(alpha: 0.25),
          width: 1.2,
        ),
        boxShadow: [
          BoxShadow(
            color: bannerThemeColor.withValues(alpha: 0.06),
            blurRadius: 10,
            spreadRadius: 1,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(16),
        child: LayoutBuilder(
          builder: (context, constraints) {
            final totalWidth = constraints.maxWidth;
            final isWide = totalWidth >= 700;
            final isTablet = totalWidth >= 500 && totalWidth < 700;

            final sceneWidth = isWide
                ? (totalWidth * 0.28).clamp(100.0, 140.0)
                : (isTablet ? (totalWidth * 0.25).clamp(80.0, 110.0) : (totalWidth * 0.24).clamp(75.0, 95.0));

            final leftPadding = (sceneWidth * 1.22) + 8.0;

            return Stack(
              children: [
                // Full card animated illustration
                Positioned.fill(
                  child: IgnorePointer(
                    child: RepaintBoundary(
                      child: CustomPaint(
                        painter: FestivalDashboardBannerPainter(
                          artworkType: widget.event.artworkType,
                          eventId: widget.event.id,
                          animation: disableAnimations ? const AlwaysStoppedAnimation(0.5) : _controller,
                          themeColor: bannerThemeColor,
                          isDark: isDark,
                          sceneWidth: sceneWidth,
                        ),
                      ),
                    ),
                  ),
                ),

                // Greeting title and complete message content
                Padding(
                  padding: EdgeInsets.fromLTRB(leftPadding, 14, 38, 14),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // Title
                      Text(
                        title,
                        style: TextStyle(
                          fontSize: isWide ? 17 : 15,
                          fontWeight: FontWeight.bold,
                          color: titleColor,
                        ),
                      ),
                      const SizedBox(height: 6),

                      // Complete Message without truncation
                      Text(
                        message,
                        style: TextStyle(
                          fontSize: isWide ? 13 : 12.5,
                          height: 1.38,
                          color: messageColor,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ],
                  ),
                ),

                // Close action
                Positioned(
                  top: 4,
                  right: 4,
                  child: IconButton(
                    onPressed: widget.onDismiss,
                    icon: Icon(
                      Icons.close,
                      size: 20,
                      color: titleColor,
                    ),
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}
