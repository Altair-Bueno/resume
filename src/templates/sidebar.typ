// Sidebar: a two-column resume in IBM Plex Sans. A light strip on the left
// holds the name, contacts, skills and languages; the main column holds the
// summary, experience (drawn as a timeline), education and the rest. All
// text is black for black and white printing; a blue accent colours only
// the graphics.
// Use for: sending to people and job portals alike; reads the strip first,
// then the main column.

#import "/src/lib/format.typ": *

/// All text is black, on white or on the light strip, so it stays sharp in
/// a black and white print. The accent only colours graphics: icons, rules,
/// heading bars and the experience timeline.
#let palette = (
  ink: black,
  paper: white,
  strip: rgb("#eef1f4"),
  accent: rgb("#0b57a4"),
)
/// Every text colour on every background it is printed on.
#let text-on = (
  (palette.ink, palette.paper),
  (palette.ink, palette.strip),
)
#let accent = palette.accent
#let semibold = "IBM Plex Sans SmBld"

#let edge = 1.2cm
#let side = 4.7cm
#let gap = 1.1cm
#let strip = edge + side + 0.65cm

/// Sections printed in the sidebar; everything else goes in the main column.
#let aside = ("skills", "languages")

#let side-section(title, body) = {
  block(above: 1.6em, below: 0.6em, sticky: true, {
    box(width: 1.6em, height: 2.5pt, fill: accent)
    v(0.35em, weak: true)
    text(font: semibold, size: 10pt, title)
  })
  body
}

#let main-section(title, body) = {
  block(above: 1.15em, below: 0.6em, sticky: true, {
    text(font: semibold, size: 12pt, title)
    v(0.3em, weak: true)
    line(length: 100%, stroke: 1.5pt + accent)
  })
  body
}

/// Experience as a timeline: a rule down the left of each position, with a
/// dot level with its title. The rule is a block stroke, so it follows the
/// entry across a page break.
#let timeline(entries) = for (i, body) in entries.enumerate() {
  let last = i == entries.len() - 1
  block(
    above: 0pt,
    below: 0pt,
    inset: (left: 1em, bottom: if last { 0pt } else { 0.8em }),
    stroke: (left: 1pt + accent),
    breakable: true,
    {
      place(top + left, dx: -1em - 3.5pt, dy: 0.2em, circle(
        radius: 3.5pt,
        fill: accent,
      ))
      body
    },
  )
}

#let item(head, ..lines) = block(above: 0.75em, breakable: false, {
  strong(head)
  for line in lines.pos().filter(x => x != none) { linebreak() + line }
})

#let entry(title, right, details: (), bullets: (), above: 0.8em) = block(
  above: above,
  breakable: true,
  {
    block(below: 0.5em, sticky: true, {
      grid(
        columns: (1fr, auto),
        column-gutter: 1em,
        strong(title), right,
      )
      let details = details.filter(x => x != none)
      if details.len() > 0 {
        v(0.35em, weak: true)
        emph(details.join(", "))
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
    timeline(entries.map(position => entry(
      above: 0pt,
      position.title,
      period(position, lang),
      details: (
        link(position.organization.url, position.organization.name),
        position.at("location", default: none),
      ),
      bullets: position.at("highlights", default: ()),
    )))
  } else if key == "projects" {
    for project in entries {
      block(above: 0.8em, breakable: false, {
        (
          link(project.url, strong(project.name)),
          link(project.url, display-url(project.url)),
          emph(project.keywords.join(", ")),
        ).join(h(0.5em) + sym.dot.c + h(0.5em))
        linebreak()
        ((project.summary,) + project.at("highlights", default: ()))
          .map(s => s.trim(".", at: end))
          .join(". ")
        [.]
      })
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

/// A light left strip with the name, contacts, skills and languages, and the
/// experience as a timeline in a wide main column. IBM Plex Sans in black,
/// with a blue accent on graphics only.
#let render(data) = {
  set page(
    paper: "a4",
    margin: (left: edge, right: 1.2cm, y: 1.2cm),
    background: place(left + top, {
      rect(width: strip, height: 100%, fill: palette.strip)
      place(left + top, dx: strip, rect(
        width: 2pt,
        height: 100%,
        fill: accent,
      ))
    }),
  )
  set text(
    font: "IBM Plex Sans",
    size: 9pt,
    fill: palette.ink,
    lang: data.locale,
  )
  set par(leading: 0.55em, spacing: 0.75em)
  set list(
    marker: text(fill: accent, sym.bullet),
    indent: 0pt,
    body-indent: 0.55em,
    spacing: 0.42em,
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
        par(leading: 0.3em, person.name),
      ))
      block(below: 1.2em, text(size: 10.5pt, person.headline))
      grid(
        columns: (1.45em, 1fr),
        row-gutter: 0.6em,
        ..contacts(person)
          .map(c => (
            icon(c, fill: accent, height: 1.1em),
            linked(c),
          ))
          .flatten(),
      )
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
