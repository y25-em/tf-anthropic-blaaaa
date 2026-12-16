# tf-anthropic-blaaaa

Laboratoire Terraform qui pilote la plateforme Anthropic (Claude) avec le provider officiel
[`anthropics/anthropic`](https://registry.terraform.io/providers/anthropics/anthropic/latest/docs).

Il crée quatre **workspaces** Anthropic, puis, dans le workspace `dev`, un **Managed Agent** et un
**Cloud Environment**. Le projet est volontairement petit et explicite : il sert à apprendre et à
expérimenter, pas à gérer une production.

> **Provider en bêta.** Les ressources et leurs arguments peuvent changer d'une version à l'autre.
> Ce dépôt est figé sur la série `0.2.0` (voir [Limitations et précautions](#limitations-et-précautions)).

## Sommaire

1. [Vocabulaire](#vocabulaire)
2. [Architecture](#architecture)
3. [Ressources créées](#ressources-créées)
4. [Providers et alias](#providers-et-alias)
5. [Prérequis et installation](#prérequis-et-installation)
6. [Authentification Anthropic](#authentification-anthropic)
7. [Variables et secrets](#variables-et-secrets)
8. [States locaux](#states-locaux)
9. [Procédure : bootstrap puis dev](#procédure--bootstrap-puis-dev)
10. [Reconstruire le laboratoire de zéro](#reconstruire-le-laboratoire-de-zéro)
11. [Protection contre la suppression](#protection-contre-la-suppression)
12. [Détruire le laboratoire](#détruire-le-laboratoire)
13. [Migrer depuis l'ancienne structure à plat](#migrer-depuis-lancienne-structure-à-plat)
14. [Limitations et précautions](#limitations-et-précautions)
15. [Dépannage](#dépannage)
16. [Vérifications de qualité](#vérifications-de-qualité)
17. [Références](#références)

## Vocabulaire

| Terme | Signification |
|---|---|
| **Provider** | Plugin qui permet à Terraform de parler à un service (ici l'API Anthropic). |
| **Alias de provider** | Nom donné à une configuration particulière d'un provider. Ici `admin` et `dev` sont deux « identités » différentes du même provider. |
| **State** | Fichier où Terraform note les ressources qu'il a créées. Sans lui, Terraform ne sait plus ce qu'il gère. |
| **Workspace Anthropic** | Espace cloisonné d'une organisation Anthropic (clés API, agents, limites). À ne pas confondre avec les *workspaces Terraform*, qui ne sont pas utilisés ici. |
| **Managed Agent** | Agent Claude hébergé par Anthropic : un modèle, un prompt système et des outils. |
| **Cloud Environment** | Conteneur isolé dans lequel les outils de l'agent s'exécutent. |
| **Profil `ant`** | Configuration de connexion enregistrée par la CLI `ant` (`ant auth login`). |
| **Deletion protection** | Garde-fou du provider : il refuse de détruire ou remplacer une ressource tant qu'il est actif. |

## Architecture

Le projet contient **deux configurations Terraform indépendantes**, chacune avec son propre state :

```
bootstrap/  ──apply──▶  4 workspaces  ──(state local lu par dev/)──▶  dev/  ──apply──▶  agent + environment
(profil admin)                                                       (clé API du workspace dev)
```

**Pourquoi deux configurations ?** Le provider s'authentifie *avant* de planifier, et c'est l'identifiant
utilisé qui détermine le workspace dans lequel il agit. Un seul `apply` ne peut donc pas à la fois créer
le workspace `dev` et y créer un agent. La documentation officielle recommande exactement ce découpage
en deux configurations (« Use a workspace that Terraform creates »).

### Arborescence

```
.
├── README.md
├── .gitignore
├── terraform.tfvars.example     # modèle du fichier de variables partagé (sans secret)
├── terraform.tfvars             # TON fichier réel : ignoré par Git, jamais commité
├── bootstrap/                   # configuration n°1 : l'organisation
│   ├── .terraform.lock.hcl      # version exacte du provider (à commiter)
│   ├── main.tf                  # version de Terraform et du provider
│   ├── providers.tf             # provider anthropic, alias « admin »
│   ├── variables.tf             # organization_id, deletion_protection
│   ├── workspaces.tf            # les quatre workspaces
│   └── outputs.tf               # IDs des workspaces
└── dev/                         # configuration n°2 : le contenu du workspace dev
    ├── .terraform.lock.hcl
    ├── main.tf                  # version de Terraform et du provider
    ├── providers.tf             # provider anthropic, alias « dev »
    ├── bootstrap_state.tf       # lit l'ID du workspace dev dans le state de bootstrap/
    ├── variables.tf             # organization_id, dev_api_key, deletion_protection
    ├── locals.tf                # metadata commun
    ├── agents.tf                # le Managed Agent
    ├── environments.tf          # le Cloud Environment
    └── outputs.tf               # IDs de l'agent et de l'environment
```

### Comment dev/ retrouve le workspace créé par bootstrap/

`dev/bootstrap_state.tf` utilise la source de données `terraform_remote_state` (backend `local`) pour
lire les **outputs** du fichier `bootstrap/terraform.tfstate`. Le provider `dev` reçoit ainsi
automatiquement le `workspace_id` du workspace créé par `bootstrap/`. Conséquences :

- aucun ID à recopier à la main, même après une reconstruction du laboratoire ;
- l'ancienne variable `dev_workspace_id` n'existe plus : si ton `terraform.tfvars` la contient encore,
  sa valeur est **ignorée** (Terraform affiche un avertissement, c'est normal) ;
- l'ordre est imposé : `bootstrap/` d'abord, `dev/` ensuite (et l'inverse pour la destruction).

## Ressources créées

### bootstrap/ (provider `anthropic.admin`)

| Ressource Terraform | Nom Anthropic | Rôle |
|---|---|---|
| `anthropic_workspace.dev` | `dev` | Workspace de développement (couleur `#00ff48`) |
| `anthropic_workspace.stg` | `stg` | Workspace de pré-production (`#ff9900`) |
| `anthropic_workspace.qual` | `qual` | Workspace de qualification (`#ae00ff`) |
| `anthropic_workspace.prd` | `prd` | Workspace de production (`#ff0000`), protégé en plus par `prevent_destroy` |

Chaque workspace porte les tags `project`, `env`, `team` et `managed_by`.

### dev/ (provider `anthropic.dev`)

| Ressource Terraform | Nom Anthropic | Rôle |
|---|---|---|
| `anthropic_beta_environment.dev` | `ant-tf-lab-dev-env` | Conteneur cloud, réseau **limité** : gestionnaires de paquets autorisés + 4 hôtes (`registry.terraform.io`, `developer.hashicorp.com`, `github.com`, `platform.claude.com`) |
| `anthropic_beta_agent.dev` | `ant-tf-lab-dev-assistant` | Modèle `claude-sonnet-5-5`, effort `medium`, prompt système « assistant technique Terraform et cloud », outils intégrés avec `web_search` et `web_fetch` **désactivés** |

L'agent et l'environment portent un `metadata` aux mêmes clés/valeurs que les tags du workspace `dev`
(ces deux ressources n'ont pas d'argument `tags`, mais `metadata`).

## Providers et alias

Le provider est déclaré dans `main.tf` de chaque répertoire :

```hcl
required_providers {
  anthropic = {
    source  = "anthropics/anthropic"
    version = "~> 0.2.0"   # 0.2.x uniquement
  }
}
```

| Répertoire | Alias | Authentification | Utilisé par |
|---|---|---|---|
| `bootstrap/` | `anthropic.admin` | profil `ant` nommé `admin` (identifiant organisation) | les 4 workspaces |
| `dev/` | `anthropic.dev` | clé API du workspace dev + `workspace_id` lu depuis bootstrap | l'agent, l'environment |

Il n'y a **pas de provider par défaut** : chaque ressource indique explicitement son provider
(`provider = anthropic.admin` ou `provider = anthropic.dev`). C'est voulu, pour qu'aucune ressource ne
puisse agir avec la mauvaise identité par accident.

Le fichier `.terraform.lock.hcl` fige la version exacte du provider et ses empreintes (hashes). Il est
commité dans les deux répertoires ; ne le supprime pas.

## Prérequis et installation

- **Terraform ≥ 1.11** — [installation](https://developer.hashicorp.com/terraform/install). Vérifier : `terraform version`.
- **CLI `ant`** (pour l'authentification admin) — [guide d'installation](https://platform.claude.com/docs/en/cli-sdks-libraries/cli/quickstart#installation).
  Exemple sur macOS : `brew install anthropics/tap/ant`. Vérifier : `ant --version`.
- Un compte **administrateur** de l'organisation Anthropic, avec accès à Claude Managed Agents.
- Git.

## Authentification Anthropic

Deux identités sont utilisées, une par configuration.

### 1. Identité admin (bootstrap/)

Elle crée les workspaces, ce qui demande des droits d'administration de l'organisation :

```bash
ant auth login --profile admin --scope org:admin
ant auth status          # affiche notamment l'identifiant de l'organisation
```

Le provider `admin` est configuré avec `profile = "admin"` : il n'utilise que ce profil et **ignore**
`ANTHROPIC_API_KEY` et `ANTHROPIC_AUTH_TOKEN`, même s'ils sont définis dans ton shell.

### 2. Clé API du workspace dev (dev/)

Terraform ne crée pas cette clé : après l'`apply` de `bootstrap/`, crée-la à la main dans la
[Claude Console](https://platform.claude.com/), **dans le workspace `dev`**, puis place-la dans
`terraform.tfvars` (variable `dev_api_key`, voir ci-dessous). Une clé limitée à un workspace est le
moindre privilège recommandé : si elle fuite, seul ce workspace est touché.

Le provider `dev` vérifie que la clé appartient bien au workspace attendu et à la bonne organisation ; il
s'arrête avec une erreur sinon.

## Variables et secrets

Un **seul** fichier de variables, à la racine du dépôt, partagé par les deux configurations :
`terraform.tfvars` (ignoré par Git). Pars du modèle :

```bash
cp terraform.tfvars.example terraform.tfvars    # puis remplis les valeurs
```

| Variable | bootstrap/ | dev/ | Description |
|---|:-:|:-:|---|
| `organization_id` | ✔ | ✔ | UUID de l'organisation (Console > Organization settings, ou `ant auth status`) |
| `dev_api_key` | — | ✔ | Clé API du workspace dev, **sensible** |
| `deletion_protection` | ✔ | ✔ | `true` par défaut ; passé à `false` seulement pour détruire (voir plus bas) |

Chaque commande reçoit le fichier avec `-var-file=../terraform.tfvars`. Terraform charge ce fichier
*tel quel* dans chaque répertoire : une variable qu'une configuration ne déclare pas (par exemple
`dev_api_key` pour `bootstrap/`) est ignorée avec un **avertissement** sans gravité (`Value for undeclared
variable`). Ajoute `-compact-warnings` pour le raccourcir.

Règles sur les secrets :

- Aucun secret dans un fichier versionné. `*.tfvars`, `*.tfstate` et les plans sont dans `.gitignore`.
- Ne mets jamais de clé dans un bloc `provider` ou dans un `.tf` : tout ce qui y figure se retrouve dans
  les fichiers de plan.
- Un fichier de plan sauvegardé (`terraform plan -out=...`) contient les valeurs des variables, secrets
  compris, en clair. Il est ignoré par Git ; supprime-le après usage.
- Le state ne contient pas la configuration des providers, mais il contient en clair la configuration
  des ressources (prompt système, etc.). Traite-le comme confidentiel.

## States locaux

Il n'y a **pas de backend distant**. Chaque configuration a son state dans son propre répertoire :

```
bootstrap/terraform.tfstate     # workspaces
dev/terraform.tfstate           # agent + environment
```

- Ces fichiers sont ignorés par Git (`*.tfstate`, `*.tfstate.*`). **Sauvegarde-les** (hors du dépôt) :
  s'ils sont perdus, Terraform ne sait plus qu'il a créé ces ressources et tenterait de les recréer.
- `dev/` lit en lecture seule `bootstrap/terraform.tfstate` ; ne déplace pas ce fichier.
- Un seul opérateur à la fois : un state local n'a pas de verrou partagé.

## Procédure : bootstrap puis dev

Toutes les commandes se lancent **depuis la racine du dépôt**. `-chdir=<dossier>` indique à Terraform
dans quelle configuration travailler (équivalent à `cd <dossier>`, et le chemin `../terraform.tfvars` est
alors relatif à ce dossier).

### Étape 1 — bootstrap/ : créer les workspaces

```bash
terraform -chdir=bootstrap init                                      # télécharge le provider (version du lock file)
terraform -chdir=bootstrap validate                                  # vérifie la syntaxe
terraform -chdir=bootstrap plan  -var-file=../terraform.tfvars       # montre ce qui sera créé : 4 workspaces
terraform -chdir=bootstrap apply -var-file=../terraform.tfvars       # crée (demande « yes »)
terraform -chdir=bootstrap output                                    # affiche workspace_ids et dev_workspace_id
```

### Étape 2 — à la main : créer la clé API du workspace dev

Dans la Claude Console, ouvre le workspace `dev`, crée une clé API et copie-la dans
`terraform.tfvars` (`dev_api_key = "..."`). Ne la colle nulle part ailleurs.

### Étape 3 — dev/ : créer l'environment et l'agent

```bash
terraform -chdir=dev init
terraform -chdir=dev validate
terraform -chdir=dev plan  -var-file=../terraform.tfvars             # 2 ressources : environment + agent
terraform -chdir=dev apply -var-file=../terraform.tfvars
terraform -chdir=dev output
```

`plan` n'écrit rien : il liste les changements prévus. `apply` les exécute. Relis toujours le plan.

### Étape 4 — contrôle

Relance un `plan` dans chaque répertoire : il doit afficher `No changes`. Sinon, ne passe pas à autre
chose avant d'avoir compris pourquoi.

## Reconstruire le laboratoire de zéro

À partir d'un clone neuf, sans aucune ressource existante :

1. Installer Terraform ≥ 1.11 et la CLI `ant` ([prérequis](#prérequis-et-installation)).
2. `git clone` du dépôt, puis `cp terraform.tfvars.example terraform.tfvars`.
3. `ant auth login --profile admin --scope org:admin`, puis noter l'identifiant d'organisation
   (`ant auth status`) et le mettre dans `organization_id`.
4. Exécuter l'[étape 1](#étape-1--bootstrap--créer-les-workspaces) (bootstrap).
5. Créer la clé API du workspace `dev` dans la Console et la mettre dans `dev_api_key`
   ([étape 2](#étape-2--à-la-main--créer-la-clé-api-du-workspace-dev)).
6. Exécuter l'[étape 3](#étape-3--dev--créer-lenvironment-et-lagent) (dev).
7. Contrôler avec `plan` ([étape 4](#étape-4--contrôle)).

Pour **détruire puis reconstruire** un laboratoire existant : [Détruire le laboratoire](#détruire-le-laboratoire),
puis les étapes 1 à 4 ci-dessus (la clé API est à recréer, puisque l'ancien workspace est archivé).

## Protection contre la suppression

Deux garde-fous indépendants :

1. **`deletion_protection`** (propre au provider). Disponible sur `anthropic_workspace`,
   `anthropic_beta_agent` et `anthropic_beta_environment`. Tant qu'il vaut `true`, le provider refuse de
   détruire ou de **remplacer** la ressource. Il est lu depuis le *state* : un même `apply` ne peut pas
   le désactiver *et* détruire la ressource. Il vaut `true` par défaut ; ce projet l'écrit
   explicitement via la variable `deletion_protection` (défaut `true`) dans chaque ressource.
2. **`lifecycle { prevent_destroy = true }`** (propre à Terraform), uniquement sur le workspace
   `prd`. Terraform refuse tout plan qui détruirait ou remplacerait cette ressource, ce qui bloque aussi
   un `terraform destroy` complet de `bootstrap/`. Cet argument doit être une valeur littérale (pas une
   variable) : on le modifie donc dans le fichier.

Un `destroy` accidentel est donc bloqué. La procédure volontaire est décrite ci-dessous.

## Détruire le laboratoire

Principe : on retire les protections, puis on détruit, **dans l'ordre inverse de la création**
(`dev/` avant `bootstrap/`), car `dev/` a besoin du state et du workspace de `bootstrap/`.

> Détruire un workspace ou un agent **l'archive** (il n'est plus utilisable) ; détruire un environment
> le supprime. Garde la clé API du workspace dev jusqu'à la fin de l'étape A.

### A. dev/ (agent + environment)

```bash
# 1. Désactive la protection (mise à jour sur place, rien n'est détruit). Relis le plan :
#    seuls deletion_protection: true -> false doivent changer.
terraform -chdir=dev apply   -var-file=../terraform.tfvars -var="deletion_protection=false"
# 2. Détruit
terraform -chdir=dev destroy -var-file=../terraform.tfvars -var="deletion_protection=false"
```

### B. bootstrap/ (workspaces)

1. Dans `bootstrap/workspaces.tf`, ressource `prd`, remplace `prevent_destroy = true` par
   `prevent_destroy = false` (ou supprime le bloc `lifecycle`).
2. Lance :

```bash
terraform -chdir=bootstrap apply   -var-file=../terraform.tfvars -var="deletion_protection=false"
terraform -chdir=bootstrap destroy -var-file=../terraform.tfvars -var="deletion_protection=false"
```

3. Remets la protection dans le fichier : `git restore bootstrap/workspaces.tf` (ne le commite jamais à `false`).

### C. Nettoyage

- Révoque la clé API du workspace dev dans la Console et retire `dev_api_key` de `terraform.tfvars`.
- Une fois les deux `destroy` terminés, les fichiers `terraform.tfstate*` sont vides de ressources ;
  tu peux les supprimer pour repartir de zéro.

## Migrer depuis l'ancienne structure à plat

Avant la séparation, tout était à la racine, avec **un seul state à la racine**
(`./terraform.tfstate`). Le nouveau code n'y touche pas et n'a aucune migration de state : l'ancien
laboratoire doit être **détruit avec l'ancien code, puis reconstruit** avec le nouveau.

Fais-le **avant** de fusionner la Pull Request (ou depuis un clone/worktree du dernier commit à plat,
`81ccdf8`), car après la fusion il n'y a plus de fichier `.tf` à la racine :

1. Dans l'ancien code, ajoute temporairement `deletion_protection = false` aux 6 ressources
   (4 `anthropic_workspace`, `anthropic_beta_agent`, `anthropic_beta_environment`).
2. `terraform apply` (relis le plan : seule la protection change), puis `terraform destroy`.
3. Supprime ensuite les restes à la racine : `terraform.tfstate*` et `.terraform/`.
4. Fusionne la PR, puis suis [Reconstruire le laboratoire de zéro](#reconstruire-le-laboratoire-de-zéro).

Dans l'ancien `terraform.tfvars`, la ligne `dev_workspace_id` devient inutile (ignorée).

## Limitations et précautions

- **Bêta.** Les arguments peuvent changer. La version 0.2.0 a notamment transformé en **objets** des
  réglages qui étaient des chaînes : `effort = { medium = {} }` (et non `"medium"`),
  `permission_policy = { always_allow = {} }` (et non `"always_allow"`). Un exemple de documentation
  écrit pour la 0.1.0 ne fonctionne donc pas tel quel. Garde `~> 0.2.0` et lis le
  [changelog](https://github.com/anthropics/terraform-provider-anthropic/blob/main/CHANGELOG.md) avant
  toute montée de version ; commite toujours `.terraform.lock.hcl`.
- **Chaque modification d'un agent publie une nouvelle version** côté serveur (attribut `version`).
- **`destroy` archive** les workspaces et l'agent au lieu de les effacer. Je n'ai pas pu vérifier si le
  nom d'un workspace archivé peut être réutilisé immédiatement lors d'une reconstruction : si la création
  échoue sur le nom, consulte la Console.
- **Le réseau limité s'applique aussi aux outils web de l'agent** : sous réseau limité, `web_search` et
  `web_fetch` n'atteignent que les hôtes de `allowed_hosts` (l'accès aux gestionnaires de paquets n'y
  compte pas). Ces deux outils sont désactivés dans la configuration actuelle de l'agent.
- **Permissions des outils** : la politique par défaut du toolset (`always_allow`) est écrite
  explicitement dans `dev/agents.tf`. Elle ne remplace pas les réglages faits au niveau d'une *session*.
- **State local** : pas de verrou, pas de chiffrement, pas de partage entre personnes.
- **Credentials sur la machine** : les provisioners et autres providers d'une configuration peuvent lire
  les identifiants de ton environnement. N'exécute que du code de confiance.
- Les **IDs** (`wrkspc_...`, agent, environment) changent à chaque reconstruction.

## Dépannage

| Symptôme | Cause probable | Solution |
|---|---|---|
| `Unable to find remote state` dans `dev/` | `bootstrap/` n'a pas été appliqué (ou son state a été déplacé) | Applique `bootstrap/` d'abord ; vérifie que `bootstrap/terraform.tfstate` existe |
| `Unsupported attribute ... dev_workspace_id` dans `dev/` | Le state de bootstrap existe mais n'a pas cet output (ancienne version) | Relance `terraform -chdir=bootstrap apply` |
| Le provider `dev` refuse la clé | Clé d'un autre workspace/organisation, ou clé révoquée | Recrée une clé **dans le workspace dev** |
| `Value for undeclared variable` | Le `terraform.tfvars` partagé contient des variables que cette configuration ne déclare pas | Normal, ignorable (`-compact-warnings`) |
| `destroy` s'arrête sur la protection | `deletion_protection` vaut encore `true` dans le state | Procédure [Détruire le laboratoire](#détruire-le-laboratoire) |
| `prevent_destroy` bloque le plan | Le workspace `prd` est protégé par Terraform | Étape B.1 de la destruction |
| `terraform plan` échoue avec une valeur de type chaîne pour `effort` ou `permission_policy` | Syntaxe 0.1.0 | Utilise la syntaxe objet de la 0.2.0 |

## Vérifications de qualité

Commandes sans effet sur l'infrastructure :

```bash
terraform fmt -check -recursive        # formatage
terraform -chdir=bootstrap init && terraform -chdir=bootstrap validate
terraform -chdir=dev       init && terraform -chdir=dev       validate
```

## Références

- [Terraform provider — démarrage](https://platform.claude.com/docs/en/cli-sdks-libraries/sdks/terraform)
- [Authentification du provider](https://platform.claude.com/docs/en/cli-sdks-libraries/sdks/terraform/authentication)
- [Comportement du provider (deletion protection, agents, workspaces)](https://platform.claude.com/docs/en/cli-sdks-libraries/sdks/terraform/behavior)
- [Documentation du provider sur le Registry](https://registry.terraform.io/providers/anthropics/anthropic/latest/docs)
- [Dépôt officiel du provider](https://github.com/anthropics/terraform-provider-anthropic)
- [Modèles Claude](https://platform.claude.com/docs/en/models/overview)
