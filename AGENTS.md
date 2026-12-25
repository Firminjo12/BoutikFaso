# Consignes du projet

- Priorité absolue au respect des maquettes frontend : elles sont la référence visuelle et fonctionnelle pour chaque écran. Ne pas improviser une navigation, une disposition ou un état absent des maquettes.
- À chaque étape du planning, repérer et consulter d’abord les écrans correspondants dans `resources/maquettes.png` et le périmètre correspondant dans `resources/planning.png`, avant toute modification du frontend.
- Implémenter les écrans et états prévus par la maquette de l’étape en cours, y compris les variantes mobile et ordinateur lorsqu’elles sont représentées ; ne pas remplacer un écran maqueté par une page générique.
- Après l’implémentation d’une étape, comparer les pages modifiées aux maquettes correspondantes et signaler clairement tout écart restant ; ne pas déclarer une correspondance visuelle exacte sans comparaison réelle.
- Si une capture de l’application diffère de la maquette, corriger l’écart dans le code réellement lancé et refaire une comparaison visuelle avant de conclure.
- Quand une demande concerne une partie précise, croiser sa maquette et son entrée du planning avant de modifier le code.
- Pour l’instant, développer l’application sans backend.
- Pour les opérations Git, envoyer les changements Flutter/frontend uniquement sur la branche `frontend` et les changements FastAPI/backend uniquement sur la branche `backend`.
- Séparer les changements frontend et backend dans leurs branches respectives ; ne jamais mélanger les deux dans un même push.
- Ne faire aucun push tant que l’utilisateur ne le demande pas explicitement.
Tout les commite et push doivent etre a mon nom de github