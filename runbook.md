# Hospital Data Transformation

Follow the step-by-step instructions to build the project in AWS. This project collects hospital data from batch files and HL7 messages, removes patient identities, and turns the cleaned data into simple numbers such as visits per hospital. The goal is faster reports and less manual work for hospitals. If something goes wrong, Part 6 tells you what to do.

**How to use it.** Do the steps in order. Every step says what to do, what it does in plain words, and what you should see. Run every command from the folder that holds the `.tf` files. When a command needs a name, such as a bucket, it looks the name up for you with `terraform output`, so you never type names by hand. If a name looks wrong, run `terraform output` to see what exists.

The examples use the default names: project `hdt`, environment `dev`. Everything is built in Montreal (`ca-central-1`), with backups in London (`eu-west-2`).

## Words you will see

- **AWS.** Amazon's cloud, where everything runs.
- **Terraform.** A tool that builds all the AWS parts from the code files.
- **Bucket.** A storage folder in AWS.
- **Message.** One hospital event, such as an admission, sent in a standard format called HL7.
- **Secret.** A password-like value that AWS stores safely.
- **Region.** A place where AWS runs things.
- **Quarantine.** A bucket where messages we could not process are kept safe.

**Three rules for every step**

- Use simulated data only. Never load real patient data.
- Never commit `terraform.tfvars`, state files, `.terraform/` or `lambda.zip` to git.
- Nothing is deleted on purpose. Old data is archived, not removed.

## Part 1. Build it

Run these four commands, one after the other, from the folder that holds the `.tf` files. If a command fails, Part 2 checks your setup: your AWS login, your Terraform version, and the backup region.

**Step 1. Download what Terraform needs.**

```bash
terraform init
```

What it does: downloads the AWS plug-in and prepares the folder. You should see: `Terraform has been successfully initialized!`

**Step 2. Check the code for mistakes.**

```bash
terraform validate
```

You should see: `Success! The configuration is valid.` If you see an error, go to Part 6.

**Step 3. Preview what will be built.**

```bash
terraform plan
```

What it does: lists everything Terraform would create, and changes nothing yet. You should see: a long list ending with a line like `Plan: 171 to add, 0 to change, 0 to destroy.` The first time, it should only add things.

Terraform will first stop and ask for your email address, because the project does not store one. It looks like this:

```
var.alert_email
  Your email address. Alarm emails are sent here.

  Enter a value:
```

Type your own email address and press Enter. Alarm emails are sent to it, and you confirm it in Part 3 step 1. Terraform asks for it again when you run apply in the next step, because nothing is saved between the two commands. To avoid typing it twice, create a file called `terraform.tfvars` that contains `alert_email = "you@example.com"`. Never commit that file.

**Step 4. Build it.**

```bash
terraform apply
```

What it does: creates everything in AWS. Terraform asks for your email address again, shows the same plan, and then asks `Do you want to perform these actions?` Type `yes` and press Enter. It takes several minutes. You should see: `Apply complete!` followed by `Resources: 171 added, 0 changed, 0 destroyed.` If it stops with an error, go to Part 6.

## Part 2. Check your setup

Use this part to check your setup before the build, or when a command in Part 1 fails.

**Step 1. Check that you are signed in to AWS.**

```bash
aws sts get-caller-identity
```

What it does: asks AWS who you are. You should see: your account number and your user or role name. If you see an error, sign in to the AWS CLI first.

Example (your numbers will differ):

```
{
    "UserId": "AIDAEXAMPLEEXAMPLE",
    "Account": "123456789012",
    "Arn": "arn:aws:iam::123456789012:user/your-user-name"
}
```

**Step 2. Check Terraform.**

```bash
terraform version
```

What it does: shows which version you have. You should see: version 1.17.0 or newer.

Example:

```
Terraform v1.17.3
on darwin_arm64
+ provider registry.terraform.io/hashicorp/archive v2.8.1
+ provider registry.terraform.io/hashicorp/aws v6.75.0
+ provider registry.terraform.io/hashicorp/random v3.9.1
```

The provider lines only appear once `terraform init` has run. The first line is the one that matters here.

**Step 3. Check the backup region.** The backup region is set by `dr_region` in `variables.tf`. By default it is `eu-west-2` (London), which is switched on in every AWS account, so there is nothing to do. London is outside Canada, which is fine for simulated data. If you would rather keep the backup in Canada, set `dr_region` to `ca-west-1` (Calgary) and switch it on first. Calgary is off in every new AWS account, and the build fails until you turn it on. Only do the rest of this step if you use Calgary.

1. Sign in to the AWS console and click your account name at the top right.
2. Click Account.
3. Scroll to AWS Regions, find Canada West (Calgary), and click Enable.
4. Wait a few minutes, sometimes up to an hour, until it says Enabled.

Then check it:

```bash
aws sts get-caller-identity --region ca-west-1
```

You should see: your account number again, not an error. If you see InvalidClientTokenId, Calgary is not switched on yet.

**Step 4. Install the extra tools you need later.** You only need these for some of the tests in Part 4.

- Python 3.12, for the sample tools.
- Java 17 or newer, only to run Synthea.

**Step 5. Tell your terminal to use Montreal.** The AWS command line has its own default region, which can be different from the place where Terraform built everything. If it is different, commands say that a secret or table cannot be found.

```bash
export AWS_REGION=ca-central-1
export AWS_DEFAULT_REGION=ca-central-1
```

What it does: sets the region for this terminal window only, so run it again whenever you open a new terminal. You should see: nothing printed. To check, run `echo $AWS_REGION`, and it should print `ca-central-1`.

Want it to stick? Run `aws configure set region ca-central-1` once. It saves Montreal as the default region for the AWS command line, so you do not need the `export` lines. This changes the default for every AWS project on this computer, so only do it if that suits you.

## Part 3. First-time setup

Do these three steps once, right after the first build.

**Step 1. Confirm the alert email.** AWS sends a message to the email address you typed when you ran the plan. Open it and click the confirm link. Why: until you do, no alarm emails arrive.

**Step 2. Create the secret used for scrambling IDs.**

```bash
aws secretsmanager put-secret-value \
  --secret-id "$(terraform output -raw hash_salt_secret_name)" \
  --secret-string "$(openssl rand -hex 32)"
```

What it does: makes a random value and stores it in AWS. The project mixes it into every ID before scrambling, so IDs cannot be guessed. Do not change it later, because new scrambled IDs would no longer match old ones. You should see: a short block of text that includes the secret name.

Example:

```
{
    "ARN": "arn:aws:secretsmanager:ca-central-1:123456789012:secret:hdt-dev/hash-salt-AbCdEf",
    "Name": "hdt-dev/hash-salt",
    "VersionId": "11111111-2222-3333-4444-555555555555",
    "VersionStages": [
        "AWSCURRENT"
    ]
}
```

The part that matters is `AWSCURRENT`. If you see `ResourceNotFoundException` instead, do Part 2 step 5 and run the command again.

**Step 3. Turn on the column rules.**

```bash
./scripts/revoke_iam_allowed_principals.sh
```

What it does: removes the default open access so the rule that hides the patient hash column actually applies. You should see two lines, one for the table and one for the database. Each says either `Removed open access from the ...` or `The ... already has no open access. Nothing to do.` Both are fine, and the script ends with `Done. Column rules now apply to` followed by the database name.

## Part 4. Try it out

Pick a path. Path A is the quickest, so start there. Keep test runs small, with 200 to 500 messages at most.

### Path A. Send made-up HL7 messages

The load balancer is internal, so from your laptop you run a copy of the listener on your own computer. It still saves messages into the real AWS bucket, and that starts the processing.

**Step 1. Set up Python and install the AWS helper.**

```bash
python3 -m venv .venv
source .venv/bin/activate
pip install boto3
```

What it does: creates a private Python folder called `.venv`, so the packages you install match the `python3` you run. Run `source .venv/bin/activate` again in every new terminal, including the second one in step 3. You should see: `(.venv)` at the start of your prompt.

**Step 2. Start the listener.** Open a first terminal and run:

```bash
RAW_BUCKET="$(terraform output -raw raw_bucket_name)" TABLE_NAME="$(terraform output -raw messages_table_name)" python3 listener/listener.py
```

What it does: starts a small receiver, like a hospital system would talk to. You should see: `listening on port 2575`. Leave this window open.

**Step 3. Send messages.**

### **Open a second terminal now**

Open a new terminal window and go to the same folder. Every new terminal needs the region and the Python folder set up again, so run these three lines first:

```bash
export AWS_REGION=ca-central-1
export AWS_DEFAULT_REGION=ca-central-1
source .venv/bin/activate
```

Then send the messages:

```bash
python3 tools/send_hl7.py --count 5
```

What it does: sends five made-up admission messages. You should see: `5 accepted, 0 rejected`. In the first terminal you will see one `stored` line per message.

**Step 4. Wait one minute, then check progress.**

```bash
aws dynamodb scan --table-name "$(terraform output -raw messages_table_name)" \
  --projection-expression "message_id, #s" \
  --expression-attribute-names '{"#s":"status"}' --output table --no-cli-pager
```

What it does: lists every message and its status. You should see: your five messages marked `PUBLISHED`.

If nothing has arrived yet, the table is empty and looks like this:

```
-----------------------------------------------
|                    Scan                     |
+-------------------+--------+----------------+
| ConsumedCapacity  | Count  | ScannedCount   |
+-------------------+--------+----------------+
|  None             |  0     |  0             |
+-------------------+--------+----------------+
```

That is normal before you send messages. After a successful send, the count goes up and your messages are listed with their status.

| Status | What it means |
| --- | --- |
| RECEIVED | Saved, still being worked on |
| PARSED | Read and understood |
| PUBLISHED | Cleaned and ready to use |
| SKIPPED | A message type we do not process, such as a lab result. This is normal |
| FAILED | Something broke. A copy is in the quarantine bucket. See Part 6 |

**To get back to the prompt.** The command above includes `--no-cli-pager`, so the output should not stop. If it ever stops with a `:` on the last line, you are inside a viewer. Press `q` to leave it. Control+C also gets you back to the prompt. Do not press Control+Z, because that only freezes the command. When you have finished testing, press Control+C in the first terminal to stop the listener.

**Step 5. Look at the clean data.**

```bash
aws s3 ls "s3://$(terraform output -raw curated_bucket_name)/patient_visits/" --recursive | head
```

You should see: a few small files named after your messages.

**Step 6. Ask for the numbers.**

```bash
aws lambda invoke --function-name "$(terraform output -raw metrics_function_name)" \
  --cli-binary-format raw-in-base64-out --payload '{}' out.json && cat out.json
```

What it does: runs the same code the private API runs. You should see: visit counts and average stay for each hospital. An empty list means no clean data exists yet.

### Path B. Use Open Sim Hospital messages

These are simulated NHS-style messages from a public dataset. Start the listener first, as in Path A step 2. In each terminal, run source .venv/bin/activate before anything else.

**Step 1. Install the database tool.**

```bash
pip install psycopg2-binary
```

**Step 2. Set the connection.** Copy the whole command below and run it exactly as it is, without changing anything. It is the public read-only login that the Open Sim Hospital page publishes for this demo data (github.com/dataremodeler/open-sim-hospital, Connect section, NHS database). If it ever stops working, copy the current NHS connection string from that page. Keep the single quotes, because the password contains an exclamation mark that your terminal would otherwise misread.

```bash
export OPEN_SIM_DB_URL='postgresql://dr_open_sim_demo:OpenDemoData2026!@db-open-demo-do-user-25666328-0.l.db.ondigitalocean.com:25060/dr_open_sim_demo_nhs?sslmode=require'
```

**Step 3. Download a small sample.**

```bash
python3 tools/export_open_sim.py --count 200
```

What it does: saves 200 messages as files in a folder called `hl7_samples`. You should see: `Saved` followed by a count and a list of message types. Most of this public sample is lab results and other message types that the project skips on purpose, so the visit numbers will not change. To look for admission messages, which do produce visit numbers, add --type ADT to the command.

**Step 4. Send them.**

```bash
python3 tools/send_hl7.py --folder hl7_samples
```

You should see: a count of accepted and rejected messages. Some rejections are normal, for example when a message has no ID.

### Path C. Process batch files with Synthea

**Step 1. Get Java and Synthea (once).** Synthea is a free tool that makes fake patients. It needs Java 17 or newer, and works best with a long-term-support version. Install Java 17 and point this terminal at it:

```bash
brew install openjdk@17
export PATH="/opt/homebrew/opt/openjdk@17/bin:$PATH"
java -version
```

What it does: installs Java 17 and tells this terminal where to find it. Run the `export` line again in every new terminal. You should see: a line that starts with `openjdk version "17`. Java 17 goes first, so this works even if a newer Java is installed too.

Now download Synthea. It goes in a folder next to your project folder:

```bash
[ -d ../synthea ] || git clone https://github.com/synthetichealth/synthea.git ../synthea
```

What it does: downloads Synthea only if the folder `../synthea` does not exist yet, so it is safe to run as many times as you like. You should see: `Cloning into '../synthea'...` the first time, and nothing at all when Synthea is already downloaded.

**Step 2. Make fake patients.**

```bash
(cd ../synthea && ./run_synthea -p 25 --exporter.csv.export=true)
```

What it does: creates 25 fake patients and saves spreadsheets in ../synthea/output/csv. The first run downloads extra tools and can take several minutes. You should see: encounters.csv in the list when you run ls ../synthea/`output/csv`.

**Step 3. Upload the encounters file.**

```bash
./tools/upload_synthea.sh ../synthea/output/csv
```

**Step 4. Start the cleaning job.**

```bash
aws glue start-job-run --job-name "$(terraform output -raw batch_job_name)"
```

The daily schedule is switched off, so the job only runs when you start it.

**Step 5. Watch it finish.**

```bash
aws glue get-job-runs --job-name "$(terraform output -raw batch_job_name)" --max-items 1
```

Run it again every minute or so. You should see: `JobRunState` change to `SUCCEEDED`. Then check the clean data as in Path A step 5. If JobRunState says FAILED, read the ErrorMessage line and look it up in Part 6.

## Part 5. Regular checks

Do these after any test run, and at least once a week while the project exists.

| Check | How | What is good |
| --- | --- | --- |
| Alarm emails | Read the alert inbox | None, or ones you already know about |
| Failed messages | Run the status check from Path A step 4 and look for FAILED | None |
| Failed workflows | `aws stepfunctions list-executions --state-machine-arn "$(terraform output -raw project_arn)" --status-filter FAILED --max-items 10` | An empty list |
| Quarantine bucket | `aws s3 ls "s3://$(terraform output -raw quarantine_bucket_name)/"` | Nothing listed |
| Privacy scan | AWS console, Macie, Findings | No findings |
| Suspicious activity | AWS console, GuardDuty, Findings | No findings |
| Spending | AWS console, Billing, and the budget email | Under your limit |

**What each alarm email means**

| Alarm | Plain meaning | What to do first |
| --- | --- | --- |
| parse-errors | The step that reads messages failed | Look in the quarantine bucket and the function's logs |
| deidentify-errors | The step that removes identities failed | Make sure the secret from Part 3 is set |
| project-failed | A message failed part-way through | Open it in the Step Functions console |
| metrics-api-errors | The numbers function failed | Check the column rules and the Athena endpoint |
| backup-failed | A daily backup did not finish | Check the job in the AWS Backup console |
| Macie or GuardDuty finding | Possible leaked identity or suspicious activity | Follow the steps in Part 6 |
| Budget alert | You have spent 80 percent of the limit | Turn off paid parts, see Part 7 |

## Part 6. When something goes wrong

Find what you see in the first column.

| What you see | What it means | What to do |
| --- | --- | --- |
| `InvalidClientTokenId` that mentions the `dr` provider | The backup region is not switched on | Do Part 2 step 3 and wait, or set dr\_region to a region that is already switched on |
| Reference to undeclared resource `raw_dr` or `curated_dr` | A file is missing, or the names do not match | Make sure `dr_storage.tf` is in the folder |
| `BucketAlreadyExists` | Bucket names are shared across all of AWS and yours is taken | Change the bucket name variables, for example add a number |
| Terraform asks you to type a value | A variable has no default | Check `variables.tf` |
| Lake Formation permission error | Terraform ran as a different user than before | Run Terraform as the same user each time |
| A message stays RECEIVED | The workflow never started | Check the rule that watches the raw bucket is on |
| A message is FAILED | The message is broken or has no ID | Read the quarantine copy, fix the source, send it again |
| Workflow fails when removing identities | The secret is not set | Do Part 3 step 2 |
| No clean data after the batch job | The file is in the wrong folder, or the job failed | The file must be under `batch/encounters/`. Check the job run |
| The cleaning job cannot start | The private connections are switched off | Set `enable_interface_endpoints` to `true` and apply |
| The numbers come back empty | No clean data yet | Finish a path in Part 4 first |
| The numbers fail with an access error | Column rules not set up, or Athena connection is off | Do Part 3 step 3 and check the switch above |
| No alarm emails | The email was never confirmed | Do Part 3 step 1 |
| ResourceNotFoundException, Requested resource not found, or Function not found (with us-east-1 in the message) from an AWS command | The command line is looking in a different region from where Terraform built everything | Do Part 2 step 5, then run the command again |
| zsh: command not found: python | On a Mac the command is called python3 | Use python3 instead of python |
| ModuleNotFoundError: No module named boto3 | The python3 you run is not the Python that has boto3 installed | Use the .venv steps in Path A step 1, and activate it in every terminal |
| ConnectionRefusedError when sending messages | The listener from Path A step 2 is not running | Start the listener first and keep that window open |
| No permissions revoked. Grantee does not have ALL | The open access was already removed. An older copy of the script stops at this message | Use the updated script. This is not a real problem |
| invalid dsn, or invalid integer value PORT | The placeholder text was used instead of the real connection string | Run the command in Path B step 2 exactly as written |
| The folder hl7\_samples was not found (or FileNotFoundError) | The export in Path B step 3 did not finish, so the folder was never created | Fix the export first, then send the files |
| Messages stay PARSED and never reach PUBLISHED | The workflow's last step could not update the table, because its role was not allowed to use the encryption key | Use the updated processing\_roles.tf, run terraform apply, then send a new message |
| zsh: no such file or directory: ./run\_synthea | Synthea is not downloaded, or the command was run from the wrong folder | Do Path C step 1, then run step 2 exactly as written |
| encounters.csv was not found in path/to/... | The example path was used as written, or Synthea has not finished running | Use ../synthea/output/csv as in Path C step 3, and check that step 2 finished |
| OSError: address already in use (port 2575) | A listener is already running in another terminal window, often an older one | Press Control+C in that window to stop it. If you cannot find it, run lsof -i :2575, then run kill followed by the PID number it shows |
| Unable to locate a Java Runtime | Java is not installed, or this terminal cannot find it | Do Path C step 1, including the export line, in this terminal |
| destination path ../synthea already exists | Synthea is already downloaded | Use the command in Path C step 1, which only downloads when the folder is missing, then go to step 2 |
| Glue job FAILED: Failed to CreateLogGroup with customer kmsKeyId | The encryption key does not allow CloudWatch Logs to use it, so the cleaning job cannot write its logs | Use the updated kms.tf and processing\_roles.tf, run terraform apply, then start the job again |

**If Macie or GuardDuty reports something**

1. Open the finding and note which file and which field it names.
2. Stop new data. Press Control+C to stop the listener, and do not start the batch job.
3. Fix the code so that field is dropped or scrambled.
4. Send the affected messages through again.
5. Run the Macie scan again and check the finding is gone. The old file stays in older versions, because nothing is deleted, so write down what happened.

## Part 7. Why some things do not run all the time

Some parts of this project could run on their own around the clock. We left them off, or manual, on purpose, because anything that runs all day costs money even when no data is moving, and this is a small project.

**What we left off**

- **The daily batch job.** The Synthea cleaning job can run itself every day at 06:00 UTC. We switched the schedule off, so it only runs when you start it (Part 4, Path C).
- **The private connections.** These let the parts talk to AWS without the internet, and they are billed by the hour. Switch them off when you are not using the project: set `enable_interface_endpoints` to `false` and run `terraform apply`. The numbers function and the cleaning job will not work until you switch them back on.

**If you want it to run all the time**

1. **Turn on the daily batch job.** In `batch_job.tf`, find the Glue trigger and change `enabled = false` to `enabled = true`. Run `terraform apply`. The job then runs every day at 06:00 UTC.
2. **Keep the private connections on.** Make sure `enable_interface_endpoints` is `true`.
3. **Watch the bill.** These now cost money every day, so check the Billing console now and then.

To go back to the low-cost setup, reverse those settings and run `terraform apply` again.

## Part 8. Remove everything

Use this part when you are finished and want to stop all charges. It removes everything Terraform built.

**Step 1. Stop the listener.** If a listener is still running in a terminal, press Control+C in that window.

**Step 2. Remove it all.**

```bash
terraform destroy
```

What it does: deletes everything Terraform built. Terraform asks for your email address again, shows what it will remove, and asks you to confirm: type `yes` and press Enter. You should see: `Destroy complete!` and a count of what was removed. If it stops with an error, read the next step before you try again.

**Step 3. If it fails on the Glue database.** This is a known problem. You will see an access error that mentions Lake Formation and the database `hdt_dev_curated`.

Why it happens: Terraform removes your permission to delete the database before it removes the database, and it also empties the Lake Formation administrator list. With both gone, AWS refuses the last step. Do not keep retrying `terraform destroy`. Give yourself the permission back first, using the steps below.

**3a. Save who you are.**

```bash
ME="$(aws sts get-caller-identity --query Arn --output text)"
echo "$ME"
```

What it does: stores your AWS user in a shortcut called `ME`. You should see: your user address, which looks like `arn:aws:iam::123456789012:user/your-user-name`. If you sign in with a role instead of a user, use that role's address.

**3b. Make yourself a Lake Formation administrator.**

```bash
aws lakeformation put-data-lake-settings --region ca-central-1 \
  --data-lake-settings '{"DataLakeAdmins":[{"DataLakePrincipalIdentifier":"'"$ME"'"}]}'
```

What it does: sets the administrator list to you. It replaces any list that exists, so only use it in your own account. You should see: no output.

**3c. Check that it worked.**

```bash
aws lakeformation get-data-lake-settings --region ca-central-1 --no-cli-pager
```

You should see: your user address under `DataLakeAdmins`. If the list is empty, do not go on. Run step 3b again.

**3d. Give yourself permission to delete the database.**

```bash
aws lakeformation grant-permissions --region ca-central-1 \
  --principal DataLakePrincipalIdentifier="$ME" \
  --resource '{"Database":{"Name":"hdt_dev_curated"}}' \
  --permissions DROP
```

What it does: lets you delete the database. If your database has a different name, use the name from the error message. You should see: no output.

**3e. Run the destroy again.**

```bash
terraform destroy
```

Type your email address and `yes` again. You should see: `Destroy complete!`

**Step 4. Check what is left.**

- Encryption keys wait 30 days before they are fully deleted. This is normal.
- Open the S3 console in both regions and look for leftover buckets.
- Look at the Billing console after a day, to confirm nothing is still charging.

If `terraform destroy` stops on something other than the Glue database, read which resource it names. Common causes are a bucket that still holds files, a repository that still holds images, or a backup vault that still holds backups. Each of these has a comment in the code that says what to change.
