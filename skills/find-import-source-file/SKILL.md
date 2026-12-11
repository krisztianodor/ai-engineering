---
name: find-import-source-file
description: Find the original uploaded input file (and the importer's conversion result) behind a customer-reported Adriana import problem, such as missing rows or a wrong closing balance, when a Zendesk ticket or issue gives only a company name and a month. Use before reproducing or fixing an importer bug when no test file is attached. Read-only; never changes production data.
---

# Find the import source file (Adriana)

Facts below were verified on 2026-11-20 while working on issue 2662 (Raiffeisen CSV, rows skipped as duplicates). Re-check names if the schema or buckets changed. Never write credentials, hosts or customer data into notes, commits or tickets. Background, the worked case and open questions: `docs/adriana-import-source-file.md` in the ai-engineering repo.

## Rules
- Read-only everywhere: SQL runs in `SET SESSION TRANSACTION READ ONLY`; AWS only `s3api list-*`, `head-object`, `get-*`, `s3 cp` from S3 to local.
- Use the company AWS profile (check `aws sts get-caller-identity`), never a personal one.
- The user gives the DB password at run time; the scripts prompt for it. Never ask for it to be pasted into the chat or stored in a file.
- Downloaded customer files go to the git-ignored `gitignore/<task id>/` folder of the `adriana` repo (ignored by the global gitignore). Never commit or paste their content; analyze with aggregated output only (type, date, id, amount). Anonymize only when asked.
- Run Python on downloaded files with `python3 -I`, from a different directory than the file.

## Where the data is
1. **MySQL (adriana prod).** Tables (Doctrine, underscore naming):
   - `uploaded_file`: `id`, `file_name`, `original_file_name`, `created_at`, `status` (`processed`, `softDeleted`, ...), `file_deleted_at`, `most_importalt_count`, `file_size`, `uploaded_file_group_id`, `uploaded_file_format_id`, `konyvelt_ceg_bank_szamla_id`.
   - `uploaded_file_format.import_converter_class_name` (importer class), `uploaded_file_group.konyvelo_iroda_id`, `bank_szamla` (`szam` account number, `ceg_id`), `ceg.nev` (company name), `tranzakcio.uploaded_file_id`.
   - Raiffeisen files carry the account number (`8-8-8` digits) in `original_file_name`.
2. **S3 bucket `adriana-prod`.** Uploaded file: `userfiles/<konyvelo_iroda_id>/<uploaded_file_group_id>/upload/<file_name>`. The conversion result sits next to it as `upload/converted-<uploaded_file_id>.txt` (JSON: `details` groups `fileban`, `kihagyott`, `mostImportalt`, `marImportalt`, `devizaKovetelmeny`, each with a `data` list; `marImportalt` = rows treated as already imported, which also catches in-file duplicates). Exports land in `download/`.
3. Not useful for adriana uploads: the `import-orchestrator-*` buckets (they serve the Connect flow; adriana code never references them) and `adriana-bank-statement-bucket` (PDF reader). Old repos `receiver-api` and `import-aggregator`/`-converter`/`-uploader` are archived.

## Procedure
1. Get company name (or account number) and month from the ticket. Ask the user for the DB access; run `scripts/list-uploaded-files.sh <company fragment | account> <from> <to-exclusive>` (optionally `CONVERTER_CLASS_PATTERN=%RaiffeisenBank%`). `created_at` is the upload time, not the statement month; widen the window if needed. The company name search may match several companies.
2. For each candidate run `scripts/show-uploaded-file-location.sh <uploaded_file_id>` to get `expected_storage_key`.
3. `aws s3api head-object --bucket adriana-prod --key <key>`. If found, `aws s3 cp` it (and the `converted-*.txt`) to `gitignore/<task id>/`.
4. If it is 404: files are deleted from storage when the processing period is exported or closed, or the user deletes them (`UploadedFileGroup::deleteFiles`, sets `file_deleted_at`). There is no S3 lifecycle rule, but `adriana-prod` is not versioned, so a deleted object is gone. Then search the same office for a **later re-upload of the same statement**: list `userfiles/<konyvelo_iroda_id>/` with `--query "Contents[?contains(Key,'<account digits>')]"`, newest group last. Match a candidate by comparing its row count and dates with the report.
5. If nothing is left, ask the user to get the statement re-exported from the customer.

## Analysis hints
- Raiffeisen CSV V1: first line `Könyvelt tételek`, header on line 2, 9 columns, `;` separated, UTF-8 with BOM, CRLF. The adriana importer uses header row 1.
- Compare `fileban` (rows in file) with `mostImportalt` + `marImportalt` + `kihagyott` in the converted JSON; a gap or unexpected `marImportalt` on a first upload points at hash collisions of identical rows.
- Identity of a bank row in adriana is a hash of amount, currency, transaction id, booking date, message, counter-party, type and account owner (`ImportConverter::generateTranzakcioHash`). Converters that need identical rows kept use `generateTranzakcioHashWithCounter`.

## Environment gotchas
- Homebrew MySQL 9.x client cannot authenticate with `mysql_native_password` (error 2059). Use `MYSQL_BIN=/opt/homebrew/opt/mysql-client@8.0/bin/mysql`.
- Report to the user in Hungarian; separate verified facts from hypotheses.
