
# TP Week-end G35 — Réponses aux questions et scénarios d'exploitation

**Auteur :** Abdel Malek  
**Formation :** DevOps G35  
**Ticket :** PLAT-412  
**Projet :** Mise en production d'un wiki interne en GitOps

---

# Partie 1 — Scénarios d'exploitation

Les cinq scénarios suivants permettent de vérifier le fonctionnement de la plateforme dans différentes situations d'exploitation.

L'objectif est de comprendre le comportement de Kubernetes, Helm et Argo CD lors d'une évolution applicative, d'une erreur de configuration, d'une dérive, d'une perte de données et d'une suppression de namespace.

---

## S1 — Évolution et promotion staging vers production

### Objectif

Activer la NetworkPolicy en staging, vérifier que le wiki fonctionne et que les Pods non autorisés ne peuvent plus accéder à PostgreSQL, puis appliquer cette évolution en production.

### 1. Vérification de l'état initial

Avant de modifier la configuration, j'ai vérifié l'état du dépôt Git et des applications Argo CD.

```bash
git status
argocd app list
```

Les deux applications étaient dans l'état Synced et Healthy.

### 2. Vérification du CNI

```bash
kubectl get pods -n kube-system | grep -i calico
```

J'ai constaté que Calico était installé et opérationnel sur mon cluster.

Calico permet d'appliquer les NetworkPolicies. Avec Flannel seul, les règles peuvent être acceptées par Kubernetes sans être réellement appliquées.

### 3. Activation de la NetworkPolicy en staging

J'ai modifié le fichier suivant :

```text
charts/wiki-platform/values-staging.yaml
```

J'ai ajouté la configuration :

```yaml
networkPolicy:
  enabled: true
```

J'ai également modifié la version du chart dans le fichier Chart.yaml :

```yaml
version: 0.2.0
```

La version précédente était 0.1.0.

### 4. Validation et envoi des modifications

```bash
helm lint charts/wiki-platform \
  -f charts/wiki-platform/values-staging.yaml
```

```bash
git add charts/wiki-platform/Chart.yaml
git add charts/wiki-platform/values-staging.yaml
git commit -m "feat(chart): active la NetworkPolicy en staging et passe en version 0.2.0"
git push
```

Commit réalisé : `91b81dc`.

### 5. Observation dans Argo CD

```bash
argocd app get wiki-staging --refresh
argocd app list
```

Argo CD a détecté la nouvelle configuration dans Git.

L'application staging est temporairement passée à l'état OutOfSync, puis la synchronisation automatique a créé la NetworkPolicy.

J'ai vérifié sa présence :

```bash
kubectl get networkpolicy -n wiki-staging
```

La NetworkPolicy wiki-staging-postgresql était présente.

### 6. Test d'un Pod non autorisé

J'ai créé un Pod temporaire ne possédant pas le label db-access.

```bash
kubectl run test-db-denied \
  -n wiki-staging \
  --image=postgres:16-alpine \
  --restart=Never \
  --rm -it -- \
  pg_isready -h wiki-staging-postgresql -p 5432 -t 5
```

Résultat obtenu :

```text
wiki-staging-postgresql:5432 - no response
```

Le Pod ne pouvait pas accéder à PostgreSQL.

### 7. Test d'un Pod autorisé

J'ai réalisé le même test avec le label db-access.

```bash
kubectl run test-db-allowed \
  -n wiki-staging \
  --image=postgres:16-alpine \
  --labels='db-access=true' \
  --restart=Never \
  --rm -it -- \
  pg_isready -h wiki-staging-postgresql -p 5432 -t 5
```

Résultat obtenu :

```text
wiki-staging-postgresql:5432 - accepting connections
```

Le Pod autorisé pouvait joindre PostgreSQL.

Ces deux tests confirment que la NetworkPolicy filtre correctement les connexions réseau.

### 8. Vérification du fonctionnement du wiki

```bash
kubectl get pods -n wiki-staging
```

```bash
curl -i -H "Host: wiki-staging.tp.local" \
  http://172.16.35.202/healthz
```

Résultat obtenu :

```text
HTTP/1.1 200 OK
{"ok":true}
```

Le wiki continuait de fonctionner après l'activation de la NetworkPolicy.

### 9. Promotion en production

Après avoir validé le staging, j'ai ajouté la même configuration dans le fichier :

```text
charts/wiki-platform/values-prod.yaml
```

```yaml
networkPolicy:
  enabled: true
```

J'ai envoyé les modifications sur GitHub.

```bash
git add charts/wiki-platform/values-prod.yaml
git commit -m "feat(prod): active la NetworkPolicy apres validation en staging"
git push
```

Commit de promotion : `6f0d1a8`.

### 10. Vérification du diff et synchronisation

```bash
argocd app get wiki-prod --refresh
argocd app diff wiki-prod
```

J'ai vérifié les modifications avant de synchroniser la production.

Le diff montrait notamment l'évolution de la version du chart et l'ajout de la NetworkPolicy.

```bash
argocd app sync wiki-prod
```

```bash
kubectl get networkpolicy -n wiki-prod
argocd app list
```

La synchronisation s'est terminée avec succès.

### 11. État final

| Application | Synchronisation | Santé |
|---|---|---|
| wiki-staging | Synced | Healthy |
| wiki-prod | Synced | Healthy |

### Conclusion

J'ai réussi à isoler PostgreSQL avec une NetworkPolicy sans empêcher le fonctionnement de Wiki.js.

J'ai d'abord testé la modification en staging avant de la promouvoir en production.

Cette méthode permet de limiter les risques et de respecter le principe GitOps.

---

## S2 — Déploiement d'une image inexistante

### Objectif

Simuler une erreur de configuration en utilisant un tag d'image Wiki.js inexistant dans l'environnement staging, observer le comportement de Kubernetes et d'Argo CD, puis corriger l'erreur avec Git.

### 1. Vérification de l'état initial

```bash
git status
argocd app list
```

Les deux applications étaient dans l'état Synced et Healthy.

### 2. Modification du tag de l'image

J'ai modifié le fichier :

```text
charts/wiki-platform/values-staging.yaml
```

J'ai ajouté la configuration suivante :

```yaml
image:
  tag: "2.5-hotfix"
```

Ce tag n'existe pas dans le registre d'images.

### 3. Envoi de la modification

```bash
git add charts/wiki-platform/values-staging.yaml
git commit -m "test(staging): simule un deploiement avec une image inexistante"
git push
```

Commit réalisé : `881ee3d`.

### 4. Observation dans Argo CD

```bash
argocd app get wiki-staging --refresh
argocd app list
```

Argo CD a détecté la modification et a lancé la synchronisation automatique.

L'application staging est passée à l'état Synced et Progressing.

J'ai vérifié les Pods :

```bash
kubectl get pods -n wiki-staging
```

J'ai constaté que le nouveau Pod était dans l'état ErrImagePull, car Kubernetes ne pouvait pas télécharger l'image demandée.

L'ancien Pod Wiki.js restait dans l'état Running.

PostgreSQL continuait également de fonctionner.

### 5. Vérification du site

```bash
curl -i -H "Host: wiki-staging.tp.local" \
  http://172.16.35.202/healthz
```

Résultat obtenu :

```text
HTTP/1.1 200 OK
{"ok":true}
```

Le site restait accessible grâce à l'ancien Pod.

Le mécanisme RollingUpdate du Deployment permet de conserver l'ancien Pod tant que le nouveau n'est pas prêt.

La production n'a pas été affectée par cette erreur.

### 6. Correction de l'erreur

Pour corriger proprement le problème, j'ai annulé le commit contenant le mauvais tag.

```bash
git revert --no-edit 881ee3d
git push
```

Cette commande crée un nouveau commit qui annule la modification précédente sans supprimer l'historique Git.

### 7. Vérification après correction

```bash
argocd app get wiki-staging --refresh
kubectl get pods -n wiki-staging
argocd app list
```

J'ai constaté que le Pod en erreur avait disparu et que l'application staging était revenue à l'état Synced et Healthy.

### 8. État final

| Application | Synchronisation | Santé |
|---|---|---|
| wiki-staging | Synced | Healthy |
| wiki-prod | Synced | Healthy |

### Conclusion

Ce scénario m'a permis de comprendre la différence entre la synchronisation et la santé d'une application Argo CD.

Une application peut être Synced sans être Healthy.

J'ai également constaté que le RollingUpdate permet de maintenir le service disponible pendant certaines erreurs de déploiement.

La correction avec git revert permet de conserver Git comme source de vérité.

---

## S3 — Modification manuelle et détection de dérive

### Objectif

Modifier volontairement le nombre de réplicas de Wiki.js directement dans Kubernetes et comparer le comportement d'Argo CD en production et en staging.

### 1. Simulation de la dérive en production

La configuration de production prévoit deux réplicas de Wiki.js.

J'ai volontairement réduit le nombre de réplicas à un.

```bash
kubectl -n wiki-prod scale deploy wiki-prod --replicas=1
```

J'ai vérifié le Deployment :

```bash
kubectl get deploy wiki-prod -n wiki-prod
```

Le Deployment ne possédait plus qu'un seul réplica.

### 2. Observation dans Argo CD

```bash
argocd app get wiki-prod --refresh
argocd app diff wiki-prod
```

Argo CD a détecté une différence entre l'état réel du cluster et la configuration présente dans Git.

L'application production est passée à l'état OutOfSync.

Le diff montrait que le nombre de réplicas était de 1 dans Kubernetes alors que Git demandait 2 réplicas.

La production pouvait rester Healthy, car le Pod restant fonctionnait normalement.

### 3. Correction de la dérive en production

La synchronisation automatique n'est pas activée en production.

J'ai donc lancé une synchronisation manuelle :

```bash
argocd app sync wiki-prod
```

J'ai vérifié le résultat :

```bash
kubectl get deploy wiki-prod -n wiki-prod
argocd app list
```

Le Deployment est revenu à deux réplicas et l'application production à l'état Synced et Healthy.

### 4. Comparaison avec le staging

Le staging possède normalement un seul réplica.

Pour provoquer une dérive, j'ai temporairement réduit le nombre de réplicas à zéro.

```bash
kubectl -n wiki-staging scale deploy wiki-staging --replicas=0
```

Cette opération peut provoquer une courte interruption du staging.

J'ai observé le Deployment :

```bash
kubectl get deploy wiki-staging -n wiki-staging -w
```

J'ai également vérifié Argo CD :

```bash
argocd app get wiki-staging --refresh
argocd app list
```

Grâce à l'option selfHeal, Argo CD a automatiquement rétabli le nombre de réplicas à un.

Aucune synchronisation manuelle n'a été nécessaire en staging.

### 5. Comparaison des deux environnements

| Comportement | Staging | Production |
|---|---|---|
| Détection de la dérive | Oui | Oui |
| Synchronisation automatique | Oui | Non |
| SelfHeal | Activé | Désactivé |
| Correction manuelle nécessaire | Non | Oui |
| Nombre final de réplicas | 1 | 2 |

### 6. État final

Les deux applications sont revenues à l'état Synced et Healthy.

Aucun commit Git n'a été nécessaire, car la configuration présente dans Git était déjà correcte.

### Conclusion

Ce scénario montre que Git reste la source de vérité.

En production, Argo CD détecte la dérive mais attend une synchronisation manuelle.

En staging, selfHeal permet de corriger automatiquement les modifications effectuées directement dans Kubernetes.

---

## S4 — Sauvegarde et restauration en production

### Objectif

Déclencher une sauvegarde PostgreSQL sans attendre l'exécution automatique à 2 h du matin, vérifier le fichier produit, supprimer volontairement la page Procédure VPN et la récupérer depuis la sauvegarde.

### 1. Vérification du CronJob

```bash
kubectl get cronjob -n wiki-prod
```

Le CronJob wiki-prod-backup était présent avec la planification suivante :

```text
0 2 * * *
```

Cette configuration correspond à une sauvegarde quotidienne à 2 h du matin.

### 2. Déclenchement manuel de la sauvegarde

J'ai créé un Job à partir du CronJob existant.

```bash
kubectl -n wiki-prod create job \
  --from=cronjob/wiki-prod-backup \
  backup-manuel
```

J'ai attendu la fin du Job :

```bash
kubectl wait -n wiki-prod \
  --for=condition=complete job/backup-manuel \
  --timeout=120s
```

J'ai vérifié son état :

```bash
kubectl get jobs -n wiki-prod
```

Le Job backup-manuel a obtenu le statut Complete.

### 3. Création d'un Pod temporaire

Pour vérifier le contenu du PVC de sauvegarde, j'ai créé un Pod temporaire utilisant l'image postgres:16-alpine.

Le PVC est monté en lecture seule dans le répertoire /backup.

```bash
kubectl run backup-check -n wiki-prod \
  --image=postgres:16-alpine \
  --restart=Never \
  --overrides='{
    "spec": {
      "containers": [{
        "name": "backup-check",
        "image": "postgres:16-alpine",
        "command": ["sleep", "3600"],
        "volumeMounts": [{
          "name": "backup",
          "mountPath": "/backup",
          "readOnly": true
        }]
      }],
      "volumes": [{
        "name": "backup",
        "persistentVolumeClaim": {
          "claimName": "wiki-prod-backup"
        }
      }]
    }
  }'
```

### 4. Vérification du fichier de sauvegarde

```bash
kubectl exec -n wiki-prod backup-check -- ls -lh /backup
```

Le fichier suivant était présent :

```text
wiki-2026-12-12-224118.dump
```

Sa taille était d'environ 141,5 Kio.

J'ai vérifié le contenu de l'archive :

```bash
kubectl exec -n wiki-prod backup-check -- \
  pg_restore -l /backup/wiki-2026-12-12-224118.dump
```

La commande a confirmé que le fichier était une archive PostgreSQL au format custom.

### 5. Récupération de la sauvegarde

J'ai créé un répertoire local sécurisé en dehors du dépôt Git.

```bash
mkdir -p ~/wiki-backups
chmod 700 ~/wiki-backups
```

J'ai récupéré le fichier de sauvegarde :

```bash
kubectl exec -n wiki-prod backup-check -- \
  cat /backup/wiki-2026-12-12-224118.dump \
  > ~/wiki-backups/wiki-S4.dump
```

```bash
chmod 600 ~/wiki-backups/wiki-S4.dump
ls -lh ~/wiki-backups/wiki-S4.dump
```

J'ai vérifié que l'archive pouvait être lue entièrement :

```bash
kubectl exec -i -n wiki-prod wiki-prod-postgresql-0 -- \
  pg_restore -f /dev/null \
  < ~/wiki-backups/wiki-S4.dump
```

```bash
echo $?
```

Le code retour obtenu était 0.

### 6. Vérification des pages avant suppression

J'ai exécuté une requête SQL pour vérifier les pages présentes dans la base.

```bash
kubectl exec -n wiki-prod wiki-prod-postgresql-0 -- \
  psql -U wiki -d wiki \
  -c "SELECT id, path, title FROM pages;"
```

Résultat obtenu :

| ID | Path | Titre |
|---|---|---|
| 1 | home | Accueil |
| 2 | procedure-vpn | Procédure VPN |

### 7. Suppression volontaire de la page

Depuis l'administration de Wiki.js en production, j'ai supprimé la page Procédure VPN avec l'action Delete.

J'ai exécuté une nouvelle fois la requête SQL :

```bash
kubectl exec -n wiki-prod wiki-prod-postgresql-0 -- \
  psql -U wiki -d wiki \
  -c "SELECT id, path, title FROM pages;"
```

Résultat obtenu :

| ID | Path | Titre |
|---|---|---|
| 1 | home | Accueil |

La page Procédure VPN n'était plus présente dans la base PostgreSQL.

### 8. Procédure de restauration

Attention : cette procédure restaure l'ensemble de la base à partir de la sauvegarde. Les modifications réalisées après la sauvegarde peuvent être perdues.

Avant la restauration, il faut vérifier l'état des applications :

```bash
argocd app list
```

Il faut ensuite arrêter temporairement les deux réplicas Wiki.js afin d'éviter les écritures pendant la restauration.

```bash
kubectl -n wiki-prod scale deploy wiki-prod --replicas=0
```

```bash
kubectl get pods -n wiki-prod
```

Il faut attendre la disparition des Pods Wiki.js tout en conservant PostgreSQL en fonctionnement.

La restauration est réalisée avec la commande suivante :

```bash
kubectl exec -i -n wiki-prod wiki-prod-postgresql-0 -- \
  pg_restore -U wiki -d wiki \
  --clean --if-exists \
  --single-transaction --exit-on-error \
  < ~/wiki-backups/wiki-S4.dump
```

Les options utilisées permettent de supprimer les anciens objets présents dans l'archive, de les restaurer et d'annuler la transaction en cas d'erreur.

```bash
echo $?
```

Le code retour attendu est 0.

### 9. Vérification des données restaurées

```bash
kubectl exec -n wiki-prod wiki-prod-postgresql-0 -- \
  psql -U wiki -d wiki \
  -c "SELECT id, path, title FROM pages;"
```

Résultat attendu : les pages Accueil et Procédure VPN sont de nouveau présentes.

### 10. Remise en service de la production

Pour rétablir les deux réplicas Wiki.js définis dans Git :

```bash
argocd app sync wiki-prod
```

Vérifier le résultat :

```bash
kubectl get pods -n wiki-prod
kubectl get deploy wiki-prod -n wiki-prod
argocd app list
```

La production doit revenir à deux réplicas et à l'état Synced et Healthy.

La page restaurée doit être accessible à l'adresse :

http://wiki.tp.local:32400/en/procedure-vpn

Après vérification, supprimer le Pod temporaire :

```bash
kubectl delete pod backup-check -n wiki-prod
```

La sauvegarde locale est conservée en dehors du dépôt Git

### Conclusion

Ce scénario montre qu'Argo CD permet de gérer les ressources Kubernetes, mais ne permet pas de restaurer directement les données applicatives.

Les sauvegardes PostgreSQL sont donc indispensables pour récupérer les données perdues.

En production réelle, il serait préférable de conserver une copie des sauvegardes sur un stockage externe au cluster.

---

## S5 — Suppression et reconstruction du staging

### Objectif

Simuler la perte complète de l'environnement staging, observer le comportement d'Argo CD et reconstruire l'environnement à partir des configurations présentes dans Git.

### 1. Vérification de l'état initial

```bash
argocd app list
kubectl get pods,pvc -n wiki-staging
```

Avant la suppression, les deux applications étaient dans l'état Synced et Healthy.

Le staging possédait un Pod Wiki.js, un Pod PostgreSQL et un PVC de 1 Gi.

### 2. Suppression volontaire du namespace

J'ai supprimé le namespace staging afin de simuler un incident.

```bash
kubectl delete namespace wiki-staging
```

Cette opération entraîne la suppression des ressources présentes dans le namespace, notamment les Deployments, StatefulSets, Services, Secrets et PVC.

### 3. Observation dans Argo CD

```bash
argocd app get wiki-staging --refresh
argocd app list
```

Argo CD a détecté la disparition des ressources.

L'application staging est passée à l'état OutOfSync et Missing.

Argo CD ne pouvait pas recréer les ressources applicatives, car le namespace wiki-staging n'existait plus.

Le message d'erreur indiquait notamment :

```text
namespaces "wiki-staging" not found
```

L'application production est restée dans l'état Synced et Healthy.

### 4. Reconstruction du socle Kubernetes

Pour remettre le staging en service, j'ai recréé les ressources du lot 1.

```bash
kubectl apply -f platform/namespaces.yaml
```

Cette commande permet de recréer le namespace, le ResourceQuota et le LimitRange.

### 5. Recréation du Secret PostgreSQL

Le Secret wiki-db avait également été supprimé avec le namespace.

Comme l'ancienne base et son volume avaient été supprimés, j'ai généré un nouveau mot de passe.

```bash
kubectl -n wiki-staging create secret generic wiki-db \
  --from-literal=password="$(openssl rand -base64 24)"
```

Le nouveau mot de passe n'est pas enregistré dans Git.

### 6. Synchronisation du staging

```bash
argocd app sync wiki-staging
```

La synchronisation s'est terminée avec succès.

J'ai vérifié les ressources recréées :

```bash
kubectl get pods,pvc -n wiki-staging
argocd app list
```

J'ai constaté que Wiki.js et PostgreSQL étaient de nouveau dans l'état Running.

Le nouveau PVC PostgreSQL était dans l'état Bound.

### 7. Comparaison du stockage

Avant la suppression, PostgreSQL utilisait le volume suivant :

```text
pvc-341bc7bd-86d1-4744-a558-b8acfa5d10ca
```

Après la reconstruction, PostgreSQL utilisait un nouveau volume :

```text
pvc-9b97ac2f-f886-4d84-8148-698877bf1417
```

Cette différence confirme qu'un nouveau volume de stockage a été créé.

### 8. Données perdues

Après la reconstruction, les anciennes données du wiki n'ont pas été récupérées, car aucune sauvegarde n'était configurée en staging.

Les éléments perdus comprennent notamment :

- Les pages du wiki.
- Les comptes utilisateurs.
- La configuration enregistrée dans PostgreSQL.
- Le contenu de l'ancien volume.
- Le Secret PostgreSQL.

Le wiki doit donc être initialisé à nouveau.

### 9. Améliorations pour une reconstruction automatique

Pour rendre la reconstruction entièrement automatique, je pourrais :

- Intégrer la gestion des namespaces, ResourceQuota et LimitRange dans une application Argo CD dédiée au socle plateforme.
- Utiliser Sealed Secrets pour gérer les Secrets de manière sécurisée dans Git.
- Configurer des sauvegardes PostgreSQL en staging.
- Mettre en place une procédure de restauration automatique des données.

L'option CreateNamespace d'Argo CD peut également permettre de recréer un namespace, mais elle ne suffit pas à restaurer les quotas, les Secrets et les données PostgreSQL.

### 10. État final

| Application | Synchronisation | Santé |
|---|---|---|
| wiki-staging | Synced | Healthy |
| wiki-prod | Synced | Healthy |

Aucune modification du chart Helm n'a été nécessaire pour reconstruire le staging.
### Conclusion

Ce scénario montre que GitOps permet de reconstruire les ressources applicatives à partir de Git.

Cependant, GitOps ne suffit pas à récupérer les données persistantes ni les Secrets absents du dépôt.

La reconstruction technique du staging a réussi sans interruption observée de la production.

---

# Partie 2 — Réponses aux questions du sujet

## Question 1 — Pourquoi PostgreSQL est-il un StatefulSet et Wiki.js un Deployment ?

PostgreSQL utilise un StatefulSet car il a besoin de conserver ses données et de garder une identité stable.

Le StatefulSet permet d'associer un volume persistant au Pod PostgreSQL. Si le Pod est remplacé, il peut retrouver son volume et ses données.

Wiki.js utilise un Deployment car ses données sont principalement stockées dans PostgreSQL.

Les Pods Wiki.js peuvent être remplacés ou multipliés sans perdre les pages du wiki.

Le Deployment permet également de gérer les mises à jour et le nombre de réplicas.

---

## Question 2 — À quoi servent les vagues de synchronisation ici ? Que se passerait-il sans elles ?

Les vagues de synchronisation permettent de définir l'ordre de déploiement des ressources avec Argo CD.

Dans mon projet :

- La vague 0 contient notamment PostgreSQL et les ressources nécessaires à son fonctionnement.
- La vague 1 contient le Deployment Wiki.js.
- Le Job PostSync vérifie le fonctionnement du wiki après la synchronisation.

Cela permet de démarrer PostgreSQL avant Wiki.js.

Sans les vagues, les ressources pourraient être déployées en même temps.

Wiki.js devrait alors attendre que PostgreSQL soit disponible grâce à son init container.

Les vagues permettent donc de mieux contrôler l'ordre de déploiement.

---

## Question 3 — Pourquoi la production est-elle en synchronisation manuelle ? Donne un argument pour activer selfHeal en production et un contre.

La production est en synchronisation manuelle pour permettre de vérifier les modifications avant de les appliquer.

Cela permet de limiter les risques liés à une mauvaise configuration ou à un changement non validé.

### Argument pour selfHeal

SelfHeal permet de corriger automatiquement les différences entre la configuration présente dans Git et l'état réel du cluster.

Par exemple, si une personne réduit accidentellement le nombre de réplicas, Argo CD peut rétablir automatiquement la configuration correcte.

### Argument contre selfHeal

Pendant un incident, une intervention manuelle temporaire peut être nécessaire.

SelfHeal risque d'annuler cette intervention avant que l'administrateur ait terminé son diagnostic ou sa réparation.

---

## Question 4 — Quelle est la différence entre le rollback de la console Argo CD et un git revert ? Lequel utiliser en staging et pourquoi ?

Le rollback d'Argo CD permet de revenir à une ancienne version déployée sans modifier directement le dépôt Git.

La commande git revert crée un nouveau commit qui annule les modifications d'un ancien commit.

En staging, je préfère utiliser git revert, car la synchronisation automatique est activée et Git doit rester la source de vérité.

Le rollback Argo CD n'est pas adapté lorsque la synchronisation automatique est activée, car la configuration présente dans Git reste la référence. Argo CD ne permet d'ailleurs pas le rollback classique tant que la synchronisation automatique est activée.

J'ai utilisé git revert dans le scénario S2 pour corriger le tag d'image inexistant.

```bash
git revert --no-edit 881ee3d
git push
```

---

## Question 5 — Le Secret wiki-db n'est pas dans Git. Cite deux inconvénients de ce choix et deux solutions utilisées en entreprise.

### Deux inconvénients

1. Le Secret doit être recréé manuellement si le namespace est supprimé.
2. Le déploiement complet ne peut pas être automatisé uniquement à partir du dépôt Git.

### Deux solutions

**Sealed Secrets :**

Cette solution permet de chiffrer les Secrets avant de les enregistrer dans Git.

Un contrôleur Kubernetes permet ensuite de recréer les Secrets utilisables par les applications.

**HashiCorp Vault :**

Cette solution permet de stocker et de gérer les informations sensibles de manière centralisée.

Les applications peuvent récupérer les Secrets nécessaires sans les enregistrer directement dans Git.

Ces solutions permettent d'améliorer la sécurité et l'automatisation des déploiements.

---

## Question 6 — Pourquoi helm list -n wiki-prod ne montre-t-il rien alors que tout est déployé avec un chart Helm ?

Argo CD utilise Helm pour générer les manifests Kubernetes à partir des charts et des fichiers de valeurs.

Il applique ensuite lui-même les ressources générées dans le cluster.

Argo CD n'utilise pas helm install pour créer une release Helm classique.

Aucune release Helm n'est donc enregistrée dans le namespace wiki-prod.

C'est pour cette raison que la commande suivante ne montre aucune release :

```bash
helm list -n wiki-prod
```

Helm est utilisé comme moteur de génération des manifests, tandis qu'Argo CD gère le déploiement et la synchronisation.

---

## Question 7 — Que protège exactement l'AppProject ? Montre-le en essayant de déployer dans default avec le projet wiki.

L'AppProject permet de limiter les actions autorisées pour les applications Argo CD.

Dans mon projet, il autorise uniquement :

- Le dépôt GitHub du projet.
- Le cluster Kubernetes local.
- Le namespace wiki-staging.
- Le namespace wiki-prod.

Les ressources de niveau cluster sont interdites.

Les ResourceQuota et les LimitRange sont également interdits, car ils sont gérés par l'équipe plateforme.

L'AppProject permet donc de limiter les destinations et les ressources utilisées par les applications.

Il ne remplace cependant pas les permissions RBAC de Kubernetes.

### Test de déploiement dans le namespace default

Pour vérifier cette restriction, j'utilise la commande suivante :

```bash
argocd app create wiki-test-interdit \
  --project wiki \
  --repo https://github.com/abdel-malek-oug/Tp-weekend-g35.git \
  --path charts/wiki-platform \
  --dest-server https://kubernetes.default.svc \
  --dest-namespace default \
  --values values-staging.yaml
```

### Résultat attendu

Argo CD doit refuser la création de l'application, car le namespace default n'est pas autorisé dans les destinations de l'AppProject wiki.

Si l'application est créée malgré la restriction attendue, elle ne doit pas être synchronisée

### Conclusion

L'AppProject permet d'empêcher les applications du projet wiki de se déployer dans des namespaces non autorisés.

---

## Question 8 — Ta sauvegarde est sur un PVC du même cluster. Pourquoi est-ce insuffisant en production réelle ? Que proposes-tu ?

Une sauvegarde stockée dans le même cluster que la base PostgreSQL ne protège pas contre tous les incidents.

Si le cluster, le nœud ou le disque de stockage tombe en panne, les données et les sauvegardes peuvent être perdues en même temps.

La suppression du namespace peut également entraîner la suppression du PVC de sauvegarde.

Pour une vraie production, je propose :

- De conserver les sauvegardes sur un stockage externe, comme Amazon S3.
- De chiffrer les fichiers de sauvegarde.
- De conserver plusieurs versions des sauvegardes.
- De limiter les accès au stockage.
- De tester régulièrement la restauration des données.

Cela permet de réduire les risques de perte définitive des données.

---

# Partie 3 — Difficultés rencontrées

Pendant ce TP, j'ai rencontré quelques difficultés avec le stockage, le démarrage de Wiki.js et la synchronisation avec Argo CD.

## 1. Problème de provisionnement du PVC de sauvegarde

Le PVC de sauvegarde restait dans l'état Pending à cause du mode WaitForFirstConsumer de la StorageClass local-path.

Argo CD attendait que le PVC soit disponible avant de poursuivre le déploiement.

J'ai ajouté un Job d'initialisation utilisant le PVC afin de déclencher le provisionnement du volume.

Après cette correction, la synchronisation a pu se terminer correctement.

## 2. Problème d'initialisation de Wiki.js en production

Lors de la première installation, les deux réplicas Wiki.js ont rencontré un problème pendant l'initialisation de la base PostgreSQL.

J'ai temporairement réduit le nombre de réplicas à un dans le fichier values-prod.yaml.

Une réparation manuelle de la base PostgreSQL a également été nécessaire. J'ai effectué une sauvegarde avant cette intervention et conservé l'ancienne base.

Après avoir terminé l'installation de Wiki.js, j'ai rétabli les deux réplicas et activé le mode HA dans Git.

La production a ensuite retrouvé son fonctionnement normal avec Argo CD.

---

# Partie 4 — Améliorations pour une vraie production

Pour une vraie production, je proposerais les améliorations suivantes :

- Sécuriser les Secrets avec Sealed Secrets ou HashiCorp Vault.
- Stocker les sauvegardes en dehors du cluster.
- Mettre en place une base PostgreSQL en haute disponibilité.
- Utiliser un stockage persistant résistant à la perte d'un nœud.
- Configurer HTTPS avec des certificats valides.
- Mettre en place une supervision avec Prometheus et Grafana.
- Automatiser la reconstruction du socle Kubernetes.
- Tester régulièrement les procédures de restauration.

---

# Conclusion générale

Ce TP m'a permis de mettre en pratique Kubernetes, Helm, Argo CD et les principes GitOps.

J'ai appris à déployer une application avec deux environnements distincts, à gérer les ressources Kubernetes, à sécuriser les accès à PostgreSQL et à mettre en place des sauvegardes.

Les cinq scénarios d'exploitation m'ont permis de mieux comprendre la gestion des incidents, la détection des dérives, les corrections avec Git et les limites de la reconstruction automatique.

J'ai également compris que GitOps permet de gérer l'infrastructure et les applications, mais que les données persistantes nécessitent une stratégie de sauvegarde et de restauration indépendante.

---

**Dépôt GitHub :** https://github.com/abdel-malek-oug/Tp-weekend-g35

**Documentation de déploiement :** [README.md](README.md)

**Projet réalisé dans le cadre de la formation DevOps G35.**
