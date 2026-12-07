# DevOps Build -- Automated CI/CD Deployment

A DevOps implementation that packages a prebuilt React application with
Docker and Nginx, publishes development and production images to Docker
Hub, and automates build and production deployment through Jenkins and
GitHub webhooks. The production application runs on AWS EC2 and is
monitored using Uptime Kuma.

## Project links

  ------------------------------------------------------------------------------------------
  Resource                            URL
  ----------------------------------- ------------------------------------------------------
  GitHub repository                   https://github.com/gansan132/devops-build

  Production application              http://16.113.47.112/

  Jenkins                             http://16.113.47.112:8080/

  Uptime Kuma                         http://16.113.47.112:3002

  Development Docker Hub image        https://hub.docker.com/r/sangan132/devops-build-dev

  Production Docker Hub image         https://hub.docker.com/r/sangan132/devops-build-prod
  ------------------------------------------------------------------------------------------

> **Note:** These URLs use the EC2 public IP recorded during
> implementation. If the instance is assigned a different public IP,
> update the links and the GitHub webhook destination. Restrict access
> to Jenkins, Uptime Kuma, and SSH using appropriate network rules; do
> not expose administrative interfaces publicly.

## Project objectives

-   Serve the prebuilt React application using Nginx in a Docker
    container.
-   Maintain separate `dev` and `main` Git branches for development and
    production.
-   Build and publish development images automatically when changes are
    pushed to `dev`.
-   Build, publish, and deploy production images automatically when
    changes reach `main`.
-   Verify production deployment using an HTTP health check.
-   Attempt rollback to the previously running image if a new production
    deployment fails its health check.
-   Monitor production availability with Uptime Kuma.

## Architecture

``` text
Developer
   |
   | Push to dev
   v
GitHub dev branch
   |
   | Webhook
   v
Jenkins: devops-build-dev
   |-- Validate project files
   |-- Build Docker image
   `-- Push numbered tag and latest
          |
          v
   Docker Hub: devops-build-dev


Developer
   |
   | Merge / push to main
   v
GitHub main branch
   |
   | Webhook
   v
Jenkins: devops-build-prod
   |-- Validate project files
   |-- Build production image
   |-- Push numbered tag and latest
   |-- Deploy production container to EC2
   `-- HTTP health check; attempt rollback on failure
          |
          v
   Docker Hub: devops-build-prod
          |
          v
   AWS EC2 – Nginx container on port 80
          |
          v
   Production React application

Uptime Kuma monitors the production HTTP URL.
```

## Technology stack

-   **Cloud:** AWS EC2
-   **Operating system:** Ubuntu 24.04 LTS
-   **Containerization:** Docker, Docker Compose
-   **Web server:** Nginx
-   **Source control:** Git, GitHub
-   **CI/CD:** Jenkins Pipeline and GitHub webhook
-   **Image registry:** Docker Hub
-   **Monitoring:** Uptime Kuma
-   **AWS Region:** `ap-south-2`

## Repository structure

``` text
devops-build/
├── build/                  # Prebuilt React static application files
├── nginx/
│   └── default.conf        # Nginx configuration
├── scripts/
│   ├── build.sh            # Local Docker image build script
│   └── deploy.sh           # Local Docker Compose deployment script
├── Dockerfile
├── docker-compose.yml
├── .dockerignore
├── .gitignore
├── Jenkinsfile             # Development CI pipeline
└── Jenkinsfile.prod        # Production CI/CD pipeline
```

The repository contains the prebuilt React `build/` output. It does not
contain the original React source project or a frontend package
manifest.

## Branching strategy

  ------------------------------------------------------------------------------
  Branch            Purpose           Jenkins job           Pipeline file
  ----------------- ----------------- --------------------- --------------------
  `dev`             Development       `devops-build-dev`    `Jenkinsfile`
                    integration                             

  `main`            Production        `devops-build-prod`   `Jenkinsfile.prod`
                    release                                 
  ------------------------------------------------------------------------------

Typical workflow:

``` bash
# Work on development
git checkout dev
git pull origin dev

# Make and commit your changes
git add .
git commit -m "Describe your change"
git push origin dev

# Promote changes to production
git checkout main
git pull origin main
git merge dev
git push origin main
```

A push to `dev` triggers the development pipeline. A push or merge to
`main` triggers the production pipeline.

## Docker image repositories

  Image                           Visibility   Purpose
  ------------------------------- ------------ --------------------
  `sangan132/devops-build-dev`    Public       Development builds
  `sangan132/devops-build-prod`   Private      Production builds

Each pipeline publishes an image tagged with the Jenkins build number
and also updates the `latest` tag. Use numbered tags when identifying a
specific build or release.

## Jenkins pipelines

### Development pipeline

Jenkins job: `devops-build-dev`

1.  Checks out the `dev` branch.
2.  Validates required files, including `Dockerfile`,
    `nginx/default.conf`, and `build/index.html`.
3.  Builds the Docker image.
4.  Logs in to Docker Hub using a Jenkins credential.
5.  Pushes the build-number tag and `latest` tag to
    `sangan132/devops-build-dev`.

### Production pipeline

Jenkins job: `devops-build-prod`

1.  Checks out the `main` branch.
2.  Validates the required project files.
3.  Builds the production Docker image.
4.  Pushes the build-number tag and `latest` tag to
    `sangan132/devops-build-prod`.
5.  Saves the currently deployed image ID for rollback.
6.  Replaces the production container on host port `80`.
7.  Checks the application response with `curl`.
8.  Attempts to restore the previous image if the new deployment fails.

The rollback implementation is a basic single-container recovery
mechanism. It is not a zero-downtime rolling deployment.

## GitHub webhook

Configure a GitHub repository webhook to notify Jenkins about push
events.

``` text
http://<JENKINS-HOST>:8080/github-webhook/
```

In this implementation, the Jenkins webhook endpoint used the EC2 public
IP recorded above. Configure the Jenkins jobs with **GitHub hook trigger
for GITScm polling** enabled and select the appropriate branch and
pipeline script path.

For production use, protect Jenkins with HTTPS and appropriate
authentication/network restrictions. Configure webhook secrets and TLS
verification where supported by the deployment. Do not publish
credentials or tokens in this repository.

## Run locally on the EC2 host

From the project directory:

``` bash
cd /home/ubuntu/projects/devops-build

# Build the local image
chmod +x scripts/build.sh scripts/deploy.sh
./scripts/build.sh v1

# Deploy using Docker Compose
./scripts/deploy.sh

# Verify the HTTP response and container
curl -I http://localhost/
docker compose ps
```

The Compose configuration maps host port `80` to container port `80`.
The production Jenkins pipeline also uses host port `80`; do not run a
separate Compose deployment on that port while the production container
is active.

## Useful verification commands

``` bash
# List running containers
docker ps

# Inspect production container status and health
sudo -u jenkins docker inspect devops-build-prod \
  --format 'Image: {{.Config.Image}} | Status: {{.State.Status}} | Health: {{.State.Health.Status}}'

# Test the production HTTP endpoint from the EC2 host
curl -I http://localhost/

# View production container logs
sudo -u jenkins docker logs --tail=50 devops-build-prod

# Check Uptime Kuma container
docker ps --filter name=uptime-kuma
docker logs --tail=50 uptime-kuma

# Check Docker service
sudo systemctl status docker
```

## Uptime Kuma monitoring

Uptime Kuma is deployed in Docker with a persistent volume. The
production monitor checks:

-   **Monitor name:** `DevOps Build Production`
-   **Type:** HTTP(s)
-   **URL:** `http://16.113.47.112/`
-   **Interval:** 60 seconds
-   **Retries:** 2
-   **Timeout:** 10 seconds

Open the dashboard at `http://16.113.47.112:3002`. Notification
integrations were intentionally not configured for this project.
Restrict access to the monitoring dashboard to trusted IP addresses.

## Security considerations

-   Store Docker Hub credentials in Jenkins Credentials, not in source
    files.
-   Use a limited-scope Docker Hub token for CI/CD and a read-only
    credential for production image pulls where applicable.
-   Never commit private keys, passwords, access tokens, `.env` files,
    or other secrets.
-   Restrict SSH and administrative web interfaces to trusted source IP
    addresses.
-   Use HTTPS and authentication for Jenkins and monitoring interfaces
    in a production environment.
-   Review Docker Hub repository visibility and access permissions
    before publishing.
-   Rotate credentials if they are accidentally exposed.

## Evidence captured

The implementation evidence includes screenshots for:

-   AWS EC2 instance running
-   Jenkins development pipeline success
-   Jenkins production pipeline success
-   GitHub webhook successful delivery
-   GitHub repository branches
-   Docker Hub development repository and tags
-   Docker Hub production repository and tags
-   Production application in the browser
-   Uptime Kuma production monitor

## Project outcome

This project demonstrates a practical CI/CD workflow for a containerized
web application: Git branch-based automation, Docker image creation and
publishing, Jenkins pipeline execution, automated production deployment
to AWS EC2, HTTP health verification, basic rollback, and availability
monitoring.

------------------------------------------------------------------------

**Maintainer:** `gansan132`\
**Repository:** https://github.com/gansan132/devops-build
