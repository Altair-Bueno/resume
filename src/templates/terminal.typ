// Terminal: a nerdy resume set entirely in IBM Plex Mono, with light code
// editor colours, `#` section headings, `//` comments for secondary details
// and dates written as Rust ranges (`2024-10..`, `2022-11..2023-09`).
// Use for: startups and edge computing companies.

#import "/src/lib/format.typ": *

#let ink = rgb("#1f2328")
#let comment = rgb("#59636e")
#let key = rgb("#0550ae")
#let literal = rgb("#116329")
#let keyword = rgb("#8250df")
#let semibold = "IBM Plex Mono SmBld"

/// Dates as a Rust range: `2022-11..2023-09`, or `2024-10..` while ongoing.
#let dates(entry) = text(
  fill: literal,
  entry.start
    + ".."
    + entry.at(
      "end",
      default: "",
    ),
)

#let note(body) = text(font: "IBM Plex Mono", fill: comment)[\/\/~#body]

#let header(person) = {
  block(below: 0.9em)[#text(font: semibold, size: 17pt, person.name) #h(
      0.4em,
    ) #note(person.headline)]
  contact-grid(person, columns: 2, fill: key, gap: 0.5em, row-gutter: 0.45em)
  block(above: 0.9em, person.summary)
}

#let section(title, body) = {
  block(above: 1em, below: 0.55em, sticky: true, text(
    font: semibold,
    size: 10pt,
  )[#text(fill: keyword)[\#] #title])
  body
}

#let entry(title, right: none, sub: none, body: none, bullets: ()) = block(
  above: 0.75em,
  breakable: true,
  {
    block(below: 0.45em, sticky: true, {
      grid(
        columns: (1fr, auto),
        column-gutter: 1.5em,
        strong(title), right,
      )
      if sub != none {
        v(0.3em, weak: true)
        sub
      }
    })
    if body != none { body }
    if bullets.len() > 0 { list(..bullets) }
  },
)

#let joined(..parts) = parts.pos().filter(x => x != none).join(", ")

#let render-section(key-name, entries, data) = {
  if key-name == "skills" {
    let rows = entries.map(group => (group.name, group.items.join(", ")))
    if languages-in-skills(data) { rows.push((t("languages"), spoken(data))) }
    grid(
      columns: (auto, 1fr),
      column-gutter: 1.2em,
      row-gutter: 0.5em,
      ..rows.map(((name, items)) => (text(fill: key, name), items)).flatten(),
    )
  } else if key-name == "languages" {
    par(spoken(data))
  } else if key-name == "experience" {
    for position in entries {
      entry(
        position.title,
        right: dates(position),
        sub: [#link(position.organization.url, text(
            fill: key,
            position.organization.name,
          )) #if "location" in position { note(position.location) }],
        bullets: position.at("highlights", default: ()),
      )
    }
  } else if key-name == "education" {
    for degree in entries {
      entry(
        [#degree.degree #t("degree-of") #degree.field],
        right: dates(degree),
        sub: [#link(degree.institution.url, text(
            fill: key,
            degree.institution.name,
          )) #if "grade" in degree { note(degree.grade) }],
      )
    }
  } else if key-name == "certifications" {
    for c in entries {
      entry(
        [#link(c.url, c.name) #note(c.issuer)],
        right: text(fill: literal, c.date),
      )
    }
  } else if key-name == "projects" {
    for project in entries {
      let sentences = (
        (project.summary,) + project.at("highlights", default: ())
      ).map(s => if type(s) == str { s.trim(".", at: end) } else { s })
      entry(
        link(project.url, project.name),
        right: link(project.url, text(fill: key, display-url(project.url))),
        body: [#sentences.join(". "). #note(project.keywords.join(", "))],
      )
    }
  } else if key-name == "contributions" {
    for contribution in entries {
      entry(
        link(contribution.url, contribution.name),
        right: link(contribution.url, text(
          fill: key,
          display-url(contribution.url),
        )),
        bullets: contribution.highlights,
      )
    }
  } else if key-name == "publications" {
    publications(entries, style: "ieee")
  }
}

/// For startups and edge computing: IBM Plex Mono throughout, light syntax
/// colours, `#` headings and dates written as Rust ranges.
#let render(data) = {
  set page(paper: "a4", margin: (x: 1.2cm, y: 1.2cm))
  set text(font: "IBM Plex Mono", size: 8.5pt, fill: ink, lang: data.locale)
  set par(leading: 0.45em, spacing: 0.6em)
  set list(
    marker: text(fill: comment, [-]),
    indent: 0pt,
    body-indent: 0.7em,
    spacing: 0.42em,
  )
  show strong: set text(font: semibold, weight: "regular")
  show "'": sym.quote.r.single

  header(data.person)
  for (k, entries) in shown-sections(data) {
    section(t(k), render-section(k, entries, data))
  }
}
