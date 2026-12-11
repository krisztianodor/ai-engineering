#!/usr/bin/env bash
# Csak olvasó lekérdezés: feltöltött fájlokat listáz egy időszakra, bankszámlaszám VAGY cégnév alapján.
# Az importer osztály szűrője a CONVERTER_CLASS_PATTERN változóval adható meg (SQL LIKE minta, például
# %RaiffeisenBank%), alapértelmezés: minden importer.
# Használat:
#   DB_HOST=... DB_NAME=... DB_USER=... \
#     ./list-uploaded-files.sh <bankszámlaszám 8-8-8 | cégnév-részlet> <kezdet> <vég, kizárólag>
# Példák:
#   ./list-uploaded-files.sh 12345678-12345678-12345678 2026-10-01 2026-11-01
#   ./list-uploaded-files.sh EUPACK 2026-10-01 2026-11-01
# A jelszót a MYSQL_PWD környezeti változóból veszi, ha nincs megadva, futáskor rejtetten bekéri.
# A script jelszót nem tárol.
# A mysql kliens a MYSQL_BIN változóval adható meg (alapértelmezés: mysql). A MySQL 9.x kliens nem
# tud mysql_native_password hitelesítéssel csatlakozni, ahhoz 8.x kliens kell, például:
#   MYSQL_BIN=/opt/homebrew/opt/mysql-client@8.0/bin/mysql
set -euo pipefail

readonly ACCOUNT_NUMBER_PATTERN='^[0-9]{8}-[0-9]{8}-[0-9]{8}$'
readonly DATE_PATTERN='^[0-9]{4}-[0-9]{2}-[0-9]{2}$'
readonly UNSAFE_COMPANY_NAME_CHARACTERS_PATTERN="['\"\\\\;%_\`]"
readonly MIN_COMPANY_NAME_LENGTH=3
readonly CONVERTER_CLASS_PATTERN_VALID='^[A-Za-z0-9%]+$'

searchTerm="${1:?Hiányzik a bankszámlaszám (8-8-8) vagy a cégnév-részlet}"
periodStartDate="${2:?Hiányzik az időszak kezdete (YYYY-MM-DD)}"
periodEndDate="${3:?Hiányzik az időszak vége, kizárólag (YYYY-MM-DD)}"
: "${DB_HOST:?Hiányzik a DB_HOST}" "${DB_NAME:?Hiányzik a DB_NAME}" "${DB_USER:?Hiányzik a DB_USER}"

converterClassPattern="${CONVERTER_CLASS_PATTERN:-%}"
[[ "$converterClassPattern" =~ $CONVERTER_CLASS_PATTERN_VALID ]] || { echo "Hibás CONVERTER_CLASS_PATTERN" >&2; exit 1; }
[[ "$periodStartDate" =~ $DATE_PATTERN ]] || { echo "Hibás kezdődátum" >&2; exit 1; }
[[ "$periodEndDate" =~ $DATE_PATTERN ]] || { echo "Hibás végdátum" >&2; exit 1; }

if [[ "$searchTerm" =~ $ACCOUNT_NUMBER_PATTERN ]]; then
    searchCondition="uploadedFile.original_file_name LIKE '%${searchTerm}%'"
else
    [[ "$searchTerm" =~ $UNSAFE_COMPANY_NAME_CHARACTERS_PATTERN ]] \
        && { echo "A cégnév-részlet nem tartalmazhat idézőjelet, \\, ;, %, _ vagy \` karaktert" >&2; exit 1; }
    (( ${#searchTerm} >= MIN_COMPANY_NAME_LENGTH )) \
        || { echo "A cégnév-részlet legalább ${MIN_COMPANY_NAME_LENGTH} karakter legyen" >&2; exit 1; }
    searchCondition="company.nev LIKE '%${searchTerm}%'"
fi

if [[ -z "${MYSQL_PWD:-}" ]]; then
    read -r -s -p "Adatbázis jelszó (${DB_USER}@${DB_HOST}): " MYSQL_PWD
    echo >&2
    export MYSQL_PWD
fi

"${MYSQL_BIN:-mysql}" --host="$DB_HOST" --user="$DB_USER" --database="$DB_NAME" --batch --table <<SQL
SET SESSION TRANSACTION READ ONLY;

SELECT
    uploadedFile.id AS uploaded_file_id,
    company.nev AS company_name,
    bankAccount.szam AS bank_account_number,
    uploadedFile.original_file_name,
    uploadedFile.created_at,
    uploadedFile.status,
    uploadedFile.file_deleted_at,
    uploadedFile.most_importalt_count,
    COUNT(transaction.id) AS saved_transaction_count
FROM uploaded_file AS uploadedFile
JOIN uploaded_file_format AS fileFormat
    ON fileFormat.id = uploadedFile.uploaded_file_format_id
LEFT JOIN bank_szamla AS bankAccount
    ON bankAccount.id = uploadedFile.konyvelt_ceg_bank_szamla_id
LEFT JOIN ceg AS company
    ON company.id = bankAccount.ceg_id
LEFT JOIN tranzakcio AS transaction
    ON transaction.uploaded_file_id = uploadedFile.id
WHERE fileFormat.import_converter_class_name LIKE '${converterClassPattern}'
    AND ${searchCondition}
    AND uploadedFile.created_at >= '${periodStartDate}'
    AND uploadedFile.created_at < '${periodEndDate}'
GROUP BY uploadedFile.id, company.nev, bankAccount.szam
ORDER BY uploadedFile.created_at;
SQL
