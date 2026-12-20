// Author: SatnamSinghToor (ਲਲੋਦਾ) | Created UTC: 2026-12-19T11:20:09Z | Description: Application source for role common.

import 'package:material_ui/material_ui.dart';
import 'package:iconsax_flutter/iconsax_flutter.dart';

import '../utils/constants.dart';
import '../utils/tokens.dart';
import 'pressable.dart';

void roleSay(BuildContext context, String message) {
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(
      SnackBar(
        content: Text(message, maxLines: 2, overflow: TextOverflow.ellipsis),
      ),
    );
}

class RoleStatCard extends StatelessWidget {
  final String label;
  final String value;
  final IconData icon;

  final Color? color;

  final String? trend;

  final bool trendPositive;

  final bool dense;

  const RoleStatCard({
    super.key,
    required this.label,
    required this.value,
    required this.icon,
    this.color,
    this.trend,
    this.trendPositive = true,
    this.dense = false,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: EdgeInsets.all(dense ? 10 : 14),
      decoration: BoxDecoration(
        color: context.tokens.card,
        borderRadius: AppRadius.card,
        border: Border.all(color: context.tokens.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(
            icon,
            color: color ?? AppConstants.primaryColor,
            size: dense ? 20 : 24,
          ),
          SizedBox(height: dense ? 5 : 6),
          Text(
            value,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: dense ? 15 : 20,
              fontWeight: FontWeight.w600,
              color: AppConstants.textPrimaryColor,
            ),
          ),
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              color: AppConstants.textSecondaryColor,
              fontSize: dense ? 10 : 12,
            ),
          ),
          if (trend != null)
            Text(
              trend!,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: trendPositive
                    ? AppConstants.successColor
                    : AppConstants.dangerColor,
                fontSize: dense ? 9 : 11,
                fontWeight: FontWeight.w600,
              ),
            ),
        ],
      ),
    );
  }
}

class RoleLoading extends StatelessWidget {
  final String message;

  const RoleLoading({super.key, this.message = 'Loading…'});

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const SizedBox(
            width: 30,
            height: 30,
            child: CircularProgressIndicator(strokeWidth: 2.6),
          ),
          const SizedBox(height: 14),
          Text(
            message,
            textAlign: TextAlign.center,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              fontSize: 13,
              color: AppConstants.textSecondaryColor,
            ),
          ),
        ],
      ),
    );
  }
}

class RoleBody extends StatelessWidget {
  final bool loading;
  final String loadingMessage;

  final bool failed;
  final String errorTitle;
  final VoidCallback onRetry;

  final Widget child;

  const RoleBody({
    super.key,
    required this.loading,
    required this.failed,
    required this.onRetry,
    required this.child,
    this.loadingMessage = 'Loading…',
    this.errorTitle = "Couldn't load this",
  });

  @override
  Widget build(BuildContext context) {
    if (loading) return RoleLoading(message: loadingMessage);
    if (failed) return RoleError(title: errorTitle, onRetry: onRetry);
    return child;
  }
}

class RoleError extends StatelessWidget {
  final String message;
  final VoidCallback onRetry;

  final String title;

  const RoleError({
    super.key,
    required this.onRetry,
    this.title = "Couldn't load this",
    this.message =
        'Check your internet connection, then try again — nothing was lost.',
  });

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(
              Iconsax.wifi_square_copy,
              size: 52,
              color: AppConstants.textSecondaryColor,
            ),
            const SizedBox(height: 14),
            Text(
              title,
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w600,
                color: AppConstants.textPrimaryColor,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              message,
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontSize: 13,
                height: 1.4,
                color: AppConstants.textSecondaryColor,
              ),
            ),
            const SizedBox(height: 18),
            SizedBox(
              height: AppControl.md,
              child: Pressable(
                child: ElevatedButton.icon(
                  onPressed: onRetry,
                  icon: const Icon(Iconsax.refresh_copy, size: 18),
                  label: const Text(
                    'Try again',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class RoleEmpty extends StatelessWidget {
  final IconData icon;
  final String title;
  final String message;

  final Widget? action;

  const RoleEmpty({
    super.key,
    required this.title,
    required this.message,
    this.icon = Iconsax.box_copy,
    this.action,
  });

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 52, color: const Color(0xFFD8D3CB)),
            const SizedBox(height: 14),
            Text(
              title,
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w600,
                color: AppConstants.textPrimaryColor,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              message,
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontSize: 13,
                height: 1.4,
                color: AppConstants.textSecondaryColor,
              ),
            ),
            if (action != null) ...[const SizedBox(height: 18), action!],
          ],
        ),
      ),
    );
  }
}

class RoleStatusChip extends StatelessWidget {
  final String label;
  final Color color;

  const RoleStatusChip({super.key, required this.label, required this.color});

  static String titled(String status) {
    if (status.isEmpty) return status;
    return status[0].toUpperCase() + status.substring(1).toLowerCase();
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(AppRadius.pill),
      ),
      child: Text(
        label,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: TextStyle(
          fontSize: 11,
          fontWeight: FontWeight.w600,
          color: color,
        ),
      ),
    );
  }
}

class RoleCard extends StatelessWidget {
  final Widget child;

  final EdgeInsetsGeometry? margin;
  final EdgeInsetsGeometry? padding;

  final Color? borderColor;
  final double? borderRadius;

  const RoleCard({
    super.key,
    required this.child,
    this.margin,
    this.padding,
    this.borderColor,
    this.borderRadius,
  });

  @override
  Widget build(BuildContext context) {
    final radius = borderRadius ?? AppRadius.lg;
    return Container(
      margin: margin,
      padding: padding,
      decoration: BoxDecoration(
        color: context.tokens.card,
        borderRadius: BorderRadius.circular(radius),
        border: Border.all(color: borderColor ?? context.tokens.border),
      ),
      child: child,
    );
  }
}

class RoleEmptyNote extends StatelessWidget {
  final String message;
  final IconData icon;

  const RoleEmptyNote({
    super.key,
    required this.message,
    this.icon = Iconsax.box_copy,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: context.tokens.card,
        borderRadius: AppRadius.card,
        border: Border.all(color: context.tokens.border),
      ),
      child: Row(
        children: [
          Icon(icon, size: 24, color: const Color(0xFFCFC8BE)),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              message,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                fontSize: 13,
                height: 1.35,
                color: AppConstants.textSecondaryColor,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class RoleInlineError extends StatelessWidget {
  final String message;
  final VoidCallback? onRetry;

  const RoleInlineError({super.key, required this.message, this.onRetry});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 12, 8, 12),
      decoration: BoxDecoration(
        color: context.tokens.card,
        borderRadius: AppRadius.card,
        border: Border.all(color: context.tokens.border),
      ),
      child: Row(
        children: [
          const Icon(
            Iconsax.wifi_square_copy,
            size: 20,
            color: AppConstants.textSecondaryColor,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              message,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                fontSize: 13,
                height: 1.35,
                color: AppConstants.textSecondaryColor,
              ),
            ),
          ),
          if (onRetry != null)
            Pressable(
              child: TextButton(
                onPressed: onRetry,
                style: TextButton.styleFrom(
                  foregroundColor: AppConstants.primaryColor,
                  padding: const EdgeInsets.symmetric(horizontal: 10),
                ),
                child: const Text(
                  'Try again',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class RolePageHeader extends StatelessWidget {
  final String title;
  final Widget? trailing;

  const RolePageHeader({super.key, required this.title, this.trailing});

  @override
  Widget build(BuildContext context) {
    return Container(
      color: Colors.white,
      child: SafeArea(
        bottom: false,
        child: SizedBox(
          height: 60,
          child: Row(
            children: [
              if (Navigator.canPop(context))
                IconButton(
                  icon: const Icon(Iconsax.arrow_left_copy),
                  onPressed: () => Navigator.maybePop(context),
                )
              else
                const SizedBox(width: 16),
              Expanded(
                child: Text(
                  title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              if (trailing != null) trailing!,
            ],
          ),
        ),
      ),
    );
  }
}
