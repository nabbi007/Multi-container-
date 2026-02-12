# Multi-Container Flask + MySQL on EC2

Two-tier containerized application deployed with Docker Compose:
- `web`: Flask API
- `db`: MySQL 8

## Repository Contents

```text
multi-container/
├── docker-compose.yml
├── web/
│   ├── Dockerfile
│   ├── app.py
│   └── requirements.txt
├── db/
│   └── init.sql
├── build-push.sh
├── provision-ec2.sh
├── deploy-ec2.sh
├── cleanup-ec2.sh
├── manage.sh
└── test.sh
```

## Stack

- Docker Engine v25+
- Docker Compose v2+
- Flask (Python 3.11)
- MySQL 8.0
- AWS EC2 (Amazon Linux 2, `t3.micro`)

## Services

- `web`
  - Image: `${DOCKERHUB_USERNAME}/multi-container-flask:latest`
  - Port mapping: `5000:5000`
  - Depends on healthy MySQL service
- `db`
  - Image: `mysql:8.0`
  - Database seeded from `db/init.sql`
  - Persistent volume: `db-data`

## Environment Variables

- `DOCKERHUB_USERNAME` (required for build/push and deploy)
- `DB_HOST=db`
- `DB_USER=appuser`
- `DB_PASSWORD=apppass`
- `DB_NAME=appdb`

## End-to-End Workflow

### 1) Build and push the web image

```bash
export DOCKERHUB_USERNAME=your_dockerhub_username
./build-push.sh
```

### 2) Provision EC2

```bash
./provision-ec2.sh
```

Generated file:
- `ec2-details.txt` with `INSTANCE_ID`, `PUBLIC_IP`, and `REGION`

### 3) Copy deployment files to EC2

```bash
source ec2-details.txt
scp -i multi-container-key.pem docker-compose.yml ec2-user@${PUBLIC_IP}:~/
scp -i multi-container-key.pem -r db ec2-user@${PUBLIC_IP}:~/
scp -i multi-container-key.pem deploy-ec2.sh ec2-user@${PUBLIC_IP}:~/
```

### 4) Deploy on EC2

```bash
ssh -i multi-container-key.pem ec2-user@${PUBLIC_IP}
export DOCKERHUB_USERNAME=your_dockerhub_username
./deploy-ec2.sh
```

### 5) Verify

```bash
# On EC2
curl http://127.0.0.1:5000/
curl http://127.0.0.1:5000/health
curl http://127.0.0.1:5000/users

# From local machine
curl http://${PUBLIC_IP}:5000/
```

Expected:
- `/` returns running status JSON
- `/health` returns healthy DB status JSON
- `/users` returns seeded users from MySQL

### 6) Cleanup

```bash
# Remove app containers and volumes on EC2
docker-compose down --volumes

# Optionally terminate EC2 from local machine
./cleanup-ec2.sh
```

## Evidence Checklist (Submission)

- `docker-compose.yml`
- `web/app.py`
- `web/requirements.txt`
- `db/init.sql`
- Screenshot of:
  - `docker-compose ps`
  - `curl http://127.0.0.1:5000/`
  - `curl http://127.0.0.1:5000/health`
  - `curl http://127.0.0.1:5000/users`
  - Browser access on `http://<PUBLIC_IP>:5000`
- Cleanup proof:
  - `docker-compose down --volumes`

## Notes

- Docker Compose may show: `the attribute version is obsolete`. This is a warning and does not block deployment.
- Do not commit secrets (`.pem`, tokens, account passwords) to a public repository.
