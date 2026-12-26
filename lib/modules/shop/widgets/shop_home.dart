import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../../core/api/remote_data_controller.dart';
import '../../../core/routes/app_routes.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/formatters.dart';
import '../../products/controllers/products_controller.dart';
import '../controllers/shop_controller.dart';
import '../models/shop_application.dart';
import 'shop_widgets.dart';

/// Accueil d’un compte dont la boutique n’est pas encore ouverte.
class ShopStatusHome extends StatelessWidget {
  const ShopStatusHome({required this.status, super.key});

  final ShopStatus status;

  @override
  Widget build(BuildContext context) {
    final desktop = MediaQuery.sizeOf(context).width >= 900;
    return Obx(() {
      final shop = Get.find<ShopController>();
      final remote = Get.find<RemoteDataController>();
      final firstName = remote.activeUserName.value
          .trim()
          .split(RegExp(r'\s+'))
          .first;
      final greeting = firstName.isEmpty ? 'Bonjour' : 'Bonjour $firstName';
      final district = shop.application.value.district;
      final subtitle = switch (status) {
        ShopStatus.none =>
          desktop
              ? 'Bienvenue sur BoutikFaso. Commençons par créer votre boutique.'
              : 'Bienvenue sur BoutikFaso.',
        _ when desktop && status == ShopStatus.pending =>
          'Votre dossier est entre les mains de notre équipe.',
        _ => [
          remote.activeMerchantName.value,
          district,
        ].where((part) => part.isNotEmpty).join(' · '),
      };
      final header = [
        Text(
          greeting,
          style: TextStyle(
            color: AppColors.text,
            fontSize: desktop ? 32 : 28,
            fontWeight: FontWeight.w700,
          ),
        ),
        const SizedBox(height: 6),
        Text(
          subtitle,
          style: const TextStyle(color: AppColors.muted, fontSize: 14),
        ),
      ];
      return desktop
          ? _desktop(shop, header)
          : ListView(
              padding: const EdgeInsets.fromLTRB(24, 24, 24, 24),
              children: [
                ...header,
                const SizedBox(height: 20),
                ..._mobile(shop),
              ],
            );
    });
  }

  List<Widget> _mobile(ShopController shop) => switch (status) {
    ShopStatus.none => [
      const _CreateShopCard(),
      const SizedBox(height: 16),
      const _Notice(
        title: 'Préparez déjà votre catalogue',
        message:
            'Pendant la vérification, vous pourrez ajouter vos produits et '
            'votre stock de départ.',
      ),
    ],
    ShopStatus.rejected => [
      _RejectedCard(shop),
      const SizedBox(height: 16),
      const _Notice(
        success: true,
        title: 'Votre catalogue reste disponible',
        message:
            'Vos produits sont conservés. Les ventes s’ouvriront après la '
            'validation.',
      ),
    ],
    _ => [
      _PendingCard(shop),
      const SizedBox(height: 16),
      const _CatalogueShortcuts(),
      const SizedBox(height: 24),
      const DemoDecisionLinks(),
    ],
  };

  Widget _desktop(ShopController shop, List<Widget> header) {
    final (Widget main, Widget side) = switch (status) {
      ShopStatus.none => (
        const _CreateShopCard(desktop: true),
        const _Notice(
          title: 'Préparez déjà votre catalogue',
          message:
              'Dès l’envoi de votre dossier, vous pourrez ajouter vos '
              'produits et votre stock de départ. La caisse, les dettes et '
              'les dépenses s’ouvrent après la validation.',
        ),
      ),
      ShopStatus.rejected => (_RejectedCard(shop), const _DesktopCatalogue()),
      _ => (_DesktopPendingCard(shop), const _DesktopCatalogue()),
    };
    return ListView(
      padding: const EdgeInsets.fromLTRB(32, 40, 32, 32),
      children: [
        ...header,
        const SizedBox(height: 24),
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(flex: status == ShopStatus.none ? 2 : 1, child: main),
            const SizedBox(width: 24),
            Expanded(child: side),
          ],
        ),
      ],
    );
  }
}

const _titleStyle = TextStyle(
  color: AppColors.text,
  fontSize: 18,
  height: 1.35,
  fontWeight: FontWeight.w600,
);

const _bodyStyle = TextStyle(color: AppColors.muted, fontSize: 14, height: 1.5);

/// « Vous n’avez pas encore de boutique » et ses trois étapes.
class _CreateShopCard extends StatelessWidget {
  const _CreateShopCard({this.desktop = false});

  final bool desktop;

  static const _steps = [
    (Icons.storefront_outlined, 'Votre boutique', 'Nom, activité et adresse'),
    (Icons.badge_outlined, 'Votre CNIB', 'Photo du recto et du verso'),
    (Icons.schedule, 'Validation', 'Réponse sous 48 h en général'),
  ];

  @override
  Widget build(BuildContext context) {
    final button = FilledButton(
      style: FilledButton.styleFrom(minimumSize: const Size(220, 48)),
      onPressed: () => Get.toNamed<void>(AppRoutes.shopInfo),
      child: const Text('Créer ma boutique'),
    );
    return ShopCard(
      padding: EdgeInsets.all(desktop ? 32 : 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (!desktop) ...[
            Align(
              alignment: Alignment.centerLeft,
              child: Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: AppColors.surfaceTint,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: const Icon(
                  Icons.storefront_outlined,
                  color: AppColors.primary,
                ),
              ),
            ),
            const SizedBox(height: 16),
          ],
          Text(
            'Vous n’avez pas encore de boutique',
            style: desktop ? _titleStyle.copyWith(fontSize: 22) : _titleStyle,
          ),
          const SizedBox(height: 8),
          const Text(
            'Créez-la en trois étapes. Notre équipe la vérifie avant '
            'd’ouvrir les ventes.',
            style: _bodyStyle,
          ),
          const SizedBox(height: 16),
          if (desktop)
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                for (final (index, step) in _steps.indexed) ...[
                  if (index > 0) const SizedBox(width: 16),
                  Expanded(child: _StepBox(index + 1, step)),
                ],
              ],
            )
          else
            for (final (index, step) in _steps.indexed)
              Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: _StepRow(index + 1, step.$2, step.$3),
              ),
          SizedBox(height: desktop ? 24 : 8),
          if (desktop)
            Align(alignment: Alignment.centerLeft, child: button)
          else
            button,
        ],
      ),
    );
  }
}

class _StepNumber extends StatelessWidget {
  const _StepNumber(this.number);

  final int number;

  @override
  Widget build(BuildContext context) {
    final first = number == 1;
    return Container(
      width: 32,
      height: 32,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: first ? AppColors.primary : AppColors.surfaceTint,
        shape: BoxShape.circle,
      ),
      child: Text(
        '$number',
        style: TextStyle(
          color: first ? Colors.white : AppColors.primaryDark,
          fontSize: 14,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }
}

class _StepRow extends StatelessWidget {
  const _StepRow(this.number, this.title, this.detail);

  final int number;
  final String title;
  final String detail;

  @override
  Widget build(BuildContext context) => Row(
    children: [
      _StepNumber(number),
      const SizedBox(width: 12),
      Expanded(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              title,
              style: const TextStyle(
                color: AppColors.text,
                fontSize: 14,
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: 2),
            Text(
              detail,
              style: const TextStyle(color: AppColors.muted, fontSize: 12),
            ),
          ],
        ),
      ),
    ],
  );
}

class _StepBox extends StatelessWidget {
  const _StepBox(this.number, this.step);

  final int number;
  final (IconData, String, String) step;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(20),
    decoration: BoxDecoration(
      color: AppColors.background,
      borderRadius: BorderRadius.circular(14),
      border: Border.all(color: AppColors.border),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            _StepNumber(number),
            const SizedBox(width: 10),
            Icon(step.$1, color: AppColors.primary, size: 22),
          ],
        ),
        const SizedBox(height: 10),
        Text(
          step.$2,
          style: const TextStyle(
            color: AppColors.text,
            fontSize: 16,
            fontWeight: FontWeight.w600,
          ),
        ),
        const SizedBox(height: 6),
        Text(step.$3, style: _bodyStyle),
      ],
    ),
  );
}

/// Encadré jaune (information) ou vert (rassurant).
class _Notice extends StatelessWidget {
  const _Notice({required this.message, this.title, this.success = false});

  final String? title;
  final String message;
  final bool success;

  @override
  Widget build(BuildContext context) {
    final foreground = success ? AppColors.primaryDark : AppColors.warningText;
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: success ? const Color(0xFFF0FDF4) : AppColors.warningTint,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (title case final title?) ...[
            Text(
              title,
              style: TextStyle(
                color: foreground,
                fontSize: 14,
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: 6),
          ],
          Text(
            message,
            style: TextStyle(
              color: foreground,
              fontSize: title == null ? 14 : 12,
              height: 1.5,
            ),
          ),
        ],
      ),
    );
  }
}

String _sentOn(DateTime? date) => date == null
    ? 'Envoyé'
    : 'Envoyé le ${formatShortDate(date)} à ${formatTime(date)}';

/// Carte « Votre dossier est en cours d’examen » et sa progression.
class _PendingCard extends StatelessWidget {
  const _PendingCard(this.shop);

  final ShopController shop;

  @override
  Widget build(BuildContext context) => ShopCard(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const ShopStatusPill.pending(),
        const SizedBox(height: 14),
        const Text('Votre dossier est en cours d’examen', style: _titleStyle),
        const SizedBox(height: 10),
        Text(
          '${_sentOn(shop.submittedAt.value)}. Réponse sous 48 h en général.',
          style: _bodyStyle,
        ),
        const SizedBox(height: 20),
        const _Progress(),
      ],
    ),
  );
}

/// Envoyé → Vérification → Validation.
class _Progress extends StatelessWidget {
  const _Progress();

  @override
  Widget build(BuildContext context) {
    const labels = [
      ('Envoyé', AppColors.primary),
      ('Vérification', AppColors.warningText),
      ('Validation', AppColors.muted),
    ];
    Widget dot(int index) => switch (index) {
      0 => const CircleAvatar(radius: 6, backgroundColor: AppColors.primary),
      1 => Container(
        width: 14,
        height: 14,
        decoration: BoxDecoration(
          color: const Color(0xFFF59E0B),
          shape: BoxShape.circle,
          border: Border.all(color: const Color(0xFFFDE68A), width: 3),
        ),
      ),
      _ => const CircleAvatar(radius: 5, backgroundColor: Color(0xFFCBD5E1)),
    };
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 34),
          child: Row(
            children: [
              dot(0),
              Expanded(child: Container(height: 2, color: AppColors.primary)),
              dot(1),
              Expanded(child: Container(height: 2, color: AppColors.border)),
              dot(2),
            ],
          ),
        ),
        const SizedBox(height: 8),
        Row(
          children: [
            for (final (label, color) in labels)
              Expanded(
                child: Text(
                  label,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: color,
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
          ],
        ),
      ],
    );
  }
}

/// « En attendant, préparez votre catalogue » et ses deux raccourcis.
class _CatalogueShortcuts extends StatelessWidget {
  const _CatalogueShortcuts();

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(16),
    decoration: BoxDecoration(
      color: const Color(0xFFF0FDF4),
      borderRadius: BorderRadius.circular(14),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const Text(
          'En attendant, préparez votre catalogue',
          style: TextStyle(
            color: AppColors.primaryDark,
            fontSize: 14,
            fontWeight: FontWeight.w600,
          ),
        ),
        const SizedBox(height: 4),
        const Text(
          'Les ventes, la caisse et les dettes s’ouvriront après la '
          'validation.',
          style: TextStyle(
            color: AppColors.primaryDark,
            fontSize: 12,
            height: 1.45,
          ),
        ),
        const SizedBox(height: 14),
        Row(
          children: [
            Expanded(
              child: _Shortcut(
                icon: Icons.add,
                label: 'Ajouter un produit',
                onTap: () => Get.toNamed<void>(AppRoutes.productForm),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: _Shortcut(
                icon: Icons.inventory_2_outlined,
                label: 'Mettre à jour le stock',
                onTap: () => Get.offAllNamed<void>(AppRoutes.stock),
              ),
            ),
          ],
        ),
      ],
    ),
  );
}

class _Shortcut extends StatelessWidget {
  const _Shortcut({
    required this.icon,
    required this.label,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Material(
    color: AppColors.surface,
    shape: RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(12),
      side: const BorderSide(color: AppColors.border),
    ),
    child: InkWell(
      borderRadius: BorderRadius.circular(12),
      onTap: onTap,
      child: Container(
        height: 88,
        padding: const EdgeInsets.all(14),
        alignment: Alignment.topLeft,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(icon, color: AppColors.primary, size: 22),
            const Spacer(),
            Text(
              label,
              maxLines: 2,
              style: const TextStyle(
                color: AppColors.text,
                fontSize: 14,
                height: 1.25,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
      ),
    ),
  );
}

/// Dossier refusé : motif et correction.
class _RejectedCard extends StatelessWidget {
  const _RejectedCard(this.shop);

  final ShopController shop;

  @override
  Widget build(BuildContext context) => ShopCard(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const Align(
          alignment: Alignment.centerLeft,
          child: ShopStatusPill.rejected(),
        ),
        const SizedBox(height: 14),
        const Text('Votre dossier doit être corrigé', style: _titleStyle),
        const SizedBox(height: 14),
        Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: AppColors.errorTint,
            borderRadius: BorderRadius.circular(12),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Motif de l’équipe de vérification',
                style: TextStyle(
                  color: Color(0xFFB91C1C),
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                shop.rejectionReason.value,
                style: const TextStyle(
                  color: Color(0xFFB91C1C),
                  fontSize: 14,
                  height: 1.45,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        FilledButton(
          style: FilledButton.styleFrom(minimumSize: const Size(64, 48)),
          onPressed: () => Get.toNamed<void>(AppRoutes.shopIdentity),
          child: const Text('Corriger mon dossier'),
        ),
        const SizedBox(height: 6),
        TextButton(
          onPressed: () => Get.snackbar(
            'Support',
            'Le support sera joignable une fois le serveur branché.',
          ),
          child: const Text(
            'Contacter le support',
            style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
          ),
        ),
      ],
    ),
  );
}

/// Ordinateur : état du dossier, frise et ce qui s’ouvrira ensuite.
class _DesktopPendingCard extends StatelessWidget {
  const _DesktopPendingCard(this.shop);

  final ShopController shop;

  @override
  Widget build(BuildContext context) {
    final draft = shop.application.value;
    return ShopCard(
      padding: const EdgeInsets.all(32),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 48,
                height: 48,
                decoration: BoxDecoration(
                  color: AppColors.warningTint,
                  borderRadius: BorderRadius.circular(14),
                ),
                child: const Icon(
                  Icons.schedule,
                  color: AppColors.warningText,
                  size: 26,
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Boutique en vérification',
                      style: _titleStyle.copyWith(fontSize: 22),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Dossier ${_sentOn(shop.submittedAt.value).toLowerCase()}'
                      ' · Réponse sous 48 h en général',
                      style: _bodyStyle,
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 24),
          _TimelineStep(
            state: 0,
            title: 'Dossier envoyé',
            detail: '${draft.name} · CNIB recto et verso',
          ),
          const _TimelineStep(
            state: 1,
            title: 'Vérification par un administrateur',
            detail: 'En cours',
          ),
          const _TimelineStep(
            state: 2,
            title: 'Ouverture de la boutique',
            detail: 'Caisse, dettes et dépenses débloquées',
          ),
          const Divider(height: 28),
          const Text(
            'Disponible après la validation',
            style: TextStyle(
              color: AppColors.text,
              fontSize: 14,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 8),
          for (final label in const [
            'Caisse et ventes',
            'Clients et dettes',
            'Dépenses et rapports',
          ])
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Row(
                children: [
                  const Icon(
                    Icons.lock_outline,
                    color: Color(0xFF94A3B8),
                    size: 18,
                  ),
                  const SizedBox(width: 10),
                  Text(label, style: _bodyStyle),
                ],
              ),
            ),
          const SizedBox(height: 24),
          const DemoDecisionLinks(),
        ],
      ),
    );
  }
}

class _TimelineStep extends StatelessWidget {
  const _TimelineStep({
    required this.state,
    required this.title,
    required this.detail,
  });

  /// 0 : fait, 1 : en cours, 2 : à venir.
  final int state;
  final String title;
  final String detail;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 18),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        switch (state) {
          0 => const CircleAvatar(
            radius: 12,
            backgroundColor: AppColors.primary,
            child: Icon(Icons.check, color: Colors.white, size: 14),
          ),
          _ => Container(
            width: 24,
            height: 24,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: state == 1 ? AppColors.warningTint : null,
              border: Border.all(
                color: state == 1 ? AppColors.warningText : AppColors.border,
                width: 2,
              ),
            ),
          ),
        },
        const SizedBox(width: 14),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: TextStyle(
                  color: state == 2 ? AppColors.muted : AppColors.text,
                  fontSize: 15,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                detail,
                style: const TextStyle(color: AppColors.muted, fontSize: 13),
              ),
            ],
          ),
        ),
      ],
    ),
  );
}

/// Ordinateur : raccourcis vers le catalogue pendant la vérification.
class _DesktopCatalogue extends StatelessWidget {
  const _DesktopCatalogue();

  @override
  Widget build(BuildContext context) {
    final count = Get.isRegistered<ProductsController>()
        ? Get.find<ProductsController>().products.length
        : 0;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          'Préparez votre catalogue',
          style: _titleStyle.copyWith(fontSize: 20),
        ),
        const SizedBox(height: 6),
        const Text(
          'Tout sera prêt pour votre première vente.',
          style: _bodyStyle,
        ),
        const SizedBox(height: 16),
        _CatalogueTile(
          icon: Icons.inventory_2_outlined,
          title: 'Ajouter des produits',
          detail: count == 0
              ? '0 produit pour l’instant'
              : formatCount(count, 'produit'),
          onTap: () => Get.toNamed<void>(AppRoutes.productForm),
        ),
        _CatalogueTile(
          icon: Icons.category_outlined,
          title: 'Créer des catégories',
          detail: 'Rangez vos produits par rayon',
          onTap: () => Get.offAllNamed<void>(AppRoutes.products),
        ),
        _CatalogueTile(
          icon: Icons.inventory_outlined,
          title: 'Saisir le stock de départ',
          detail: 'Quantités et seuils d’alerte',
          onTap: () => Get.offAllNamed<void>(AppRoutes.stock),
        ),
        const _Notice(
          message:
              'Modifier le nom ou l’adresse de la boutique relance la '
              'vérification.',
        ),
      ],
    );
  }
}

class _CatalogueTile extends StatelessWidget {
  const _CatalogueTile({
    required this.icon,
    required this.title,
    required this.detail,
    required this.onTap,
  });

  final IconData icon;
  final String title;
  final String detail;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 16),
    child: Material(
      color: AppColors.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: const BorderSide(color: AppColors.border),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Row(
            children: [
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: AppColors.surfaceTint,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(icon, color: AppColors.primary),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: const TextStyle(
                        color: AppColors.text,
                        fontSize: 15,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      detail,
                      style: const TextStyle(
                        color: AppColors.muted,
                        fontSize: 13,
                      ),
                    ),
                  ],
                ),
              ),
              const Text(
                'Ouvrir',
                style: TextStyle(
                  color: AppColors.primary,
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
        ),
      ),
    ),
  );
}
