#!/usr/bin/env bash
# Csak olvasó lekérdezés: egy feltöltött fájl tárolási útvonalának összetevőit adja meg.
# Az adriana a fájlt ide teszi: userfiles/<konyvelo_iroda_id>/<uploaded_file_group_id>/upload/<file_name>
# Használat:
#   MYSQL_BIN=/opt/homebrew/opt/mysql-client@8.0/bin/mysql DB_HOST=... DB_NAME=... DB_USER=... \
#     ./show-uploaded-file-location.sh 6094253
# A jelszót a MYSQL_PWD környezeti változóból veszi, ha nincs megadva, futáskor rejtetten bekéri.
set -euo pipefail

readonly UPLOADED_FILE_ID_PATTERN='^[0-9]+$'

uploadedFileId="${1:?Hiányzik az uploaded_file azonosító}"
: "${DB_HOST:?Hiányzik a DB_HOST}" "${DB_NAME:?Hiányzik a DB_NAME}" "${DB_USER:?Hiányzik a DB_USER}"

[[ "$uploadedFileId" =~ $UPLOADED_FILE_ID_PATTERN ]] || { echo "Hibás uploaded_file azonosító" >&2; exit 1; }

if [[ -z "${MYSQL_PWD:-}" ]]; then
    read -r -s -p "Adatbázis jelszó (${DB_USER}@${DB_HOST}): " MYSQL_PWD
    echo >&2
    export MYSQL_PWD
fi

"${MYSQL_BIN:-mysql}" --host="$DB_HOST" --user="$DB_USER" --database="$DB_NAME" --batch --table <<SQL
SET SESSION TRANSACTION READ ONLY;

SELECT
    uploadedFile.id AS uploaded_file_id,
    uploadedFile.file_name,
    uploadedFile.uploaded_file_group_id,
    fileGroup.konyvelo_iroda_id,
    uploadedFile.file_size,
    uploadedFile.created_at,
    uploadedFile.file_deleted_at,
    CONCAT('userfiles/', fileGroup.konyvelo_iroda_id, '/', uploadedFile.uploaded_file_group_id, '/upload/',
        uploadedFile.file_name) AS expected_storage_key
FROM uploaded_file AS uploadedFile
LEFT JOIN uploaded_file_group AS fileGroup
    ON fileGroup.id = uploadedFile.uploaded_file_group_id
WHERE uploadedFile.id = ${uploadedFileId};
SQL
