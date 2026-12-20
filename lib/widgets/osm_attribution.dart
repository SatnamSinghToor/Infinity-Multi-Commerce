// Author: SatnamSinghToor (ਲਲੋਦਾ) | Created UTC: 2026-12-19T11:20:09Z | Description: Application source for osm attribution.

import 'package:material_ui/material_ui.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:url_launcher/url_launcher.dart';

class OsmAttribution extends StatelessWidget {
  const OsmAttribution({super.key});

  static final Uri _copyrightUri = Uri.parse(
    'https://www.openstreetmap.org/copyright',
  );

  @override
  Widget build(BuildContext context) {
    return RichAttributionWidget(
      alignment: AttributionAlignment.bottomRight,
      attributions: [
        TextSourceAttribution(
          '© OpenStreetMap contributors',
          onTap: () async {
            await launchUrl(
              _copyrightUri,
              mode: LaunchMode.externalApplication,
            );
          },
        ),
      ],
    );
  }
}
