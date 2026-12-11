# Google Play review access

Google's reviewers must be able to sign in. AdvocateMate only lets in a Google account
whose email matches an advocate code in the registry, so the review needs its own
Google account and its own test code.

## 1. Reviewer Google account (owner)

1. Create a new Gmail account used only for the Play review.
2. Leave 2-Step Verification **off** for it. A code sent to a phone would stop the reviewer.
3. Sign in to it once on any phone or browser so Google finishes setting it up.
4. Send the address to the developer. Keep the password to yourself: you type it into Play.

## 2. Server and Google sign-in (developer)

**Done 11 Dec 2026:** code 99002 "Google Play reviewer" was added on the live server for the
owner's chosen reviewer Gmail (already a Google sign-in test user). No other code changed.
99001 is the tester code. The server image has no `scripts` folder, so the import was run as
inline Python calling `app.services.registry.import_rows(..., keep_missing=True)` through
`docker compose exec -T api python -`.

Registry row, added on the live server with `--keep-missing` so no other code changes:

```
advocate_code,full_name,email,status
99002,Google Play reviewer,<reviewer gmail>,active
```

```
python -m scripts.import_registry reviewer.csv --source "AdvocateMate test accounts" --keep-missing --dry-run
python -m scripts.import_registry reviewer.csv --source "AdvocateMate test accounts" --keep-missing
```

While the Google sign-in screen (Google Cloud project "advocatemate", owned by
advocatemate01@gmail.com) is still in **Testing**, add the reviewer Gmail as a test user
under Google Auth Platform > Audience. Once it is **In production**, that is not needed.

## 3. Play Console > App content > Sign in details (owner)

- Is any part of your app restricted? **Yes**
- Name: `Google Play review account`
- Username: the reviewer Gmail
- Password: typed by the owner
- Any other information:

> AdvocateMate is for registered advocates of the High Court of Andhra Pradesh.
> Tap "Sign in with Google" and choose the account above. When the app asks for an
> advocate code, enter 99002. All features are available after that. There are no
> payments, one-time codes or second devices.

After this is saved, Target audience opens (answer: 18 and over only), then the
Data safety answers that are already saved as a draft can be submitted.
