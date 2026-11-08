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

class _SplashScreenState extends State<SplashScreen> with SingleTickerProviderStateMixin {
  late AnimationController _controller;
  late Animation<double> _dotAnim;
  late Animation<double> _dashAnim;
  late Animation<double> _solidBoxAnim;
  late Animation<double> _wordmarkAnim;
  bool _tickSoundPlayed = false;
  bool _navigated = false;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2200),
    );

    // Staggered curves
    // 1. 0.00 – 0.35: 9 black dots spring-pop in sequentially
    _dotAnim = CurvedAnimation(
      parent: _controller,
      curve: const Interval(0.00, 0.35, curve: Curves.easeOut),
    );

    // 2. 0.30 – 0.60: 8 dashed unclaimed grid segments fade in
    _dashAnim = CurvedAnimation(
      parent: _controller,
      curve: const Interval(0.30, 0.60, curve: Curves.easeIn),
    );

    // 3. 0.55 – 0.85: 4 solid walls draw clockwise around square
    _solidBoxAnim = CurvedAnimation(
      parent: _controller,
      curve: const Interval(0.55, 0.85, curve: Curves.easeInOutCubic),
    );

    // 4. 0.75 – 1.00: Wordmark fades & slides upward into place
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
        Future.delayed(const Duration(milliseconds: 200), () {
          _navigateToNext();
        });
      }
    });

    _controller.forward();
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
          transitionDuration: const Duration(milliseconds: 300),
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
    _navigateToNext();
  }

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: _skipOrDismiss,
      child: Scaffold(
        backgroundColor: AppTheme.background,
        body: Center(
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
      ),
    );
  }
}

