# Setup

Run every command from the repo root with the virtual environment active.
You need git, Python 3.11, the Azure CLI, Terraform and OpenSSL.

## 1. Accounts

- An Azure subscription where you are Owner.
- A Snowflake trial: Enterprise edition, on Azure, South Central US.

## 2. Snowflake key pair

```bash
mkdir -p ~/.snowflake && chmod 700 ~/.snowflake
openssl genrsa 2048 | openssl pkcs8 -topk8 -inform PEM -nocrypt -out ~/.snowflake/readmit_key.p8
chmod 600 ~/.snowflake/readmit_key.p8
openssl rsa -in ~/.snowflake/readmit_key.p8 -pubout | grep -v 'PUBLIC KEY' | tr -d '\n'
```

The last command prints the **public** key. In a Snowsight worksheet, as `ACCOUNTADMIN`:

```sql
ALTER USER <your user> SET RSA_PUBLIC_KEY = '<public key>';
```

## 3. Azure resources

```bash
az login
cp infra/terraform.tfvars.example infra/terraform.tfvars   # then fill it in
terraform -chdir=infra init
terraform -chdir=infra plan -out=main.tfplan
terraform -chdir=infra apply main.tfplan
```

Terraform keeps its state in `infra/terraform.tfstate` on your machine. Do not delete it.

## 4. Settings

```bash
cp .env.example .env
terraform -chdir=infra output
```

Fill in `.env` from the output and your Snowflake account.

## 5. Snowflake objects and Azure consent

```bash
python -m pipeline setup
python -m pipeline integrations
```

The second command prints two consent links and two app names. Open each link, sign in to the
tenant that holds the subscription, and accept. Then, in the Azure portal, open the storage account
and choose **Access control (IAM) > Add role assignment**:

| App from | Role |
|---|---|
| `READMIT_STORAGE` | Storage Blob Data Reader |
| `READMIT_QUEUE` | Storage Queue Data Contributor |

Search for the part of the app name **before the underscore**. Roles can take several minutes to
take effect.

## 6. Deploy and load

```bash
python -m pipeline deploy
python -m pipeline convert
python -m pipeline upload
python -m pipeline wait
python -m pipeline status
```

`status` compares the result with the expected full load, and exits with an error if anything
differs.

## 7. Model

```bash
python -m pipeline model
```

## 8. Test the incremental load

```bash
python -m pipeline upload --batch 1 --name encounters_01_again.parquet
python -m pipeline wait --rows 111942
python -m pipeline status
```

Bronze grows by 10,176 rows. Silver and fact must not change. `status` will report the larger
bronze count as a difference, which is expected here.

## 9. Stop

```bash
python -m pipeline suspend
```

To remove the Azure resources, run `terraform -chdir=infra destroy`. In Snowflake, drop the
database, the warehouse and both integrations.

## Troubleshooting

- **Pipe loads nothing:** run `status` and read the pipe error. The usual cause is a missing consent
  or role assignment.
- **Upload is refused with 403:** your own storage role can take a few minutes after `apply`.
- **Upload says the file exists:** Snowpipe ignores file names it has already loaded. Use `--name`.
