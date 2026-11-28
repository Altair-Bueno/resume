#import "/src/lib/format.typ": *

#let navy = rgb("#1e3a5f")
#let tint = rgb("#e4eaf0")
#let muted = rgb("#4a5563")
#let semibold = "IBM Plex Sans SmBld"

#let edge = 1.2cm
#let side = 4.7cm
#let gap = 1.3cm
#let strip = edge + side + gap / 2

/// Sections printed in the sidebar; everything else goes in the main column.
#let aside = ("skills", "languages")

#let side-section(title, body) = {
  block(above: 1.6em, below: 0.6em, sticky: true, text(
    font: semibold,
    size: 10pt,
    fill: navy,
    title,
  ))
  body
}

#let main-section(title, body) = {
  block(above: 1.5em, below: 0.75em, sticky: true, {
    text(font: semibold, size: 12.5pt, fill: navy, title)
    v(0.3em, weak: true)
    line(length: 100%, stroke: 0.75pt + navy)
  })
  body
}

#let item(head, ..lines) = block(above: 0.75em, breakable: false, {
  strong(head)
  for line in lines.pos().filter(x => x != none) { linebreak() + line }
})

#let entry(title, right, details: (), bullets: ()) = block(
  above: 1em,
  breakable: true,
  {
    block(below: 0.5em, sticky: true, {
      grid(
        columns: (1fr, auto),
        column-gutter: 1em,
        strong(title), text(fill: muted, right),
      )
      let details = details.filter(x => x != none)
      if details.len() > 0 {
        v(0.35em, weak: true)
        text(fill: navy, details.join(", "))
      }
    })
    if bullets.len() > 0 { list(..bullets) }
  },
)

#let side-content(key, entries, data) = {
  if key == "skills" {
    for group in entries { item(group.name, group.items.join(", ")) }
    if languages-in-skills(data) {
      item(t("languages"), ..data.languages.map(l => [#l.name (#l.level)]))
    }
  } else if key == "languages" {
    for l in entries { item(l.name, l.level) }
  }
}

#let main-content(key, entries, data) = {
  let lang = data.locale
  if key == "education" {
    for degree in entries {
      entry(
        [#degree.degree #t("degree-of") #degree.field],
        period(degree, lang),
        details: (
          link(degree.institution.url, degree.institution.name),
          degree.at("grade", default: none),
        ),
      )
    }
  } else if key == "certifications" {
    for c in entries {
      entry(link(c.url, c.name), month(c.date, lang), details: (c.issuer,))
    }
  } else if key == "experience" {
    for position in entries {
      entry(
        position.title,
        period(position, lang),
        details: (
          link(position.organization.url, position.organization.name),
          position.at("location", default: none),
        ),
        bullets: position.at("highlights", default: ()),
      )
    }
  } else if key == "projects" {
    for project in entries {
      entry(
        link(project.url, project.name),
        link(project.url, display-url(project.url)),
        details: (project.keywords.join(", "),),
        bullets: (project.summary,) + project.at("highlights", default: ()),
      )
    }
  } else if key == "contributions" {
    for contribution in entries {
      entry(
        link(contribution.url, contribution.name),
        link(contribution.url, display-url(contribution.url)),
        bullets: contribution.highlights,
      )
    }
  } else if key == "publications" {
    publications(entries)
  } else {
    side-content(key, entries, data)
  }
}

/// A tinted left strip with the name, contacts and reference sections, and
/// the experience in a wide main column. IBM Plex Sans with navy headings.
#let render(data) = {
  set page(
    paper: "a4",
    margin: (left: edge, right: 1.4cm, y: 1.4cm),
    background: place(left + top, rect(
      width: strip,
      height: 100%,
      fill: tint,
    )),
  )
  set text(font: "IBM Plex Sans", size: 9pt, lang: data.locale)
  set par(leading: 0.55em, spacing: 0.75em)
  set list(
    marker: text(fill: navy, sym.bullet),
    indent: 0pt,
    body-indent: 0.55em,
    spacing: 0.5em,
  )
  show strong: set text(font: semibold, weight: "regular")
  show "'": sym.quote.r.single

  let person = data.person
  let sections = shown-sections(data)
  grid(
    columns: (side, 1fr),
    column-gutter: gap,
    {
      set text(size: 8.5pt)
      block(below: 0.5em, text(
        font: semibold,
        size: 19pt,
        fill: navy,
        par(leading: 0.3em, person.name),
      ))
      block(below: 1.2em, text(size: 10.5pt, person.headline))
      for c in contacts(person) {
        item(c.label, if c.url == none { c.value } else {
          link(c.url, c.value)
        })
      }
      for (key, entries) in sections.filter(((k, _)) => k in aside) {
        side-section(t(key), side-content(key, entries, data))
      }
    },
    {
      par(person.summary)
      for (key, entries) in sections.filter(((k, _)) => k not in aside) {
        main-section(t(key), main-content(key, entries, data))
      }
    },
  )
}
