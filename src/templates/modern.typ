// Modern: a Swiss-style sans resume in Source Sans 3 with a teal accent.
// Section titles sit in a wide left column, entries in the right column
// with dates after the title and organisation details in the accent colour.
// Use for: general applications that want a slightly more designed look
// than classic.

#import "/src/lib/format.typ": *

#let accent = rgb("#0f6b6b")
#let muted = luma(40%)
#let margin = 3.2cm
#let gap = 1em
#let separator = h(0.45em) + text(fill: accent, [/]) + h(0.45em)

#let header(person) = {
  block(below: 0.35em, text(size: 22pt, weight: "bold", person.name))
  block(below: 0.5em, text(size: 13pt, fill: accent, person.headline))
  block(below: 0.7em, text(
    size: 9pt,
    fill: muted,
    contact-grid(person, fill: accent),
  ))
  line(length: 100%, stroke: 1.5pt + accent)
  block(above: 0.7em, par(person.summary))
}

/// The title in a left margin column, the body to its right.
#let section(title, body) = block(above: 1.2em, breakable: true, grid(
  columns: (margin, 1fr),
  column-gutter: gap,
  text(weight: "bold", fill: accent, title), body,
))

/// Bold title and dates, then a line of details in the
/// accent colour.
#let entry(title, dates: none, details: (), bullets: ()) = block(
  above: 0.75em,
  breakable: true,
  {
    block(below: 0.45em, sticky: true, {
      strong(title)
      if dates != none { separator + text(fill: muted, dates) }
      let details = details.filter(x => x != none)
      if details.len() > 0 {
        v(0.4em, weak: true)
        text(fill: accent, details.join(separator))
      }
    })
    if bullets.len() > 0 { list(..bullets) }
  },
)

#let render-section(key, entries, data) = {
  let lang = data.locale
  let dates(entry) = period(entry, lang)
  if key == "skills" {
    let rows = entries.map(group => (group.name, group.items.join(", ")))
    if languages-in-skills(data) { rows.push((t("languages"), spoken(data))) }
    section(t("skills"), {
      set par(spacing: 0.55em)
      for (name, items) in rows { par[*#name* #h(0.3em) #items] }
    })
  } else if key == "languages" {
    section(t("languages"), par(spoken(data)))
  } else if key == "experience" {
    section(t("experience"), for position in entries {
      entry(
        position.title,
        dates: dates(position),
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
        [#degree.degree #t("degree-of") #degree.field],
        dates: dates(degree),
        details: (
          link(degree.institution.url, degree.institution.name),
          degree.at("grade", default: none),
        ),
      )
    })
  } else if key == "certifications" {
    section(t("certifications"), for certification in entries {
      entry(
        link(certification.url, certification.name),
        dates: text(fill: accent, certification.issuer)
          + separator
          + month(certification.date, lang),
      )
    })
  } else if key == "projects" {
    section(t("projects"), for project in entries {
      entry(
        link(project.url, project.name),
        dates: link(project.url, display-url(project.url))
          + separator
          + text(fill: accent, project.keywords.join(", ")),
      )
      par(
        ((project.summary,) + project.at("highlights", default: ()))
          .map(x => x.trim(".", at: end))
          .join(". ")
          + ".",
      )
    })
  } else if key == "contributions" {
    section(t("contributions"), for contribution in entries {
      entry(
        link(contribution.url, contribution.name),
        dates: link(contribution.url, display-url(contribution.url)),
        bullets: contribution.highlights,
      )
    })
  } else if key == "publications" {
    section(t("publications"), publications(entries))
  }
}

/// Swiss style: Source Sans 3, section titles in a left margin column, a
/// teal accent.
#let render(data) = {
  set page(paper: "a4", margin: (x: 1.5cm, y: 1.4cm))
  set text(font: "Source Sans 3", size: 9.5pt, lang: data.locale)
  set par(leading: 0.52em, spacing: 0.8em)
  set list(marker: text(fill: accent, [–]), indent: 0pt, spacing: 0.5em)
  show "'": sym.quote.r.single

  header(data.person)
  for (key, entries) in shown-sections(data) {
    render-section(key, entries, data)
  }
}
