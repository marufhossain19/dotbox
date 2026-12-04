import 'package:flutter/material.dart';
import '../constants/app_theme.dart';
import '../services/sound_service.dart';

/// Primary yellow pressable button with flat 3D bottom edge (#C9951A).
/// Pressed state moves down 3px and removes the edge.
class DotBoxPrimaryButton extends StatefulWidget {
  final String label;
  final IconData? icon;
  final VoidCallback? onPressed;
  final double height;
  final double fontSize;
  final double borderRadius;
  final double edgeHeight;

  const DotBoxPrimaryButton({
    super.key,
    required this.label,
    this.icon,
    required this.onPressed,
    this.height = 60,
    this.fontSize = 22,
    this.borderRadius = AppTheme.radiusMainCta,
    this.edgeHeight = 5,
  });

  @override
  State<DotBoxPrimaryButton> createState() => _DotBoxPrimaryButtonState();
}

class _DotBoxPrimaryButtonState extends State<DotBoxPrimaryButton> {
  bool _isPressed = false;

  @override
  Widget build(BuildContext context) {
    final enabled = widget.onPressed != null;
    final reduceMotion = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    final pressed = _isPressed && enabled;

    return Semantics(
      button: true,
      enabled: enabled,
      label: widget.label,
      child: GestureDetector(
        onTapDown: enabled ? (_) => setState(() => _isPressed = true) : null,
        onTapUp: enabled
            ? (_) {
                setState(() => _isPressed = false);
                SoundService().playPrimaryTap();
                widget.onPressed?.call();
              }
            : null,
        onTapCancel: enabled ? () => setState(() => _isPressed = false) : null,
        child: Opacity(
          opacity: enabled ? 1.0 : 0.45,
          child: SizedBox(
            height: widget.height + widget.edgeHeight,
            width: double.infinity,
            child: Stack(
              children: [
                AnimatedPositioned(
                  duration: reduceMotion
                      ? Duration.zero
                      : const Duration(milliseconds: 80),
                  curve: Curves.easeOut,
                  left: 0,
                  right: 0,
                  top: pressed ? 3.0 : 0.0,
                  bottom: pressed ? 2.0 : widget.edgeHeight,
                  child: Container(
                    decoration: BoxDecoration(
                      color: AppTheme.primaryYellow,
                      borderRadius: BorderRadius.circular(widget.borderRadius),
                      boxShadow: pressed
                          ? null
                          : [
                              BoxShadow(
                                color: AppTheme.pressedYellowEdge,
                                offset: Offset(0, widget.edgeHeight),
                                blurRadius: 0,
                                spreadRadius: 0,
                              ),
                            ],
                    ),
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    child: Center(
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          if (widget.icon != null) ...[
                            Icon(
                              widget.icon,
                              size: (widget.fontSize * 1.05).clamp(18.0, 26.0),
                              color: AppTheme.inkOnYellow,
                            ),
                            const SizedBox(width: 8),
                          ],
                          Flexible(
                            child: Text(
                              widget.label,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: AppTheme.displayStyle(
                                fontSize: widget.fontSize,
                                fontWeight: FontWeight.w700,
                                color: AppTheme.inkOnYellow,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Secondary outlined button: transparent fill, 2px border-strong, text color.
class DotBoxSecondaryButton extends StatelessWidget {
  final String label;
  final IconData? icon;
  final VoidCallback? onPressed;
  final double height;
  final double fontSize;
  final double borderRadius;

  const DotBoxSecondaryButton({
    super.key,
    required this.label,
    this.icon,
    required this.onPressed,
    this.height = 54,
    this.fontSize = 18,
    this.borderRadius = AppTheme.radiusBottomBtn,
  });

  @override
  Widget build(BuildContext context) {
    final enabled = onPressed != null;
    return Semantics(
      button: true,
      enabled: enabled,
      label: label,
      child: Opacity(
        opacity: enabled ? 1.0 : 0.4,
        child: Material(
          color: Colors.transparent,
          borderRadius: BorderRadius.circular(borderRadius),
          child: InkWell(
            onTap: onPressed == null
                ? null
                : () {
                    SoundService().playSecondaryTap();
                    onPressed!();
                  },
            borderRadius: BorderRadius.circular(borderRadius),
            child: Container(
              height: height,
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 16),
              decoration: BoxDecoration(
                color: Colors.transparent,
                borderRadius: BorderRadius.circular(borderRadius),
                border: Border.all(
                  color: AppTheme.borderStrong,
                  width: AppTheme.borderWidth,
                ),
              ),
              child: Center(
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    if (icon != null) ...[
                      Icon(icon, size: 20, color: AppTheme.textPrimary),
                      const SizedBox(width: 8),
                    ],
                    Flexible(
                      child: Text(
                        label,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppTheme.displayStyle(
                          fontSize: fontSize,
                          fontWeight: FontWeight.w600,
                          color: AppTheme.textPrimary,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Destructive button (forfeit, leave room): coral fill with ink text or coral outline.
class DotBoxDestructiveButton extends StatelessWidget {
  final String label;
  final IconData? icon;
  final VoidCallback? onPressed;
  final double height;
  final double fontSize;
  final bool outlined;

  const DotBoxDestructiveButton({
    super.key,
    required this.label,
    this.icon,
    required this.onPressed,
    this.height = 52,
    this.fontSize = 18,
    this.outlined = false,
  });

  @override
  Widget build(BuildContext context) {
    final bg = outlined ? Colors.transparent : AppTheme.aiCoral;
    final fg = outlined ? AppTheme.aiCoralText : AppTheme.inkOnAccent;
    return Semantics(
      button: true,
      label: label,
      child: Material(
        color: bg,
        borderRadius: BorderRadius.circular(AppTheme.radiusBottomBtn),
        child: InkWell(
          onTap: onPressed == null
              ? null
              : () {
                  SoundService().playSecondaryTap();
                  onPressed!();
                },
          borderRadius: BorderRadius.circular(AppTheme.radiusBottomBtn),
          child: Container(
            height: height,
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: 16),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(AppTheme.radiusBottomBtn),
              border: outlined
                  ? Border.all(
                      color: AppTheme.aiCoral,
                      width: AppTheme.borderWidth,
                    )
                  : null,
            ),
            child: Center(
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (icon != null) ...[
                    Icon(icon, size: 20, color: fg),
                    const SizedBox(width: 8),
                  ],
                  Flexible(
                    child: Text(
                      label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppTheme.displayStyle(
                        fontSize: fontSize,
                        fontWeight: FontWeight.w600,
                        color: fg,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// 44x44 square icon button, surface-2 fill, radius 14, text-colored icon.
class DotBoxIconButton extends StatelessWidget {
  final IconData icon;
  final String semanticLabel;
  final VoidCallback? onPressed;
  final Color? iconColor;
  final double size;

  const DotBoxIconButton({
    super.key,
    required this.icon,
    required this.semanticLabel,
    required this.onPressed,
    this.iconColor,
    this.size = 44,
  });

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: semanticLabel,
      child: Tooltip(
        message: semanticLabel,
        child: Material(
          color: AppTheme.surface2,
          borderRadius: BorderRadius.circular(AppTheme.radiusIconBtn),
          child: InkWell(
            onTap: onPressed == null
                ? null
                : () {
                    SoundService().playIconTick();
                    onPressed!();
                  },
            borderRadius: BorderRadius.circular(AppTheme.radiusIconBtn),
            child: SizedBox(
              width: size,
              height: size,
              child: Icon(
                icon,
                size: 20,
                color: iconColor ?? AppTheme.textPrimary,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Segmented control: selected = yellow with #111111 text & 3px #C9951A edge;
/// unselected = surface-2 with text-secondary.
class DotBoxSegmentedControl<T> extends StatelessWidget {
  final List<({T value, String label})> items;
  final T selected;
  final ValueChanged<T> onChanged;
  final double height;
  final double fontSize;

  const DotBoxSegmentedControl({
    super.key,
    required this.items,
    required this.selected,
    required this.onChanged,
    this.height = 44,
    this.fontSize = 16,
  });

  @override
  Widget build(BuildContext context) {
    final reduceMotion = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    return Row(
      children: [
        for (int i = 0; i < items.length; i++) ...[
          if (i > 0) const SizedBox(width: 8),
          Expanded(
            child: Semantics(
              button: true,
              selected: items[i].value == selected,
              label: items[i].label,
              child: GestureDetector(
                onTap: () {
                  if (items[i].value != selected) {
                    SoundService().playSelectBlip();
                  }
                  onChanged(items[i].value);
                },
                child: AnimatedContainer(
                  duration: reduceMotion
                      ? Duration.zero
                      : const Duration(milliseconds: 140),
                  height: height,
                  decoration: BoxDecoration(
                    color: items[i].value == selected
                        ? AppTheme.primaryYellow
                        : AppTheme.surface2,
                    borderRadius: BorderRadius.circular(AppTheme.radiusSegment),
                    boxShadow: items[i].value == selected
                        ? const [
                            BoxShadow(
                              color: AppTheme.pressedYellowEdge,
                              offset: Offset(0, 3),
                              blurRadius: 0,
                            ),
                          ]
                        : null,
                  ),
                  alignment: Alignment.center,
                  padding: const EdgeInsets.symmetric(horizontal: 6),
                  child: Text(
                    items[i].label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppTheme.displayStyle(
                      fontSize: fontSize,
                      fontWeight: FontWeight.w600,
                      color: items[i].value == selected
                          ? AppTheme.inkOnYellow
                          : AppTheme.textSecondary,
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ],
    );
  }
}

/// Custom toggle switch: on = yellow track with dark thumb; off = border-strong track.
class DotBoxSwitch extends StatelessWidget {
  final bool value;
  final ValueChanged<bool> onChanged;
  final String? semanticLabel;

  const DotBoxSwitch({
    super.key,
    required this.value,
    required this.onChanged,
    this.semanticLabel,
  });

  @override
  Widget build(BuildContext context) {
    final reduceMotion = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    return Semantics(
      toggled: value,
      label: semanticLabel,
      child: GestureDetector(
        onTap: () {
          SoundService().playSwitchSnap();
          onChanged(!value);
        },
        child: Container(
          constraints: const BoxConstraints(minWidth: 52, minHeight: 44),
          alignment: Alignment.center,
          child: AnimatedContainer(
            duration: reduceMotion
                ? Duration.zero
                : const Duration(milliseconds: 150),
            width: 52,
            height: 30,
            padding: const EdgeInsets.all(3),
            decoration: BoxDecoration(
              color: value ? AppTheme.primaryYellow : AppTheme.borderStrong,
              borderRadius: BorderRadius.circular(15),
            ),
            child: AnimatedAlign(
              duration: reduceMotion
                  ? Duration.zero
                  : const Duration(milliseconds: 150),
              curve: Curves.easeOut,
              alignment: value ? Alignment.centerRight : Alignment.centerLeft,
              child: Container(
                width: 24,
                height: 24,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: value ? AppTheme.inkOnYellow : AppTheme.textPrimary,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Circular player avatar (32px or 44px): blue for player 1, coral for AI / player 2.
class DotBoxAvatar extends StatelessWidget {
  final String? initial;
  final bool isAi;
  final bool isPlayer1;
  final double size;
  final Color? fillColor;

  const DotBoxAvatar({
    super.key,
    this.initial,
    this.isAi = false,
    required this.isPlayer1,
    this.size = 32,
    this.fillColor,
  });

  @override
  Widget build(BuildContext context) {
    final bg = fillColor ?? (isPlayer1 ? AppTheme.playerBlue : AppTheme.aiCoral);
    final fg = AppTheme.inkOnAccent;
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: bg,
        shape: BoxShape.circle,
      ),
      alignment: Alignment.center,
      child: isAi
          ? Icon(
              Icons.smart_toy_outlined,
              size: size * 0.52,
              color: fg,
            )
          : Text(
              (initial ?? '?').toUpperCase(),
              style: AppTheme.displayStyle(
                fontSize: size * 0.46,
                fontWeight: FontWeight.w700,
                color: fg,
              ),
            ),
    );
  }
}

/// Shared dialog shell: surface, 2px border, radius 28.
class DotBoxDialog extends StatelessWidget {
  final Widget child;
  final EdgeInsetsGeometry padding;

  const DotBoxDialog({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(24),
  });

  @override
  Widget build(BuildContext context) {
    return Dialog(
      backgroundColor: AppTheme.surface,
      elevation: 0,
      shadowColor: Colors.transparent,
      insetPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppTheme.radiusDialog),
        side: BorderSide(
          color: AppTheme.border,
          width: AppTheme.borderWidth,
        ),
      ),
      child: Padding(
        padding: padding,
        child: child,
      ),
    );
  }
}

/// Helper to show a themed toast/snackbar: surface-2 fill, 2px border, Inter 14/500,
/// coral dot/border for errors, yellow dot for info.
void showDotBoxSnackBar(
  BuildContext context,
  String message, {
  bool isError = false,
  Duration duration = const Duration(seconds: 2),
}) {
  if (isError) {
    SoundService().playErrorBuzz();
  }
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(
      SnackBar(
        duration: duration,
        backgroundColor: AppTheme.surface2,
        elevation: 0,
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppTheme.radiusInput),
          side: BorderSide(
            color: isError ? AppTheme.aiCoral : AppTheme.border,
            width: AppTheme.borderWidth,
          ),
        ),
        content: Row(
          children: [
            Container(
              width: 8,
              height: 8,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: isError ? AppTheme.aiCoral : AppTheme.primaryYellow,
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                message,
                style: AppTheme.bodyStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w500,
                  color: AppTheme.textPrimary,
                ),
              ),
            ),
          ],
        ),
      ),
    );
}
