---
name: switzerland-job-matcher
description: Find job ads in Switzerland (or any EU/EEA country) that match a person's CV, score each one with weighted skills plus language and region rules, and keep a ranked spreadsheet whose scores are live formulas the user can tune. Pulls from the EURES job API and more-jobs.ch. Use this whenever the user wants to search for jobs, rank or shortlist vacancies against their resume or CV, find jobs that fit their skills in Switzerland or Europe, check which job ads need German/French/Italian, refresh or re-sync an existing job list, or tune how jobs are scored, even if they don't mention EURES, more-jobs.ch or spreadsheets.
---

# Switzerland job matcher

Turns a CV into a ranked list of job ads from EURES and, for Switzerland, more-jobs.ch. The result is a workbook with two tabs:

- **Jobs:** one row per ad, with link, company, region, remote policy, languages, the posting date and one column per skill. Match, Fit, Skill points and the language factor are formulas.
- **Weights:** points per skill, language and region factors, and the last sync.

Changing a number on Weights re-scores every job, so the user tunes the ranking without you.

All the mechanical work is in `scripts/jobmatch.py` (in this skill's directory). Your job is the judgment: turning the CV into a profile, reading the results and tuning. The script needs [uv](https://docs.astral.sh/uv/) (it declares its own Python dependencies). Run it as `<skill-dir>/scripts/jobmatch.py <command> --profile <profile.yaml> --dir <work-dir>`.

## 1. Ask first

Get these before fetching anything. Ask in one go, and skip what the user already said:

1. **The CV.** A file (YAML, JSON, Markdown, PDF) or pasted text.
2. **Languages.** Their level in each, and hard limits. For example: "German is fine, never French or Italian; I can't apply if German is required." These become the language factors.
3. **Where.** Country, and regions they would or wouldn't move to.
4. **The spreadsheet.** Where do they want to work with it?
   - **Local `.xlsx`** (default): opens in Excel, Numbers or LibreOffice.
   - **Google Sheets or Excel online:** you still build the `.xlsx`, and the user imports it (Google Sheets: File → Import → Upload). Named ranges, links and formulas survive the import. If a connector for their sheet tool is available in this session, offer to do the upload.
5. **Working directory** for caches and the workbook. The files describe a job search, so keep them out of anything shared or published: a directory outside the repo, or one the repo's `.gitignore` covers. Check with `git check-ignore` before writing inside a repo.

## 2. Write the profile

Copy [`profiles/embedded-linux-ch.yaml`](profiles/embedded-linux-ch.yaml) into the working directory and adapt it. Read [`references/profile.md`](references/profile.md) first: it has the format, the scoring maths and the regex pitfalls.

- **Queries:** 10–15 from the CV's skills and headline, in the languages of the target country. Specific terms search `EVERYWHERE`, rare ones `DESCRIPTION`, job titles `TITLE`.
- **Ingredients:** one entry per skill the person has, weighted by what they want to do next, not just what they've done most. Add penalties for the kinds of job they don't want.
- **Language and region factors** from step 1.

Show the user the ingredient list and the factors before fetching, because those decide the ranking.

## 3. Fetch, small first

```bash
jobmatch.py fetch --profile P --dir D --max-pages 1 --limit 30
jobmatch.py score --profile P --dir D
```

A trial run takes a few minutes (most of it is downloading the more-jobs.ch sitemaps). When the top of the list looks sane, run the full fetch with the defaults (`--max-pages 6`, no `--limit`). Ads are cached in `D/raw-*.json`, so re-scoring never re-fetches, and later fetches only download new ads.

## 4. Tune before building

`score` prints the top 25 and writes `D/scored.json`. Read it critically:

- **Top 20 by hand.** Keyword noise (an ad mentioning Rust once, a security officer role) means a weight or a penalty needs changing.
- **Hidden gems.** Look further down for real matches that score low. Use `jobmatch.py explain --profile P --dir D <ID>` to see which patterns hit, with the matched text. Fix the cause by adding or changing an ingredient, never by special-casing one ad.
- **Zeros from language detection.** A promising job with factor 0 probably had a language marked "required". `explain` prints the clauses it read.

Edit the profile and re-run `score` until the top looks right. Then build:

```bash
jobmatch.py workbook --profile P --dir D            # writes D/jobs.xlsx
```

## 5. Hand over

Tell the user where the file is and how to use it:

- Sort by **Match** (rows are already sorted when built). Freeze panes, the Remote dropdown and filters are set up.
- Tune the **Points** and factors on Weights. Scores update, but the row order doesn't, so re-sort afterwards.
- **Mark rows with fill colour only** (the fill tool or "paste format only"). Pasting a whole cell to spread its colour also pastes the Job link and title, and the row then opens a different ad.
- Language, region and remote policy come from regular expressions. Check them before applying.
- To fix a misread language, move it from "Languages required" to "Languages wanted" in the row. The formulas do the rest.
- What's not covered: jobs.ch, LinkedIn and company career sites. See [`references/sources.md`](references/sources.md) before adding any source.

## 6. Re-syncing later

1. Read "Last sync" on the Weights tab, or `D/sync.json`.
2. If the sheet lives in Google Sheets or Excel online, ask the user to download it as `.xlsx` first, and to re-import it afterwards (Google Sheets: File → Import → Replace spreadsheet keeps the URL).
3. Run `fetch --profile P --dir D --xlsx <file>` (`--period auto` picks a week or a month from the last sync), `score`, then `workbook --xlsx <file>`.

`workbook` on an existing file only appends new rows, extends the Match formulas and updates "Last sync". The user's colours, edits and tuned weights stay. It refuses to run if the profile's ingredient list no longer matches the sheet's. Don't rebuild the Jobs tab from scratch, because that wipes the user's work. If the ingredient list has to change, build a second workbook.

## When something fails

- **EURES search returns 404 or 500:** the unofficial API changed, or a filter it can't handle was sent. See [`references/sources.md`](references/sources.md).
- **Certificate errors:** the script uses the OS trust store (`truststore`). If it still fails, the network is intercepting TLS; tell the user rather than disabling verification.
- **A country other than Switzerland:** EURES works for any EU/EEA country. Change `country`, the queries' languages, and the NUTS mapping. more-jobs.ch is skipped automatically.
