part of '../email_song_dialog.dart';

class _SectionCard extends StatelessWidget {

  final Widget child;
  final Color? color;

  const _SectionCard({required this.child, this.color});

  @override
  Widget build(BuildContext context) => Container(
    padding: EdgeInsets.all(Dimen.defMarg),
    decoration: BoxDecoration(
      color: color ?? backgroundIcon_(context),
      borderRadius: BorderRadius.circular(AppCard.bigRadius),
    ),
    child: child,
  );

}

/// Wspólny układ: ikona po lewej, główna treść, opcjonalny "trailing".
class _IconRow extends StatelessWidget {

  final IconData icon;
  final Color? iconColor;
  final Widget child;
  final Widget? trailing;
  final CrossAxisAlignment crossAxisAlignment;

  const _IconRow({
    required this.icon,
    required this.child,
    this.iconColor,
    this.trailing,
    this.crossAxisAlignment = CrossAxisAlignment.center,
  });

  @override
  Widget build(BuildContext context) => Row(
    crossAxisAlignment: crossAxisAlignment,
    children: [
      Padding(
        padding: EdgeInsets.symmetric(horizontal: Dimen.defMarg),
        child: Icon(icon, color: iconColor ?? hintEnab_(context)),
      ),
      SizedBox(width: Dimen.defMarg),
      Expanded(child: child),
      if(trailing != null) trailing!,
    ],
  );

}

class _Pill extends StatelessWidget {

  final String label;
  final Color bgColor;
  final Color textColor;
  final IconData? trailingIcon;
  final VoidCallback? onTap;

  const _Pill({
    required this.label,
    required this.bgColor,
    required this.textColor,
    this.trailingIcon,
    this.onTap,
  });

  factory _Pill.green(String label, {IconData? trailingIcon, VoidCallback? onTap}) => _Pill(
    label: label,
    bgColor: Colors.green.withValues(alpha: 0.18),
    textColor: Colors.green.shade800,
    trailingIcon: trailingIcon,
    onTap: onTap,
  );

  factory _Pill.amber(String label, {IconData? trailingIcon, VoidCallback? onTap}) => _Pill(
    label: label,
    bgColor: Colors.amber.withValues(alpha: 0.18),
    textColor: Colors.orange.shade900,
    trailingIcon: trailingIcon,
    onTap: onTap,
  );

  @override
  Widget build(BuildContext context) {
    final inner = Padding(
      padding: EdgeInsets.symmetric(horizontal: Dimen.defMarg + 2, vertical: 2),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            label,
            style: TextStyle(
              color: textColor,
              fontWeight: FontWeight.w600,
              fontSize: Dimen.textSizeSmall,
            ),
          ),
          if(trailingIcon != null) ...[
            SizedBox(width: Dimen.iconMarg / 2),
            Icon(trailingIcon, color: textColor, size: Dimen.textSizeSmall + 4),
          ],
        ],
      ),
    );

    final radius = BorderRadius.circular(10);
    if(onTap == null)
      return Container(
        decoration: BoxDecoration(color: bgColor, borderRadius: radius),
        child: inner,
      );
    return Material(
      color: bgColor,
      borderRadius: radius,
      clipBehavior: Clip.antiAlias,
      child: InkWell(onTap: onTap, child: inner),
    );
  }

}
