// Author: SatnamSinghToor (ਲਲੋਦਾ) | Created UTC: 2026-12-19T11:20:09Z | Description: Application source for auth skip button.

import 'package:material_ui/material_ui.dart';
import 'package:infinity/l10n/app_localizations.dart';
import 'package:iconsax_flutter/iconsax_flutter.dart';
import 'package:provider/provider.dart';

import '../../providers/auth_provider.dart';
import '../../utils/constants.dart';
import '../root_router.dart';
import '../../widgets/pressable.dart';

class AuthSkipButton extends StatelessWidget {
  final bool closeAllScreens;

  final Color color;

  final bool pill;

  const AuthSkipButton({
    super.key,
    this.closeAllScreens = false,
    this.color = AppConstants.primaryColor,
    this.pill = false,
  });

  void _skip(BuildContext context) {
    final auth = context.read<AuthProvider>();

    if (auth.isGuest && !closeAllScreens) {
      Navigator.of(context).pop();
      return;
    }

    final navigator = Navigator.of(context);
    if (!navigator.canPop() &&
        context.findAncestorWidgetOfExactType<RootRouter>() != null) {
      auth.continueAsGuest();
      return;
    }

    auth.continueAsGuest();
    navigator.pushAndRemoveUntil(
      MaterialPageRoute(builder: (_) => const RootRouter()),
      (route) => false,
    );
  }

  @override
  Widget build(BuildContext context) {
    if (pill) {
      return Pressable(
        child: Material(
          color: Colors.white,
          shape: const StadiumBorder(
            side: BorderSide(color: Color(0xFFE4E4E4)),
          ),
          child: InkWell(
            customBorder: const StadiumBorder(),
            onTap: () => _skip(context),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              child: Text(
                AppLocalizations.of(context).authSkip,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontSize: 13.5,
                  fontWeight: FontWeight.w500,
                  color: AppConstants.textPrimaryColor,
                ),
              ),
            ),
          ),
        ),
      );
    }
    return Pressable(
      child: TextButton(
        onPressed: () => _skip(context),
        style: TextButton.styleFrom(
          foregroundColor: color,
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          textStyle: const TextStyle(fontSize: 14, fontWeight: FontWeight.w500),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              AppLocalizations.of(context).authSkip,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
            const SizedBox(width: 4),
            const Icon(Iconsax.arrow_right_3_copy, size: 16),
          ],
        ),
      ),
    );
  }
}
