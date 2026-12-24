import 'package:flutter/material.dart';
import '../../theme/colors.dart';
import '../../theme/dimens.dart';

class ReLoopButton extends StatelessWidget {
  final String label;
  final VoidCallback? onPressed;
  final ReLoopButtonVariant variant;
  final ReLoopButtonSize size;
  final IconData? icon;
  final bool isLoading;
  final bool expanded;

  const ReLoopButton({
    super.key,
    required this.label,
    this.onPressed,
    this.variant = ReLoopButtonVariant.primary,
    this.size = ReLoopButtonSize.md,
    this.icon,
    this.isLoading = false,
    this.expanded = true,
  });

  @override
  Widget build(BuildContext context) {
    final isDisabled = onPressed == null || isLoading;

    // A minimum height, so a larger system font makes the button taller
    // instead of cutting its label.
    return ConstrainedBox(
      constraints: BoxConstraints(
        minWidth: expanded ? double.infinity : 0,
        minHeight: size.height,
      ),
      child: ElevatedButton(
        onPressed: isDisabled ? null : onPressed,
        style: variant.style(context, size).copyWith(
              // The theme's 50px minimum is for full-width form buttons.
              minimumSize: WidgetStatePropertyAll(Size(0, size.height)),
              // A small button looks small, but a finger needs the room around it.
              tapTargetSize: MaterialTapTargetSize.padded,
            ),
        child: isLoading
            ? SizedBox(
                height: 20,
                width: 20,
                child: CircularProgressIndicator(
                  strokeWidth: 2.5,
                  color: variant == ReLoopButtonVariant.primary ||
                          variant == ReLoopButtonVariant.danger
                      ? Colors.white
                      : ReLoopColors.brand600,
                ),
              )
            : Row(
                mainAxisSize: MainAxisSize.min,
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  if (icon != null) ...[
                    Icon(icon, size: size.iconSize),
                    const SizedBox(width: 8),
                  ],
                  Flexible(
                    child: Text(
                      label,
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: size.fontSize,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ],
              ),
      ),
    );
  }
}

/// [danger] is for confirming something destructive; [dangerText] is for the
/// button in a list that leads there ("Hapus", "Tangguhkan").
enum ReLoopButtonVariant { primary, secondary, outline, ghost, danger, dangerText }

extension _ButtonVariantStyle on ReLoopButtonVariant {
  ButtonStyle style(BuildContext context, ReLoopButtonSize size) {
    switch (this) {
      case ReLoopButtonVariant.primary:
        return ElevatedButton.styleFrom(
          backgroundColor: ReLoopColors.brand600,
          foregroundColor: Colors.white,
          disabledBackgroundColor: context.isDarkMode ? ReLoopColors.brand800 : ReLoopColors.brand300,
          disabledForegroundColor: Colors.white70,
          padding: size.padding,
          shape: RoundedRectangleBorder(
            borderRadius: ReLoopRadius.brMd,
          ),
        );
      case ReLoopButtonVariant.secondary:
        return ElevatedButton.styleFrom(
          backgroundColor: context.reloopBrandSoft,
          foregroundColor: context.reloopBrandText,
          side: BorderSide(color: context.reloopBorder),
          disabledBackgroundColor: context.reloopBrandSoft,
          disabledForegroundColor: context.reloopMutedSoft,
          padding: size.padding,
          shape: RoundedRectangleBorder(
            borderRadius: ReLoopRadius.brMd,
          ),
        );
      // ReLoopButton always renders an ElevatedButton, so outline and ghost
      // must clear the app theme's filled brand background explicitly.
      case ReLoopButtonVariant.outline:
        return OutlinedButton.styleFrom(
          backgroundColor: Colors.transparent,
          disabledBackgroundColor: Colors.transparent,
          shadowColor: Colors.transparent,
          elevation: 0,
          foregroundColor: context.reloopForeground,
          side: BorderSide(color: context.reloopBorder),
          padding: size.padding,
          shape: RoundedRectangleBorder(
            borderRadius: ReLoopRadius.brMd,
          ),
        );
      case ReLoopButtonVariant.ghost:
        return TextButton.styleFrom(
          backgroundColor: Colors.transparent,
          disabledBackgroundColor: Colors.transparent,
          shadowColor: Colors.transparent,
          elevation: 0,
          foregroundColor: context.reloopForeground,
          padding: size.padding,
          shape: RoundedRectangleBorder(
            borderRadius: ReLoopRadius.brMd,
          ),
        );
      case ReLoopButtonVariant.dangerText:
        return ReLoopButtonVariant.ghost.style(context, size).copyWith(
              foregroundColor: WidgetStatePropertyAll(context.reloopTone('danger').text),
            );
      case ReLoopButtonVariant.danger:
        return ElevatedButton.styleFrom(
          backgroundColor: ReLoopColors.danger,
          foregroundColor: Colors.white,
          disabledBackgroundColor: ReLoopColors.danger.withValues(alpha: 0.5),
          padding: size.padding,
          shape: RoundedRectangleBorder(
            borderRadius: ReLoopRadius.brMd,
          ),
        );
    }
  }
}

enum ReLoopButtonSize { sm, md, lg, icon }

extension _ButtonSizeStyle on ReLoopButtonSize {
  double get height {
    switch (this) {
      case ReLoopButtonSize.sm: return 36;
      case ReLoopButtonSize.md: return 44;
      case ReLoopButtonSize.lg: return 50;
      case ReLoopButtonSize.icon: return 44;
    }
  }

  double get fontSize {
    switch (this) {
      case ReLoopButtonSize.sm: return 13;
      case ReLoopButtonSize.md: return 14;
      case ReLoopButtonSize.lg: return 15;
      case ReLoopButtonSize.icon: return 14;
    }
  }

  double get iconSize {
    switch (this) {
      case ReLoopButtonSize.sm: return 16;
      case ReLoopButtonSize.md: return 18;
      case ReLoopButtonSize.lg: return 20;
      case ReLoopButtonSize.icon: return 20;
    }
  }

  EdgeInsets get padding {
    switch (this) {
      case ReLoopButtonSize.sm:
        return const EdgeInsets.symmetric(horizontal: 12, vertical: 4);
      case ReLoopButtonSize.md:
        return const EdgeInsets.symmetric(horizontal: 20, vertical: 6);
      case ReLoopButtonSize.lg:
        return const EdgeInsets.symmetric(horizontal: 28, vertical: 8);
      case ReLoopButtonSize.icon:
        return EdgeInsets.zero;
    }
  }
}
