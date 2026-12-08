# HL7 listener: build, push and test

## 1. Create the repository and the rest of the infrastructure
```bash
terraform apply          # hl7_listener_count is 0, so no container runs yet
terraform output ecr_repository_url
```

## 2. Build and push the image
Mac with Apple silicon: the platform flag is required, because Fargate runs x86.
```bash
REPO=$(terraform output -raw ecr_repository_url)
aws ecr get-login-password --region ca-central-1 | docker login --username AWS --password-stdin "${REPO%%/*}"
docker build --platform linux/amd64 -t "$REPO:latest" listener/
docker push "$REPO:latest"
```

## 3. Start the listener
Set `default = 1` for `hl7_listener_count` in `variables.tf`, then run `terraform apply`.

## 4. Test it on your own computer first
Run these from the folder with the `.tf` files. The listener runs locally and writes to the real raw bucket, using your AWS login.
```bash
pip install boto3
RAW_BUCKET=$(terraform output -raw raw_bucket_name) TABLE_NAME=$(terraform output -raw messages_table_name) python listener/listener.py
```
In a second terminal, in the same folder:
```bash
python tools/send_hl7.py --count 5
aws s3 ls s3://$(terraform output -raw raw_bucket_name)/hl7/
```
The load balancer is internal, so from your laptop you can only test the local copy. Testing through the load balancer needs a machine inside the VPC or a VPN.

## Batch files
```bash
./tools/upload_batch.sh path/to/file-or-folder
```
Files land in the raw bucket under `batch/`.
