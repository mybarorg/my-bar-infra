# Privilèges DB : SA deploy (DDL) vs SA runtime (DML)

Modèle d'accès Cloud SQL avec auth IAM, en moindre privilège :

| Identité | SA | Rôle DB | Droits |
| --- | --- | --- | --- |
| **Deploy** | `my-bar-deploy-<env>` | owner des tables | joue les migrations (DDL : CREATE/ALTER/DROP) |
| **Runtime** | `my-bar-backend-<env>` | utilisateur app | DML seul (SELECT/INSERT/UPDATE/DELETE) |

> ⚠️ Rappel : les rôles GCP IAM (`roles/cloudsql.client`, `roles/cloudsql.instanceUser`)
> n'ouvrent **que** la connexion + l'authentification. Les droits **sur les tables**
> sont des `GRANT` **PostgreSQL** — invisibles de Terraform.

## Qui fait quoi

- **Terraform** (`modules/cloudsql-pg`, `environments/*`) :
  - enregistre les deux SA comme utilisateurs IAM de la base (`google_sql_user … CLOUD_IAM_SERVICE_ACCOUNT`) ;
  - donne `cloudsql.client` + `cloudsql.instanceUser` au SA deploy comme au runtime ;
  - autorise le déployeur CI à `actAs` sur le SA deploy.
- **Job de migration** (`deploy.yml` → `pnpm migrate:deploy:prod`) : tourne **sous le SA deploy**,
  joue les migrations puis accorde le DML au runtime de façon idempotente
  (`src/database/scripts/grant-runtime.ts` : `GRANT … ON ALL TABLES/SEQUENCES`
  + `ALTER DEFAULT PRIVILEGES` pour les futures tables).
- **Bootstrap one-time** (ci-dessous) : seul un superuser peut donner `CREATE`/`USAGE` sur
  le schéma `public` (dont il est owner) et reprendre l'ownership des tables existantes.

## Bootstrap one-time (par environnement)

À jouer **une seule fois par env**, **avant le premier déploiement** sous le nouveau schéma,
connecté en superuser `mybar_user` sur la base `mybar_db`. Remplacer `<env>` par `dev` ou `prod`.

```sql
-- Le SA deploy peut créer dans public (owner DDL des futures tables).
GRANT CREATE, USAGE ON SCHEMA public TO "my-bar-deploy-<env>@mybar-472412.iam";

-- Le runtime peut traverser le schéma (le DML lui est accordé ensuite par le job de migration).
GRANT USAGE ON SCHEMA public TO "my-bar-backend-<env>@mybar-472412.iam";

-- Le SA deploy devient MEMBRE du rôle runtime → il peut ALTER/DROP/GRANT les tables
-- déjà créées par le runtime (l'ancien migrateur) lors des prochaines migrations.
-- Non circulaire : le SA deploy est neuf, le runtime n'est pas membre de deploy.
GRANT "my-bar-backend-<env>@mybar-472412.iam" TO "my-bar-deploy-<env>@mybar-472412.iam";
```

> **Pas de `REASSIGN` ici** : les tables existantes restent owned par le runtime (qui y a
> donc déjà accès), les nouvelles seront owned par le SA deploy (qui accorde alors le DML au
> runtime). L'appartenance ci-dessus suffit à ce que le SA deploy gère les deux.
>
> ⚠️ Ne **pas** faire `GRANT … TO "mybar_user"` : le runtime IAM est **déjà membre** de
> `mybar_user`, donc l'inverse créerait une appartenance circulaire (erreur `is a member of`).

### Variante « ownership propre » (optionnelle)

Pour que **toutes** les tables (existantes comprises) soient owned par le SA deploy, il faut
d'abord retirer l'appartenance circulaire, puis transférer. ⚠️ Pendant le transfert le runtime
perd l'ownership : enchaîner immédiatement le déploiement (qui réaccorde le DML), ou faire un
backup avant en prod.

```sql
REVOKE "mybar_user" FROM "my-bar-backend-<env>@mybar-472412.iam";
GRANT "my-bar-backend-<env>@mybar-472412.iam",
      "my-bar-deploy-<env>@mybar-472412.iam" TO "mybar_user";
REASSIGN OWNED BY "my-bar-backend-<env>@mybar-472412.iam"
      TO "my-bar-deploy-<env>@mybar-472412.iam";
```

### Comment se connecter en superuser

L'instance est en **IP privée uniquement** : passer par le Cloud SQL Auth Proxy depuis le VPC
(ou via le VPN WireGuard), en auth mot de passe avec `mybar_user` (mot de passe = secret
`db-password-<env>` dans Secret Manager) :

```sh
# Récupérer le mot de passe superuser
gcloud secrets versions access latest --secret="db-password-<env>" --project=mybar-472412

# Proxy (IP privée) vers l'instance, puis psql
cloud-sql-proxy --private-ip mybar-472412:europe-west1:my-bar-db-instance-<env> &
psql "host=127.0.0.1 user=mybar_user dbname=mybar_db"
```

> En **dev**, alternative plus simple si la base peut être vidée : lancer le workflow
> `seed` avec `reset=true` (recrée le schéma) **après** le bootstrap ci-dessus.

## Seed / reset (workflows `seed` et `seed-prod`)

Mêmes règles de privilèges : le **DDL** passe par le SA deploy, le **DML** par le runtime. Le
workflow de seed est donc en **deux étapes** :

| Étape | Quand | Identité | Commande |
| --- | --- | --- | --- |
| **Reset** (wipe) | si `reset=true` | `my-bar-deploy-<env>` | `db:reset:ddl:prod` (DROP/recreate `public` + USAGE runtime + migrations + grants) |
| **Seed** (données) | toujours | `my-bar-backend-<env>` | `seed:run:prod` (INSERT + lecture GCS + secret admin) |

- Le reset recrée `public` **owned par le SA deploy** → après un reset, l'ownership est « propre »
  (tables owned par deploy, runtime en DML seul). `db-reset.ts` ré-accorde `USAGE` au runtime
  (le schéma recréé perd ses ACL), puis `db:grant:prod` rejoue le DML.
- Le seed reste sous le runtime car le seeder d'attachements **lit le bucket GCS**, accès porté
  par le SA runtime (pas le deploy).

> **Prérequis du reset** : le SA deploy doit pouvoir `DROP SCHEMA public` → être owner du schéma
> **ou** membre du rôle owner. C'est garanti par `GRANT "my-bar-backend-<env>@…" TO
> "my-bar-deploy-<env>@…"` (bootstrap) tant que le runtime possède `public` ; après le premier
> reset, c'est le SA deploy qui possède `public` (cas le plus simple).

## Vérifier

```sql
-- Le runtime doit voir le DML sur les tables du schéma public :
\dp public.*
-- Les tables doivent être owned par my-bar-deploy-<env>@… :
\dt public.*
```
