// Author: SatnamSinghToor (ਲਲੋਦਾ) | Created UTC: 2026-12-19T11:20:09Z | Description: Application source for plain app bar.

import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:iconsax_flutter/iconsax_flutter.dart';

import '../utils/constants.dart';
import 'pressable.dart';

class PlainAppBar extends AppBar {
  PlainAppBar({
    super.key,
    required String titleText,
    required VoidCallback onBack,
    super.actions,
  }) : super(
         backgroundColor: AppConstants.backgroundColor,
         surfaceTintColor: Colors.transparent,
         shadowColor: Colors.transparent,
         elevation: 0,
         scrolledUnderElevation: 0,
         toolbarHeight: 64,
         automaticallyImplyLeading: false,
         titleSpacing: 0,
         centerTitle: false,
         systemOverlayStyle: const SystemUiOverlayStyle(
           statusBarColor: AppConstants.backgroundColor,
           statusBarIconBrightness: Brightness.dark,
           statusBarBrightness: Brightness.light,
         ),
         leading: Pressable(
           child: IconButton(
             onPressed: onBack,
             icon: const Icon(Iconsax.arrow_left_copy, size: 24),
           ),
         ),
         title: Padding(
           padding: const EdgeInsets.only(left: 8),
           child: Text(
             titleText,
             maxLines: 1,
             overflow: TextOverflow.ellipsis,
             style: const TextStyle(
               fontSize: 21,
               fontWeight: FontWeight.w600,
               color: AppConstants.textPrimaryColor,
             ),
           ),
         ),
         bottom: const PreferredSize(
           preferredSize: Size.fromHeight(1),
           child: Divider(height: 1, thickness: 1, color: Color(0xFFEBEBEB)),
         ),
       );
}
