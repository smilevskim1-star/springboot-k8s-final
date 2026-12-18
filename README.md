# Spring Boot + MySQL on Minikube with Jenkins and Nexus

DevOps final project. A Spring Boot "hello world" web app that connects to MySQL, deployed on Minikube together with Jenkins and Nexus. Jenkins checks out this repo, builds the JAR and pushes it to Nexus.

GitHub repository: `https://github.com/smilevskim1-star/springboot-k8s-final`

## Files and tasks

| Task | File |
|---|---|
| Spring Boot app that connects to MySQL | `pom.xml`, `src/`, `Dockerfile` |
| Jenkins Deployment | `k8s/jenkins-deployment.yaml` |
| Nexus Deployment | `k8s/nexus-deployment.yaml` |
| MySQL Deployment | `k8s/mysql-deployment.yaml` |
| ConfigMap for MySQL username and password | `k8s/mysql-configmap.yaml` |
| Jenkinsfile (checkout, build JAR, push to Nexus) | `Jenkinsfile` |
| Webapp Deployment | `k8s/webapp-deployment.yaml` |
| PersistentVolumes | `k8s/pv.yaml` |
| PersistentVolumeClaims | `k8s/pvc.yaml` |
| Services | `k8s/service.yaml` |
| Startup and deployment script | `deploy.sh` |

## Images

| Component | Image | Service name : port | NodePort |
|---|---|---|---|
| Webapp | `springboot-webapp:1.0` (built into Minikube by `deploy.sh`) | `webapp-service:8080` | 30090 |
| MySQL | `mysql:8.4` | `mysql-service:3306` | none (cluster only) |
| Jenkins | `jenkins/jenkins:lts-jdk21` | `jenkins:8080` | 30080 |
| Nexus | `sonatype/nexus3:latest` | `nexus:8081` | 30081 |

## Prerequisites

- Docker Desktop (running), with about 6 GB of memory available to it
- [Minikube](https://minikube.sigs.k8s.io/docs/start/) and [kubectl](https://kubernetes.io/docs/tasks/tools/)
- Git. On Windows, run every command below in **Git Bash** (or WSL).
- Java 17+ is only needed to run the app outside Kubernetes. The Docker image builds the JAR itself.

## Run the app locally (optional, uses in-memory H2)

```bash
./mvnw spring-boot:run
curl http://localhost:8080/          # Hello World from Spring Boot!
curl http://localhost:8080/db        # {"connected":true,"databaseProduct":"H2 ..."}
```

## Deploy everything to Minikube

```bash
chmod +x deploy.sh
./deploy.sh
```

`deploy.sh` does the following:

1. Checks that `minikube`, `kubectl` and every YAML file are present.
2. Starts Minikube if it isn't running (`--driver=docker --cpus=4 --memory=6144`). You can override these with `MINIKUBE_CPUS` and `MINIKUBE_MEMORY`.
3. Builds the webapp image inside Minikube (`minikube image build -t springboot-webapp:1.0 .`).
4. Applies every YAML file in order: ConfigMap, PV, PVC, Services, MySQL, Jenkins, Nexus, webapp.
5. Waits for every rollout.
6. Checks that the ConfigMap exists, every PVC is Bound, every Deployment is ready and every Service has endpoints.
7. Calls the webapp from a temporary curl pod.

Nexus takes 2 to 5 minutes to start the first time.

## Apply and verify each file by hand

| File | Apply | Verify |
|---|---|---|
| mysql-configmap.yaml | `kubectl apply -f k8s/mysql-configmap.yaml` | `kubectl get configmap`, `kubectl describe configmap mysql-config` |
| pv.yaml | `kubectl apply -f k8s/pv.yaml` | `kubectl get pv` |
| pvc.yaml | `kubectl apply -f k8s/pvc.yaml` | `kubectl get pvc` (STATUS `Bound`) |
| service.yaml | `kubectl apply -f k8s/service.yaml` | `kubectl get svc`, `kubectl get endpoints` |
| mysql-deployment.yaml | `kubectl apply -f k8s/mysql-deployment.yaml` | `kubectl get pods -l app=mysql`, `kubectl logs deployment/mysql` |
| jenkins-deployment.yaml | `kubectl apply -f k8s/jenkins-deployment.yaml` | `kubectl get pods -l app=jenkins`, `kubectl logs deployment/jenkins` |
| nexus-deployment.yaml | `kubectl apply -f k8s/nexus-deployment.yaml` | `kubectl get pods -l app=nexus`, `kubectl logs deployment/nexus` |
| webapp-deployment.yaml | `kubectl apply -f k8s/webapp-deployment.yaml` | `kubectl get pods -l app=webapp`, `kubectl logs deployment/webapp` |

Overall status: `kubectl get configmap,pv,pvc,deployments,pods,svc`

Check that the database user works inside MySQL:

```bash
kubectl exec deployment/mysql -- sh -c 'MYSQL_PWD="$MYSQL_PASSWORD" mysql -u "$MYSQL_USER" "$MYSQL_DATABASE" -e "SELECT 1; SHOW TABLES;"'
```

## Open the apps

Run each port-forward in its own terminal (press Ctrl+C to stop it):

| App | Command | URL |
|---|---|---|
| Webapp | `kubectl port-forward service/webapp-service 8080:8080` | http://localhost:8080/ and http://localhost:8080/db |
| Jenkins | `kubectl port-forward service/jenkins 8083:8080` | http://localhost:8083/ |
| Nexus | `kubectl port-forward service/nexus 8081:8081` | http://localhost:8081/ |

`minikube service webapp-service --url` also works.

### Test the webapp against MySQL

With the webapp port-forward running:

```bash
curl http://localhost:8080/
curl http://localhost:8080/db                     # databaseProduct should say MySQL 8.4...
curl -X POST http://localhost:8080/api/messages -H 'Content-Type: application/json' -d '{"content":"hello from k8s"}'
curl http://localhost:8080/api/messages
kubectl exec deployment/mysql -- sh -c 'MYSQL_PWD="$MYSQL_PASSWORD" mysql -u "$MYSQL_USER" "$MYSQL_DATABASE" -e "SELECT * FROM messages;"'
```

The row returned by the last command should match the one created by the POST request. That shows the webapp wrote it to MySQL.

## Nexus setup (once)

1. Get the initial password: `kubectl exec deployment/nexus -- cat /nexus-data/admin.password`
2. Sign in at http://localhost:8081 as `admin` and finish the setup wizard, which asks for a new password. Enable anonymous access if you want to browse without signing in.
3. Use the built-in `maven-snapshots` repository. The project version is `0.0.1-SNAPSHOT`, so you don't need to create a repository.

## Jenkins setup (once)

1. Get the initial password: `kubectl exec deployment/jenkins -- cat /var/jenkins_home/secrets/initialAdminPassword`
2. Open http://localhost:8083, choose **Install suggested plugins**, then create your admin user.
3. **Manage Jenkins > Credentials > System > Global credentials > Add Credentials**
   - Kind: *Username with password*
   - ID: `nexus-credentials`
   - Username: `admin`, Password: your new Nexus password
4. **New Item > Pipeline**, named `springboot-k8s-final`
   - Definition: *Pipeline script from SCM*, SCM: *Git*
   - Repository URL: your GitHub repo URL
   - Branch: `*/main`, Script Path: `Jenkinsfile`
5. Click **Build Now**. The stages are Checkout > Test > Build JAR > Archive JAR > Push to Nexus > Verify in Nexus.
6. In Nexus, go to **Browse > maven-snapshots > com/example/springboot-k8s-final** to see the uploaded JAR.

Jenkins reaches Nexus at `http://nexus:8081` through the Kubernetes Service DNS name.

## Clean up

```bash
kubectl delete -f k8s/
minikube stop            # or: minikube delete
```

## Troubleshooting

- **Pod stuck in Pending:** run `kubectl describe pod <name>`. The usual cause is not enough memory, so start Minikube with more (`minikube delete && MINIKUBE_MEMORY=8192 ./deploy.sh`).
- **Webapp in CrashLoopBackOff:** run `kubectl logs deployment/webapp`. MySQL may still be initializing. The pod restarts by itself.
- **MySQL password changed but login fails:** MySQL only reads the ConfigMap on an empty data directory. Reset it with `kubectl delete -f k8s/mysql-deployment.yaml && minikube ssh -- sudo rm -rf /data/mysql`, then run `./deploy.sh` again.
- **Git Bash turns `/var/...` into `C:/Program Files/Git/var/...`:** prefix the command with `MSYS_NO_PATHCONV=1`.
- **`./mvnw: /bin/sh^M: bad interpreter` in Jenkins:** the file was committed with Windows line endings. `.gitattributes` prevents this. Run `git add --renormalize .` and commit again.
