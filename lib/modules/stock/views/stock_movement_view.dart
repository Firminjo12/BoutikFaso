import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';

import '../../../core/navigation/app_navigation.dart';
import '../../../core/routes/app_routes.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/formatters.dart';
import '../../../core/widgets/mockup_widgets.dart';
import '../../products/models/product.dart';
import '../controllers/stock_controller.dart';
import '../models/stock_movement.dart';

/// Motif proposé et type de mouvement enregistré.
typedef _Reason = ({String label, StockMovementType type});

class StockMovementView extends StatefulWidget {
  const StockMovementView({super.key});

  @override
  State<StockMovementView> createState() => _StockMovementViewState();
}

class _StockMovementViewState extends State<StockMovementView> {
  static const List<_Reason> _entryReasons = [
    (label: 'Réapprovisionnement', type: StockMovementType.entry),
    (label: 'Retour fournisseur', type: StockMovementType.entry),
    (label: 'Ajustement', type: StockMovementType.entry),
  ];
  static const List<_Reason> _exitReasons = [
    (label: 'Produit endommagé', type: StockMovementType.loss),
    (label: 'Produit périmé', type: StockMovementType.loss),
    (label: 'Perte / casse', type: StockMovementType.loss),
    (label: 'Produit vendu', type: StockMovementType.exit),
    (label: 'Utilisation interne', type: StockMovementType.exit),
    (label: 'Ajustement', type: StockMovementType.exit),
  ];

  final _formKey = GlobalKey<FormState>();
  final _quantityController = TextEditingController();
  final _noteController = TextEditingController();
  final _stock = Get.find<StockController>();
  String? _productId;
  bool _isEntry = true;
  _Reason _reason = _entryReasons.first;

  List<_Reason> get _reasons => _isEntry ? _entryReasons : _exitReasons;

  Product? get _product => _productId == null
      ? null
      : _stock.productsController.productById(_productId!);

  int get _quantity => int.tryParse(_quantityController.text) ?? 0;

  @override
  void initState() {
    super.initState();
    final arguments = Get.arguments;
    final values = arguments is Map ? arguments : const <String, dynamic>{};
    _productId =
        values['productId'] as String? ??
        _stock.trackedProducts.firstOrNull?.id;
    final type = values['type'] as StockMovementType?;
    _selectDirection(isEntry: type == null || type == StockMovementType.entry);
  }

  @override
  void dispose() {
    _quantityController.dispose();
    _noteController.dispose();
    super.dispose();
  }

  void _selectDirection({required bool isEntry}) {
    _isEntry = isEntry;
    _reason = _reasons.first;
  }

  @override
  Widget build(BuildContext context) => AppShell(
    title: 'Nouveau mouvement',
    child: LayoutBuilder(
      builder: (context, constraints) {
        final form = Form(
          key: _formKey,
          child: Obx(
            () => Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: _stock.trackedProducts.isEmpty
                  ? _emptyCatalog()
                  : _fields(),
            ),
          ),
        );
        if (constraints.maxWidth < 660) {
          return SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(24, 20, 24, 24),
            child: form,
          );
        }
        return SingleChildScrollView(
          padding: const EdgeInsets.all(32),
          child: Center(
            child: SizedBox(
              width: 640,
              child: Card(
                child: Padding(padding: const EdgeInsets.all(32), child: form),
              ),
            ),
          ),
        );
      },
    ),
  );

  Widget get _title => Text(
    'Mettre à jour le stock',
    style: Theme.of(context).textTheme.headlineSmall,
  );

  List<Widget> _emptyCatalog() => [
    _title,
    const SizedBox(height: 16),
    Text(
      _stock.productsController.products.isEmpty
          ? 'Ajoutez d’abord un produit au catalogue.'
          : 'Aucun de vos produits n’a de stock à suivre.',
    ),
    const SizedBox(height: 16),
    FilledButton(
      onPressed: () => Get.offNamed<void>(AppRoutes.products),
      child: const Text('Voir les produits'),
    ),
  ];

  List<Widget> _fields() {
    const gap = SizedBox(height: 16);
    final current = _product?.quantity ?? 0;
    final updated = current + (_isEntry ? _quantity : -_quantity);
    return [
      _title,
      gap,
      LabeledField(
        label: 'Produit',
        child: AppDropdown<String>(
          value: _product?.id,
          hint: 'Choisir un produit',
          items: [
            for (final product in _stock.trackedProducts)
              DropdownMenuItem(
                value: product.id,
                child: Text(product.name, overflow: TextOverflow.ellipsis),
              ),
          ],
          onChanged: (value) => setState(() => _productId = value),
          validator: (value) => value == null ? 'Choisissez un produit' : null,
        ),
      ),
      gap,
      Row(
        children: [
          Expanded(child: _directionButton('Entrée', isEntry: true)),
          const SizedBox(width: 12),
          Expanded(child: _directionButton('Sortie', isEntry: false)),
        ],
      ),
      gap,
      LabeledField(
        label: 'Quantité',
        child: TextFormField(
          controller: _quantityController,
          keyboardType: TextInputType.number,
          inputFormatters: [
            FilteringTextInputFormatter.digitsOnly,
            LengthLimitingTextInputFormatter(9),
          ],
          decoration: const InputDecoration(hintText: '0'),
          onChanged: (_) => setState(() {}),
          validator: (_) {
            if (_quantity <= 0) {
              return 'Saisissez une quantité supérieure à zéro';
            }
            final available = _product?.quantity ?? 0;
            if (!_isEntry && _quantity > available) {
              return 'Le stock disponible est de ${formatNumber(available)}';
            }
            return null;
          },
        ),
      ),
      gap,
      LabeledField(
        label: 'Motif',
        child: AppDropdown<_Reason>(
          value: _reason,
          items: [
            for (final reason in _reasons)
              DropdownMenuItem(value: reason, child: Text(reason.label)),
          ],
          onChanged: (value) {
            if (value != null) setState(() => _reason = value);
          },
        ),
      ),
      gap,
      LabeledField(
        label: 'Note (facultatif)',
        child: TextFormField(
          controller: _noteController,
          minLines: 3,
          maxLines: 3,
          decoration: InputDecoration(
            hintText: _isEntry
                ? 'Livraison du fournisseur'
                : 'Sachet abîmé, retiré de la vente',
          ),
        ),
      ),
      gap,
      Text(
        'Stock actuel : ${formatNumber(current)} → Nouveau stock : ${formatNumber(updated)}',
        style: Theme.of(context).textTheme.titleSmall?.copyWith(
          color: updated < 0 ? AppColors.error : AppColors.primary,
        ),
      ),
      gap,
      FilledButton(
        onPressed: _save,
        child: const Text('Enregistrer le mouvement'),
      ),
      gap,
      const AppNotice(
        title: 'Enregistrement sur cet appareil',
        message: 'Le mouvement sera conservé même sans connexion.',
      ),
    ];
  }

  Widget _directionButton(String label, {required bool isEntry}) =>
      ChoiceButton(
        label: label,
        selected: _isEntry == isEntry,
        onSelected: () => setState(() => _selectDirection(isEntry: isEntry)),
      );

  void _save() {
    final product = _product;
    if (!_formKey.currentState!.validate() || product == null) return;
    final recorded = _stock.recordMovement(
      productId: product.id,
      type: _reason.type,
      quantity: _quantity,
      note: [
        _reason.label,
        _noteController.text.trim(),
      ].where((part) => part.isNotEmpty).join(' · '),
    );
    if (recorded) {
      Get.back<dynamic>(result: true);
    } else {
      Get.snackbar(
        'Mouvement non enregistré',
        'Vérifiez le produit et la quantité disponible.',
      );
    }
  }
}
