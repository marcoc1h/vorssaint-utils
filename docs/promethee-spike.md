# Spike Promethee Island (lot 0)

Étude du 2026-12-30, sur Promethee 1.4.8 (macOS, Apple silicon). Lecture seule : aucune écriture dans la
base, aucune tâche cochée. Le code de Promethee cité ici a été lu dans le bundle installé
(`app.asar`, minifié) ; ce sont des détails internes, sans garantie de stabilité.

## Conclusion

La V1 est faisable. Le temps live et la liste des tâches sont simples et fiables. Cocher une tâche passe
par le serveur MCP officiel. L'île ne commande pas la session : la V1 affiche le temps et coche les tâches,
sans autorisation Accessibilité.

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
| (c) Cocher | Outil MCP officiel `complete_task`, avec OAuth | Moyenne à haute, **non testée** | Faible : interface publique | Aucune bonne. Ne jamais écrire dans la base |

### (a) État et temps

Session live : `ended_at IS NULL AND deleted = 0 AND parked_at IS NULL`, la plus récente.
`parked_at` renseigné signifie « session mise de côté », donc pas de temps live.

- En pause si `pause_started_at` n'est pas nul.
- `fin = pause_started_at ?? maintenant`
- `écoulé = fin - started_at - total_pause_ms - resumed_gap_ms` (millisecondes)

L'île calcule le temps localement chaque seconde ; la base ne sert qu'à détecter les changements d'état.
Sur une session en cours, base et MCP donnaient le même `started_at`, et 3668,3 s contre 3667 s pour deux
lectures lancées ensemble (l'écart inclut le délai réseau). Les champs
de pause ne servent qu'à garder un temps exact ; ils se testent sur des bases fictives.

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
MCP, même quand elles sont synchronisées. On ne peut donc pas compter sur (c) pour elles. Proposition : les masquer
en V1. Une tâche encore en `sync_state = 'pending_upsert'` peut aussi être inconnue du serveur.

### (c) Cocher une tâche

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
| 2. Lecture | Service Promethee : base, calcul du temps, détection app fermée ; tests sur bases fictives | ±1 s ; base absente ou invalide sans crash |
| 3. Île fermée | Enregistrement du module, temps live, réglage d'activation | Promethee fermé = île vide |
| 4. Île ouverte, tâches | Liste depuis la base, connexion OAuth, cocher et annuler | Une tâche cochée l'est aussi dans Promethee ; échec réseau visible |
| 5. Finition | Essai d'une journée, langues, documentation | Tous les critères V1 validés |

Pomodoro : V2 (`sessions.pomodoro` existe déjà en base).

**CI** : `.github/workflows/ci.yml` tourne telle quelle sur les PR et les push sur `main` du fork (build, selftest et
tests, macOS 15 et 26). Aucun secret requis ; `release.yml` est déjà limité au dépôt upstream.

**Avant toute distribution** : `TRADEMARKS.md` impose un autre nom, une autre icône et un autre
identifiant. Sans effet pour un usage personnel.

## Frictions

1. `gh repo fork <repo> --remote` est refusé quand le dépôt est passé en argument : fork puis remote faits séparément.
2. Le code de Promethee est minifié : l'analyser a pris l'essentiel du temps.
