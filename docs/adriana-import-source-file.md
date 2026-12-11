# Adriana: honnan szerezhető be egy importált fájl, és mit tanít az esetből

Ellenőrzés dátuma: 2026-11-20. Alapja egy valós hibajegy vizsgálata (Raiffeisen CSV, azonos sorok kihagyása). Az eljárás lépésenkénti változata a `skills/find-import-source-file/SKILL.md`. Ügyfélnév, számlaszám, prod host és hitelesítő adat nem szerepel itt, és nem is szabad beleírni.

## Mikor kell

Egy ügyfél azt jelzi, hogy egy importált fájlból sor hiányzik, vagy a záróegyenleg nem egyezik, a jegyben viszont nincs csatolt fájl (csak cégnév és hónap). A hiba reprodukálásához az eredeti bemeneti fájl kell.

## Két külön import-útvonal

| | Adriana (PHP) | Connect + import-orchestrator (TS) |
|---|---|---|
| Fájl helye | adriana saját tároló (`adriana-prod` S3 bucket, `userfiles/…`) | orchestrator import bucket (`import-orchestrator-<stage>-import-bucket`) |
| Egyediség | `egyedi_azonosito` hash (`ImportConverter::generateTranzakcioHash`) | `uniqueId` = a konvertált sor SHA-256 hash-e (`UniqueIdGenerator`) |
| Duplikátumszűrés | `TranzakcioEntityMapper::checkIfAlreadyImported` | Connect backend upsert: `entry.uniqueId` + `groupId` (`apps/backend/file/file.repository.ts`) |

Az adriana kódja sehol nem hivatkozik az orchestratorra, ezért egy adrianás feltöltést az orchestrator bucketekben nem érdemes keresni. Az archivált repók (`receiver-api`, `import-aggregator`, `import-converter`, `import-uploader`, `importer-after-process`, `importer-notification-service`) már nem az élő útvonal.

## Adatbázis (MySQL, Doctrine, `underscore_number_aware` elnevezés)

- `uploaded_file`: `id`, `file_name` (tárolt név), `original_file_name`, `created_at` (a feltöltés ideje, nem a kivonat hónapja), `status` (`processed`, `softDeleted`, …), `file_deleted_at`, `most_importalt_count`, `file_size`, `uploaded_file_group_id`, `uploaded_file_format_id`, `konyvelt_ceg_bank_szamla_id`.
- `uploaded_file_format.import_converter_class_name`: melyik importer dolgozta fel.
- `uploaded_file_group.konyvelo_iroda_id`: a könyvelőiroda azonosítója.
- `bank_szamla`: `szam` (számlaszám), `ceg_id`; `ceg.nev`: cégnév (a `ceg` táblában partnercégek is vannak, a cégnévkeresés többet találhat).
- `tranzakcio.uploaded_file_id`: a mentett tranzakciók. Fontos: egy `processed`, 151 sort importált feltöltésnél a lekérdezés 0 hozzákapcsolt tranzakciót adott. Hogy miért (leválasztás törléskor, vagy más tárolás, például Bifrost/Redis), nincs megállapítva.

## Tároló (S3 `adriana-prod`)

- Feltöltött fájl: `userfiles/<konyvelo_iroda_id>/<uploaded_file_group_id>/upload/<file_name>` (a kódban `UploadedFileGroup::getUploadedFilesPath`).
- Konverziós eredmény: ugyanott `converted-<uploaded_file_id>.txt`. JSON, `details` csoportok: `fileban` (sorok a fájlban), `kihagyott`, `mostImportalt`, `marImportalt`, `devizaKovetelmeny`. A `marImportalt` olyan sor, amit az importer már importáltnak vett, a fájlon belüli azonos hash-ű sort is.
- Export: `download/` mappa.
- A mappaazonosítók (iroda, csoport) az adatbázisból jönnek, nem kikövetkeztethetők.

## Megőrzés (ellenőrzött)

- A fájl törlődik a lemezről, ha a feldolgozási időszakot exportálják vagy lezárják, vagy a felhasználó törli (`UploadedFileGroup::deleteFiles`, `file_deleted_at` kitöltődik). A vizsgált esetben ez a feltöltés után pár órával megtörtént.
- Egyik érintett bucketen (`adriana-prod`, orchestrator import/processing bucketek) sincs lifecycle-szabály. Az `adriana-prod` nincs verziózva, ezért a törölt objektum nem állítható vissza (`head-object` 404, `list-object-versions` üres).
- Mégis előfordul, hogy a fájl más helyen megvan: az ügyfél a kivonatot később újra feltöltheti egy újabb csoportba (más `uploaded_file_group_id`) ugyanannál az irodánál. Ezt a számlaszám részlet alapján lehet megtalálni az iroda mappájában.

## Az eset (névtelenül): azonos sorok kihagyása

- Tünet: ugyanazon a napon több azonos bankköltségnél a második sor nem töltődött be, a záróegyenleg eltért.
- Ok (igazolva a valós fájlon): a Raiffeisen CSV (V1, 9 oszlop) 4 párban teljesen azonos `Díj, jutalék` sort tartalmazott (azonos dátum, azonos **nem üres** azonosító, azonos összeg). A hash így azonos, az adriana a második sort „már importáltnak" vette: a fájl 179 sorából 175 `mostImportalt`, 4 `marImportalt`, 0 `kihagyott`. Az eltérés együtt 6 569,29 HUF volt.
- A jegy feltételezése (üres vagy azonos azonosító) pontosítva: itt az azonosító nem üres, hanem a két sorban azonos.
- Javítás (a munkafában, commit nélkül, mindkét repóban): az első előfordulás megtartja a mostani azonosítót, a fájlon belüli további azonos sorok `-2`, `-3` utótagot kapnak. Adriana: `UniqueIdentifierForRepeatedLinesTrait`. Orchestrator: `UniqueIdGenerator.distinguishRepeatedUniqueIds` az `afterAllRowConverted` hookban. Ez azért visszafelé kompatibilis, mert a már importált sorok azonosítója nem változik.
- Szerkezeti kitettség: az adriana 221 converteréből 83 használ számláló nélküli hash-t (15 számlálós), az orchestratorban kb. 180 converter `uniqueId`-je a konvertált sor hash-e. Hogy melyik bankot érinti valójában, az attól függ, van-e a hash-ben bank által adott soronkénti egyedi mező. Ezt bankonként még nem néztük végig.

## Nem igazolt, nyitott

- Az az eredeti fájl, amelyre a hibát jelezték, nem volt meg; a hibát egy későbbi, azonos számlájú feltöltésen igazoltuk.
- A `tranzakcio` kapcsolat hiánya (fent).
- A `converted-<id>.txt` és a feltöltés összepárosítása a tartalom (sorszám) egyezésén alapul.

## Biztonság és adatkezelés

- Csak olvasás: SQL `READ ONLY` munkamenetben, AWS-en `list`, `head`, `get`, letöltés S3-ról helyi mappába.
- A jelszót a felhasználó adja meg futáskor; fájlba, chatbe vagy commitba nem kerülhet.
- Letöltött ügyféladat az adriana repó git-ignore-olt `gitignore/<feladat>/` mappájába megy. Commitba és jegybe nem kerül, elemzéskor csak összesített adat (típus, dátum, azonosító, összeg) jelenik meg.
- Céges AWS-profilt használj, személyeset ne.
- A Homebrew MySQL 9.x kliens `mysql_native_password` hitelesítésnél hibát ad (2059); 8.x kliens kell (`mysql-client@8.0`).
