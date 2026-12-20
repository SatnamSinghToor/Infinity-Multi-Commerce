// Author: SatnamSinghToor (ਲਲੋਦਾ) | Created UTC: 2026-12-19T11:20:09Z | Description: Application source for gradient app bar.

import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';

import '../utils/constants.dart';

class GradientAppBar extends AppBar {
  GradientAppBar({
    super.key,
    super.leading,
    super.automaticallyImplyLeading,
    super.title,
    super.actions,
    super.bottom,
    super.centerTitle,
    super.titleSpacing,
    super.toolbarHeight,
    super.leadingWidth,
  }) : super(
         backgroundColor: AppConstants.backgroundColor,
         surfaceTintColor: Colors.transparent,
         shadowColor: Colors.transparent,
         elevation: 0,
         scrolledUnderElevation: 0,
         systemOverlayStyle: const SystemUiOverlayStyle(
           statusBarColor: AppConstants.backgroundColor,
           statusBarIconBrightness: Brightness.dark,
           statusBarBrightness: Brightness.light,
         ),
       );
}
