# `provision-ec2.sh` Review Notes

This document is a full walkthrough of `provision-ec2.sh` so you can explain it line by line during code review.

## 1. What the script does

`provision-ec2.sh` provisions an EC2 instance and related resources in AWS:
- Creates or reuses an EC2 key pair and saves the private key locally.
- Creates or reuses a security group.
- Ensures inbound rules for SSH (`22`) and app traffic (`5000`).
- Launches an EC2 instance from a fixed AMI.
- Waits for the instance to become `running`.
- Reads and prints the public IP.
- Writes instance metadata to `ec2-details.txt` (non-dry-run only).

## 2. Expected prerequisites

- AWS CLI installed (`aws` command available).
- AWS credentials configured (`aws configure` or equivalent environment setup).
- IAM permissions to call:
  - `sts:GetCallerIdentity`
  - EC2 APIs used in the script (`create-key-pair`, `describe-security-groups`, `create-security-group`, `authorize-security-group-ingress`, `run-instances`, `wait`, `describe-instances`)

## 3. Runtime flow summary

1. Enable strict shell behavior.
2. Load fixed configuration constants.
3. Parse optional `--dry-run`.
4. Define logging helpers and ingress helper function.
5. Validate local AWS CLI and AWS auth.
6. Ensure key-pair PEM exists (create if missing).
7. Ensure security group exists (create if missing).
8. Ensure ingress rules exist for SSH and app port.
9. Launch instance (or simulate in dry-run).
10. Print summary and write `ec2-details.txt` (real run only).

## 4. Line-by-line explanation

### Lines 1 to 16: shell mode and configuration

- `1`: `#!/bin/bash` tells the OS to execute with Bash.
- `2`: Blank line for readability.
- `3`: Blank line for readability.
- `4`: Blank line for readability.
- `5`: `set -euo pipefail` enables strict mode:
  - `-e`: exit on command failure.
  - `-u`: fail on undefined variables.
  - `pipefail`: pipeline fails if any segment fails.
- `6`: Blank line.
- `7`: Configuration section comment.
- `8`: Sets AWS region to `eu-west-1`.
- `9`: Sets EC2 instance type to `t3.micro`.
- `10`: Sets AWS key pair name to `multi-container-key`.
- `11`: Sets security group name to `multi-container-sg`.
- `12`: Defines SSH port as `22`.
- `13`: Defines app port as `5000`.
- `14`: Defines ingress source CIDR as `0.0.0.0/0` (open internet).
- `15`: Pins AMI ID to `ami-0d71ea30463e0ff8d`.
- `16`: Initializes `DRY_RUN` flag as empty (real mode by default).

### Lines 18 to 23: argument parsing

- `18`: Comment for argument parsing block.
- `19`: Checks if first CLI argument is `--dry-run`.
- `20`: Sets `DRY_RUN="--dry-run"` when dry-run requested.
- `21`: Prints dry-run banner message.
- `22`: Prints blank line.
- `23`: Ends the `if` block.

### Lines 25 to 56: helper functions

- `25`: Comment for logging helper block.
- `26`: `log_info()` prints `[INFO] ...`.
- `27`: `log_success()` prints `[SUCCESS] ...`.
- `28`: `log_error()` prints `[ERROR] ...` to stderr (`>&2`).
- `29`: Blank line.
- `30`: Starts `ensure_ingress_rule()` helper function.
- `31`: Captures first function arg as `group_id`.
- `32`: Captures second arg as `port`.
- `33`: Captures third arg as `cidr`.
- `34`: Blank line.
- `35`: If dry-run mode is active, do not call AWS.
- `36`: Logs what ingress rule would be ensured.
- `37`: Returns success early in dry-run mode.
- `38`: Ends dry-run check.
- `39`: Blank line.
- `40`: Declares local variable to store AWS output/error text.
- `41`: Runs `authorize-security-group-ingress` and captures stdout/stderr.
- `42`: Passes SG ID.
- `43`: Uses TCP protocol.
- `44`: Uses provided port.
- `45`: Uses provided source CIDR.
- `46`: Uses configured region and redirects stderr into captured output.
- `47`: On failure, checks if reason is duplicate permission.
- `48`: Logs that rule already exists if duplicate detected.
- `49`: Returns success for duplicate case.
- `50`: Ends duplicate-rule check.
- `51`: Logs full AWS error for non-duplicate failures.
- `52`: Exits script with error.
- `53`: Ends the command-failure branch.
- `54`: Blank line.
- `55`: Logs success if ingress rule creation succeeded.
- `56`: Ends function definition.

### Lines 58 to 71: environment validation and start log

- `58`: Comment for AWS CLI validation.
- `59`: Checks if `aws` command exists in PATH.
- `60`: Prints error if AWS CLI missing.
- `61`: Exits if AWS CLI missing.
- `62`: Ends CLI check.
- `63`: Blank line.
- `64`: Comment for credentials validation.
- `65`: Calls `aws sts get-caller-identity` to verify auth.
- `66`: Prints error if credentials unavailable/invalid.
- `67`: Exits on credential error.
- `68`: Ends credential check.
- `69`: Blank line.
- `70`: Logs provisioning start with selected region.
- `71`: Prints blank line.

### Lines 73 to 90: key pair handling

- `73`: Comment for key pair section.
- `74`: Logs key-pair check.
- `75`: If local PEM file does not exist, proceed to create path.
- `76`: If not dry-run, call AWS to create key pair.
- `77`: Starts `aws ec2 create-key-pair`.
- `78`: Passes key pair name.
- `79`: Passes region.
- `80`: Extracts only `KeyMaterial` field.
- `81`: Writes key material directly to `${KEY_NAME}.pem`.
- `82`: Sets PEM file permission to `400` (owner read-only).
- `83`: Logs successful key creation.
- `84`: Else branch for dry-run mode.
- `85`: Logs what would happen in dry-run.
- `86`: Ends dry-run branch.
- `87`: Else branch when PEM file already exists locally.
- `88`: Logs local PEM already exists.
- `89`: Ends PEM existence check.
- `90`: Prints blank line.

### Lines 92 to 120: security group creation/reuse and ingress

- `92`: Comment for security group section.
- `93`: Logs SG existence check.
- `94`: Starts command substitution to resolve existing SG ID.
- `95`: Sets region for SG query.
- `96`: Filters SG list by `group-name`.
- `97`: Reads first matching group ID from query result.
- `98`: Uses text output; on command failure sets fallback `None`.
- `99`: Blank line.
- `100`: If no SG found (`None`), create one.
- `101`: If not dry-run, call AWS create SG API.
- `102`: Starts `aws ec2 create-security-group`.
- `103`: Sends group name.
- `104`: Sends description.
- `105`: Sends region.
- `106`: Queries only `GroupId`.
- `107`: Writes GroupId into `SG_ID`.
- `108`: Blank line.
- `109`: Logs SG creation success.
- `110`: Else branch for dry-run mode.
- `111`: Logs dry-run SG creation action.
- `112`: Sets placeholder SG ID (`sg-dryrun123`) for later flow continuity.
- `113`: Ends dry-run SG creation branch.
- `114`: Else branch when SG already exists.
- `115`: Logs existing SG ID.
- `116`: Ends SG existence check.
- `117`: Blank line.
- `118`: Ensures SSH ingress rule exists.
- `119`: Ensures app ingress rule exists.
- `120`: Prints blank line.

### Lines 122 to 154: instance launch and public IP fetch

- `122`: Comment for launch section.
- `123`: Logs launch intent with instance type.
- `124`: If not dry-run, launch real instance.
- `125`: Starts `aws ec2 run-instances`.
- `126`: Passes AMI ID.
- `127`: Passes instance type.
- `128`: Passes key pair name.
- `129`: Passes security group ID.
- `130`: Passes region.
- `131`: Applies tag `Name=multi-container-app`.
- `132`: Queries first returned instance ID.
- `133`: Saves result into `INSTANCE_ID`.
- `134`: Blank line.
- `135`: Logs instance launch success.
- `136`: Logs that script will wait until running.
- `137`: Blank line.
- `138`: Calls waiter for `instance-running`.
- `139`: Specifies instance to wait on.
- `140`: Specifies region.
- `141`: Blank line.
- `142`: Starts command to fetch public IP.
- `143`: Targets launched instance ID.
- `144`: Specifies region.
- `145`: Queries `PublicIpAddress` from describe response.
- `146`: Saves public IP into `PUBLIC_IP`.
- `147`: Blank line.
- `148`: Logs that instance is running.
- `149`: Else branch for dry-run.
- `150`: Logs simulated launch details.
- `151`: Assigns fake instance ID.
- `152`: Assigns fake public IP.
- `153`: Ends dry-run launch branch.
- `154`: Prints blank line.

### Lines 156 to 179: console summary and next commands

- `156`: Comment for summary output section.
- `157`: Prints top border line.
- `158`: Prints completion title.
- `159`: Prints border line again.
- `160`: Prints instance ID.
- `161`: Prints public IP.
- `162`: Prints instance type.
- `163`: Prints region.
- `164`: Prints key file path/name.
- `165`: Prints key pair name.
- `166`: Prints security group ID.
- `167`: Prints app port and ingress CIDR.
- `168`: Prints blank line.
- `169`: Prints "SSH Command:" label.
- `170`: Prints direct SSH command using resolved `PUBLIC_IP`.
- `171`: Prints blank line.
- `172`: Prints "Next Steps:" label.
- `173`: Prints step to source `ec2-details.txt`.
- `174`: Prints SCP command with escaped `${PUBLIC_IP}` literal.
- `175`: Prints SCP command for `db/` folder with escaped `${PUBLIC_IP}`.
- `176`: Prints SCP for `deploy-ec2.sh` with escaped `${PUBLIC_IP}`.
- `177`: Prints SSH command with escaped `${PUBLIC_IP}`.
- `178`: Prints closing border line.
- `179`: Blank line.

### Lines 180 to 191: writing `ec2-details.txt`

- `180`: Only in non-dry-run mode, write details file.
- `181`: Starts heredoc to create `ec2-details.txt`.
- `182`: Writes `INSTANCE_ID=...`.
- `183`: Writes `PUBLIC_IP=...`.
- `184`: Writes `KEY_FILE=...`.
- `185`: Writes `KEY_PAIR_NAME=...`.
- `186`: Writes `SECURITY_GROUP_ID=...`.
- `187`: Writes `SECURITY_GROUP_NAME=...`.
- `188`: Writes `REGION=...`.
- `189`: Ends heredoc block.
- `190`: Logs that details file was saved.
- `191`: Ends final `if` block.

## 5. Behavior details worth mentioning in review

- The script is mostly idempotent for ingress rules because it treats duplicate-rule errors as success.
- Dry-run mode does not actually pass `--dry-run` to AWS APIs; it skips resource-creating commands manually and uses mock IDs for flow continuity.
- Key pair logic checks only local PEM presence, not remote AWS key pair existence.
- Security group lookup is by group name and returns first match, which can be ambiguous if multiple VPCs contain same group name.
- Ingress CIDR is wide-open (`0.0.0.0/0`) for both SSH and app port.
- The script assumes public IP assignment from account/subnet defaults (no explicit subnet or public-IP flag in `run-instances`).

## 6. Known risks and improvement ideas

1. Restrict ingress CIDR for SSH and app traffic (for example trusted office/VPN CIDR).
2. Resolve key pair state against AWS (`describe-key-pairs`) in addition to local PEM check.
3. Scope security group by VPC ID in `describe-security-groups` filter.
4. Add explicit subnet/public IP strategy in `run-instances`.
5. Optionally make region, AMI, and instance type overridable via CLI flags.

## 7. Reviewer Q&A quick answers

- Why `set -euo pipefail`?
  - To fail fast and avoid silent errors from undefined vars or partial pipeline failures.
- Why custom `ensure_ingress_rule()`?
  - To keep rule creation idempotent and avoid hard failure on duplicates.
- Why write `ec2-details.txt`?
  - It centralizes outputs for later scripts and reduces manual copy/paste mistakes.
- Why escaped `${PUBLIC_IP}` in printed next steps?
  - So the text shows a variable placeholder the user can run after sourcing `ec2-details.txt`.

