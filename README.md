
# TP Week-end G35 — Mise en production d'un wiki interne en GitOps

**Auteur :** Abdel Malek  
**Formation :** DevOps — G35  
**Ticket :** PLAT-412  
**Dépôt GitHub :** https://github.com/abdel-malek-oug/Tp-weekend-g35

---

## 1. Présentation du projet

Dans le cadre de ma formation DevOps G35, j'ai réalisé un projet de mise en production d'un wiki interne en suivant une approche GitOps.

L'objectif est de remplacer les documents Word partagés par une plateforme centralisée permettant à l'équipe Documentation de consulter et de gérer ses procédures internes.

La solution utilise Wiki.js pour la gestion des pages et PostgreSQL pour le stockage des données. Les applications sont déployées sur Kubernetes avec Helm et Argo CD.

Deux environnements sont disponibles :

- Staging : environnement de test et de validation.
- Production : environnement destiné aux utilisateurs.

Git constitue la source de vérité pour les configurations applicatives.

---

## 2. Objectifs

- Séparer les environnements staging et production.
- Créer des charts Helm réutilisables.
- Déployer PostgreSQL avec un stockage persistant.
- Déployer Wiki.js avec deux réplicas en production.
- Automatiser les déploiements avec Argo CD.
- Sécuriser les mots de passe avec les Secrets Kubernetes.
- Limiter les accès réseau à PostgreSQL.
- Mettre en place des sauvegardes automatiques en production.
- Tester plusieurs scénarios d'incidents et de restauration.

---

## 3. Technologies utilisées

| Technologie | Utilisation |
|---|---|
| Kubernetes | Orchestration des conteneurs |
| Helm | Création et paramétrage des manifests Kubernetes |
| Argo CD | Déploiement GitOps |
| ApplicationSet | Génération des applications staging et production |
| AppProject | Restrictions de déploiement |
| Wiki.js | Gestion du wiki interne |
| PostgreSQL | Stockage des données |
| Ingress NGINX | Accès aux applications |
| Calico | Gestion du réseau et des NetworkPolicies |
| Local Path Provisioner | Provisionnement dynamique du stockage |
| Git et GitHub | Versionnement des configurations |
| OpenSSL | Génération des mots de passe |

---

## 4. Architecture de la plateforme

Le cluster Kubernetes est composé d'un nœud master et d'un nœud worker.

Le dépôt GitHub contient les configurations Kubernetes, les charts Helm et les configurations Argo CD.

Argo CD récupère les configurations depuis GitHub et déploie les applications dans les namespaces correspondants.

```mermaid
flowchart TD
    G[Depot GitHub] --> A[Argo CD]
    A --> P[AppProject wiki]
    P --> AS[ApplicationSet wiki]

    AS --> ST[Application wiki-staging]
    AS --> PR[Application wiki-prod]

    U[Utilisateurs] --> I[Ingress NGINX]

    subgraph S[Namespace wiki-staging]
        WS[Wiki.js - 1 replica]
        DBS[PostgreSQL]
        PVCS[PVC 1 Gi]
        SS[Secret wiki-db]
        NPS[NetworkPolicy]
        WS --> DBS
        DBS --> PVCS
        SS --> WS
        SS --> DBS
        NPS -. Filtrage .-> DBS
    end

    subgraph PROD[Namespace wiki-prod]
        WP[Wiki.js - 2 replicas HA]
        DBP[PostgreSQL]
        PVCP[PVC 3 Gi]
        SP[Secret wiki-db]
        NPP[NetworkPolicy]
        CJ[CronJob de sauvegarde]
        B[PVC sauvegarde 2 Gi]
        WP --> DBP
        DBP --> PVCP
        SP --> WP
        SP --> DBP
        NPP -. Filtrage .-> DBP
        CJ --> DBP
        CJ --> B
    end

    ST --> WS
    ST --> DBS
    PR --> WP
    PR --> DBP
    PR --> CJ

    I --> WS
    I --> WP
```

Chaque environnement possède ses propres ressources, son Secret PostgreSQL, son stockage et sa configuration réseau.

---

## 5. Comparaison des environnements

| Paramètre | Staging | Production |
|---|---|---|
| Namespace | wiki-staging | wiki-prod |
| Réplicas Wiki.js | 1 | 2 |
| Mode HA | Désactivé | Activé |
| Réplicas PostgreSQL | 1 | 1 |
| Stockage PostgreSQL | 1 Gi | 3 Gi |
| Sauvegarde | Désactivée | Activée |
| Fréquence de sauvegarde | - | Tous les jours à 2 h |
| Rétention configurée | - | 7 jours |
| PVC de sauvegarde | - | 2 Gi |
| Synchronisation Argo CD | Automatique | Manuelle |
| Prune automatique | Activé | Désactivé |
| SelfHeal | Activé | Désactivé |
| NetworkPolicy | Activée | Activée |
| Adresse | wiki-staging.tp.local | wiki.tp.local |

La NetworkPolicy est désactivée par défaut dans le chart et activée dans les fichiers de valeurs des deux environnements après validation du scénario S1.

---

## 6. Organisation du dépôt

```text
Tp-weekend-g35/
├── .gitignore
├── README.md
├── REPONSES.md
├── platform/
│   └── namespaces.yaml
├── charts/
│   ├── postgresql/
│   │   ├── Chart.yaml
│   │   ├── values.yaml
│   │   └── templates/
│   │       ├── _helpers.tpl
│   │       ├── configmap.yaml
│   │       ├── service.yaml
│   │       └── statefulset.yaml
│   └── wiki-platform/
│       ├── Chart.yaml
│       ├── Chart.lock
│       ├── values.yaml
│       ├── values-staging.yaml
│       ├── values-prod.yaml
│       ├── values.schema.json
│       └── templates/
│           ├── _helpers.tpl
│           ├── configmap.yaml
│           ├── deployment.yaml
│           ├── service.yaml
│           ├── ingress.yaml
│           ├── pvc.yaml
│           ├── cronjob.yaml
│           ├── job.yaml
│           └── networkpolicy.yaml
└── argocd/
    ├── appproject.yaml
    └── applicationset.yaml
```

- `platform/` : configuration du socle Kubernetes.
- `charts/postgresql/` : chart Helm réutilisable pour PostgreSQL.
- `charts/wiki-platform/` : chart principal de la plateforme.
- `argocd/` : configuration GitOps.
- `README.md` : documentation de déploiement.
- `REPONSES.md` : réponses aux questions et scénarios d'exploitation.

---

## 7. Prérequis

Avant de déployer le projet, il faut disposer des éléments suivants :

- Un cluster Kubernetes fonctionnel.
- La commande kubectl configurée.
- Helm installé.
- Argo CD installé et accessible.
- La CLI Argo CD.
- Un contrôleur Ingress NGINX.
- Une StorageClass par défaut.
- Un CNI compatible avec les NetworkPolicies, comme Calico.
- Git et OpenSSL.

### 7.1. Vérification du cluster

```bash
kubectl get nodes
```

Les nœuds doivent être dans l'état Ready.

### 7.2. Vérification de Helm

```bash
helm version
```

### 7.3. Vérification d'Argo CD

```bash
kubectl get pods -n argocd
```

Les composants Argo CD doivent être opérationnels.

### 7.4. Vérification de l'Ingress

```bash
kubectl get ingressclass
```

La classe nginx doit être disponible.

### 7.5. Vérification du CNI

```bash
kubectl get pods -n kube-system | grep -i calico
```

Calico permet d'appliquer les règles NetworkPolicy utilisées dans ce projet.

### 7.6. Vérification du stockage

```bash
kubectl get storageclass
```

Si aucune StorageClass n'est disponible, installer Local Path Provisioner :

```bash
kubectl apply -f https://raw.githubusercontent.com/rancher/local-path-provisioner/master/deploy/local-path-storage.yaml
```

Définir local-path comme StorageClass par défaut :

```bash
kubectl patch storageclass local-path \
  -p '{"metadata":{"annotations":{"storageclass.kubernetes.io/is-default-class":"true"}}}'
```

Vérifier son installation :

```bash
kubectl get storageclass
kubectl get pods -n local-path-storage
```

Dans ce projet, local-path utilise le mode WaitForFirstConsumer. Le volume est provisionné lorsqu'un Pod utilise le PVC.

Le stockage local est adapté à ce TP, mais il ne protège pas contre la perte d'un nœud.

---

## 8. Récupération du projet

Cloner le dépôt GitHub :

```bash
git clone https://github.com/abdel-malek-oug/Tp-weekend-g35.git
```

Accéder au projet :

```bash
cd Tp-weekend-g35
```

Vérifier la branche et le contenu du dépôt :

```bash
git branch
git status
ls
```

La branche utilisée pour le déploiement est main.

---

## 9. Lot 1 — Mise en place du socle Kubernetes

### 9.1. Création des namespaces, quotas et LimitRange

Le fichier `platform/namespaces.yaml` contient les ressources nécessaires aux deux environnements.

Appliquer le fichier :

```bash
kubectl apply -f platform/namespaces.yaml
```

Vérifier les namespaces :

```bash
kubectl get namespaces wiki-staging wiki-prod --show-labels
```

Vérifier les quotas :

```bash
kubectl get resourcequota -n wiki-staging
kubectl get resourcequota -n wiki-prod
```

Vérifier les LimitRange :

```bash
kubectl get limitrange -n wiki-staging
kubectl get limitrange -n wiki-prod
```

### 9.2. Quotas des environnements

| Ressource | Staging | Production |
|---|---|---|
| CPU demandé | 2 | 4 |
| Mémoire demandée | 2 Gi | 4 Gi |
| Limite mémoire | 4 Gi | 8 Gi |
| Stockage demandé | 5 Gi | 10 Gi |
| Nombre de PVC | 5 | 10 |
| Nombre de Pods | 10 | 20 |

Les quotas permettent de contrôler la consommation des ressources de chaque environnement.

Les LimitRange définissent des valeurs par défaut pour les conteneurs qui ne déclarent pas leurs ressources.

### 9.3. Création des Secrets PostgreSQL

Les mots de passe ne sont pas enregistrés dans Git.

Créer un Secret différent dans chaque namespace :

```bash
for ns in wiki-staging wiki-prod; do
  kubectl -n "$ns" create secret generic wiki-db \
    --from-literal=password="$(openssl rand -base64 24)"
done
```

Cette commande doit être exécutée lors d'une nouvelle installation, lorsque les Secrets n'existent pas encore.

Vérifier uniquement leur présence :

```bash
kubectl get secret wiki-db -n wiki-staging
kubectl get secret wiki-db -n wiki-prod
```

Les charts Helm utilisent le Secret wiki-db et la clé password pour récupérer le mot de passe PostgreSQL.

Il ne faut jamais afficher ou enregistrer les valeurs des mots de passe dans le dépôt Git.

Il ne faut pas non plus remplacer le Secret d'une base existante sans prévoir une modification du mot de passe PostgreSQL.

---

## 10. Lot 2 — Chart Helm PostgreSQL

Le chart PostgreSQL se trouve dans :

```text
charts/postgresql/
```

Il permet de déployer une base PostgreSQL indépendante et réutilisable.

Les principales ressources sont :

- Un StatefulSet avec un réplica.
- Un Service ClusterIP sur le port 5432.
- Une ConfigMap.
- Un volume persistant.
- Des sondes readiness et liveness.

Le StatefulSet permet de conserver une identité stable et d'associer un volume persistant au Pod PostgreSQL.

L'image utilisée est :

```text
postgres:16-alpine
```

Les paramètres suivants sont configurables :

- Utilisateur PostgreSQL.
- Nom de la base.
- Nom du Secret existant.
- Clé du mot de passe.
- Taille du stockage.
- StorageClass.
- Ressources CPU et mémoire.

### 10.1. Validation du chart PostgreSQL

Depuis la racine du projet :

```bash
helm lint charts/postgresql \
  --set auth.existingSecret=wiki-db
```

Générer les manifests sans déployer :

```bash
helm template test charts/postgresql \
  --set auth.existingSecret=wiki-db
```

Vérifier que le rendu échoue lorsque le Secret n'est pas renseigné :

```bash
helm template test charts/postgresql
```

La fonction required doit signaler que le Secret est obligatoire.

Ces commandes permettent de tester le chart sans installer directement PostgreSQL avec Helm.

---

## 11. Lot 3 — Chart Helm Wiki-platform

Le chart principal se trouve dans :

```text
charts/wiki-platform/
```

Il contient une dépendance locale vers le chart PostgreSQL.

La dépendance peut être activée ou désactivée avec le paramètre :

```yaml
postgresql:
  enabled: true
```

### 11.1. Fonctionnement du chart

Wiki.js est déployé avec l'image :

```text
ghcr.io/requarks/wiki:2.5
```

Le Deployment utilise les variables suivantes :

| Variable | Rôle |
|---|---|
| DB_TYPE | Type de base de données |
| DB_HOST | Adresse de PostgreSQL |
| DB_PORT | Port PostgreSQL |
| DB_USER | Utilisateur PostgreSQL |
| DB_NAME | Nom de la base |
| DB_PASS | Mot de passe issu du Secret |
| HA_ACTIVE | Activation du mode HA |

Un init container attend que PostgreSQL accepte les connexions avant de démarrer Wiki.js.

Les sondes readiness et liveness utilisent le chemin `/healthz`.

Un Service et un Ingress permettent d'accéder au wiki.

### 11.2. Mise à jour des dépendances

Depuis la racine du projet :

```bash
cd charts/wiki-platform
helm dependency update
```

Le fichier Chart.lock permet de conserver les informations sur les dépendances.

Les archives Helm générées dans le sous-répertoire charts/ sont exclues du dépôt avec .gitignore.

### 11.3. Validation des deux environnements

```bash
helm lint . -f values-staging.yaml
helm lint . -f values-prod.yaml
```

Générer les manifests staging :

```bash
helm template wiki-staging . \
  -f values-staging.yaml
```

Générer les manifests production :

```bash
helm template wiki-prod . \
  -f values-prod.yaml
```

Ces commandes permettent de vérifier les configurations avant le déploiement avec Argo CD.

### 11.4. Validation du fichier values.schema.json

Le fichier values.schema.json permet de contrôler les paramètres du chart.

Les règles concernent notamment :

- replicaCount : entier compris entre 1 et 5.
- image.tag : chaîne de caractères non vide.
- ingress.host : format du nom d'hôte.

Exemples de configurations incorrectes :

```bash
helm template test . --set replicaCount=deux
helm template test . --set replicaCount=6
helm template test . --set image.tag=""
helm template test . --set ingress.host=http://wiki.local
```

Ces commandes doivent retourner une erreur de validation.

### 11.5. Utilisation d'une base externe

Le chart permet également d'utiliser une base PostgreSQL externe.

Exemple de configuration :

```yaml
postgresql:
  enabled: false

externalDatabase:
  host: postgres.example.local
```

Les paramètres de connexion et le Secret doivent être adaptés à la base externe.

Si PostgreSQL est désactivé sans renseigner l'adresse externe, le rendu du chart doit échouer :

```bash
helm template test . --set postgresql.enabled=false
```

La configuration actuelle utilise PostgreSQL à l'intérieur du cluster.

### 11.6. Retour à la racine du projet

```bash
cd ../..
```

---

## 12. Lot 4 — Déploiement GitOps avec Argo CD

### 12.1. AppProject

Le fichier suivant définit les restrictions du projet wiki :

```text
argocd/appproject.yaml
```

L'AppProject autorise uniquement :

- Le dépôt GitHub du projet.
- Le cluster Kubernetes local.
- Le namespace wiki-staging.
- Le namespace wiki-prod.

Les ressources de niveau cluster sont interdites.

Les ResourceQuota et LimitRange sont également interdits aux applications du projet wiki, car ils sont gérés par l'équipe plateforme.

La détection des ressources orphelines est activée.

### 12.2. ApplicationSet

Le fichier suivant permet de générer automatiquement les deux applications :

```text
argocd/applicationset.yaml
```

Les applications générées sont :

- wiki-staging.
- wiki-prod.

Elles utilisent le même chart Helm avec des fichiers de valeurs différents.

En staging, la synchronisation automatique, prune et selfHeal sont activés.

En production, la synchronisation est manuelle pour permettre une vérification des changements avant leur déploiement.

### 12.3. Création des ressources Argo CD

Depuis la racine du projet :

```bash
kubectl apply -f argocd/appproject.yaml
kubectl apply -f argocd/applicationset.yaml
```

Vérifier les ressources :

```bash
kubectl get appproject,applicationset -n argocd
kubectl get applications -n argocd
```

### 12.4. Connexion à Argo CD

Dans mon environnement de formation, Argo CD est accessible à l'adresse :

```text
https://172.16.35.202:30843
```

Connexion avec la CLI :

```bash
argocd login 172.16.35.202:30843 \
  --username admin \
  --insecure
```

Le mot de passe doit être renseigné lors de la connexion.

L'adresse et le port doivent être adaptés si le projet est déployé sur un autre cluster.

L'option --insecure est utilisée uniquement dans le cadre du TP avec un certificat non reconnu.

### 12.5. Vérification des applications

```bash
argocd app list
```

L'application wiki-staging se synchronise automatiquement.

Pour attendre la fin de son déploiement :

```bash
argocd app wait wiki-staging \
  --sync --health --timeout 300
```

### 12.6. Synchronisation de la production

Vérifier les modifications avant le déploiement :

```bash
argocd app get wiki-prod --refresh
argocd app diff wiki-prod
```

Synchroniser la production :

```bash
argocd app sync wiki-prod
```

Attendre la fin du déploiement :

```bash
argocd app wait wiki-prod \
  --sync --health --timeout 300
```

Vérifier l'état final :

```bash
argocd app list
```

Résultat attendu :

| Application | Synchronisation | Santé |
|---|---|---|
| wiki-staging | Synced | Healthy |
| wiki-prod | Synced | Healthy |

Les déploiements applicatifs sont réalisés par Argo CD et non par helm install ou helm upgrade.

---

## 13. Ordre de déploiement

Les vagues de synchronisation Argo CD permettent de contrôler l'ordre de création des ressources.

### Vague 0

- Ressources PostgreSQL.
- ConfigMaps nécessaires.
- Services.
- PVC de sauvegarde en production.
- Job d'initialisation du PVC de sauvegarde.

### Vague 1

- Deployment Wiki.js.

### PostSync

- Job de test HTTP sur le chemin /healthz.

Le Job PostSync vérifie que Wiki.js répond après le déploiement.

Le Job d'initialisation du PVC de sauvegarde permet également de déclencher le provisionnement du volume avec le mode WaitForFirstConsumer, sans attendre l'exécution du CronJob à 2 h du matin.

---

## 14. Vérification des ressources Kubernetes

### 14.1. Environnement staging

```bash
kubectl get pods,svc,ingress,pvc -n wiki-staging
```

```bash
kubectl get deployment,statefulset -n wiki-staging
```

### 14.2. Environnement production

```bash
kubectl get pods,svc,ingress,pvc -n wiki-prod
```

```bash
kubectl get deployment,statefulset -n wiki-prod
```

### 14.3. Vérification des Jobs de test

```bash
kubectl get jobs -n wiki-staging
kubectl get jobs -n wiki-prod
```

Les Jobs de test doivent se terminer avec succès.

### 14.4. Vérification des NetworkPolicies

```bash
kubectl get networkpolicy -n wiki-staging
kubectl get networkpolicy -n wiki-prod
```

### 14.5. Vérification des sauvegardes

```bash
kubectl get cronjob,pvc -n wiki-prod
```

Le CronJob wiki-prod-backup doit être présent et le PVC de sauvegarde doit être dans l'état Bound.

---

## 15. Accès à Wiki.js

### 15.1. Configuration des noms d'hôtes

Vérifier l'adresse du contrôleur Ingress :

```bash
kubectl get svc -A | grep ingress
```

Dans mon environnement, l'adresse IP utilisée est :

```text
172.16.35.202
```

Ajouter les lignes suivantes dans le fichier hosts de la machine cliente :

```text
172.16.35.202 wiki-staging.tp.local
172.16.35.202 wiki.tp.local
```

Sous Linux, le fichier se trouve dans :

```text
/etc/hosts
```

Sous Windows, le fichier se trouve dans :

```text
C:\Windows\System32\drivers\etc\hosts
```

La modification du fichier hosts nécessite les droits administrateur.

### 15.2. Accès depuis le navigateur

Staging :

http://wiki-staging.tp.local:32400

Production :

http://wiki.tp.local:32400

Le port 32400 correspond au NodePort HTTP du contrôleur Ingress dans mon environnement de formation.

Les adresses et les ports doivent être adaptés selon la configuration du cluster.

### 15.3. Vérification HTTP

Staging :

```bash
curl -i -H "Host: wiki-staging.tp.local" \
  http://172.16.35.202/healthz
```

Production :

```bash
curl -i -H "Host: wiki.tp.local" \
  http://172.16.35.202/healthz
```

Résultat attendu :

```text
HTTP/1.1 200 OK
```

```json
{"ok":true}
```

---

## 16. Initialisation de Wiki.js

Lors du premier accès, Wiki.js affiche un écran d'installation.

Il faut renseigner :

- Une adresse e-mail administrateur.
- Un mot de passe administrateur.
- L'adresse du site.

Les comptes et mots de passe doivent être configurés en dehors du dépôt Git.

### 16.1. Initialisation du staging

Accéder à l'adresse du staging et terminer l'installation depuis le navigateur.

### 16.2. Initialisation de la production

Pour une nouvelle installation, il est préférable d'initialiser Wiki.js avec un seul réplica afin d'éviter que deux Pods tentent de configurer la base en même temps.

Avant la première synchronisation de la production, modifier temporairement les valeurs de production dans Git :

```yaml
replicaCount: 1
ha: false
```

Versionner la modification :

```bash
git add charts/wiki-platform/values-prod.yaml
git commit -m "fix(prod): initialise Wiki.js avec un replica"
git push
```

Vérifier le diff et synchroniser :

```bash
argocd app diff wiki-prod
argocd app sync wiki-prod
```

Terminer l'installation depuis le navigateur.

Une fois l'installation terminée, rétablir les valeurs finales :

```yaml
replicaCount: 2
ha: true
```

Versionner la modification :

```bash
git add charts/wiki-platform/values-prod.yaml
git commit -m "feat(prod): active le mode haute disponibilite"
git push
```

Vérifier et synchroniser la production :

```bash
argocd app diff wiki-prod
argocd app sync wiki-prod
```

Vérifier les deux réplicas :

```bash
kubectl get deployment wiki-prod -n wiki-prod
```

Résultat attendu :

```text
READY   UP-TO-DATE   AVAILABLE
2/2     2            2
```

Cette étape d'initialisation avec un seul réplica concerne uniquement une nouvelle installation. Elle n'est pas nécessaire si Wiki.js est déjà configuré.

### 16.3. Création des pages

Dans le wiki de production, créer une page d'accueil intitulée :

```text
Accueil
```

Créer ensuite une page intitulée :

```text
Procédure VPN
```

Avec le chemin :

```text
procedure-vpn
```

Cette page est utilisée pour le scénario de sauvegarde et de restauration S4.

---

## 17. Sécurité de la plateforme

### 17.1. Gestion des Secrets

Les mots de passe PostgreSQL sont générés avec OpenSSL et stockés dans les Secrets Kubernetes.

Les charts Helm référencent uniquement le nom du Secret et la clé utilisée.

Aucun mot de passe ne doit être enregistré dans Git.

### 17.2. Isolation réseau

La NetworkPolicy limite les connexions vers PostgreSQL aux Pods du même namespace portant le label :

```yaml
db-access: "true"
```

Les connexions sont autorisées sur le port TCP 5432.

Les Pods Wiki.js et les Pods de sauvegarde possèdent ce label.

La NetworkPolicy est activée dans les deux environnements :

```yaml
networkPolicy:
  enabled: true
```

Cette règle nécessite un CNI compatible, comme Calico.

### 17.3. Restrictions Argo CD

L'AppProject limite les destinations, les dépôts Git et les ressources autorisées.

Les ressources du socle plateforme restent gérées séparément.

L'AppProject ne remplace pas les permissions RBAC de Kubernetes.

---

## 18. Sauvegarde PostgreSQL

### 18.1. Sauvegarde automatique

Un CronJob est configuré en production pour sauvegarder PostgreSQL.

Configuration :

```yaml
backup:
  enabled: true
  schedule: "0 2 * * *"
  retentionDays: 7
```

La sauvegarde est réalisée avec pg_dump au format custom compressé.

Les fichiers sont enregistrés dans le PVC wiki-prod-backup.

La rétention configurée est de sept jours.

La planification utilise le fuseau horaire du contrôleur Kubernetes lorsqu'aucun fuseau horaire n'est explicitement défini.

### 18.2. Protection du PVC

Les annotations suivantes sont utilisées :

```yaml
helm.sh/resource-policy: keep
argocd.argoproj.io/sync-options: Prune=false,Delete=false
```

Elles permettent de protéger le PVC contre les opérations normales de suppression par Helm et Argo CD.

Elles ne protègent pas contre une suppression directe avec kubectl, la suppression du namespace ou une panne du stockage.

### 18.3. Déclenchement manuel d'une sauvegarde

Vérifier le CronJob :

```bash
kubectl get cronjob -n wiki-prod
```

Créer un Job à partir du CronJob :

```bash
kubectl -n wiki-prod create job \
  --from=cronjob/wiki-prod-backup \
  backup-manuel
```

Attendre la fin de la sauvegarde :

```bash
kubectl wait -n wiki-prod \
  --for=condition=complete job/backup-manuel \
  --timeout=120s
```

Vérifier le résultat :

```bash
kubectl get jobs -n wiki-prod
```

Le Job doit obtenir le statut Complete.

Si le Job backup-manuel existe déjà, utiliser un autre nom pour la nouvelle sauvegarde.

---

## 19. Procédure de restauration PostgreSQL

Cette procédure permet de restaurer la base de production après une perte de données.

Attention : la restauration concerne toute la base PostgreSQL. Les modifications réalisées depuis la sauvegarde peuvent être perdues.

### 19.1. Accéder au PVC de sauvegarde

Créer un Pod temporaire qui monte le PVC en lecture seule :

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

Attendre que le Pod soit prêt :

```bash
kubectl wait -n wiki-prod \
  --for=condition=Ready pod/backup-check \
  --timeout=120s
```

Afficher les fichiers disponibles :

```bash
kubectl exec -n wiki-prod backup-check -- ls -lh /backup
```

### 19.2. Vérification et récupération du fichier

Dans le scénario S4, le fichier généré était :

```text
wiki-2026-12-12-224118.dump
```

Pour une nouvelle restauration, remplacer ce nom par celui du fichier sélectionné.

Vérifier le contenu de l'archive :

```bash
kubectl exec -n wiki-prod backup-check -- \
  pg_restore -l /backup/wiki-2026-12-12-224118.dump
```

Créer un répertoire local sécurisé en dehors de Git :

```bash
mkdir -p ~/wiki-backups
chmod 700 ~/wiki-backups
```

Récupérer le fichier :

```bash
kubectl exec -n wiki-prod backup-check -- \
  cat /backup/wiki-2026-12-12-224118.dump \
  > ~/wiki-backups/wiki-S4.dump
```

Protéger le fichier :

```bash
chmod 600 ~/wiki-backups/wiki-S4.dump
```

Vérifier la lecture complète de l'archive :

```bash
kubectl exec -i -n wiki-prod wiki-prod-postgresql-0 -- \
  pg_restore -f /dev/null \
  < ~/wiki-backups/wiki-S4.dump
```

Vérifier le code retour :

```bash
echo $?
```

Le code retour attendu est 0.

### 19.3. Arrêt temporaire de Wiki.js

Vérifier l'état d'Argo CD :

```bash
argocd app list
```

Arrêter temporairement les réplicas Wiki.js :

```bash
kubectl -n wiki-prod scale deploy wiki-prod --replicas=0
```

Vérifier les Pods :

```bash
kubectl get pods -n wiki-prod
```

Attendre la disparition des deux Pods Wiki.js avant de continuer.

PostgreSQL doit rester en fonctionnement.

Cette intervention manuelle est limitée à l'opération de restauration du scénario S4.

### 19.4. Restauration de la base

```bash
kubectl exec -i -n wiki-prod wiki-prod-postgresql-0 -- \
  pg_restore -U wiki -d wiki \
  --clean --if-exists \
  --single-transaction --exit-on-error \
  < ~/wiki-backups/wiki-S4.dump
```

Vérifier le code retour :

```bash
echo $?
```

Le code retour attendu est 0.

Les options utilisées permettent de remplacer les objets de la base présents dans la sauvegarde et d'annuler la transaction en cas d'erreur.

En cas d'échec, analyser le message d'erreur avant de poursuivre.

### 19.5. Vérification des données restaurées

```bash
kubectl exec -n wiki-prod wiki-prod-postgresql-0 -- \
  psql -U wiki -d wiki \
  -c "SELECT id, path, title FROM pages;"
```

La page Procédure VPN doit être présente si elle existait au moment de la sauvegarde.

### 19.6. Remise en service de la production

Synchroniser Argo CD pour rétablir les deux réplicas définis dans Git :

```bash
argocd app sync wiki-prod
```

Vérifier les ressources :

```bash
kubectl get pods -n wiki-prod
argocd app list
```

Vérifier également la page depuis le navigateur :

http://wiki.tp.local:32400/en/procedure-vpn

Supprimer le Pod temporaire :

```bash
kubectl delete pod backup-check -n wiki-prod
```

Conserver la copie de sauvegarde dans un emplacement sécurisé, en dehors du dépôt Git.

---

## 20. Gestion des évolutions avec GitOps

Les modifications applicatives doivent être réalisées dans les fichiers versionnés dans Git.

### 20.1. Modification du staging

Modifier le fichier :

```text
charts/wiki-platform/values-staging.yaml
```

Valider le chart :

```bash
helm lint charts/wiki-platform \
  -f charts/wiki-platform/values-staging.yaml
```

Versionner les modifications :

```bash
git add charts/wiki-platform/values-staging.yaml
git commit -m "feat(staging): modifie la configuration"
git push
```

Argo CD détecte les changements et synchronise automatiquement le staging.

Vérifier le résultat :

```bash
argocd app get wiki-staging --refresh
argocd app list
```

### 20.2. Promotion en production

Après validation du staging, appliquer les modifications nécessaires dans :

```text
charts/wiki-platform/values-prod.yaml
```

Valider le chart :

```bash
helm lint charts/wiki-platform \
  -f charts/wiki-platform/values-prod.yaml
```

Versionner les modifications :

```bash
git add charts/wiki-platform/values-prod.yaml
git commit -m "feat(prod): promotion apres validation staging"
git push
```

Vérifier les changements :

```bash
argocd app get wiki-prod --refresh
argocd app diff wiki-prod
```

Synchroniser manuellement :

```bash
argocd app sync wiki-prod
```

Cette méthode permet de tester les évolutions avant leur mise en production.

---

## 21. Lot 5 — Scénarios d'exploitation

Cinq scénarios permettent de tester le fonctionnement de la plateforme face aux incidents.

### S1 — Évolution et promotion staging vers production

Activation de la NetworkPolicy en staging, vérification du fonctionnement du wiki et des accès PostgreSQL, puis promotion en production.

La version du chart wiki-platform passe de 0.1.0 à 0.2.0.

### S2 — Déploiement d'une image inexistante

Modification du tag de l'image Wiki.js en staging avec la valeur 2.5-hotfix.

Le nouveau Pod ne peut pas récupérer l'image. L'ancien Pod continue de fonctionner grâce au RollingUpdate.

La correction est réalisée avec git revert.

### S3 — Modification manuelle et détection de dérive

Modification volontaire du nombre de réplicas en production et en staging.

En production, Argo CD détecte la dérive et nécessite une synchronisation manuelle.

En staging, selfHeal rétablit automatiquement la configuration définie dans Git.

### S4 — Sauvegarde et restauration

Déclenchement manuel d'une sauvegarde PostgreSQL, vérification du fichier, suppression volontaire de la page Procédure VPN et procédure de restauration.

Ce scénario permet de comprendre qu'Argo CD ne restaure pas les données applicatives.

### S5 — Suppression et reconstruction du staging

Suppression volontaire du namespace wiki-staging.

Argo CD détecte la disparition des ressources et affiche OutOfSync et Missing.

La reconstruction nécessite de recréer le socle plateforme et le Secret PostgreSQL, puis de synchroniser l'application.

Un nouveau volume PostgreSQL est créé. Les anciennes données ne sont pas récupérées en l'absence de sauvegarde.

Les commandes, les observations et les conclusions détaillées des cinq scénarios sont présentées dans le fichier :

[REPONSES.md](REPONSES.md)

---

## 22. Reconstruction du staging

En cas de suppression complète du namespace staging, il faut recréer les ressources du socle plateforme :

```bash
kubectl apply -f platform/namespaces.yaml
```

Recréer le Secret si celui-ci est absent :

```bash
kubectl -n wiki-staging create secret generic wiki-db \
  --from-literal=password="$(openssl rand -base64 24)"
```

Cette génération d'un nouveau mot de passe est adaptée au scénario S5, dans lequel la base et son volume ont été supprimés.

Synchroniser le staging :

```bash
argocd app sync wiki-staging
```

Vérifier les ressources :

```bash
kubectl get pods,pvc -n wiki-staging
argocd app list
```

Accéder au wiki :

http://wiki-staging.tp.local:32400

Si la base a été supprimée, Wiki.js doit être initialisé à nouveau.

La reconstruction de l'infrastructure ne signifie pas que les anciennes données ont été restaurées.

---

## 23. Commandes utiles de diagnostic

### Vérifier les applications Argo CD

```bash
argocd app list
```

### Vérifier les détails d'une application

```bash
argocd app get wiki-staging --refresh
argocd app get wiki-prod --refresh
```

### Comparer Git avec le cluster

```bash
argocd app diff wiki-staging
argocd app diff wiki-prod
```

### Vérifier les Pods

```bash
kubectl get pods -n wiki-staging
kubectl get pods -n wiki-prod
```

### Consulter les logs de Wiki.js

```bash
kubectl logs -n wiki-staging deploy/wiki-staging
```

```bash
kubectl logs -n wiki-prod \
  -l app.kubernetes.io/name=wiki-platform \
  --tail=100 --prefix
```

### Consulter les logs PostgreSQL

```bash
kubectl logs -n wiki-prod wiki-prod-postgresql-0
```

### Vérifier les événements Kubernetes

```bash
kubectl get events -n wiki-staging \
  --sort-by=.metadata.creationTimestamp
```

```bash
kubectl get events -n wiki-prod \
  --sort-by=.metadata.creationTimestamp
```

### Vérifier le stockage

```bash
kubectl get pvc -n wiki-staging
kubectl get pvc -n wiki-prod
kubectl get pv
```

### Vérifier l'historique Git

```bash
git log --oneline
```

---

## 24. Règles de gestion du projet

Les règles suivantes sont appliquées :

- Git reste la source de vérité.
- Les modifications applicatives sont versionnées.
- Les commits utilisent des messages explicites.
- Les mots de passe ne sont pas enregistrés dans Git.
- Les déploiements applicatifs passent par Argo CD.
- Les modifications sont testées en staging avant leur promotion.
- La production est synchronisée après vérification du diff.
- Les commandes kubectl apply sont réservées au socle et à la configuration de la plateforme.
- Les interventions manuelles liées aux incidents doivent être documentées.

Exemples de messages de commit :

```text
feat(platform): ajoute les namespaces, quotas et LimitRange
feat(chart): ajoute le chart PostgreSQL
feat(chart): ajoute le chart Wiki-platform
feat(argocd): ajoute AppProject wiki
fix(chart): initialise le PVC de sauvegarde
```

---

## 25. Difficultés rencontrées

Pendant ce TP, j'ai rencontré quelques difficultés avec le stockage, le démarrage de Wiki.js et la synchronisation avec Argo CD.

### 25.1. PVC de sauvegarde en attente

Le PVC de sauvegarde restait dans l'état Pending à cause du mode WaitForFirstConsumer.

J'ai ajouté un Job d'initialisation qui utilise le PVC afin de déclencher le provisionnement du volume avant le démarrage de Wiki.js.

### 25.2. Initialisation de Wiki.js en production

Le démarrage initial avec deux réplicas a provoqué un problème lors de l'installation de Wiki.js.

J'ai temporairement réduit le nombre de réplicas à un dans Git. Une réparation manuelle de la base PostgreSQL a également été nécessaire.

Après l'installation, j'ai rétabli les deux réplicas et le mode HA avec Argo CD.

Ces difficultés m'ont permis de mieux comprendre le fonctionnement de Kubernetes, du stockage persistant et de GitOps.

---

## 26. Limites et améliorations pour une vraie production

Cette plateforme est adaptée à un environnement de formation.

Pour une vraie production, plusieurs améliorations sont possibles :

- Utiliser Sealed Secrets ou HashiCorp Vault pour sécuriser les Secrets.
- Stocker les sauvegardes en dehors du cluster.
- Chiffrer les sauvegardes.
- Tester régulièrement la restauration des données.
- Mettre en place PostgreSQL en haute disponibilité.
- Utiliser un stockage résistant à la perte d'un nœud.
- Configurer HTTPS avec des certificats valides.
- Mettre en place une supervision avec Prometheus et Grafana.
- Automatiser la création des namespaces et du socle plateforme.
- Automatiser la restauration des données après un incident.

Wiki.js fonctionne avec deux réplicas en production, mais PostgreSQL possède un seul réplica. La haute disponibilité de toute la plateforme n'est donc pas garantie.

---

## 27. Documentation complémentaire

- [Réponses aux questions et scénarios d'exploitation](REPONSES.md)
- [Documentation Kubernetes](https://kubernetes.io/docs/)
- [Documentation Helm](https://helm.sh/docs/)
- [Documentation Argo CD](https://argo-cd.readthedocs.io/)
- [Documentation Wiki.js](https://docs.requarks.io/)
- [Documentation PostgreSQL](https://www.postgresql.org/docs/)

---

## 28. Conclusion

Ce projet m'a permis de mettre en pratique Kubernetes, Helm et Argo CD dans une approche GitOps.

J'ai mis en place deux environnements distincts avec des configurations adaptées, un stockage persistant, des règles de sécurité et un système de sauvegarde PostgreSQL.

Les scénarios d'exploitation m'ont permis de mieux comprendre la gestion des incidents, la détection des dérives, la correction des configurations avec Git et les limites de la reconstruction automatique.

Ce TP m'a également permis de comprendre l'importance du versionnement, de la sécurité et des sauvegardes dans la gestion d'une plateforme en production.

---

**Projet réalisé dans le cadre de la formation DevOps G35.**


