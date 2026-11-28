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

#let note(body) = text(fill: comment)[\/\/ #body]

#let header(person) = {
  block(below: 0.5em, text(font: semibold, size: 19pt, person.name))
  block(below: 1em, note(person.headline))
  // Each label shares a cell with its value, padded to 13 characters, so
  // that extraction keeps them together.
  let width = 13
  grid(
    columns: (1fr, 1fr),
    column-gutter: 2em,
    row-gutter: 0.5em,
    ..contacts(person).map(c => par(hanging-indent: width * 0.6em, {
      box(width: width * 0.6em, text(fill: key, c.label))
      if c.url == none { c.value } else { link(c.url, c.value) }
    })),
  )
  block(above: 1.3em, person.summary)
}

#let section(title, body) = {
  block(above: 1.6em, below: 0.8em, sticky: true, text(
    font: semibold,
    size: 11pt,
  )[#text(fill: keyword)[\#] #title])
  body
}

#let entry(title, right: none, sub: none, bullets: ()) = block(
  above: 1em,
  breakable: true,
  {
    block(below: 0.5em, sticky: true, {
      grid(
        columns: (1fr, auto),
        column-gutter: 1.5em,
        strong(title), right,
      )
      if sub != none {
        v(0.35em, weak: true)
        sub
      }
    })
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
      row-gutter: 0.65em,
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
        link(c.url, c.name),
        right: text(fill: literal, c.date),
        sub: text(fill: key, c.issuer),
      )
    }
  } else if key-name == "projects" {
    for project in entries {
      entry(
        link(project.url, project.name),
        right: link(project.url, text(fill: key, display-url(project.url))),
        sub: note(project.keywords.join(", ")),
        bullets: (project.summary,) + project.at("highlights", default: ()),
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
  set page(paper: "a4", margin: (x: 1.5cm, y: 1.4cm))
  set text(font: "IBM Plex Mono", size: 8.4pt, fill: ink, lang: data.locale)
  set par(leading: 0.62em, spacing: 0.8em)
  set list(
    marker: text(fill: comment, [-]),
    indent: 0pt,
    body-indent: 0.7em,
    spacing: 0.55em,
  )
  show strong: set text(font: semibold, weight: "regular")
  show "'": sym.quote.r.single

  header(data.person)
  for (k, entries) in shown-sections(data) {
    section(t(k), render-section(k, entries, data))
  }
}
