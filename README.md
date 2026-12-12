## Lot 1 — Socle plateforme

### Objectif

Préparer deux environnements Kubernetes distincts pour l'équipe Documentation.

### Réalisation

Le fichier `platform/namespaces.yaml` définit les namespaces `wiki-staging` et `wiki-prod`, avec les labels permettant d'identifier l'équipe et l'environnement.

Chaque namespace possède un ResourceQuota permettant de limiter la consommation des ressources. La production dispose du double des quotas de la staging.

Un LimitRange définit les requests et limits par défaut des conteneurs afin d'éviter le rejet des Pods ne déclarant pas leurs ressources.

Les Secrets `wiki-db` sont créés directement dans Kubernetes avec des mots de passe générés aléatoirement. Aucun mot de passe n'est versionné dans Git.

### Vérification

Commandes utilisées :

- `kubectl get ns --show-labels`
- `kubectl get resourcequota,limitrange,secret -n wiki-staging`
- `kubectl get resourcequota,limitrange,secret -n wiki-prod`

## Lot 2 – Création du Chart Helm PostgreSQL

### Objectif

L'objectif de ce lot est de créer un Chart Helm PostgreSQL réutilisable et configurable, indépendant de l'application Wiki.js.

### Structure du Chart

```
charts/postgresql/
├── Chart.yaml
├── values.yaml
└── templates/
    ├── service.yaml
    └── statefulset.yaml
```

### Description des fichiers

- Chart.yaml : contient les informations du Chart et la version de PostgreSQL.
- values.yaml : contient les paramètres modifiables du Chart.
- service.yaml : permet d'accéder à PostgreSQL depuis le cluster sur le port 5432.
- statefulset.yaml : permet de gérer le Pod PostgreSQL avec un stockage persistant.

### Configuration

J'ai utilisé les paramètres suivants : 

 Image : postgres:16-alpine 
 Nombre de replicas : 1 
 Port : 5432 
 StorageClass : local-path 
 Stockage par défaut : 1Gi 
 CPU request : 100m 
 CPU limit : 500m 
 Memory request : 256Mi 
 Memory limit : 512Mi 
 Sync-wave Argo CD : 0 

J'ai utilisé un StatefulSet pour conserver les données PostgreSQL grâce à un PVC.

Le mot de passe est récupéré depuis le Secret Kubernetes `wiki-db`. Aucun mot de passe n'est enregistré dans les fichiers du Chart.

J'ai également configuré les probes de readiness et de liveness avec la commande `pg_isready`.

### Conclusion

Les tests Helm ont été réalisés avec succès. Le Chart PostgreSQL est réutilisable et configurable. Il sera utilisé comme dépendance du Chart wiki-platform dans le lot 3.

Le déploiement réel sera effectué avec Argo CD.
## Lot 3 : Création du chart Helm Wiki-platform

### Objectif

Créer un chart Helm permettant de déployer Wiki.js avec PostgreSQL dans deux environnements : staging et production.

### Fichiers créés

| Fichier | Rôle |
|---|---|
| Chart.yaml | Déclaration du chart et de la dépendance PostgreSQL |
| Chart.lock | Version de la dépendance PostgreSQL |
| values.yaml | Configuration par défaut |
| deployment.yaml | Déploiement de Wiki.js |
| service.yaml | Accès interne à Wiki.js |
| ingress.yaml | Accès à Wiki.js avec un nom DNS |
| pvc.yaml | Stockage des sauvegardes |
| cronjob.yaml | Sauvegarde automatique de PostgreSQL |
| job.yaml | Test automatique de Wiki.js |
| networkpolicy.yaml | Protection des accès à PostgreSQL |
| values.schema.json | Validation des paramètres Helm |
| values-staging.yaml | Configuration de staging |
| values-prod.yaml | Configuration de production |

### Fonctionnement

- PostgreSQL est déclaré comme dépendance du chart Wiki-platform.
- PostgreSQL est déployé dans la vague 0 et Wiki.js dans la vague 1.
- Un initContainer attend que PostgreSQL soit disponible.
- Les sondes readiness et liveness vérifient la disponibilité de Wiki.js sur `/healthz`.
- Le mot de passe PostgreSQL est récupéré depuis le Secret `wiki-db`.
- Le chart permet également de configurer une base PostgreSQL externe.
- Un Job vérifie automatiquement Wiki.js après un déploiement Helm ou une synchronisation Argo CD.

### Configuration des environnements

| Paramètre | Staging | Production |
|---|---|---|
| Réplicas Wiki.js | 1 | 2 |
| Haute disponibilité | Non | Oui |
| DNS | wiki-staging.tp.local | wiki.tp.local |
| Stockage PostgreSQL | 1Gi | 3Gi |
| Sauvegarde | Désactivée | Activée |
| Rétention | - | 7 jours |
| Ressources | Par défaut | Augmentées |

### Sauvegarde

Un CronJob utilise la commande `pg_dump` pour sauvegarder PostgreSQL dans un fichier compressé.

La sauvegarde est programmée tous les jours à 2h en production.

Les fichiers sont stockés dans un PVC dédié de 2Gi. Ce PVC possède des annotations de protection contre la suppression par Helm et Argo CD.

### Sécurité réseau

La NetworkPolicy autorise uniquement les Pods possédant le label `db-access: "true"` à accéder à PostgreSQL sur le port 5432.

Elle est désactivée par défaut.

Le cluster utilise Calico, qui supporte les NetworkPolicies.

### Conclusion

Le chart Wiki-platform est préparé pour les environnements staging et production.

Les tests de génération Helm réalisés sont concluants. Les tests de fonctionnement réel seront effectués après le déploiement avec Argo CD.