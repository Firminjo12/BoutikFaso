import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';

import '../../../core/navigation/app_navigation.dart';
import '../../../core/routes/app_routes.dart';
import '../../../core/widgets/mockup_widgets.dart';
import '../controllers/clients_controller.dart';
import '../models/client.dart';

/// Ouvre la fiche client : écran sur mobile, fenêtre sur ordinateur.
/// Renvoie le client enregistré, ou `null` si la saisie est abandonnée.
Future<Client?> openClientForm({Client? client}) async {
  final saved = Get.width >= 900
      ? await Get.dialog<Client>(
          MockupDialog(
            width: 560,
            children: [_ClientForm(client: client, dialog: true)],
          ),
        )
      : await Get.toNamed<dynamic>(AppRoutes.clientForm, arguments: client);
  return saved is Client ? saved : null;
}

class ClientFormView extends StatefulWidget {
  const ClientFormView({super.key});

  @override
  State<ClientFormView> createState() => _ClientFormViewState();
}

class _ClientFormViewState extends State<ClientFormView> {
  final _client = Get.arguments is Client ? Get.arguments as Client : null;

  @override
  Widget build(BuildContext context) => AppShell(
    title: _client == null ? 'Ajouter un client' : 'Modifier un client',
    child: MobileColumn(children: [_ClientForm(client: _client)]),
  );
}

class _ClientForm extends StatefulWidget {
  const _ClientForm({this.client, this.dialog = false});

  final Client? client;
  final bool dialog;

  @override
  State<_ClientForm> createState() => _ClientFormState();
}

class _ClientFormState extends State<_ClientForm> {
  final _controller = Get.find<ClientsController>();
  final _formKey = GlobalKey<FormState>();
  late final _name = TextEditingController(text: widget.client?.name);
  late final _phone = TextEditingController(text: widget.client?.phone);
  late final _address = TextEditingController(text: widget.client?.address);
  late final _notes = TextEditingController(text: widget.client?.notes);

  @override
  void dispose() {
    _name.dispose();
    _phone.dispose();
    _address.dispose();
    _notes.dispose();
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
            'Gardez le contact.',
            style: Theme.of(context).textTheme.headlineSmall,
          ),
          gap,
          LabeledField(
            label: 'Nom du client *',
            child: TextFormField(
              controller: _name,
              textCapitalization: TextCapitalization.words,
              inputFormatters: [LengthLimitingTextInputFormatter(160)],
              decoration: const InputDecoration(hintText: 'Fatou Kaboré'),
              validator: (value) => (value?.trim().length ?? 0) < 2
                  ? 'Saisissez le nom du client.'
                  : null,
            ),
          ),
          gap,
          LabeledField(
            label: 'Téléphone *',
            child: TextFormField(
              controller: _phone,
              keyboardType: TextInputType.phone,
              inputFormatters: [
                FilteringTextInputFormatter.allow(RegExp(r'[0-9+ ]')),
                LengthLimitingTextInputFormatter(32),
              ],
              decoration: const InputDecoration(hintText: '+226 70 88 19 02'),
              validator: (value) {
                final phone = value ?? '';
                if (phone.replaceAll(RegExp(r'\D'), '').length < 8) {
                  return 'Saisissez un numéro d’au moins 8 chiffres.';
                }
                return _controller.phoneInUse(
                      phone,
                      exceptId: widget.client?.id,
                    )
                    ? 'Ce numéro est déjà utilisé.'
                    : null;
              },
            ),
          ),
          gap,
          LabeledField(
            label: 'Quartier (facultatif)',
            child: TextFormField(
              controller: _address,
              inputFormatters: [LengthLimitingTextInputFormatter(255)],
              decoration: const InputDecoration(hintText: 'Gounghin'),
            ),
          ),
          gap,
          LabeledField(
            label: 'Note (facultatif)',
            child: TextFormField(
              controller: _notes,
              minLines: 3,
              maxLines: 3,
              decoration: const InputDecoration(hintText: 'Cliente régulière'),
            ),
          ),
          gap,
          FilledButton(
            onPressed: _save,
            child: const Text('Enregistrer le client'),
          ),
          if (widget.dialog) ...[
            gap,
            OutlinedButton(
              onPressed: Get.back<void>,
              child: const Text('Annuler'),
            ),
          ],
          gap,
          Text(
            'Le numéro permettra de partager un reçu ou un rappel WhatsApp '
            'avec l’accord du client.',
            style: Theme.of(context).textTheme.bodySmall,
          ),
        ],
      ),
    );
  }

  void _save() {
    if (!_formKey.currentState!.validate()) return;
    final existing = widget.client;
    final saved = existing == null
        ? _controller.addClient(
            name: _name.text,
            phone: _phone.text,
            address: _address.text,
            notes: _notes.text,
          )
        : _controller.updateClient(
            id: existing.id,
            name: _name.text,
            phone: _phone.text,
            address: _address.text,
            notes: _notes.text,
          );
    if (!saved) {
      Get.snackbar('Client non enregistré', 'Cette fiche n’existe plus.');
      return;
    }
    final client = existing == null
        ? _controller.selectedClient
        : _controller.clientById(existing.id);
    if (widget.dialog) {
      Get.back<Client>(result: client);
    } else {
      Get.back<dynamic>(result: client);
    }
  }
}
