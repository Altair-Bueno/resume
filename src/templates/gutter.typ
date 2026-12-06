// Gutter: a European CV in the moderncv tradition, in Libertinus Serif with
// a burgundy accent. Dates and labels sit in a narrow left gutter, section
// headings carry a coloured bar in that gutter.
// Note: every entry line starts with a date, which the Harvard resume guide
// advises against ("DON'T: Start each line with a date"). Kept as an
// option, not recommended as a default.

#import "/src/lib/format.typ": *

#let accent = rgb("#8c2f39")
#let muted = luma(38%)
#let gutter = 2.9cm
#let gap = 0.8em

/// A row with a muted label in the gutter, flush right, and the body.
#let row(label, body, above: 0.55em) = block(
  above: above,
  below: 0.55em,
  breakable: true,
  grid(
    columns: (gutter, 1fr),
    column-gutter: gap,
    align(right, text(size: 9pt, fill: muted, label)), body,
  ),
)

#let header(person) = {
  block(below: 0.4em, text(size: 22pt, fill: accent, person.name))
  block(below: 0.7em, text(size: 12pt, fill: muted, emph(person.headline)))
  row(
    [],
    text(
      size: 9.5pt,
      contact-grid(person, columns: 2, fill: accent),
    ),
    above: 0.35em,
  )
  row([], par(justify: true, person.summary), above: 0.8em)
}

#let section(title, body) = {
  block(above: 1.1em, below: 0.6em, sticky: true, grid(
    columns: (gutter, 1fr),
    column-gutter: gap,
    align: horizon,
    box(width: 100%, height: 0.35em, fill: accent.lighten(25%)),
    text(size: 13pt, fill: accent, title),
  ))
  body
}

#let entry(dates, title, details: (), bullets: (), body: none) = row(dates, {
  block(below: 0.4em, sticky: true, {
    title
    let details = details.filter(x => x != none)
    if details.len() > 0 { [, ] + emph(details.join(", ")) }
  })
  if bullets.len() > 0 { list(..bullets) }
  body
})

#let render-section(key, entries, data) = {
  let lang = data.locale
  let dates(entry) = period(entry, lang)
  if key == "skills" {
    section(t("skills"), {
      for group in entries { row(group.name, group.items.join(", ")) }
      if languages-in-skills(data) { row(t("languages"), spoken(data)) }
    })
  } else if key == "languages" {
    section(t("languages"), for language in entries {
      row(language.name, language.level)
    })
  } else if key == "experience" {
    section(t("experience"), for position in entries {
      entry(
        dates(position),
        strong(position.title),
        details: (
          link(position.organization.url, position.organization.name),
          position.at("location", default: none),
        ),
        bullets: position.at("highlights", default: ()),
      )
    })
  } else if key == "education" {
    section(t("education"), for degree in entries {
      entry(
        dates(degree),
        strong[#degree.degree #t("degree-of") #degree.field],
        details: (
          link(degree.institution.url, degree.institution.name),
          degree.at("grade", default: none),
        ),
      )
    })
  } else if key == "certifications" {
    section(t("certifications"), for certification in entries {
      entry(
        month(certification.date, lang),
        link(certification.url, strong(certification.name)),
        details: (certification.issuer,),
      )
    })
  } else if key == "projects" {
    section(t("projects"), for project in entries {
      entry(
        [],
        link(project.url, strong(project.name)),
        details: (
          link(project.url, display-url(project.url)),
          project.keywords.join(", "),
        ),
        body: (
          ((project.summary,) + project.at("highlights", default: ()))
            .map(item => item.trim(".", at: end))
            .join(". ")
            + "."
        ),
      )
    })
  } else if key == "contributions" {
    section(t("contributions"), for contribution in entries {
      entry(
        [],
        link(contribution.url, strong(contribution.name)),
        details: (link(contribution.url, display-url(contribution.url)),),
        bullets: contribution.highlights,
      )
    })
  } else if key == "publications" {
    section(t("publications"), row([], publications(entries)))
  }
}

/// A European CV in the moderncv tradition: Libertinus Serif, dates and
/// labels in a left gutter, a burgundy accent.
#let render(data) = {
  set page(paper: "a4", margin: (x: 1.5cm, y: 1.4cm))
  set text(font: "Libertinus Serif", size: 9.5pt, lang: data.locale)
  set par(leading: 0.5em, spacing: 0.75em)
  set list(
    marker: text(fill: accent, sym.bullet),
    indent: 0.1em,
    spacing: 0.45em,
  )
  show "'": sym.quote.r.single

  header(data.person)
  for (key, entries) in shown-sections(data) {
    render-section(key, entries, data)
  }
}
