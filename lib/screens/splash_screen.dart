import 'package:flutter/material.dart';
import '../constants/app_theme.dart';
import '../services/settings_service.dart';
import '../services/sound_service.dart';
import '../widgets/dotbox_logo.dart';
import 'home_screen.dart';
import 'onboarding_name_screen.dart';

class SplashScreen extends StatefulWidget {
  final bool isReplay;

  const SplashScreen({
    super.key,
    this.isReplay = false,
  });

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen>
    with SingleTickerProviderStateMixin {
  late AnimationController _controller;
  late Animation<double> _dotAnim;
  late Animation<double> _dashAnim;
  late Animation<double> _solidBoxAnim;
  late Animation<double> _wordmarkAnim;
  late Animation<double> _loaderAnim;
  bool _tickSoundPlayed = false;
  bool _navigated = false;
  bool _animCompleted = false;
  bool _preloadCompleted = false;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: Duration(milliseconds: widget.isReplay ? 2000 : 2800),
    );

    _dotAnim = CurvedAnimation(
      parent: _controller,
      curve: const Interval(0.00, 0.30, curve: Curves.easeOut),
    );

    _dashAnim = CurvedAnimation(
      parent: _controller,
      curve: const Interval(0.25, 0.55, curve: Curves.easeIn),
    );

    _solidBoxAnim = CurvedAnimation(
      parent: _controller,
      curve: const Interval(0.45, 0.75, curve: Curves.easeInOutCubic),
    );

    _wordmarkAnim = CurvedAnimation(
      parent: _controller,
      curve: const Interval(0.62, 0.88, curve: Curves.easeOutCubic),
    );

    _loaderAnim = CurvedAnimation(
      parent: _controller,
      curve: const Interval(0.0, 1.0, curve: Curves.easeInOutCubic),
    );

    _controller.addListener(() {
      if (_controller.value >= 0.45 && !_tickSoundPlayed) {
        _tickSoundPlayed = true;
        SoundService().playTimerTick();
      }
    });

    _controller.addStatusListener((status) {
      if (status == AnimationStatus.completed) {
        _animCompleted = true;
        _tryNavigate();
      }
    });

    if (widget.isReplay || SoundService().isPreloaded) {
      _preloadCompleted = true;
    } else {
      SoundService().preloadAll().then((_) {
        if (!mounted) return;
        _preloadCompleted = true;
        _tryNavigate();
      });
    }

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final reduceMotion =
          MediaQuery.maybeDisableAnimationsOf(context) ?? false;
      if (reduceMotion) {
        _controller.value = 1.0;
        _animCompleted = true;
        _tryNavigate();
      } else {
        _controller.forward();
      }
    });
  }

  void _tryNavigate() {
    if (_navigated || !mounted) return;
    if (!_animCompleted || !_preloadCompleted) return;
    Future.delayed(const Duration(milliseconds: 180), _navigateToNext);
  }

  void _navigateToNext() {
    if (_navigated || !mounted) return;
    _navigated = true;

    if (widget.isReplay) {
      Navigator.of(context).pop();
    } else {
      final nextScreen = SettingsService().hasCompletedOnboarding
          ? const HomeScreen()
          : const OnboardingNameScreen();

      Navigator.of(context).pushReplacement(
        PageRouteBuilder(
          pageBuilder: (context, anim, secAnim) => nextScreen,
          transitionsBuilder: (context, anim, secAnim, child) {
            return FadeTransition(opacity: anim, child: child);
          },
          transitionDuration: const Duration(milliseconds: 260),
        ),
      );
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _skipOrDismiss() {
    if (_preloadCompleted || widget.isReplay) {
      _navigateToNext();
    }
  }

  @override
  Widget build(BuildContext context) {
    final showLoader = !widget.isReplay && !SoundService().isPreloaded;

    return GestureDetector(
      onTap: _skipOrDismiss,
      child: Scaffold(
        backgroundColor: AppTheme.background,
        body: SafeArea(
          child: AnimatedBuilder(
            animation: _controller,
            builder: (context, _) {
              final progress = _loaderAnim.value;
              final percent = (progress * 100).round().clamp(0, 100);
              return Stack(
                children: [
                  Center(
                    child: DotBoxLogo(
                      size: 140,
                      showWordmark: true,
                      dotProgress: _dotAnim.value,
                      dashedProgress: _dashAnim.value,
                      solidBoxProgress: _solidBoxAnim.value,
                      wordmarkProgress: _wordmarkAnim.value,
                    ),
                  ),
                  if (showLoader)
                    Positioned(
                      left: 56,
                      right: 56,
                      bottom: 48,
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          ClipRRect(
                            borderRadius: BorderRadius.circular(999),
                            child: Container(
                              height: 22,
                              decoration: BoxDecoration(
                                color: AppTheme.surface2,
                                borderRadius: BorderRadius.circular(999),
                                border: Border.all(
                                  color: AppTheme.border,
                                  width: 1.5,
                                ),
                              ),
                              child: Stack(
                                children: [
                                  FractionallySizedBox(
                                    widthFactor: progress.clamp(0.06, 1.0),
                                    child: Container(
                                      decoration: BoxDecoration(
                                        color: AppTheme.primaryYellow,
                                        borderRadius:
                                            BorderRadius.circular(999),
                                      ),
                                    ),
                                  ),
                                  Center(
                                    child: Text(
                                      '$percent%',
                                      style: AppTheme.displayStyle(
                                        fontSize: 12,
                                        fontWeight: FontWeight.w700,
                                        color: percent >= 45
                                            ? AppTheme.inkOnYellow
                                            : AppTheme.textPrimary,
                                        tabularFigures: true,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                ],
              );
            },
          ),
        ),
      ),
    );
  }
}
