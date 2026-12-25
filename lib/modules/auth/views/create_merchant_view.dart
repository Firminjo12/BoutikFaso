import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../controllers/auth_controller.dart';

class CreateMerchantView extends StatefulWidget {
  const CreateMerchantView({super.key});

  @override
  State<CreateMerchantView> createState() => _CreateMerchantViewState();
}

class _CreateMerchantViewState extends State<CreateMerchantView> {
  final _formKey = GlobalKey<FormState>();
  final _name = TextEditingController();
  late final AuthController controller;

  @override
  void initState() {
    super.initState();
    controller = Get.find<AuthController>();
  }

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Créer une boutique')),
    body: Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 470),
          child: Card(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Obx(
                () => Form(
                  key: _formKey,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      const Icon(Icons.storefront_rounded, size: 42),
                      const SizedBox(height: 16),
                      Text(
                        'Votre compte est prêt',
                        textAlign: TextAlign.center,
                        style: Theme.of(context).textTheme.headlineSmall,
                      ),
                      const SizedBox(height: 8),
                      const Text(
                        'Créez maintenant votre première boutique pour commencer.',
                        textAlign: TextAlign.center,
                      ),
                      const SizedBox(height: 20),
                      TextFormField(
                        controller: _name,
                        textCapitalization: TextCapitalization.words,
                        decoration: const InputDecoration(
                          labelText: 'Nom de la boutique',
                        ),
                        validator: (value) => (value?.trim().length ?? 0) < 2
                            ? 'Saisissez le nom de la boutique.'
                            : null,
                      ),
                      const SizedBox(height: 20),
                      FilledButton(
                        onPressed: controller.busy.value
                            ? null
                            : () {
                                if (_formKey.currentState!.validate()) {
                                  controller.createMerchant(_name.text);
                                }
                              },
                        child: controller.busy.value
                            ? const SizedBox(
                                width: 20,
                                height: 20,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                ),
                              )
                            : const Text('Créer ma boutique'),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    ),
  );
}
