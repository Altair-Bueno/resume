// Classic: a clean single-column resume in Source Sans 3, with a blue
// accent, small caps section headings over a thin rule and flush-left
// entries (title, then a muted line of organisation, place and dates).
// Contacts sit in a three-column grid under the headline.
// Use for: general applications and job portals; the safest choice.
//
// Layout loosely derived from Rezume, a resume template for developers
// Author: Nanu Panchamurthy
// Based off of: https://www.overleaf.com/latex/templates/rezume/kfrvqywfkwjs
// License: MIT

#import "/src/lib/format.typ": *

#let accent = rgb("#1d4f91")
#let muted = luma(35%)
#let separator = h(0.5em) + sym.dot.c + h(0.5em)

#let header(person) = {
  block(below: 1.2em, {
    block(below: 0.8em, text(size: 22pt, weight: "bold", person.name))
    block(below: 0.7em, text(size: 13pt, fill: accent, person.headline))
    set text(size: 9pt, fill: muted)
    contact-grid(person, fill: accent)
  })
  par(person.summary)
}

#let section(title, body) = {
  block(above: 1.15em, below: 0.65em, sticky: true, {
    text(size: 11pt, weight: "bold", fill: accent, smallcaps(title))
    v(0.3em, weak: true)
    line(length: 100%, stroke: 0.5pt + accent.lighten(50%))
  })
  body
}

/// A bold title line, then a muted line of details. Everything is flush
/// left: right-aligned text makes extractors such as poppler detach it from
/// the entry it belongs to.
#let entry(title, details: (), bullets: ()) = block(
  above: 0.75em,
  below: 0.75em,
  breakable: true,
  {
    block(below: 0.45em, sticky: true, {
      title
      let details = details.filter(x => x != none)
      if details.len() > 0 {
        linebreak()
        text(size: 9pt, fill: muted, details.join(separator))
      }
    })
    if bullets.len() > 0 {
      list(..bullets)
    }
  },
)

#let labelled-rows(rows) = grid(
  columns: (auto, 1fr),
  column-gutter: 0.6em,
  row-gutter: 0.55em,
  align: (right, left),
  ..rows.map(((label, value)) => (strong[#label:], value)).flatten(),
)

#let render-section(key, entries, data) = {
  let lang = data.locale

  if key == "skills" {
    let rows = entries.map(group => (group.name, group.items.join(", ")))
    if languages-in-skills(data) and spoken(data) != none {
      rows.push((t("languages"), spoken(data)))
    }
    section(t("skills"), labelled-rows(rows))
  } else if key == "languages" {
    section(t("languages"), par(spoken(data)))
  } else if key == "experience" {
    section(t("experience"), for position in entries {
      entry(
        strong(position.title),
        details: (
          link(position.organization.url, position.organization.name),
          position.at("location", default: none),
          period(position, lang),
        ),
        bullets: position.at("highlights", default: ()),
      )
    })
  } else if key == "education" {
    section(t("education"), for degree in entries {
      entry(
        strong[#degree.degree #t("degree-of") #degree.field],
        details: (
          link(degree.institution.url, degree.institution.name),
          degree.at("grade", default: none),
          period(degree, lang),
        ),
      )
    })
  } else if key == "certifications" {
    section(t("certifications"), for certification in entries {
      entry(
        (
          link(certification.url, strong(certification.name)),
          text(fill: muted, certification.issuer),
          text(fill: muted, month(certification.date, lang)),
        ).join(separator),
      )
    })
  } else if key == "projects" {
    section(t("projects"), for project in entries {
      entry(
        (
          link(project.url, strong(project.name)),
          link(project.url, text(fill: muted, display-url(project.url))),
          text(size: 9pt, fill: muted, project.keywords.join(", ")),
        ).join(separator)
          + linebreak()
          + (
            (project.summary,) + project.at("highlights", default: ())
          )
            .map(s => s.trim(".", at: end))
            .join(". ")
          + ".",
      )
    })
  } else if key == "contributions" {
    section(t("contributions"), for contribution in entries {
      entry(
        (
          link(contribution.url, strong(contribution.name)),
          link(contribution.url, text(
            fill: muted,
            display-url(contribution.url),
          )),
        ).join(separator),
        bullets: contribution.highlights,
      )
    })
  } else if key == "publications" {
    section(t("publications"), publications(entries))
  }
}

/// Source Sans 3, a blue accent, small caps section rules and flush-left
/// entries.
#let render(data) = {
  set page(paper: "a4", margin: (x: 1.5cm, y: 1.3cm))
  set text(font: "Source Sans 3", size: 9.5pt, lang: data.locale)
  set par(leading: 0.5em, spacing: 0.8em)
  set list(
    marker: text(fill: accent, sym.bullet),
    indent: 0.3em,
    spacing: 0.5em,
  )
  show "'": sym.quote.r.single

  header(data.person)
  for (key, entries) in shown-sections(data) {
    render-section(key, entries, data)
  }
}
