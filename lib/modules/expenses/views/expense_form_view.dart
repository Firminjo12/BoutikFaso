import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';

import '../../../core/navigation/app_navigation.dart';
import '../../../core/routes/app_routes.dart';
import '../../../core/widgets/mockup_widgets.dart';
import '../controllers/expenses_controller.dart';

/// Saisit une dépense : écran sur mobile, fenêtre sur ordinateur.
Future<void> addExpense() async {
  final saved = Get.width >= 900
      ? await Get.dialog<bool>(
          const MockupDialog(
            width: 560,
            children: [_ExpenseForm(dialog: true)],
          ),
        )
      : await Get.toNamed<dynamic>(AppRoutes.expenseForm);
  if (saved != true) return;
  Get.snackbar(
    'Dépense enregistrée',
    'Elle est prise en compte dans l’estimation du bénéfice.',
  );
}

class ExpenseFormView extends StatelessWidget {
  const ExpenseFormView({super.key});

  @override
  Widget build(BuildContext context) => const AppShell(
    title: 'Ajouter une dépense',
    child: MobileColumn(children: [_ExpenseForm()]),
  );
}

class _ExpenseForm extends StatefulWidget {
  const _ExpenseForm({this.dialog = false});

  final bool dialog;

  @override
  State<_ExpenseForm> createState() => _ExpenseFormState();
}

class _ExpenseFormState extends State<_ExpenseForm> {
  final _formKey = GlobalKey<FormState>();
  final _label = TextEditingController();
  final _amountField = TextEditingController();
  final _note = TextEditingController();
  String? _category;
  DateTime _day = DateTime.now();
  int _amount = 0;
  bool _submitted = false;

  @override
  void dispose() {
    _label.dispose();
    _amountField.dispose();
    _note.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final gap = SizedBox(height: widget.dialog ? 20 : 16);
    return Form(
      key: _formKey,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            'Une dépense bien suivie,\nune caisse plus claire.',
            style: Theme.of(context).textTheme.titleLarge,
          ),
          gap,
          LabeledField(
            label: 'Libellé *',
            child: TextFormField(
              controller: _label,
              textCapitalization: TextCapitalization.sentences,
              inputFormatters: [LengthLimitingTextInputFormatter(180)],
              decoration: const InputDecoration(
                hintText: 'Transport fournisseur',
              ),
              validator: (value) => value == null || value.trim().isEmpty
                  ? 'Saisissez un libellé.'
                  : null,
            ),
          ),
          gap,
          LabeledField(
            label: 'Montant (FCFA) *',
            child: AmountField(
              controller: _amountField,
              hint: '2 000',
              errorText: _submitted && _amount == 0
                  ? 'Saisissez un montant supérieur à zéro.'
                  : null,
              onChanged: (value) => setState(() => _amount = value ?? 0),
            ),
          ),
          gap,
          LabeledField(
            label: 'Catégorie *',
            child: AppDropdown<String>(
              value: _category,
              hint: 'Choisir une catégorie',
              items: [
                for (final category in ExpensesController.categories)
                  DropdownMenuItem(value: category, child: Text(category)),
              ],
              onChanged: (value) => setState(() => _category = value),
              validator: (value) =>
                  value == null ? 'Choisissez une catégorie.' : null,
            ),
          ),
          gap,
          LabeledField(
            label: 'Date',
            child: DateField(
              value: _day,
              firstDate: DateTime(2020),
              lastDate: DateTime.now(),
              onChanged: (value) => setState(() => _day = value),
            ),
          ),
          gap,
          LabeledField(
            label: 'Note',
            child: TextFormField(
              controller: _note,
              minLines: 3,
              maxLines: 3,
              decoration: const InputDecoration(hintText: 'Livraison du matin'),
            ),
          ),
          gap,
          FilledButton(
            onPressed: _save,
            child: const Text('Enregistrer la dépense'),
          ),
          if (widget.dialog) ...[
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

  void _save() {
    setState(() => _submitted = true);
    final category = _category;
    if (!_formKey.currentState!.validate() ||
        _amount == 0 ||
        category == null) {
      return;
    }
    final now = DateTime.now();
    Get.find<ExpensesController>().addExpense(
      description: _label.text,
      category: category,
      amount: _amount,
      // Le calendrier ne donne que le jour : garder l’heure de saisie.
      date: DateTime(_day.year, _day.month, _day.day, now.hour, now.minute),
      note: _note.text,
    );
    if (widget.dialog) {
      Get.back<bool>(result: true);
    } else {
      Get.back<dynamic>(result: true);
    }
  }
}
