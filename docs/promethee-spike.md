# Spike Promethee Island (lot 0)

Étude du 2026-12-30, sur Promethee 1.4.8 (macOS, Apple silicon). Lecture seule : aucune écriture dans la
base, aucune pause ni tâche cochée. Le code de Promethee cité ici a été lu dans le bundle installé
(`app.asar`, minifié) ; ce sont des détails internes, sans garantie de stabilité.

## Conclusion

La V1 est faisable. Le temps live et la liste des tâches sont simples et fiables. Cocher une tâche passe
par le serveur MCP officiel. **La pause est le point fragile** : aucune API publique ne la propose. Le lot 5
commence donc par un essai réel, avant de construire le bouton.

## Build de référence

| Commande | Résultat |
|---|---|
| `./build.sh --dev` | OK en 2 min 35, 1 avertissement déjà présent en amont (`FinderNewFileService.swift:193`) |
| `./build/VorssaintDeveloper --selftest` | `SELFTEST OK` |
| `./build.sh --test` | OK |

Pas de projet Xcode : tout passe par `build.sh`. Le premier build crée dans le trousseau une identité de
signature locale, « Vorssaint Utils Signing ».

## Méthodes par besoin

| Besoin | Méthode retenue | Fiabilité | Risque si Promethee se met à jour | Alternative |
|---|---|---|---|---|
| (a) Session live | Lire `sessions` dans `promethee.db` (SQLite, lecture seule) | Haute | Moyen : schéma interne, déjà enrichi par migrations | Outil MCP `me` (officiel, mais réseau et appels répétés) |
| (b) Tâches | Lire `tasks` et `task_projects` dans la même base | Haute | Moyen : idem | Outil MCP `list_tasks` (officiel, sans les tâches bonus) |
| (c) Pause / reprise | Menu natif de l'icône Promethee, via Accessibilité | Moyenne, **non testée** | Moyen à élevé : libellés et structure du menu | File serveur `session_commands`, ou clic sur la pilule |
| (d) Cocher | Outil MCP officiel `complete_task`, avec OAuth | Moyenne à haute, **non testée** | Faible : interface publique | Aucune bonne. Ne jamais écrire dans la base |

### (a) État et temps

Session live : `ended_at IS NULL AND deleted = 0 AND parked_at IS NULL`, la plus récente.
`parked_at` renseigné signifie « session mise de côté », donc pas de temps live.

- En pause si `pause_started_at` n'est pas nul.
- `fin = pause_started_at ?? maintenant`
- `écoulé = fin - started_at - total_pause_ms - resumed_gap_ms` (millisecondes)

L'île calcule le temps localement chaque seconde ; la base ne sert qu'à détecter les changements d'état.
Sur une session en cours, base et MCP donnaient le même `started_at`, et 3668,3 s contre 3667 s pour deux
lectures lancées ensemble (l'écart inclut le délai réseau). Au lot 2, même accord à ±1 s sur une session
reprise après 28 min de pause, et la formule redonne à ±1 s la durée enregistrée des 109 sessions terminées
ayant eu une pause. **Reste à vérifier en direct : une session en pause, et `resumed_gap_ms`** (toujours nul ici).

À respecter :

- Ouvrir avec `SQLITE_OPEN_READONLY`. Pas de `immutable=1`, qui ignorerait le journal WAL où se trouvent
  les écritures récentes.
- Surveiller `promethee.db-wal` et prévoir une relecture lente de secours.
- N'afficher une session que si `app.promethee` tourne : une session peut rester ouverte en base.
- Base absente, verrouillée ou colonne manquante : île vide, jamais de crash.

### (b) Tâches

`tasks` : `deleted = 0`, `completed = 0`, tri par `position`. Champs utiles : `text`, `project_id`,
`scheduled_date`, `due_date`, `priority`, `recurrence`, `parent_id`. Les tâches récurrentes ont leur état
du jour dans `task_completions` ; leur affichage reste à concevoir.

**Piège** : les tâches `source = 'bonus'`, proposées pendant les sessions, sont absentes de la liste du
MCP, même quand elles sont synchronisées. On ne peut donc pas compter sur (d) pour elles. Proposition : les masquer
en V1. Une tâche encore en `sync_state = 'pending_upsert'` peut aussi être inconnue du serveur.

### (c) Pause et reprise

Voies écartées : le MCP n'a pas d'outil de pause ; les liens `promethee://` repérés ne concernent que
la connexion et le paiement ; les raccourcis globaux ne proposent pas la pause.

**Voie retenue, le menu de la barre des menus.** Le clic droit sur l'icône ouvre un menu natif avec
« Pause session » ou « Resume session », relié aux vraies fonctions de l'app. Séquence prévue :

1. Lire la base et vérifier que l'état est bien celui attendu.
2. Trouver l'icône via `AXExtrasMenuBar` du processus `app.promethee`.
3. Ouvrir le menu (`AXShowMenu`), trouver l'élément par son libellé, puis `AXPress`.
4. Relire la base et ne confirmer dans l'île que si `pause_started_at` a changé. Sinon, afficher l'échec.

Limites : autorisation Accessibilité obligatoire ; menu visible un court instant ; libellés traduits (en
français, la pause est « Mettre la session en pause » et la reprise « Reprendre la session »). Ne jamais
choisir par position : « Terminer la session » est juste en dessous. Il reste à vérifier que l'icône expose
bien `AXShowMenu` ; l'essai passif a échoué, faute d'autorisation Accessibilité.

**Alternative 1, `session_commands`.** L'app lit une file de commandes sur son serveur (`pause`, `resume`,
`end`), à réception d'un signal et toutes les 15 s pendant une session. Ce serait plus propre et sans
Accessibilité. Mais l'émission n'est pas documentée, et il faudrait sans doute le jeton de session de
l'app. À n'utiliser qu'avec l'accord de Promethee : **leur demander un outil MCP de pause est la meilleure
solution à long terme**.

**Alternative 2, `promethee-pomodoro`.** Ce paquet capture la pilule à l'écran, reconnaît le bouton et
simule un clic. Il exige Accessibilité et Enregistrement de l'écran, et suppose une pilule visible, celle
que l'on veut justement remplacer. À éviter.

### (d) Cocher une tâche

`https://mcp.promethee.io/mcp`, outil `complete_task` (`task_id`, `completed`). Il gère l'XP et les séries,
et permet d'annuler avec `completed: false`. L'identifiant est le même que dans la base locale pour les
tâches visibles des deux côtés, à confirmer au lot 4.

Le serveur d'autorisation annonce l'enregistrement dynamique de clients, PKCE (S256) et le renouvellement
de jeton. Le module peut donc avoir sa propre connexion, avec jeton dans le trousseau, sans toucher à celui
de Promethee (ce que fait `promethee-companion`, à éviter). Reste à mesurer le délai avant que l'app
locale affiche la tâche cochée. Hors ligne, l'action échoue et la case revient à son état initial.

## Modèle : le module « AI Agents »

- **Enregistrement** : `AppFeature.notchAgents` (`Core/FeatureCatalog.swift`), réglages dans `Core/Defaults.swift`, cas `.agents` des énumérations de `Services/Notch/NotchSupport.swift`.
- **Données** : `Services/AgentUsage/AgentUsageService.swift`, singleton qui publie `snapshot` ; démarré, suspendu et arrêté par `Services/Notch/NotchService.swift`.
- **Île fermée** : `UI/Notch/NotchAgentStrip.swift`, choisie dans `UI/Notch/NotchView.swift:253` ; largeur calculée dans `NotchService`.
- **Île ouverte** : `UI/Notch/NotchAgentsView.swift` ; réglages dans `UI/Settings/NotchAgentsSettings.swift`.
- **Rafraîchissement** : événements fichiers, relecture toutes les 2 s si actif, balayage toutes les 30 s ; `NotchService` ne redessine que si la taille ou la présence change.

Les chemins sont relatifs à `Sources/Vorssaint/`. `Services/AgentUsage/AgentOpenCodeReader.swift` montre
déjà une lecture SQLite en lecture seule. `NotchTimerService.swift` est un modèle plus petit pour un
minuteur.

## Plan V1

| Lot | Contenu | Terminé quand |
|---|---|---|
| 1. CI | Faire tourner la CI existante sur le fork | CI verte sur la PR |
| 2. Lecture | Service Promethee : base, calcul du temps (y compris pause faite dans Promethee), détection app fermée ; tests sur bases fictives | ±1 s avec et sans pause ; base absente ou invalide sans crash |
| 3. Île fermée | Enregistrement du module, logo Promethee, temps live, état en pause, réglage d'activation | Promethee fermé = île vide |
| 4. Île ouverte, tâches | Liste depuis la base, connexion OAuth, cocher et annuler via `complete_task` | Une tâche cochée l'est aussi dans Promethee ; échec réseau visible |
| 5. Île ouverte, pause | D'abord un essai réel du menu via Accessibilité, sur une session de test et avec l'accord de Marco ; puis bouton pause / reprise avec confirmation par la base | Essai : 10 réussites sur 10 vues dans la base ; une pause dans l'île met vraiment Promethee en pause |
| 6. Finition | Essai d'une journée, langues, documentation | Tous les critères V1 validés |

Si l'essai du lot 5 échoue, on livre la V1 sans bouton pause, ou on attend une réponse de Promethee.
Pomodoro : V2 (`sessions.pomodoro` existe déjà en base).

**CI** : `.github/workflows/ci.yml` tourne telle quelle sur les PR et les push sur `main` du fork (build, selftest et
tests, macOS 15 et 26). Aucun secret requis ; `release.yml` est déjà limité au dépôt upstream.

**Avant toute distribution** : `TRADEMARKS.md` impose un autre nom, une autre icône et un autre
identifiant. Sans effet pour un usage personnel.

## Frictions

1. La pause n'a aucune API publique, et l'essai passif de l'Accessibilité a échoué faute d'autorisation.
2. `gh repo fork <repo> --remote` est refusé quand le dépôt est passé en argument : fork puis remote faits séparément.
3. Le code de Promethee est minifié : retrouver le menu et la file de commandes a pris l'essentiel du temps.
