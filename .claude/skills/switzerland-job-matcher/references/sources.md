# Data sources

`jobmatch.py fetch` implements both sources below. Read this when a fetch fails, or when the user wants to add a source.

## EURES (any EU/EEA country and Switzerland)

The search page (`europa.eu/eures/portal/jv-se/search?...`) is a JavaScript app, so fetching it returns only "Loading...". The script calls the backend the page uses. It's unofficial, but documented by the community at <https://github.com/rorar/EURES-API-Documentation> (`openapi.yaml`).

- **Search:** `POST https://europa.eu/eures/api/jv-searchengine/public/jv-search/search`
- **One ad:** `GET https://europa.eu/eures/api/jv-searchengine/public/jv/id/{id}?requestLang=en`
- **Link for a human:** `https://europa.eu/eures/portal/jv-se/jv-details/{id}?lang=en`

Every key in the search body is required, even the empty ones (see `fetch_eures` in the script). The response is `{"numberRecords", "jvs", "facets"}`. Each job has `id`, `title`, `description`, `employer.name`, `locationMap` (country → NUTS codes, sometimes `null`), `creationDate` (ms) and `availableLanguages`.

Known behaviour:

- **`requiredLanguages` breaks the API.** Any value returns HTTP 500, so the script leaves it empty and reads languages from the text.
- **Keyword matching is loose.** Broad words ("IoT", "BSP") match thousands of unrelated ads. Restrict rare words to `DESCRIPTION` and job titles to `TITLE`.
- **`publicationPeriod`** is `LAST_DAY`, `LAST_THREE_DAYS`, `LAST_WEEK` or `LAST_MONTH`. `--period auto` uses `LAST_MONTH` on the first run or after a week, otherwise `LAST_WEEK`.
- **Paging:** 50 per page, 0.3 s between pages, `--max-pages` (default 6) per query.
- **If search returns 404,** the path changed. Check the community docs.

EURES only carries what each country's public employment service passes on. Many tech employers post only on national job boards or their own sites.

## more-jobs.ch (Switzerland only)

About 100,000 current Swiss ads, many from employers that never post on EURES. In the original run it roughly doubled the useful matches. It has no API or feed.

**Stay within its rules.** robots.txt disallows `?q=` (search), `?page=` (paging) and `?mode=redirect`. The terms say automated use must follow robots.txt. The script uses only what's allowed:

- `https://www.more-jobs.ch/sitemap.php`, an index of 5 sitemaps (`?start=0`, `20000`, …) listing about 99,000 `/emploi/{slug}-{id}.html` URLs, without dates.
- The job pages, each with a schema.org `JobPosting` in `<script type="application/ld+json">`: `title`, `description` (HTML), `datePosted`, `hiringOrganization.name`, `jobLocation.address` (`addressLocality`, sometimes `postalCode`).

The script filters URLs by `more_jobs.slug_pattern` (start of a word only, so `iot` doesn't match "bibliothécaire"), skips IDs already cached or already in `--xlsx`, and fetches 4 pages at a time with 2 retries and a generic User-Agent. `--limit` caps the number of pages for a trial run. Downloading the sitemaps takes most of the time (a few minutes).

Limits:

- The slug filter misses ads with generic titles ("Software Engineer") that mention the field only in the text. Widening it means thousands more pages.
- The site also aggregates other sources, so the same job can appear under two recruiters. The script drops a more-jobs ad when its normalised title and company match an EURES ad.

## Adding a source

Before adding any site (jobs.ch, LinkedIn, company career pages), read its robots.txt and terms of use and tell the user what they allow. Don't scrape what they forbid, and don't log in to scrape. If a site is allowed, add a `fetch_<site>` function that writes `raw-<site>.json` with the same fields as more-jobs (`id`, `title`, `description`, `company`, `locality`, `postal_code`, `posted`, `url`), and include it in `cmd_score`.
