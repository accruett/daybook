# Database backups

`Backups::Dump` runs every night at 2am Mumbai time (`config/recurring.yml`). It runs
`pg_dump --format=custom` on `daybook_app_production` and uploads the result to the
S3 bucket in `ap-south-1` named in the production credentials (`backups.bucket`), as
`daybook_app_production/YYYY-MM-DDTHHMM.dump`. Take one by hand (e.g. before a risky
migration) with:

```sh
bin/kamal app exec "bin/rails backups:dump"
```

The queue and cache databases aren't backed up: `db:prepare` recreates them empty on boot.
`daybook_production` (the retired portfolio app) isn't touched.

## Retention

The bucket has a lifecycle rule that expires objects 28 days after creation, so the privacy
policy's "no more than 30 days" holds even when S3 expires them a day or two late. Keep the
rule at 28 days or less unless the privacy policy changes too.

## Bucket and IAM setup

The app's IAM user (`daybook-backups`) can only add new objects: no get, list or delete, and
no overwriting an existing key. A leaked key (it's in the production credentials baked into
the image) then can't read old dumps or replace them with junk. Restores use your own AWS
credentials, never the app's.

Its only policy (replace `<bucket>`), following AWS's "Enforce conditional writes" example:

```json
{
  "Version": "2012-10-17",
  "Statement": [
    {
      "Sid": "PutOnlyNewKeys",
      "Effect": "Allow",
      "Action": "s3:PutObject",
      "Resource": "arn:aws:s3:::<bucket>/*",
      "Condition": { "Null": { "s3:if-none-match": "false" } }
    },
    {
      "Sid": "MultipartParts",
      "Effect": "Allow",
      "Action": "s3:PutObject",
      "Resource": "arn:aws:s3:::<bucket>/*",
      "Condition": { "Bool": { "s3:ObjectCreationOperation": "false" } }
    },
    {
      "Sid": "AbortFailedMultipart",
      "Effect": "Allow",
      "Action": "s3:AbortMultipartUpload",
      "Resource": "arn:aws:s3:::<bucket>/*"
    }
  ]
}
```

The first statement allows only uploads that send `If-None-Match: *`, which S3 refuses when
the key already exists, so the key can create new dumps but never overwrite one. Dump sends
that header. Dumps over 100 MB go up in parts: the second statement lets the parts through
(they can't carry the header and don't create an object), and the final
`CompleteMultipartUpload` is still held to the first.

Also on the bucket: Block Public Access on (all four settings), default encryption (SSE-S3),
versioning off (the lifecycle rule would otherwise need to expire old versions too), and a
second lifecycle rule that deletes incomplete multipart uploads after 1 day.

## Test restore (into a scratch database)

Do this after setting backups up, and again every few months.

1. Download the latest dump on your laptop (with your own AWS credentials):

   ```sh
   aws s3 ls s3://<bucket>/daybook_app_production/ --region ap-south-1
   aws s3 cp s3://<bucket>/daybook_app_production/<file>.dump latest.dump --region ap-south-1
   scp latest.dump ubuntu@daybook.accruett.com:~/
   ```

2. On the server, restore it into a scratch database next to production:

   ```sh
   docker exec daybook-db createdb -U daybook daybook_restore_test
   docker exec -i daybook-db pg_restore -U daybook --no-owner --exit-on-error \
     -d daybook_restore_test < ~/latest.dump
   ```

3. Compare a few counts with production (the dump is up to a day old, so they may trail a
   little) and check the latest migration matches:

   ```sh
   for db in daybook_app_production daybook_restore_test; do
     docker exec daybook-db psql -U daybook -d $db -tAc \
       "select '$db', (select count(*) from users), (select count(*) from entries),
        (select count(*) from budgets), (select max(version) from schema_migrations)"
   done
   ```

4. Clean up:

   ```sh
   docker exec daybook-db dropdb -U daybook daybook_restore_test
   rm ~/latest.dump
   ```

## Real restore (after data loss)

1. Download the dump to the server as in step 1 above.
2. Stop the app so nothing writes meanwhile: `bin/kamal app stop`.
3. Recreate the database and restore:

   ```sh
   docker exec daybook-db dropdb -U daybook daybook_app_production
   docker exec daybook-db createdb -U daybook daybook_app_production
   docker exec -i daybook-db pg_restore -U daybook --no-owner --exit-on-error \
     -d daybook_app_production < ~/latest.dump
   ```

4. Start the app: `bin/kamal app boot`. `db:prepare` runs any migrations newer than the dump.

5. Delete again the accounts deleted since the dump. Every deletion emails
   support@accruett.com an "[Daybook] Account N deleted" message with the time and the command
   to run; for each one sent after the dump's time, run it:

   ```sh
   bin/kamal app exec 'bin/rails runner "User.find_by(id: N)&.destroy!"'
   ```

   No-email accounts deleted by `Accounts::DeleteAbandoned` need nothing: the next nightly run
   deletes them again.

Anything else written after the dump is lost.
