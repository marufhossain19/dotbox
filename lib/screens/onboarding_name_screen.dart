import 'package:flutter/material.dart';
import 'package:lottie/lottie.dart';
import '../constants/app_theme.dart';
import '../services/settings_service.dart';
import '../widgets/ds_components.dart';
import 'home_screen.dart';

class OnboardingNameScreen extends StatefulWidget {
  const OnboardingNameScreen({super.key});

  @override
  State<OnboardingNameScreen> createState() => _OnboardingNameScreenState();
}

class _OnboardingNameScreenState extends State<OnboardingNameScreen> {
  final TextEditingController _nameController = TextEditingController();
  final FocusNode _focusNode = FocusNode();
  String? _errorMessage;

  @override
  void dispose() {
    _nameController.dispose();
    _focusNode.dispose();
    super.dispose();
  }

  void _onContinue() {
    final name = _nameController.text.trim();
    if (name.isEmpty) {
      setState(() {
        _errorMessage = 'Please enter your name';
      });
      _focusNode.requestFocus();
      return;
    }

    // Save profile and mark onboarding as complete
    SettingsService().completeOnboarding(name);

    Navigator.of(context).pushReplacement(
      PageRouteBuilder(
        pageBuilder: (context, anim, secAnim) => const HomeScreen(),
        transitionsBuilder: (context, anim, secAnim, child) {
          return FadeTransition(opacity: anim, child: child);
        },
        transitionDuration: const Duration(milliseconds: 300),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppTheme.background,
      resizeToAvoidBottomInset: true,
      body: SafeArea(
        child: LayoutBuilder(
          builder: (context, constraints) {
            return SingleChildScrollView(
              padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
              physics: const ClampingScrollPhysics(),
              child: ConstrainedBox(
                constraints: BoxConstraints(
                  minHeight: constraints.maxHeight - 32,
                ),
                child: IntrinsicHeight(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      // Top Bar: Step progress indicator
                      Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Container(
                            width: 38,
                            height: 6,
                            decoration: BoxDecoration(
                              color: AppTheme.primaryYellow,
                              borderRadius: BorderRadius.circular(
                                  AppTheme.radiusProgressSeg),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Container(
                            width: 38,
                            height: 6,
                            decoration: BoxDecoration(
                              color: AppTheme.border,
                              borderRadius: BorderRadius.circular(
                                  AppTheme.radiusProgressSeg),
                            ),
                          ),
                        ],
                      ),
                      const Spacer(),
                      const SizedBox(height: 20),

                      // Hello Animation Graphic from assets
                      SizedBox(
                        width: 170,
                        height: 170,
                        child: Lottie.asset(
                          'lib/assets/hello animation.json',
                          fit: BoxFit.contain,
                          repeat: true,
                          errorBuilder: (context, error, stackTrace) {
                            return const Icon(
                              Icons.waving_hand_rounded,
                              size: 72,
                              color: AppTheme.playerBlue,
                            );
                          },
                        ),
                      ),
                      const SizedBox(height: 18),

                      // Headline
                      Text(
                        "What's your name?",
                        style: AppTheme.displayStyle(
                          fontSize: 28,
                          fontWeight: FontWeight.w700,
                          color: AppTheme.textPrimary,
                        ),
                        textAlign: TextAlign.center,
                      ),
                      const SizedBox(height: 8),

                      // Subtitle
                      Text(
                        'This helps personalize your DotBox matches & multiplayer identity.',
                        style: AppTheme.bodyStyle(
                          fontSize: 14,
                          color: AppTheme.textMuted,
                          height: 1.4,
                        ),
                        textAlign: TextAlign.center,
                      ),
                      const SizedBox(height: 32),

                      // Input Container
                      TextField(
                        controller: _nameController,
                        focusNode: _focusNode,
                        maxLength: 14,
                        textCapitalization: TextCapitalization.words,
                        textInputAction: TextInputAction.done,
                        onSubmitted: (_) => _onContinue(),
                        onChanged: (_) {
                          if (_errorMessage != null) {
                            setState(() {
                              _errorMessage = null;
                            });
                          }
                        },
                        style: AppTheme.bodyStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w500,
                          color: AppTheme.textPrimary,
                        ),
                        decoration: InputDecoration(
                          filled: true,
                          fillColor: AppTheme.surface2,
                          hintText: 'Enter your name',
                          hintStyle: AppTheme.bodyStyle(
                            fontSize: 15,
                            color: AppTheme.textMuted,
                          ),
                          counterText: '',
                          contentPadding: const EdgeInsets.symmetric(
                              horizontal: 16, vertical: 16),
                          enabledBorder: OutlineInputBorder(
                            borderRadius:
                                BorderRadius.circular(AppTheme.radiusInput),
                            borderSide: BorderSide(
                              color: _errorMessage != null
                                  ? AppTheme.aiCoral
                                  : AppTheme.border,
                              width: AppTheme.borderWidth,
                            ),
                          ),
                          focusedBorder: OutlineInputBorder(
                            borderRadius:
                                BorderRadius.circular(AppTheme.radiusInput),
                            borderSide: BorderSide(
                              color: _errorMessage != null
                                  ? AppTheme.aiCoral
                                  : AppTheme.playerBlue,
                              width: AppTheme.borderWidth,
                            ),
                          ),
                        ),
                      ),

                      // Validation Error Message
                      if (_errorMessage != null) ...[
                        const SizedBox(height: 8),
                        Align(
                          alignment: Alignment.centerLeft,
                          child: Padding(
                            padding: const EdgeInsets.only(left: 4),
                            child: Text(
                              _errorMessage!,
                              style: AppTheme.bodyStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w500,
                                color: AppTheme.aiCoralText,
                              ),
                            ),
                          ),
                        ),
                      ],

                      const Spacer(),
                      const SizedBox(height: 24),

                      // Continue CTA
                      DotBoxPrimaryButton(
                        label: 'Continue',
                        onPressed: _onContinue,
                        height: 56,
                        fontSize: 20,
                      ),
                    ],
                  ),
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}

