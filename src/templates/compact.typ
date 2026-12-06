// Compact: the LaTeX engineering resume look popularised by Jake's
// Resume, in New Computer Modern. Centred small caps name, small caps
// headings over full-width rules, dense entries with the dates after the
// title. Black only.
// Use for: North American style software roles and job portals, where a
// dense, familiar layout is expected.

#import "/src/lib/format.typ": *

#let rule = 0.6pt + black

#let header(person) = {
  align(center, {
    block(below: 0.55em, text(size: 22pt, smallcaps(person.name)))
    block(below: 0.55em, text(size: 11pt, person.headline))
    set text(size: 9pt)
    contact-grid(person, gap: 0.25em, align: left)
  })
  block(above: 0.9em, par(justify: true, person.summary))
}

#let section(title, body) = {
  block(above: 0.85em, below: 0.5em, sticky: true, {
    text(size: 12pt, smallcaps(title))
    v(0.15em, weak: true)
    line(length: 100%, stroke: rule)
  })
  body
}

/// The bold title and the dates, then the italic place and location. All
/// flush left: poppler gathers flush right text into a column of its own and
/// prints it after the entries.
#let entry(
  title,
  right: none,
  subtitle: none,
  location: none,
  bullets: (),
  body: none,
) = {
  block(above: 0.6em, below: 0.6em, breakable: true, {
    block(below: 0.4em, sticky: true, {
      title
      if right != none { h(0.45em) + [|] + h(0.45em) + right }
      let below = (subtitle, location).filter(x => x != none)
      if below.len() > 0 { linebreak() + emph(below.join(", ")) }
    })
    if bullets.len() > 0 { list(..bullets) }
    if body != none { par(body) }
  })
}

#let render-section(key, entries, data) = {
  let lang = data.locale
  let dates(entry) = period(entry, lang, separator: [ -- ])
  if key == "skills" {
    let rows = entries.map(group => (group.name, group.items.join(", ")))
    if languages-in-skills(data) { rows.push((t("languages"), spoken(data))) }
    section(t("skills"), {
      set par(spacing: 0.45em, hanging-indent: 1em)
      for (name, items) in rows { par[*#name:* #items] }
    })
  } else if key == "languages" {
    section(t("languages"), par(spoken(data)))
  } else if key == "experience" {
    section(t("experience"), for position in entries {
      entry(
        strong(position.title),
        right: dates(position),
        subtitle: link(
          position.organization.url,
          position.organization.name,
        ),
        location: position.at("location", default: none),
        bullets: position.at("highlights", default: ()),
      )
    })
  } else if key == "education" {
    section(t("education"), for degree in entries {
      entry(
        strong(link(degree.institution.url, degree.institution.name)),
        right: dates(degree),
        subtitle: [#degree.degree #t("degree-of") #degree.field],
        location: degree.at("grade", default: none),
      )
    })
  } else if key == "certifications" {
    section(t("certifications"), for certification in entries {
      entry(
        [#strong(link(certification.url, certification.name)), #emph(certification.issuer)],
        right: month(certification.date, lang),
      )
    })
  } else if key == "projects" {
    section(t("projects"), for project in entries {
      entry(
        [#strong(link(project.url, project.name)) #h(0.3em) #emph(
            project.keywords.join(", "),
          )],
        right: link(project.url, display-url(project.url)),
        body: ((project.summary,) + project.at("highlights", default: ()))
          .map(item => item.trim(".", at: end))
          .join(". ")
          + ".",
      )
    })
  } else if key == "contributions" {
    section(t("contributions"), for contribution in entries {
      entry(
        strong(link(contribution.url, contribution.name)),
        right: link(contribution.url, display-url(contribution.url)),
        bullets: contribution.highlights,
      )
    })
  } else if key == "publications" {
    section(t("publications"), publications(entries))
  }
}

/// A dense single page in the LaTeX tradition: New Computer Modern, small
/// caps headings over full-width rules.
#let render(data) = {
  set page(paper: "a4", margin: (x: 1.4cm, y: 1.2cm))
  set text(font: "New Computer Modern", size: 9.5pt, lang: data.locale)
  set par(leading: 0.48em, spacing: 0.7em)
  set list(indent: 0.6em, spacing: 0.42em, marker: [•])
  show link: set text(fill: black)
  show "'": sym.quote.r.single

  header(data.person)
  for (key, entries) in shown-sections(data) {
    render-section(key, entries, data)
  }
}
