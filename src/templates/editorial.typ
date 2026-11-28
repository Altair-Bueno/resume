// Editorial: a magazine-like layout in Libertinus Serif, black only. A
// large name, the summary as a lead paragraph, a heavy full-width rule
// opening each section, and dates, places and links in a right margin
// column level with each entry's heading.
// Use for: sending directly to people. In job portals the certification
// dates extract after all the certification names.

#import "/src/lib/format.typ": *

#let margin = 4.4cm
#let gap = 0.9cm
#let grey = luma(30%)

/// The main text, with its metadata set small in the right margin column,
/// level with the first row. The `rest`, such as bullets, follows below so
/// that the metadata stays with the heading it describes.
#let row(body, meta: none, rest: none, above: 1.1em) = block(
  above: above,
  breakable: true,
  grid(
    columns: (1fr, margin),
    column-gutter: gap,
    row-gutter: 0.5em,
    body,
    {
      set text(size: 8.5pt, fill: grey, number-type: "old-style")
      set par(leading: 0.5em, spacing: 0.45em, justify: false)
      meta
    },
    ..if rest != none { (rest, []) },
  ),
)

#let lines(..items) = items.pos().filter(x => x != none).join(linebreak())

#let header(person) = {
  block(below: 0.35em, text(size: 36pt, tracking: -0.01em, person.name))
  block(below: 1.4em, text(size: 13pt, style: "italic", person.headline))
  row(
    above: 0pt,
    text(size: 11.5pt, par(leading: 0.58em, person.summary)),
    meta: grid(
      columns: (1.3em, 1fr),
      row-gutter: 0.45em,
      ..contacts(person)
        .map(c => (icon(c, fill: grey, height: 1em), linked(c)))
        .flatten(),
    ),
  )
}

/// A heavy rule across the page, margin included, opens each section, so
/// sections can be counted at a glance without coloured or boxed headings.
#let section(title, body) = {
  block(above: 1.6em, below: 0.35em, sticky: true, {
    line(length: 100%, stroke: 2.5pt)
    v(0.35em)
    text(size: 15pt, title)
  })
  body
}

#let render-section(key, entries, data) = {
  let lang = data.locale
  if key == "skills" {
    let rows = entries.map(group => (group.name, group.items.join(", ")))
    if languages-in-skills(data) { rows.push((t("languages"), spoken(data))) }
    for (name, items) in rows { row(above: 0.7em)[_#name._ #items] }
  } else if key == "languages" {
    row(above: 0.7em, spoken(data))
  } else if key == "experience" {
    for position in entries {
      row(
        [*#position.title* \
          _#link(position.organization.url, position.organization.name)_],
        meta: lines(
          period(position, lang),
          position.at("location", default: none),
        ),
        rest: list(..position.at("highlights", default: ())),
      )
    }
  } else if key == "education" {
    for degree in entries {
      row(
        [*#degree.degree #t("degree-of") #degree.field* \
          _#link(degree.institution.url, degree.institution.name)_],
        meta: lines(period(degree, lang), degree.at("grade", default: none)),
      )
    }
  } else if key == "certifications" {
    for certification in entries {
      row(
        above: 0.7em,
        [#link(certification.url, strong(certification.name)), _#certification.issuer _],
        meta: month(certification.date, lang),
      )
    }
  } else if key == "projects" {
    for project in entries {
      let highlights = project.at("highlights", default: ())
      row(
        [#link(project.url, strong(project.name)). #project.summary \
          _#project.keywords.join(", ")_],
        meta: link(project.url, display-url(project.url)),
        rest: if highlights.len() > 0 { list(..highlights) },
      )
    }
  } else if key == "contributions" {
    for contribution in entries {
      row(
        above: 0.8em,
        [#link(contribution.url, strong(contribution.name)).
          #contribution.highlights.join(" ")],
        meta: link(contribution.url, display-url(contribution.url)),
      )
    }
  } else if key == "publications" {
    row(above: 0.7em, publications(entries))
  }
}

/// Editorial: Libertinus Serif in black only, a large name, the summary as a
/// lede and dates, places and links in a right margin column.
#let render(data) = {
  set page(paper: "a4", margin: (left: 2cm, right: 1.2cm, y: 1.4cm))
  set text(
    font: "Libertinus Serif",
    size: 10pt,
    lang: data.locale,
  )
  set par(leading: 0.58em, spacing: 0.75em)
  set list(marker: [–], indent: 0pt, body-indent: 0.6em, spacing: 0.55em)
  show "'": sym.quote.r.single

  header(data.person)
  for (key, entries) in shown-sections(data) {
    section(t(key), render-section(key, entries, data))
  }
}
