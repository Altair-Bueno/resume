# Profile format and tuning

The profile is a YAML file. Start from [`profiles/embedded-linux-ch.yaml`](../profiles/embedded-linux-ch.yaml) and change what the CV and the person's limits need.

## Contents

- [Keys](#keys)
- [How a job is scored](#how-a-job-is-scored)
- [Writing ingredients](#writing-ingredients)
- [Languages](#languages)
- [Regions](#regions)
- [Remote policy](#remote-policy)

## Keys

| Key                                     | What it holds                                                                                                                     |
| --------------------------------------- | --------------------------------------------------------------------------------------------------------------------------------- |
| `country`                               | ISO code for EURES `locationCodes` (`ch`, `de`, `at`, …). more-jobs.ch only runs when this is `ch`.                               |
| `eures.queries`                         | `{keyword, where}` pairs. `where` is `EVERYWHERE`, `TITLE` or `DESCRIPTION`.                                                      |
| `more_jobs.slug_pattern`                | Regex tested against the start of each word of the URL slug.                                                                      |
| `ingredients`                           | `{label, points, kind, pattern}`. Labels must be unique. Negative points are penalties.                                           |
| `languages.working`                     | The language the person works in. Ads that never mention it get the `ad_written_in_without_working` factor for the ad's language. |
| `languages.factors`                     | Per language: `required`, `wanted`, `bonus` multipliers. A language that isn't listed never changes the score.                    |
| `regions.factors`                       | Region name → multiplier.                                                                                                         |
| `regions.nuts`                          | NUTS code prefix → `[area, region]`. The longest prefix wins. EURES only.                                                         |
| `regions.postal_codes`, `regions.towns` | Fallbacks for sources without NUTS codes (more-jobs.ch). Towns are checked first.                                                 |

## How a job is scored

For each ingredient, **strength** is:

- `0` if the pattern doesn't match title + description,
- `1` if it does, or `2` if it also matches the title,
- plus `0.25` per extra match, up to `+0.5`.

**Skill points** = Σ strength × points. **Factor** = product of every language factor that applies × the region factor × the ad-language factor. **Fit** = max(0, skill points) × factor. **Match** = fit ÷ best fit.

Ads with skill points ≤ 0 are dropped. Everything else is kept, so weak matches sink to the bottom instead of vanishing.

Points tiers that worked for the example profile:

| Kind                                                                         | Points   |
| ---------------------------------------------------------------------------- | -------- |
| Core skills (what the person wants to do next)                               | 9–10     |
| Strong skills                                                                | 7–8      |
| Supporting skills                                                            | 5–6      |
| Nice to have                                                                 | 1–4      |
| Penalties (wrong field, wrong level, internships, trades, sales, management) | −1 to −8 |

## Writing ingredients

Patterns are Python regexes, matched case-insensitively.

- **Short acronyms: match case-sensitively.** German ads write "Bsp." for "Beispiel", so BSP needs `(?-i:\bBSP\b)(?!\.)`. Use `(?-i:\bCRA\b)` and similar for other short capitals.
- **Short tokens need word boundaries.** Without them, `rauc` matches "Energieverbrauch" and `klima` matches "Arbeitsklima".
- **Generic words get few points.** A bare `security` matches nearly every ad, so give it 1 point and keep a specific entry (CRA, IEC 62443) for the real signal.
- **Include every language the ads use.** German compounds (`Treiberentwicklung`, `hardwarenah`), French (`embarqué`, `temps réel`) and Italian where relevant.
- **Cover adjacent vocabulary.** For embedded work, RTOS/real-time/Echtzeit, microcontroller/MCU/bare-metal and low-level/hardwarenah were needed, or real embedded jobs scored near zero.
- **Fix noise with penalties, not special cases.** If an unrelated kind of job keeps ranking high, add a penalty for its vocabulary.
- **Keep the ingredient list stable once a workbook exists.** `workbook` refuses to sync if labels or their order differ from the sheet. Change points in the sheet, not the profile. To change the list itself, build a new workbook.

Use `jobmatch.py explain --profile … --dir … <ID>` to see which patterns matched, with the matched text.

## Languages

The script finds mentions of English, German, French and Italian (including compounds like "Deutschkenntnisse"). It ignores mentions without language-skill context nearby ("Kenntnisse", "fluent", "C1", "courant", …), which filters out company names and places.

Each mention takes its level from its own comma-separated part of the sentence, or else from the whole sentence:

- **bonus:** "a plus", "advantage", "von Vorteil", "un atout", "nice to have", "wünschenswert", …
- **required:** "fluent", "sehr gute", "verhandlungssicher", "Muttersprache", "C1/C2", "must", "vorausgesetzt", "courant", …
- **wanted:** anything else.

Languages joined by "und/and" in one part share a level, so "Deutsch und Englisch vorausgesetzt" makes both required. The ad's own language is guessed from common words.

Example factors for "German is fine, no French or Italian; can't apply if German is a hard requirement":

| Situation                                      | Factor |
| ---------------------------------------------- | ------ |
| German required                                | 0      |
| German wanted / bonus                          | 1      |
| French or Italian required                     | 0      |
| French or Italian wanted                       | 0.3    |
| French or Italian bonus                        | 0.9    |
| Ad in German, English not mentioned            | 0.85   |
| Ad in French or Italian, English not mentioned | 0.3    |

Language detection is regex-based. When a promising job scores 0, check it with `explain`. In the sheet, moving a language from "Languages required" to "Languages wanted" fixes the row, because the factor is a formula.

## Regions

The example profile maps Swiss NUTS codes to cantons and language regions: Vaud, Geneva, Neuchâtel and Jura are French-speaking; Valais and Fribourg are bilingual; Ticino is Italian-speaking; Graubünden is German/Italian/Romansh; the rest is German-speaking. 4-character codes (`CH05` → Eastern Switzerland) and plain `CH` are mapped too.

For another country, replace `regions.nuts` with that country's NUTS codes (Eurostat publishes the list) and pick region names that mean something for the person's languages or commute.

## Remote policy

"fully remote", "100% remote" or "remote-first" → **Remote**. Otherwise "hybrid", "home office", "remote" or "télétravail" → **Hybrid**. Anything else → **On-site** (which includes "not stated"). This isn't part of the score: it's a column to filter on.
