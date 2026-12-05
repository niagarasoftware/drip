import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:oro_drip_irrigation/models/special_day_wish_model.dart';
import 'package:oro_drip_irrigation/providers/special_day_wish_provider.dart';
import 'package:oro_drip_irrigation/providers/user_provider.dart';
import 'package:oro_drip_irrigation/views/common/widgets/special_day_artworks.dart';

class SplashScreen extends StatefulWidget {
  final VoidCallback? onComplete;

  const SplashScreen({super.key, this.onComplete});

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen> with SingleTickerProviderStateMixin {
  late AnimationController _animationController;

  @override
  void initState() {
    super.initState();
    _animationController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 3000),
    )..repeat();

    WidgetsBinding.instance.addPostFrameCallback((_) {
      _initAndCheckGreeting();
    });
  }

  @override
  void dispose() {
    _animationController.dispose();
    super.dispose();
  }

  Future<void> _initAndCheckGreeting() async {
    final wishProvider = context.read<SpecialDayWishProvider>();
    final userProvider = context.read<UserProvider>();

    final userId = userProvider.loggedInUser.id;
    final userRole = userProvider.loggedInUser.role.name;

    await wishProvider.initializeForToday(
      userId: userId,
      userRole: userRole,
    );

    if (!mounted) return;

    final splashEvent = wishProvider.currentSplashEvent;
    if (splashEvent != null) {
      // Display full-screen animated festival splash for 6 seconds on special days
      await Future.delayed(const Duration(milliseconds: 6000));
    }

    if (mounted && widget.onComplete != null) {
      widget.onComplete!();
    }
  }

  @override
  Widget build(BuildContext context) {
    return Consumer<SpecialDayWishProvider>(
      builder: (context, wishProvider, child) {
        final event = wishProvider.currentSplashEvent;
        if (event == null) {
          return Scaffold(
            backgroundColor: Theme.of(context).primaryColor,
            body: const SizedBox.shrink(),
          );
        }

        return FestivalSplashDesign(
          event: event,
          animationController: _animationController,
        );
      },
    );
  }
}

class FestivalSplashDesign extends StatelessWidget {
  final SpecialDayEvent event;
  final AnimationController animationController;

  const FestivalSplashDesign({
    super.key,
    required this.event,
    required this.animationController,
  });

  @override
  Widget build(BuildContext context) {
    final lang = Localizations.localeOf(context).languageCode;
    final title = event.getTitle(lang);
    final message = event.getMessage(lang);
    final screenSize = MediaQuery.sizeOf(context);

    Color themeColor;
    try {
      themeColor = event.themeColor != null
          ? Color(int.parse(event.themeColor!.replaceFirst('#', '0xFF')))
          : Theme.of(context).primaryColor;
    } catch (_) {
      themeColor = Theme.of(context).primaryColor;
    }

    final progressColor = Color.lerp(themeColor, Colors.white, 0.8) ?? Colors.white;

    return Scaffold(
      body: Stack(
        children: [
          // Full-screen living background painter
          RepaintBoundary(
            child: SizedBox(
              width: screenSize.width,
              height: screenSize.height,
              child: CustomPaint(
                size: Size(screenSize.width, screenSize.height),
                painter: FestivalBackgroundPainter(
                  artworkType: event.artworkType,
                  eventId: event.id,
                  animation: animationController,
                ),
              ),
            ),
          ),

          // Content overlay with SafeArea & high contrast
          SafeArea(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 24.0, vertical: 20.0),
              child: Column(
                children: [
                  // Title badge at top
                  Align(
                    alignment: Alignment.topCenter,
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
                      decoration: BoxDecoration(
                        color: Colors.black.withValues(alpha: 0.35),
                        borderRadius: BorderRadius.circular(24),
                        border: Border.all(color: Colors.white.withValues(alpha: 0.25)),
                      ),
                      child: Text(
                        title,
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                          fontSize: 22,
                          fontWeight: FontWeight.bold,
                          color: Colors.white,
                          letterSpacing: 0.5,
                          shadows: [
                            Shadow(color: Colors.black54, blurRadius: 6, offset: Offset(0, 2)),
                          ],
                        ),
                      ),
                    ),
                  ),

                  // Spacer in the middle so horizon & plant/scene are not covered
                  const Spacer(),

                  // Message pill at the bottom (max width 720, centered)
                  ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 720),
                    child: Container(
                      width: double.infinity,
                      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
                      decoration: BoxDecoration(
                        color: Colors.black.withValues(alpha: 0.38),
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(color: Colors.white.withValues(alpha: 0.25)),
                      ),
                      child: Text(
                        message,
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                          fontSize: 15,
                          height: 1.4,
                          color: Colors.white,
                          fontWeight: FontWeight.w500,
                          shadows: [
                            Shadow(color: Colors.black87, blurRadius: 4, offset: Offset(0, 1)),
                          ],
                        ),
                      ),
                    ),
                  ),

                  const SizedBox(height: 16),

                  // Progress bar below message pill, tinted Color.lerp(themeColor, Colors.white, 0.8)
                  Container(
                    width: 180,
                    height: 4,
                    clipBehavior: Clip.antiAlias,
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.3),
                      borderRadius: BorderRadius.circular(2),
                    ),
                    child: AnimatedBuilder(
                      animation: animationController,
                      builder: (context, child) {
                        return LinearProgressIndicator(
                          valueColor: AlwaysStoppedAnimation<Color>(progressColor),
                          backgroundColor: Colors.transparent,
                        );
                      },
                    ),
                  ),
                  const SizedBox(height: 8),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
