# Plateforme d'observabilité et d'auto-remédiation sur AWS

Infrastructure qui **détecte ses propres incidents et les corrige automatiquement**, sans intervention humaine, puis notifie l'administrateur et historise chaque action corrective.

Entièrement déployée en **Infrastructure as Code (Terraform)** et validée par **injection de panne**.

## Architecture

```
            ┌──────────────────── Terraform ────────────────────┐
            │                                                    │
  EC2 (nginx + CloudWatch Agent + SSM Agent)                     │
     │  métriques + logs                                         │
     ▼                                                           │
  CloudWatch (3 alarmes) ── changement d'état ──► EventBridge    │
                                                   │        │    │
                                     ALARM ────────┘        └── ALARM / OK
                                       ▼                         ▼
                           SSM Run Command                 SNS → email
                           (script de remédiation)
                                       │
                                       └──► /var/log/remediation.log
                                            → CloudWatch Logs (historique)
```

| Service | Rôle |
|---|---|
| **EC2** | Héberge le service surveillé (nginx), aucun port SSH ouvert |
| **CloudWatch Agent** | Collecte les métriques système et de disponibilité + les logs |
| **CloudWatch Alarms** | Détectent les incidents (1 alarme par scénario) |
| **EventBridge** | Route les changements d'état des alarmes vers les actions |
| **Systems Manager** | Exécute les scripts de remédiation sur l'instance |
| **SNS** | Notifie l'administrateur par email (incident + rétablissement) |
| **CloudWatch Logs** | Historise les actions correctives |
| **Terraform** | Provisionne l'ensemble de l'infrastructure |

## Scénarios d'incident

| Scénario | Métrique surveillée | Seuil | Remédiation automatique |
|---|---|---|---|
| `nginx-down` | `procstat_lookup_pid_count` (nginx) | < 1 pendant 1 min | `systemctl restart nginx` |
| `cpu-high` | `cpu_usage_active` | > 80 % pendant 2 min | Arrêt des processus > 5 % CPU (hors services système) |
| `disk-full` | `disk_used_percent` (/) | > 80 % pendant 1 min | Purge de `/var/tmp`, des journaux et du cache dnf |

Pour ajouter un scénario : une nouvelle entrée dans la map `local.scenarios` (`scenarios.tf`). L'alarme, le document SSM et la règle EventBridge sont générés automatiquement.

## Structure

```
├── providers.tf        # Provider AWS + rôle LabRole
├── variables.tf
├── compute.tf          # EC2 + security group
├── user_data.sh        # Installation nginx + config CloudWatch Agent
├── scenarios.tf        # Définition des 3 scénarios
├── monitoring.tf       # Alarmes, log groups, dashboard
├── remediation.tf      # Documents SSM + règles EventBridge
├── notifications.tf    # SNS + règle EventBridge de notification
├── outputs.tf
└── tests/inject-failures.sh
```

## Déploiement (AWS Learner Lab)

1. Démarrer le Learner Lab, ouvrir **AWS Details → AWS CLI** et copier les identifiants dans `~/.aws/credentials` (Windows : `%USERPROFILE%\.aws\credentials`).
2. Créer `terraform.tfvars` à partir de `terraform.tfvars.example` avec ton email.
3. Déployer :
   ```bash
   terraform init
   terraform apply
   ```
4. **Confirmer l'abonnement SNS** dans l'email reçu (sinon aucune notification).
5. Attendre **3 à 5 minutes** : le temps que l'agent installe tout et envoie les premières métriques. Les 3 alarmes doivent passer à **OK** dans le dashboard.

## Validation par injection de panne

1. Console AWS → **Systems Manager → Session Manager → Start session** → choisir l'instance.
2. Copier le script `tests/inject-failures.sh` sur l'instance (ou lancer les commandes à la main), puis :
   ```bash
   sudo bash inject-failures.sh nginx   # ou cpu, ou disk
   ```
3. Observer :
   - l'alarme passe en **ALARM** puis revient à **OK** ;
   - l'email `[ALARM]` puis l'email `[OK]` ;
   - **Systems Manager → Run Command → Command history** : exécution du document `auto-remediation-fix-*` ;
   - **CloudWatch Logs → /auto-remediation/history** : la ligne d'historique.
4. Calculer le **MTTR** = heure de l'email `[OK]` − heure de l'injection.

Un scénario à la fois : attendre le retour à OK avant d'injecter le suivant.

## Résultats

| Scénario | Heure injection | Heure retour OK | MTTR |
|---|---|---|---|
| nginx-down |20:4x UTC |20:46:48 |~2 min |
| cpu-high |21:03:26 | 21:06:53| ~3 min 30|
| disk-full | | | |

## Nettoyage

```bash
terraform destroy
```
À faire à la fin de chaque session pour préserver le crédit du Learner Lab.
