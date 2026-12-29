import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';

import '../../../core/navigation/app_navigation.dart';
import '../../../core/routes/app_routes.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/formatters.dart';
import '../../../core/widgets/mockup_widgets.dart';
import '../controllers/products_controller.dart';
import '../models/product.dart';
import '../widgets/product_image.dart';
import 'product_saved_view.dart';

bool get _isDesktop => Get.width >= 900;

/// Ouvre le formulaire : page entière sur mobile, fenêtre sur ordinateur.
Future<Product?> _openForm([Product? product]) async {
  if (_isDesktop) {
    return Get.dialog<Product>(ProductFormDialog(product: product));
  }
  final result = await Get.toNamed<dynamic>(
    AppRoutes.productForm,
    arguments: product,
  );
  return result is Product ? result : null;
}

Future<void> addProduct() async {
  final product = await _openForm();
  if (product == null) return;
  Get.find<ProductsController>().saveProduct(product);
  if (_isDesktop) {
    await Get.dialog<void>(ProductSavedDialog(product: product));
  } else {
    await Get.toNamed<dynamic>(AppRoutes.productSaved, arguments: product);
  }
}

Future<void> editProduct(Product product) async {
  final updated = await _openForm(product);
  if (updated == null) return;
  Get.find<ProductsController>().saveProduct(updated);
  Get.snackbar('Produit modifié', 'Les informations ont été mises à jour.');
}

class ProductFormView extends StatefulWidget {
  const ProductFormView({super.key});

  @override
  State<ProductFormView> createState() => _ProductFormViewState();
}

class _ProductFormViewState extends State<ProductFormView> {
  final _product = Get.arguments is Product ? Get.arguments as Product : null;

  @override
  Widget build(BuildContext context) => AppShell(
    title: _product == null ? 'Ajouter un produit' : 'Modifier un produit',
    child: SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(24, 20, 24, 24),
      child: _ProductForm(product: _product, desktop: false),
    ),
  );
}

class ProductFormDialog extends StatelessWidget {
  const ProductFormDialog({this.product, super.key});

  final Product? product;

  @override
  Widget build(BuildContext context) => Dialog(
    backgroundColor: AppColors.surface,
    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
    child: SizedBox(
      width: 640,
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                const Icon(
                  Icons.inventory_2_outlined,
                  color: AppColors.primary,
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: Text(
                    product == null
                        ? 'Ajouter un produit'
                        : 'Modifier un produit',
                    style: Theme.of(context).textTheme.headlineSmall,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 20),
            Text(
              product == null
                  ? 'Un nouveau produit prêt à être vendu.'
                  : 'Mettez à jour les informations du produit.',
              style: Theme.of(context).textTheme.bodyMedium,
            ),
            const SizedBox(height: 20),
            _ProductForm(product: product, desktop: true),
          ],
        ),
      ),
    ),
  );
}

class _ProductForm extends StatefulWidget {
  const _ProductForm({required this.product, required this.desktop});

  final Product? product;
  final bool desktop;

  @override
  State<_ProductForm> createState() => _ProductFormState();
}

class _ProductFormState extends State<_ProductForm> {
  static const _newCategory = '__new_category__';

  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  final _skuController = TextEditingController();
  final _purchaseController = TextEditingController();
  final _saleController = TextEditingController();
  final _quantityController = TextEditingController();
  final _thresholdController = TextEditingController();
  String? _category;
  bool _trackStock = true;
  int _categoryFieldVersion = 0;
  String? _imagePath;
  Uint8List? _imageBytes;
  String? _imageFilename;

  ProductsController get _productsController => Get.find<ProductsController>();

  @override
  void initState() {
    super.initState();
    final product = widget.product;
    if (product == null) return;
    _nameController.text = product.name;
    _skuController.text = product.sku;
    _purchaseController.text = formatNumber(product.purchasePrice);
    _saleController.text = formatNumber(product.salePrice);
    _quantityController.text = formatNumber(product.quantity);
    _thresholdController.text = formatNumber(product.alertThreshold);
    _category = product.category;
    _trackStock = product.trackStock;
    _imagePath = product.imagePath;
    _imageBytes = product.imageBytes;
    _imageFilename = product.imageFilename;
  }

  @override
  void dispose() {
    _nameController.dispose();
    _skuController.dispose();
    _purchaseController.dispose();
    _saleController.dispose();
    _quantityController.dispose();
    _thresholdController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isEditing = widget.product != null;
    final desktop = widget.desktop;
    final gap = SizedBox(height: desktop ? 20 : 16);
    return Form(
      key: _formKey,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (!desktop) ...[_photoCard(), gap],
          _field(
            label: 'Nom du produit *',
            hint: 'Ex. : Riz local · 5 kg',
            controller: _nameController,
            validator: (value) => value == null || value.trim().isEmpty
                ? 'Ce champ est obligatoire'
                : null,
          ),
          gap,
          LabeledField(label: 'Catégorie *', child: _categorySelector()),
          gap,
          _pair(
            _numberField('Prix d’achat (FCFA)', _purchaseController, '0'),
            _numberField('Prix de vente (FCFA)', _saleController, '0'),
          ),
          gap,
          _trackStockSwitch(),
          gap,
          if (_trackStock) ...[
            _pair(
              _numberField(
                isEditing ? 'Quantité en stock' : 'Quantité initiale',
                _quantityController,
                '0',
              ),
              _numberField('Seuil d’alerte', _thresholdController, '5'),
            ),
            gap,
          ],
          _field(
            label: 'Code produit',
            hint: 'Ex. : RIZ-005',
            controller: _skuController,
          ),
          gap,
          FilledButton(
            onPressed: _save,
            child: Text(
              isEditing
                  ? 'Enregistrer les modifications'
                  : 'Enregistrer le produit',
            ),
          ),
          if (desktop) ...[
            gap,
            OutlinedButton(
              onPressed: Get.back<void>,
              child: const Text('Annuler'),
            ),
          ],
        ],
      ),
    );
  }

  Widget _trackStockSwitch() => SwitchListTile(
    contentPadding: EdgeInsets.zero,
    value: _trackStock,
    onChanged: (value) => setState(() => _trackStock = value),
    title: Text(
      'Suivre le stock',
      style: Theme.of(context).textTheme.titleSmall,
    ),
    subtitle: Text(
      'Désactivez pour un plat ou un service, vendu sans quantité.',
      style: Theme.of(context).textTheme.bodySmall,
    ),
  );

  Widget _pair(Widget first, Widget second) => Row(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Expanded(child: first),
      SizedBox(width: widget.desktop ? 16 : 12),
      Expanded(child: second),
    ],
  );

  Widget _categorySelector() => Obx(() {
    final categories = _productsController.categories.toList();
    final current = _category;
    if (current != null && !categories.contains(current)) {
      categories.insert(0, current);
    }
    return AppDropdown<String>(
      key: ValueKey(_categoryFieldVersion),
      value: current,
      hint: categories.isEmpty
          ? 'Créez votre première catégorie'
          : 'Choisir une catégorie',
      items: [
        for (final category in categories)
          DropdownMenuItem(value: category, child: Text(category)),
        const DropdownMenuItem(
          value: _newCategory,
          child: Text(
            'Nouvelle catégorie…',
            style: TextStyle(color: AppColors.primary),
          ),
        ),
      ],
      onChanged: (value) {
        if (value == _newCategory) {
          _showAddCategoryDialog();
        } else {
          setState(() => _category = value);
        }
      },
      validator: (value) => value == null || value == _newCategory
          ? categories.isEmpty
                ? 'Créez d’abord une catégorie'
                : 'Choisissez une catégorie'
          : null,
    );
  });

  Future<void> _showAddCategoryDialog() async {
    final textController = TextEditingController();
    final newCategory = await Get.dialog<String>(
      AlertDialog(
        title: const Text('Nouvelle catégorie'),
        content: TextField(
          controller: textController,
          autofocus: true,
          decoration: const InputDecoration(
            labelText: 'Nom de la catégorie',
            hintText: 'Ex. : Boissons, Plats, Outils',
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Get.back<String>(),
            child: const Text('Annuler'),
          ),
          FilledButton(
            onPressed: () {
              final name = textController.text.trim();
              if (name.isNotEmpty) {
                Get.back<String>(result: name);
              }
            },
            child: const Text('Créer'),
          ),
        ],
      ),
    );
    if (newCategory != null && newCategory.isNotEmpty) {
      _productsController.addCategory(newCategory);
      // « plats » choisit la catégorie « Plats » si elle existe déjà.
      _category = _productsController.categories.firstWhere(
        (item) => item.toLowerCase() == newCategory.toLowerCase(),
        orElse: () => newCategory,
      );
    }
    // Reconstruit la liste même après annulation, pour quitter l’entrée
    // « Nouvelle catégorie ».
    if (mounted) setState(() => _categoryFieldVersion++);
  }

  Widget _photoCard() {
    final hasImage = _imagePath != null || _imageBytes != null;
    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: _pickImage,
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(
                child: hasImage
                    ? ClipRRect(
                        borderRadius: BorderRadius.circular(10),
                        child: SizedBox.square(
                          dimension: 86,
                          child: ProductImage(
                            imagePath: _imagePath,
                            imageBytes: _imageBytes,
                            placeholder: const Icon(
                              Icons.inventory_2_outlined,
                              color: AppColors.primary,
                            ),
                          ),
                        ),
                      )
                    : const Icon(
                        Icons.inventory_2_outlined,
                        color: AppColors.primary,
                      ),
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: Text(
                      hasImage ? 'Changer la photo' : 'Ajouter une photo',
                      style: Theme.of(context).textTheme.titleSmall
                          ?.copyWith(color: AppColors.primary),
                    ),
                  ),
                  if (hasImage)
                    InkWell(
                      onTap: () => setState(() {
                        _imagePath = null;
                        _imageBytes = null;
                        _imageFilename = null;
                      }),
                      child: const Text(
                        'Retirer',
                        style: TextStyle(color: AppColors.error, fontSize: 14),
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 12),
              Text(
                'Facultatif · Une photo facilite la vente.',
                style: Theme.of(context).textTheme.bodySmall,
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _pickImage() async {
    final files = await FilePicker.pickFiles(
      type: FileType.image,
      allowedExtensions: ['jpg', 'jpeg', 'png', 'webp'],
    );
    if (files.isEmpty) return;
    final path = files.first.path;
    if (mounted) {
      final bytes = await files.first.readAsBytes();
      if (!mounted) return;
      setState(() {
        _imagePath = path;
        _imageBytes = bytes;
        _imageFilename = files.first.name;
      });
    }
  }

  Widget _numberField(
    String label,
    TextEditingController controller,
    String hint,
  ) => _field(label: label, hint: hint, controller: controller, numeric: true);

  Widget _field({
    required String label,
    required String hint,
    required TextEditingController controller,
    String? Function(String?)? validator,
    bool numeric = false,
  }) => LabeledField(
    label: label,
    child: TextFormField(
      controller: controller,
      keyboardType: numeric ? TextInputType.number : TextInputType.text,
      inputFormatters: numeric ? [_ThousandsFormatter()] : null,
      validator: validator,
      decoration: InputDecoration(hintText: hint),
    ),
  );

  /// Un champ laissé vide prend la valeur affichée en indication.
  static int _number(TextEditingController controller, int fallback) =>
      int.tryParse(controller.text.replaceAll(' ', '')) ?? fallback;

  void _save() {
    if (!_formKey.currentState!.validate()) return;
    final previous = widget.product;
    final product = Product(
      id: previous?.id ?? DateTime.now().microsecondsSinceEpoch.toString(),
      name: _nameController.text.trim(),
      category: _category!,
      sku: _skuController.text.trim(),
      purchasePrice: _number(_purchaseController, 0),
      salePrice: _number(_saleController, 0),
      // Le stock déjà compté reste en mémoire si le suivi est coupé.
      quantity: _trackStock
          ? _number(_quantityController, 0)
          : previous?.quantity ?? 0,
      alertThreshold: _number(_thresholdController, 5),
      trackStock: _trackStock,
      description: previous?.description ?? '',
      imagePath: _imagePath,
      imageBytes: _imageBytes,
      imageFilename: _imageFilename,
    );
    Get.back<dynamic>(result: product);
  }
}

/// N’accepte que des chiffres et les groupe par milliers (`5 600`).
class _ThousandsFormatter extends TextInputFormatter {
  @override
  TextEditingValue formatEditUpdate(
    TextEditingValue oldValue,
    TextEditingValue newValue,
  ) {
    final digits = newValue.text.replaceAll(RegExp(r'\D'), '');
    if (digits.isEmpty) return TextEditingValue.empty;
    if (digits.length > 12) return oldValue;
    final text = formatNumber(int.parse(digits));
    // Replace le curseur après le même nombre de chiffres qu’avant.
    final end = newValue.selection.end.clamp(0, newValue.text.length);
    final digitsAfter = newValue.text
        .substring(end)
        .replaceAll(RegExp(r'\D'), '')
        .length;
    var offset = text.length;
    for (var remaining = digitsAfter; remaining > 0 && offset > 0; offset--) {
      if (text[offset - 1] != ' ') remaining--;
    }
    return TextEditingValue(
      text: text,
      selection: TextSelection.collapsed(offset: offset),
    );
  }
}
