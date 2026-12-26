import 'package:flutter/cupertino.dart' show CupertinoIcons;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../theme/app_theme.dart';
import '../utils/formatters.dart';

enum AppNoticeKind { warning, error, success }

/// Encadré d’information des maquettes (fond jaune ou rouge clair).
class AppNotice extends StatelessWidget {
  const AppNotice({
    required this.title,
    required this.message,
    this.kind = AppNoticeKind.warning,
    super.key,
  });

  /// Confirmation locale affichée après chaque enregistrement.
  const AppNotice.savedLocally({super.key})
    : title = 'Enregistré sur cet appareil',
      message = 'En attente de confirmation du serveur.',
      kind = AppNoticeKind.warning;

  final String title;
  final String message;
  final AppNoticeKind kind;

  @override
  Widget build(BuildContext context) {
    final (background, foreground) = switch (kind) {
      AppNoticeKind.warning => (AppColors.warningTint, AppColors.warningText),
      AppNoticeKind.error => (AppColors.errorTint, AppColors.error),
      AppNoticeKind.success => (AppColors.surfaceTint, AppColors.primary),
    };
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: TextStyle(
              color: foreground,
              fontSize: 14,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            message,
            style: TextStyle(color: foreground, fontSize: 12, height: 1.4),
          ),
        ],
      ),
    );
  }
}

/// Libellé placé au-dessus d’un champ.
class LabeledField extends StatelessWidget {
  const LabeledField({required this.label, required this.child, super.key});

  final String label;
  final Widget child;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Text(
        label,
        style: const TextStyle(
          color: AppColors.text,
          fontSize: 14,
          height: 1.2,
          fontWeight: FontWeight.w600,
        ),
      ),
      const SizedBox(height: 8),
      child,
    ],
  );
}

/// Carte avec icône, titre, sous-titre et chevron (Menu, Paramètres).
class LinkCard extends StatelessWidget {
  const LinkCard({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
    this.color = AppColors.primary,
    this.titleColor,
    super.key,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  /// Couleur de l’icône ; le titre la reprend si [titleColor] est donné.
  final Color color;
  final Color? titleColor;

  @override
  Widget build(BuildContext context) => Card(
    margin: const EdgeInsets.only(bottom: 16),
    clipBehavior: Clip.antiAlias,
    child: InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 16, 20, 16),
        child: Row(
          children: [
            Icon(icon, color: color, size: 24),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: Theme.of(context).textTheme.titleSmall
                        ?.copyWith(color: titleColor),
                  ),
                  const SizedBox(height: 4),
                  ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 165),
                    child: Text(
                      subtitle,
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                  ),
                ],
              ),
            ),
            const Text(
              '›',
              style: TextStyle(
                color: AppColors.text,
                fontSize: 16,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
      ),
    ),
  );
}

/// Indicateur chiffré : libellé, valeur et note verte.
class StatCard extends StatelessWidget {
  const StatCard({
    required this.label,
    required this.value,
    required this.note,
    this.height = 132,
    this.padding = 12,
    this.labelSize = 12,
    this.negative = false,
    super.key,
  });

  final String label;
  final String value;
  final String note;
  final double height;
  final double padding;
  final double labelSize;
  final bool negative;

  @override
  Widget build(BuildContext context) => Card(
    child: ConstrainedBox(
      constraints: BoxConstraints(minHeight: height, minWidth: double.infinity),
      child: Padding(
        padding: EdgeInsets.symmetric(horizontal: padding, vertical: 16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              label,
              style: TextStyle(
                color: AppColors.muted,
                fontSize: labelSize,
                height: 1.4,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              value,
              style: TextStyle(
                color: negative ? AppColors.error : AppColors.text,
                fontSize: 20,
                height: 1.3,
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              note,
              style: const TextStyle(
                color: AppColors.primary,
                fontSize: 12,
                height: 1.4,
              ),
            ),
          ],
        ),
      ),
    ),
  );
}

/// Filtre horizontal (« Tous », catégories, types de mouvement).
class AppFilterChip extends StatelessWidget {
  const AppFilterChip({
    required this.label,
    required this.selected,
    required this.onTap,
    super.key,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Material(
    color: selected ? AppColors.surfaceTint : AppColors.surface,
    shape: RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(10),
      side: selected
          ? BorderSide.none
          : const BorderSide(color: AppColors.border),
    ),
    child: InkWell(
      borderRadius: BorderRadius.circular(10),
      onTap: onTap,
      child: Container(
        height: 44,
        constraints: const BoxConstraints(minWidth: 100),
        padding: const EdgeInsets.only(left: 16, right: 36),
        // widthFactor : la puce garde la largeur de son texte dans un Wrap.
        child: Align(
          alignment: Alignment.centerLeft,
          widthFactor: 1,
          child: Text(
            label,
            style: TextStyle(
              color: selected ? AppColors.primary : AppColors.muted,
              fontSize: 14,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
      ),
    ),
  );
}

/// Liste déroulante à la hauteur des champs de saisie (52 px).
class AppDropdown<T> extends StatelessWidget {
  const AppDropdown({
    required this.value,
    required this.items,
    required this.onChanged,
    this.hint = '',
    this.validator,
    super.key,
  });

  final T? value;
  final List<DropdownMenuItem<T>> items;
  final ValueChanged<T?> onChanged;
  final String hint;
  final String? Function(T?)? validator;

  @override
  Widget build(BuildContext context) => DropdownButtonFormField<T>(
    // Le champ garde sa valeur initiale : le recréer quand elle change.
    key: ValueKey((value, items.length)),
    initialValue: value,
    isExpanded: true,
    style: Theme.of(context).textTheme.bodyLarge,
    icon: const Icon(Icons.keyboard_arrow_down, color: AppColors.primary),
    decoration: const InputDecoration(
      contentPadding: EdgeInsets.symmetric(horizontal: 13, vertical: 14),
    ),
    hint: Text(
      hint,
      style: const TextStyle(color: AppColors.muted, fontSize: 14),
    ),
    items: items,
    onChanged: onChanged,
    validator: validator,
  );
}

/// Ligne de liste : icône, titre, détail et valeur à droite.
class InfoTile extends StatelessWidget {
  const InfoTile({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.trailing,
    this.onTap,
    super.key,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final String trailing;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => Card(
    margin: const EdgeInsets.only(bottom: 16),
    clipBehavior: Clip.antiAlias,
    child: InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 16, 20, 16),
        child: Row(
          children: [
            Icon(icon, color: AppColors.primary),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title, style: Theme.of(context).textTheme.titleSmall),
                  const SizedBox(height: 4),
                  Text(subtitle, style: Theme.of(context).textTheme.bodySmall),
                ],
              ),
            ),
            const SizedBox(width: 12),
            Text(trailing, style: Theme.of(context).textTheme.titleSmall),
          ],
        ),
      ),
    ),
  );
}

/// Choix exclusif présenté comme un bouton (Entrée/Sortie, paiement).
class ChoiceButton extends StatelessWidget {
  const ChoiceButton({
    required this.label,
    required this.selected,
    required this.onSelected,
    this.showRadio = false,
    super.key,
  });

  final String label;
  final bool selected;

  /// `null` : choix indisponible, affiché en gris.
  final VoidCallback? onSelected;
  final bool showRadio;

  @override
  Widget build(BuildContext context) => Semantics(
    selected: selected,
    child: OutlinedButton(
      style: selected
          ? OutlinedButton.styleFrom(
              backgroundColor: AppColors.surfaceTint,
              side: BorderSide.none,
            )
          : onSelected == null
          ? OutlinedButton.styleFrom(
              disabledBackgroundColor: AppColors.border,
              disabledForegroundColor: AppColors.muted,
              side: BorderSide.none,
            )
          : null,
      onPressed: selected ? () {} : onSelected,
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          if (showRadio && onSelected != null) ...[
            Icon(selected ? Icons.circle : Icons.circle_outlined, size: 14),
            const SizedBox(width: 8),
          ],
          Flexible(
            child: Text(
              onSelected == null ? '$label · indisponible' : label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ),
        ],
      ),
    ),
  );
}

/// Saisie d’un montant en chiffres, affiché avec les milliers séparés.
class AmountField extends StatelessWidget {
  const AmountField({
    required this.controller,
    required this.onChanged,
    this.hint = '0',
    this.errorText,
    super.key,
  });

  final TextEditingController controller;

  /// Reçoit `null` quand le champ est vide.
  final ValueChanged<int?> onChanged;
  final String hint;
  final String? errorText;

  @override
  Widget build(BuildContext context) => TextField(
    controller: controller,
    keyboardType: TextInputType.number,
    inputFormatters: [
      FilteringTextInputFormatter.digitsOnly,
      LengthLimitingTextInputFormatter(9),
      TextInputFormatter.withFunction((_, value) {
        final amount = int.tryParse(value.text);
        final text = amount == null ? '' : formatNumber(amount);
        return TextEditingValue(
          text: text,
          selection: TextSelection.collapsed(offset: text.length),
        );
      }),
    ],
    decoration: InputDecoration(hintText: hint, errorText: errorText),
    onChanged: (value) => onChanged(int.tryParse(value.replaceAll(' ', ''))),
  );
}

/// Icône du lecteur de codes-barres.
const scannerIcon = Icon(
  CupertinoIcons.barcode_viewfinder,
  color: AppColors.primary,
  size: 24,
);

/// Montant principal d’un écran (40 px).
class BigAmount extends StatelessWidget {
  const BigAmount(
    this.amount, {
    this.alignment = Alignment.centerLeft,
    this.color = AppColors.primaryDark,
    super.key,
  });

  final Color color;
  final int amount;
  final Alignment alignment;

  @override
  Widget build(BuildContext context) => FittedBox(
    fit: BoxFit.scaleDown,
    alignment: alignment,
    child: Text(
      formatFcfa(amount),
      style: TextStyle(
        color: color,
        fontSize: 40,
        height: 1.4,
        fontWeight: FontWeight.w700,
      ),
    ),
  );
}

/// Colonne défilante des écrans mobiles, centrée sur grand écran.
class MobileColumn extends StatelessWidget {
  const MobileColumn({required this.children, this.top = 20, super.key});

  final List<Widget> children;
  final double top;

  @override
  Widget build(BuildContext context) => SingleChildScrollView(
    padding: EdgeInsets.fromLTRB(24, top, 24, 24),
    child: Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 520),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: children,
        ),
      ),
    ),
  );
}

/// Filtre ouvrant un menu, sur les écrans ordinateur.
class FilterMenuButton<T> extends StatelessWidget {
  const FilterMenuButton({
    required this.label,
    required this.items,
    required this.onSelected,
    super.key,
  });

  final String label;
  final Map<T, String> items;
  final ValueChanged<T> onSelected;

  @override
  Widget build(BuildContext context) => MenuAnchor(
    menuChildren: [
      for (final entry in items.entries)
        MenuItemButton(
          onPressed: () => onSelected(entry.key),
          child: Text(entry.value),
        ),
    ],
    builder: (context, menu, _) => SizedBox(
      width: double.infinity,
      child: OutlinedButton(
        onPressed: () => menu.isOpen ? menu.close() : menu.open(),
        child: Text(label, maxLines: 1, overflow: TextOverflow.ellipsis),
      ),
    ),
  );
}

/// Étiquette d’état de 150 × 30 px, par exemple « En retard ».
class StatusTag extends StatelessWidget {
  const StatusTag({
    required this.label,
    this.kind = AppNoticeKind.success,
    super.key,
  });

  final String label;
  final AppNoticeKind kind;

  @override
  Widget build(BuildContext context) {
    final (background, foreground) = switch (kind) {
      AppNoticeKind.warning => (AppColors.warningTint, AppColors.warningText),
      AppNoticeKind.error => (AppColors.errorTint, AppColors.error),
      AppNoticeKind.success => (AppColors.surfaceTint, AppColors.primary),
    };
    return Align(
      alignment: Alignment.centerLeft,
      widthFactor: 1,
      child: Container(
        constraints: const BoxConstraints(minWidth: 150, minHeight: 30),
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        decoration: BoxDecoration(
          color: background,
          borderRadius: BorderRadius.circular(6),
        ),
        child: Text(
          label,
          style: TextStyle(
            color: foreground,
            fontSize: 12,
            height: 1.4,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
    );
  }
}

/// Date en toutes lettres qui ouvre le calendrier.
class DateField extends StatelessWidget {
  const DateField({
    required this.value,
    required this.firstDate,
    required this.lastDate,
    required this.onChanged,
    super.key,
  });

  final DateTime value;
  final DateTime firstDate;
  final DateTime lastDate;
  final ValueChanged<DateTime> onChanged;

  @override
  Widget build(BuildContext context) => InkWell(
    borderRadius: BorderRadius.circular(12),
    onTap: () async {
      final picked = await showDatePicker(
        context: context,
        initialDate: value,
        firstDate: firstDate,
        lastDate: lastDate,
      );
      if (picked != null && context.mounted) onChanged(picked);
    },
    child: InputDecorator(
      decoration: const InputDecoration(),
      child: Text(
        formatFullDate(value),
        style: Theme.of(context).textTheme.bodyLarge,
      ),
    ),
  );
}

/// Fenêtre des maquettes ordinateur : coins de 16 px et marges de 32 px.
class MockupDialog extends StatelessWidget {
  const MockupDialog({required this.children, this.width = 480, super.key});

  final List<Widget> children;
  final double width;

  @override
  Widget build(BuildContext context) => Dialog(
    backgroundColor: AppColors.surface,
    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
    child: SizedBox(
      width: width,
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: children,
        ),
      ),
    ),
  );
}

/// Petit titre en capitales au-dessus d’un montant.
class OverlineLabel extends StatelessWidget {
  const OverlineLabel(this.label, {super.key});

  final String label;

  @override
  Widget build(BuildContext context) => Text(
    label,
    style: Theme.of(context).textTheme.bodySmall
        ?.copyWith(fontWeight: FontWeight.w600),
  );
}
