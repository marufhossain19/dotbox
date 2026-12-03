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
  bool _tickSoundPlayed = false;
  bool _navigated = false;
  bool _animCompleted = false;
  bool _preloadCompleted = false;
  double _preloadProgress = 0.0;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2000),
    );

    _dotAnim = CurvedAnimation(
      parent: _controller,
      curve: const Interval(0.00, 0.35, curve: Curves.easeOut),
    );

    _dashAnim = CurvedAnimation(
      parent: _controller,
      curve: const Interval(0.30, 0.60, curve: Curves.easeIn),
    );

    _solidBoxAnim = CurvedAnimation(
      parent: _controller,
      curve: const Interval(0.55, 0.85, curve: Curves.easeInOutCubic),
    );

    _wordmarkAnim = CurvedAnimation(
      parent: _controller,
      curve: const Interval(0.75, 1.00, curve: Curves.easeOutCubic),
    );

    _controller.addListener(() {
      if (_controller.value >= 0.55 && !_tickSoundPlayed) {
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
      _preloadProgress = 1.0;
    } else {
      SoundService().preloadAll(
        onProgress: (p) {
          if (!mounted) return;
          setState(() {
            _preloadProgress = p;
          });
        },
      ).then((_) {
        if (!mounted) return;
        setState(() {
          _preloadCompleted = true;
          _preloadProgress = 1.0;
        });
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
    final percent = (_preloadProgress * 100).round().clamp(0, 100);

    return GestureDetector(
      onTap: _skipOrDismiss,
      child: Scaffold(
        backgroundColor: AppTheme.background,
        body: SafeArea(
          child: Stack(
            children: [
              Center(
                child: AnimatedBuilder(
                  animation: _controller,
                  builder: (context, child) {
                    return DotBoxLogo(
                      size: 140,
                      showWordmark: true,
                      dotProgress: _dotAnim.value,
                      dashedProgress: _dashAnim.value,
                      solidBoxProgress: _solidBoxAnim.value,
                      wordmarkProgress: _wordmarkAnim.value,
                    );
                  },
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
                                widthFactor: _preloadProgress.clamp(0.08, 1.0),
                                child: Container(
                                  decoration: BoxDecoration(
                                    color: AppTheme.primaryYellow,
                                    borderRadius: BorderRadius.circular(999),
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
          ),
        ),
      ),
    );
  }
}
