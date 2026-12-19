import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:url_launcher/url_launcher.dart';

TileLayer openStreetMapTiles() => TileLayer(
  urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
  userAgentPackageName: 'com.journeysync.app',
  panBuffer: 0,
);

class OpenStreetMapCredit extends StatelessWidget {
  const OpenStreetMapCredit({
    super.key,
    this.alignment = Alignment.bottomLeft,
    this.padding = const EdgeInsets.all(4),
  });

  final Alignment alignment;
  final EdgeInsets padding;

  @override
  Widget build(BuildContext context) => Align(
    alignment: alignment,
    child: Padding(
      padding: padding,
      child: Material(
        color: const Color(0xE610110F),
        child: InkWell(
          onTap:
              () => launchUrl(Uri.https('www.openstreetmap.org', '/copyright')),
          child: const Padding(
            padding: EdgeInsets.symmetric(horizontal: 5, vertical: 3),
            child: Text(
              '© OpenStreetMap contributors',
              style: TextStyle(color: Colors.white, fontSize: 10),
            ),
          ),
        ),
      ),
    ),
  );
}
