import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';

Widget nahhasSettingsSectionLabel(
  String title,
  IconData icon,
  Color accent,
  Color fg,
) {
  return Padding(
    padding: const EdgeInsets.only(right: 4, bottom: 8),
    child: Row(
      children: [
        Icon(icon, size: 14, color: accent),
        const SizedBox(width: 6),
        Text(
          title,
          style: TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.w800,
            color: fg,
          ),
        ),
      ],
    ),
  );
}

Widget nahhasSettingsSwitchRow({
  required Key tileKey,
  required IconData icon,
  required Color iconColor,
  required String title,
  required String subtitle,
  required bool value,
  required Color textColor,
  required Color mutedColor,
  required ValueChanged<bool> onChanged,
}) {
  return Padding(
    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
    child: Row(
      children: [
        Container(
          width: 34,
          height: 34,
          decoration: BoxDecoration(
            color: iconColor.withValues(alpha: 0.12),
            borderRadius: BorderRadius.circular(10),
          ),
          child: Icon(icon, size: 17, color: iconColor),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: TextStyle(
                  fontSize: 13.5,
                  fontWeight: FontWeight.w700,
                  color: textColor,
                ),
              ),
              Text(
                subtitle,
                style: TextStyle(fontSize: 11, color: mutedColor),
              ),
            ],
          ),
        ),
        CupertinoSwitch(
          key: tileKey,
          value: value,
          activeTrackColor: const Color(0xFF174C3C),
          onChanged: onChanged,
        ),
      ],
    ),
  );
}

Widget nahhasSettingsQuickTile({
  required Key tileKey,
  required IconData icon,
  required Color color,
  required String label,
  required Color cardBg,
  required Color textColor,
  required Color borderColor,
  required VoidCallback onTap,
}) {
  return Material(
    color: cardBg,
    borderRadius: BorderRadius.circular(14),
    child: InkWell(
      key: tileKey,
      borderRadius: BorderRadius.circular(14),
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: borderColor),
        ),
        child: Row(
          children: [
            Container(
              width: 34,
              height: 34,
              decoration: BoxDecoration(
                color: color.withValues(alpha: 0.13),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Icon(icon, size: 17, color: color),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                label,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 12.2,
                  fontWeight: FontWeight.w800,
                  color: textColor,
                ),
              ),
            ),
          ],
        ),
      ),
    ),
  );
}

Widget nahhasSettingsActionRow({
  Key? tileKey,
  required IconData icon,
  required Color iconColor,
  required String title,
  required String subtitle,
  required Color textColor,
  required Color mutedColor,
  required VoidCallback onTap,
}) {
  return InkWell(
    key: tileKey,
    onTap: onTap,
    borderRadius: BorderRadius.circular(14),
    child: Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      child: Row(
        children: [
          Container(
            width: 34,
            height: 34,
            decoration: BoxDecoration(
              color: iconColor.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(icon, size: 17, color: iconColor),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w700,
                    color: textColor,
                  ),
                ),
                Text(
                  subtitle,
                  style: TextStyle(fontSize: 11, color: mutedColor),
                ),
              ],
            ),
          ),
          Icon(CupertinoIcons.chevron_left, size: 15, color: mutedColor),
        ],
      ),
    ),
  );
}
