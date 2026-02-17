# Multi-Container Project Full Explanation (Reviewer Guide)

This document explains the whole project so you can present it in code review.

Scope covered:
- `README.md`
- `docker-compose.yml`
- `web/app.py`
- `web/Dockerfile`
- `web/requirements.txt`
- `db/init.sql`
- `build-push.sh`
- `provision-ec2.sh`
- `deploy-ec2.sh`
- `cleanup-ec2.sh`
- `manage.sh`
- `test.sh`

## 1. Project architecture

The project deploys a two-container app:
- `web` service: Flask API (Python 3.11), serves HTTP on port `5000`.
- `db` service: MySQL 8, persists data in volume `db-data`, initializes schema/data from `db/init.sql`.

Operational scripts:
- `build-push.sh`: builds and pushes the web image to DockerHub.
- `provision-ec2.sh`: provisions EC2, key pair, and security group.
- `deploy-ec2.sh`: installs Docker/Compose on EC2 and starts app.
- `cleanup-ec2.sh`: tears down cloud resources and local artifacts.
- `manage.sh`: local helper wrapper for compose operations.
- `test.sh`: local endpoint smoke tests.

## 2. End-to-end flow

1. Build and push image with `build-push.sh`.
2. Provision infra with `provision-ec2.sh`.
3. Copy deployment files to EC2.
4. Deploy on EC2 with `deploy-ec2.sh`.
5. Verify endpoints.
6. Cleanup with `cleanup-ec2.sh`.

## 3. File-by-file explanation (complete coverage)

Note on blank lines: in all files, blank lines are readability separators and have no runtime effect.

### `README.md` (1 to 133)

Purpose: user-facing project documentation and runbook.

- `1`: Project title.
- `3` to `5`: Intro summary of two-tier setup (`web` + `db`).
- `7`: Starts repository contents section.
- `9` to `24`: Shows expected repository tree.
- `26`: Starts stack section.
- `28` to `33`: Lists tech stack versions/targets.
- `34`: Starts services section.
- `36` to `44`: Documents `web` and `db` behavior and deployment assumptions.
- `45`: Starts environment variables section.
- `47` to `52`: Lists required variables for image and DB config.
- `53`: Starts workflow section.
- `55` to `60`: Build and push instructions.
- `62` to `70`: EC2 provisioning step and generated `ec2-details.txt`.
- `71` to `78`: SCP commands to move deployment assets to EC2.
- `80` to `86`: SSH + deploy commands on EC2.
- `88` to `98`: Verification commands (inside EC2 and remote).
- `100` to `104`: Expected endpoint behavior.
- `105` to `113`: Cleanup instructions.
- `115` to `129`: Submission/evidence checklist.
- `130`: Starts notes.
- `132` to `133`: Extra warnings (compose warning and secrets hygiene).

### `docker-compose.yml` (1 to 65)

Purpose: defines containers, networking, health checks, and runtime wiring.

- `1`: Compose spec version (`3.8`).
- `3`: Starts `services` map.
- `4`: Starts `web` service.
- `5`: Uses DockerHub image `${DOCKERHUB_USERNAME}/multi-container-flask:latest`.
- `6`: Assigns container name `flask-app`.
- `7` to `8`: Maps host `5000` to container `5000`.
- `9`: Starts environment variables for web service.
- `10` to `13`: DB connection details (host/user/password/database).
- `14`: Sets `FLASK_ENV=production`.
- `15`: Starts dependency configuration.
- `16` to `17`: Requires DB health before web starts.
- `18`: Restart policy `unless-stopped`.
- `19`: Starts web healthcheck config.
- `20`: Healthcheck command hits `/health`.
- `21` to `24`: Healthcheck intervals/timeouts/retries/start period.
- `25` to `26`: Connects `web` to `app-network`.
- `27`: Starts deploy resource limits for web.
- `28` to `31`: Caps web at `0.5` CPU and `512M` memory.
- `33`: Starts `db` service.
- `34`: Uses `mysql:8.0`.
- `35`: Assigns container name `mysql-db`.
- `36`: Starts DB environment block.
- `37`: Root password.
- `38`: Initial DB name.
- `39`: App DB user.
- `40`: App DB password.
- `41`: Starts volumes.
- `42`: Mounts init SQL as read-only init script.
- `43`: Mounts named volume for persistent MySQL data.
- `44`: Restart policy for DB.
- `45`: Starts DB healthcheck.
- `46`: Uses `mysqladmin ping` with root auth.
- `47` to `50`: DB healthcheck timing configuration.
- `51` to `52`: Connects DB to `app-network`.
- `53`: Starts DB resource limits.
- `54` to `57`: Caps DB at `0.5` CPU and `512M` memory.
- `58`: Forces `mysql_native_password` auth plugin compatibility.
- `60`: Starts named volumes declaration.
- `61`: Declares `db-data`.
- `63`: Starts networks declaration.
- `64` to `65`: Declares bridge network `app-network`.

### `web/app.py` (1 to 110)

Purpose: Flask API with pooled MySQL access and three routes.

- `1`: Imports Flask app helpers.
- `2`: Imports MySQL connector.
- `3`: Imports pooling utilities.
- `4`: Imports `os` for env vars.
- `5`: Imports `time` for retry sleep.
- `6`: Imports `logging`.
- `8`: Creates Flask application object.
- `10`: Starts logging setup comment.
- `11`: Sets global log level to `INFO`.
- `12`: Gets module logger.
- `14`: Starts DB pool config comment.
- `15`: Starts `db_config` dict.
- `16` to `19`: Reads DB settings from env, with defaults.
- `20`: Pool name (`mypool`).
- `21`: Pool size (`5` connections).
- `22`: Ends config dict.
- `24`: Initializes global `connection_pool` variable as `None`.
- `26`: Defines `init_db_pool()` initializer.
- `27`: Uses `global connection_pool`.
- `28`: Sets retry count to `5`.
- `29`: Loops retry attempts.
- `30`: Starts `try` block.
- `31`: Creates MySQL connection pool.
- `32`: Logs successful pool init.
- `33`: Returns `True` on success.
- `34`: Starts catch block.
- `35`: Logs retry warning with attempt number and error.
- `36`: Sleeps `5` seconds between retries.
- `37`: Logs pool init failure after retries.
- `38`: Returns `False` when all retries fail.
- `41`: Defines `ensure_db_pool()` guard.
- `42` to `43`: Returns `True` if pool already exists.
- `44`: Logs re-initialization attempt if pool absent.
- `45`: Calls initializer and returns result.
- `47`: Defines `get_db_connection()` helper.
- `48` to `49`: Raises runtime error if pool cannot initialize.
- `50`: Returns a pooled MySQL connection.
- `52`: Registers `after_request` hook.
- `53`: Defines security header function.
- `54`: Adds `X-Content-Type-Options`.
- `55`: Adds `X-Frame-Options`.
- `56`: Adds `X-XSS-Protection`.
- `57`: Returns modified response.
- `59`: Registers `/` route.
- `60`: Defines root handler.
- `61` to `64`: Returns JSON app status payload.
- `66`: Registers `/health` route.
- `67`: Defines health handler.
- `68` to `69`: If pool unavailable, returns unhealthy `503`.
- `70` to `71`: Initializes `conn`/`cursor` to `None` for safe cleanup.
- `72`: Starts `try`.
- `73`: Gets DB connection.
- `74`: Pings DB with reconnect attempts.
- `75`: Creates cursor.
- `76`: Executes `SELECT 1`.
- `77`: Fetches one row to confirm query.
- `78`: Returns healthy JSON.
- `79`: Starts exception handler.
- `80`: Logs health check error.
- `81`: Returns unhealthy JSON and `503`.
- `82`: Starts `finally`.
- `83` to `84`: Closes cursor if opened.
- `85` to `86`: Closes connection if opened.
- `88`: Registers `/users` route.
- `89`: Defines users handler.
- `90` to `91`: Initializes `conn`/`cursor` placeholders.
- `92`: Starts `try`.
- `93`: Gets DB connection.
- `94`: Pings DB with reconnect attempts.
- `95`: Creates dictionary cursor.
- `96`: Executes users query.
- `97`: Fetches all rows.
- `98`: Returns rows as JSON array.
- `99`: Starts exception handler.
- `100`: Logs users retrieval error.
- `101`: Returns generic `500`.
- `102`: Starts `finally`.
- `103` to `104`: Closes cursor if initialized.
- `105` to `106`: Closes connection if initialized.
- `108`: Main-entry guard.
- `109`: Initializes DB pool once at startup.
- `110`: Runs Flask app on `0.0.0.0:5000`.

### `web/Dockerfile` (1 to 29)

Purpose: builds runtime image for Flask app.

- `1`: Base image `python:3.11-slim`.
- `3`: Sets working directory to `/app`.
- `5`: Comment for OS dependency install.
- `6` to `10`: Updates packages, upgrades security patches, installs `curl`, cleans apt cache/lists.
- `12`: Comment for dependency layer caching strategy.
- `13`: Copies `requirements.txt` first.
- `14` to `15`: Upgrades `pip` and installs dependencies.
- `17`: Comment for non-root runtime user.
- `18` to `19`: Creates `appuser` and fixes ownership.
- `21`: Comment for app code copy.
- `22`: Copies `app.py` with `appuser` ownership.
- `24`: Comment for privilege drop.
- `25`: Switches runtime user to `appuser`.
- `27`: Documents exposed port `5000`.
- `29`: Container startup command `python app.py`.

### `web/requirements.txt` (1 to 2)

Purpose: pins Python dependencies.

- `1`: Pins Flask to `3.0.0`.
- `2`: Pins mysql connector to `8.2.0`.

### `db/init.sql` (1 to 14)

Purpose: creates users table and inserts seed data on first DB init.

- `1`: Starts `users` table creation if missing.
- `2`: Integer auto-increment PK.
- `3`: `name` required.
- `4`: `email` required and unique.
- `5`: `created_at` default timestamp.
- `6`: Index on email.
- `7`: Index on created timestamp.
- `8`: Uses InnoDB and `utf8mb4` collation.
- `10`: Starts seed insert statement.
- `11` to `13`: Inserts three initial users.
- `14`: Upserts name on duplicate email.

### `build-push.sh` (1 to 80)

Purpose: builds web image and pushes to DockerHub.

- `1`: Bash shebang.
- `4`: Enables strict shell mode.
- `6`: Sets image name (`multi-container-flask`).
- `7`: Sets tag (`latest`).
- `8`: Initializes dry-run flag empty.
- `10`: Argument parsing section starts.
- `11`: Checks for `--dry-run`.
- `12`: Marks dry-run state.
- `13` to `14`: Prints dry-run notice.
- `17`: Logging helpers section.
- `18` to `20`: Defines `log_info`, `log_success`, `log_error`.
- `22`: DockerHub username validation comment.
- `23`: Fails if `DOCKERHUB_USERNAME` is not set.
- `24` to `25`: Prints error and usage hint.
- `26`: Exits on missing username.
- `29`: Docker validation comment.
- `30`: Verifies docker binary exists.
- `31`: Prints install hint on failure.
- `32`: Exits if docker missing.
- `35`: Builds full image ref `<username>/multi-container-flask:latest`.
- `37` to `39`: Logs operation start and image target.
- `41`: Build section comment.
- `42`: Logs build step.
- `43`: Real-run branch check.
- `44`: Builds Docker image from `./web`.
- `45`: Logs build success.
- `46` to `48`: Dry-run branch logs intended build command.
- `49`: Blank output spacer.
- `51`: Login section comment.
- `52`: Logs login step.
- `53`: Real-run branch.
- `54`: Executes `docker login -u <username>`.
- `55`: Logs login success.
- `56` to `58`: Dry-run branch logs intended login command.
- `59`: Spacer.
- `61`: Push section comment.
- `62`: Logs push step.
- `63`: Real-run branch.
- `64`: Pushes image to DockerHub.
- `65`: Logs push success.
- `66` to `68`: Dry-run branch logs intended push command.
- `69`: Spacer.
- `71` to `73`: Prints completion banner.
- `74` to `75`: Prints image and registry summary.
- `77`: Starts next-steps output.
- `78`: Advises running provisioning.
- `79`: Advises EC2 deployment step.
- `80`: Prints closing banner.

### `provision-ec2.sh` (1 to 191)

Purpose: provisions EC2 infrastructure and writes reusable instance metadata.

- `1`: Bash shebang.
- `5`: Enables strict shell mode.
- `7`: Configuration section.
- `8`: AWS region (`eu-west-1`).
- `9`: Instance type (`t3.micro`).
- `10`: Key pair name.
- `11`: Security group name.
- `12`: SSH port (`22`).
- `13`: App port (`5000`).
- `14`: Ingress source CIDR (`0.0.0.0/0`).
- `15`: AMI ID pinned for region.
- `16`: Dry-run flag initialization.
- `18` to `23`: Parses optional `--dry-run` and prints mode notice.
- `25` to `28`: Defines logging helper functions.
- `30`: Defines `ensure_ingress_rule` helper.
- `31` to `33`: Reads `group_id`, `port`, `cidr` function args.
- `35` to `38`: In dry-run, logs intended ingress update and returns.
- `40`: Declares local `aws_output`.
- `41` to `46`: Attempts `authorize-security-group-ingress`.
- `47` to `50`: Treats duplicate rule as success.
- `51` to `53`: Logs and exits on non-duplicate ingress errors.
- `55`: Logs ingress creation success.
- `58` to `62`: Validates AWS CLI is installed.
- `64` to `68`: Validates AWS credentials with STS.
- `70` to `71`: Logs provisioning start.
- `73`: Key pair section.
- `74`: Logs key-pair check.
- `75`: Checks local PEM existence.
- `76` to `83`: Creates key pair and writes PEM when missing (real run).
- `84` to `86`: Dry-run branch for key creation.
- `87` to `89`: Logs existing local PEM.
- `90`: Spacer.
- `92`: Security group section.
- `93`: Logs SG check.
- `94` to `98`: Looks up SG ID by name.
- `100`: If SG missing, create.
- `101` to `109`: Creates SG in AWS (real run).
- `110` to `113`: Dry-run SG creation with mock ID.
- `114` to `116`: Logs existing SG case.
- `118` to `119`: Ensures ingress rules for SSH and app.
- `122`: Instance launch section.
- `123`: Logs launch intent.
- `124`: Real-run branch condition.
- `125` to `133`: Runs EC2 instance and captures `INSTANCE_ID`.
- `135` to `136`: Logs launch and waiter start.
- `138` to `140`: Waits for instance to be `running`.
- `142` to `146`: Reads public IP from describe call.
- `148`: Logs running state.
- `149` to `153`: Dry-run branch with mock IDs/IP.
- `156`: Summary output section.
- `157` to `178`: Prints provisioning summary, SSH command, and next-step commands.
- `180`: Non-dry-run details-file condition.
- `181` to `189`: Writes `ec2-details.txt` with key values.
- `190`: Logs file save success.
- `191`: Ends script.

### `deploy-ec2.sh` (1 to 78)

Purpose: configures EC2 host and deploys containers.

- `1`: Bash shebang.
- `3`: Enables strict shell mode.
- `5` to `8`: Defines logging helpers.
- `10`: DockerHub username validation section.
- `11`: Checks `DOCKERHUB_USERNAME`.
- `12` to `13`: Prints error and usage hint when missing.
- `14`: Exits on missing username.
- `17` to `18`: Logs deployment start.
- `20`: Docker install section.
- `21`: Logs install step.
- `22`: Updates yum packages.
- `23`: Installs Docker package.
- `24`: Starts Docker service.
- `25`: Enables Docker at boot.
- `26`: Adds `ec2-user` to docker group.
- `27` to `28`: Logs completion and spacing.
- `30`: Docker Compose install section.
- `31`: Logs compose install step.
- `32` to `33`: Downloads latest compose binary by OS/arch.
- `34`: Makes compose executable.
- `35` to `36`: Logs completion and spacing.
- `38`: Verification section.
- `39`: Logs verification start.
- `40`: Prints Docker version.
- `41`: Prints compose version.
- `44`: Image pull section.
- `45`: Logs pull step.
- `46`: Pulls web image from DockerHub.
- `47` to `48`: Logs pull completion.
- `50`: Start app section.
- `51`: Logs startup.
- `52`: Runs `docker-compose up -d`.
- `53` to `54`: Logs started status.
- `56`: Wait section.
- `57`: Logs health-wait step.
- `58`: Sleeps 15 seconds.
- `61`: Status section.
- `62`: Logs status label.
- `63`: Shows compose container status.
- `66` to `68`: Prints deployment complete banner.
- `69`: Announces app port.
- `71` to `74`: Prints test endpoint commands.
- `76` to `77`: Prints logs command.
- `78`: Prints closing banner.

### `cleanup-ec2.sh` (1 to 139)

Purpose: safely terminates EC2 instance and related resources.

- `1`: Bash shebang.
- `3` to `8`: Header comment with purpose and usage.
- `10`: Strict shell mode.
- `12`: Default region.
- `13` to `15`: Default resource names/filename.
- `16`: Force flag initialization.
- `18`: Argument parsing section.
- `19`: Checks `--force`.
- `20`: Enables force mode (skip confirmation).
- `23` to `27`: Logging helper functions (`info`, `success`, `error`, `warn`).
- `29`: Checks for `ec2-details.txt`.
- `30` to `34`: Fails early if details file missing.
- `36`: Sources `ec2-details.txt`.
- `38` to `41`: Validates `INSTANCE_ID` presence.
- `43`: Applies default region if missing in sourced file.
- `44` to `47`: Hydrates SG/key variables with defaults/fallbacks.
- `49` to `53`: Reads current instance state or sets `not-found`.
- `55` to `60`: Prints cleanup header summary.
- `62`: Confirmation section.
- `63`: If not force, ask user to confirm.
- `64`: Prints destructive warning.
- `65`: Prompts `yes/no`.
- `66` to `69`: Cancels cleanup unless response is exactly `yes`.
- `73`: Logs termination step.
- `74` to `76`: Skips termination if instance already gone.
- `77` to `80`: Calls terminate API.
- `82` to `84`: Logs termination start and wait notice.
- `85` to `87`: Waits until terminated.
- `89`: Logs termination success.
- `93`: Starts SG deletion stage.
- `94`: Tracks whether SG deleted.
- `95`: If SG ID known, try delete by ID first.
- `96` to `99`: Delete by ID success path.
- `100`: Warns and falls back to delete by name.
- `104`: If not deleted by ID, try by name.
- `105` to `107`: Delete by name success path.
- `108`: Warns if SG still not deleted.
- `113`: Starts key pair deletion stage.
- `114` to `116`: Deletes key pair in AWS or logs success.
- `117`: Warns if key pair already absent/not removable.
- `120`: If local key file exists, remove it.
- `121` to `122`: Removes local key file and logs success.
- `123` to `124`: Warns if local key file absent.
- `127` to `128`: Removes local `ec2-details.txt`.
- `131` to `133`: Prints cleanup complete banner.
- `134` to `138`: Prints final resource summary.
- `139`: Prints closing banner.

### `manage.sh` (1 to 44)

Purpose: command wrapper to simplify local compose operations.

- `1`: Bash shebang.
- `3`: Script descriptor comment.
- `5`: Starts `case` over first CLI arg.
- `6`: `build` command.
- `7`: Runs `docker-compose build`.
- `8`: Ends build branch.
- `9`: `up|start` command aliases.
- `10`: Runs detached start.
- `11`: Prints wait message.
- `12`: Sleeps 15 seconds.
- `13`: Shows service status.
- `14`: Ends up/start branch.
- `15`: `down|stop` aliases.
- `16`: Runs `docker-compose down`.
- `17`: Ends down/stop branch.
- `18`: `logs` command.
- `19`: Follows logs.
- `20`: Ends logs branch.
- `21`: `test` command.
- `22`: Runs local `test.sh`.
- `23`: Ends test branch.
- `24`: `clean` command.
- `25`: Removes containers, volumes, and local images.
- `26`: Prints cleanup complete.
- `27`: Ends clean branch.
- `28`: `restart` command.
- `29`: Restarts services.
- `30`: Ends restart branch.
- `31`: Default case for unknown command.
- `32` to `41`: Prints usage and command descriptions.
- `42`: Exits with status `1`.
- `43`: Ends default case.
- `44`: Ends `case` statement.

### `test.sh` (1 to 20)

Purpose: quick smoke-test of API endpoints.

- `1`: Bash shebang.
- `3`: Test script comment.
- `5` to `6`: Prints test header.
- `8`: Announces root endpoint test.
- `9`: Calls `GET /` on local host.
- `10`: Prints spacing/newline.
- `12`: Announces health endpoint test.
- `13`: Calls `GET /health`.
- `14`: Prints spacing/newline.
- `16`: Announces users endpoint test.
- `17`: Calls `GET /users`.
- `18`: Prints spacing/newline.
- `20`: Prints completion line.

## 4. Review points you should be ready to discuss

1. Security posture:
- `docker-compose.yml` stores DB credentials inline.
- `provision-ec2.sh` opens SSH/app ingress to `0.0.0.0/0`.

2. Idempotency and resilience:
- `provision-ec2.sh` tolerates duplicate ingress rules.
- `cleanup-ec2.sh` handles already-terminated resources gracefully.
- `web/app.py` retries DB pool initialization and reconnects for requests.

3. Operational assumptions:
- `deploy-ec2.sh` assumes Amazon Linux/yum host.
- `provision-ec2.sh` assumes AMI is valid in target region.
- compose file expects `DOCKERHUB_USERNAME` resolved at runtime.

4. Testing scope:
- `test.sh` validates three main API endpoints.
- No unit tests or integration tests beyond endpoint smoke checks.

## 5. One-minute project pitch

This project implements a production-style two-container deployment path for a Flask + MySQL app. The app image is built and pushed to DockerHub, EC2 infrastructure is provisioned through AWS CLI automation, deployment is executed on-host with Docker Compose, and cleanup scripts remove both cloud and local artifacts. The Flask service includes DB health checks, pooled connections, and basic response security headers, while MySQL is initialized with schema and seed data for immediate endpoint validation.

