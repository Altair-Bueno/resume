// Datasheet: styled after a semiconductor component datasheet, in IBM Plex
// Sans. A slate title band with name and headline, a shaded contact band,
// numbered sections with solid badges, boxed tables for skills, education,
// certifications and contributions, grey title bars over each position, a
// running footer and IEEE references.
// Use for: defence, automotive and manufacturing employers; the recommended
// default for embedded roles. Extracts cleanly for job portals.

#import "/src/lib/format.typ": *

#let slate = rgb("#24384c")
#let rule = rgb("#9aa5b1")
#let cell = rgb("#e6eaee")
#let muted = rgb("#4d5966")
#let semibold = "IBM Plex Sans SmBld"

#let header(person) = {
  block(
    width: 100%,
    fill: slate,
    inset: (x: 10pt, top: 8pt, bottom: 7pt),
    below: 0pt,
    {
      set text(fill: white)
      grid(
        columns: (1fr, auto),
        align: (left + bottom, right + bottom),
        text(font: semibold, size: 18pt, person.name),
        text(weight: "light", size: 11pt, person.headline),
      )
    },
  )
  block(
    width: 100%,
    fill: cell,
    stroke: (x: 0.5pt + rule, bottom: 0.5pt + rule),
    inset: (x: 10pt, y: 4pt),
    contact-grid(person, columns: 2, fill: slate),
  )
  block(above: 0.8em, par(justify: true, person.summary))
}

/// The section number in a solid badge, as datasheets number their
/// sections, over a full-width rule.
#let section(number, title, body) = {
  block(above: 1.1em, below: 0.6em, sticky: true, {
    box(
      fill: slate,
      inset: (x: 0.45em),
      outset: (y: 0.3em),
      text(font: semibold, size: 11.5pt, fill: white, number),
    )
    h(0.6em)
    text(font: semibold, size: 11.5pt, fill: slate, title)
    v(0.4em, weak: true)
    line(length: 100%, stroke: 1pt + slate)
  })
  body
}

/// A grey title bar with the dates flush right, as a datasheet heads a
/// register or a pin description.
#let bar(title, right) = block(
  width: 100%,
  fill: cell,
  inset: (x: 5pt, y: 2.5pt),
  below: 0.4em,
  sticky: true,
  grid(
    columns: (1fr, auto),
    column-gutter: 1em,
    strong(title), right,
  ),
)

/// A ruled table, kept on one page; `labelled` shades the first column as
/// row labels.
#let boxed(columns, labelled: false, ..cells) = block(
  breakable: false,
  table(
    columns: columns,
    stroke: 0.5pt + rule,
    inset: (x: 5pt, y: 2.5pt),
    fill: (x, _) => if labelled and x == 0 { cell },
    ..cells,
  ),
)

#let render-section(key, entries, data) = {
  let lang = data.locale
  if key == "skills" {
    let rows = entries.map(group => (
      strong(group.name),
      group.items.join(
        ", ",
      ),
    ))
    if languages-in-skills(data) {
      rows.push((strong(t("languages")), spoken(data)))
    }
    boxed((3.3cm, 1fr), labelled: true, ..rows.flatten())
  } else if key == "languages" {
    boxed(
      (3.3cm, 1fr),
      labelled: true,
      ..entries.map(l => (strong(l.name), l.level)).flatten(),
    )
  } else if key == "experience" {
    for position in entries {
      block(above: 0.8em, breakable: true, {
        bar(position.title, period(position, lang))
        block(below: 0.4em, sticky: true, text(
          fill: slate,
          (
            link(position.organization.url, position.organization.name),
            position.at("location", default: none),
          )
            .filter(x => x != none)
            .join(", "),
        ))
        list(..position.at("highlights", default: ()))
      })
    }
  } else if key == "education" {
    boxed(
      (1fr, auto),
      ..entries
        .map(degree => (
          [#strong[#degree.degree #t("degree-of") #degree.field] \
            #link(degree.institution.url, degree.institution.name)#if (
              "grade" in degree
            ) [, #degree.grade]],
          period(degree, lang),
        ))
        .flatten(),
    )
  } else if key == "certifications" {
    boxed(
      (1fr, auto, auto),
      ..entries
        .map(c => (
          link(c.url, strong(c.name)),
          c.issuer,
          month(c.date, lang),
        ))
        .flatten(),
    )
  } else if key == "projects" {
    for project in entries {
      block(above: 0.8em, breakable: false, {
        bar(
          [#link(project.url, project.name)#h(0.8em)#text(
              font: "IBM Plex Sans",
              fill: slate,
              project.keywords.join(", "),
            )],
          link(project.url, display-url(project.url)),
        )
        (
          ((project.summary,) + project.at("highlights", default: ()))
            .map(s => s.trim(".", at: end))
            .join(". ")
            + "."
        )
      })
    }
  } else if key == "contributions" {
    boxed(
      (4.4cm, 1fr),
      labelled: true,
      ..entries
        .map(c => (
          link(c.url, strong(c.name)),
          c.highlights.join(linebreak()),
        ))
        .flatten(),
    )
  } else if key == "publications" {
    publications(entries, style: "ieee")
  }
}

/// A component datasheet: a title band, numbered sections, boxed tables and
/// a running footer, in IBM Plex Sans.
#let render(data) = {
  let footer = {
    set text(size: 8pt, fill: muted)
    line(length: 100%, stroke: 0.5pt + rule)
    v(-0.4em)
    grid(
      columns: (1fr, auto),
      [#data.person.name, #data.person.headline],
      context counter(page).display("1 / 1", both: true),
    )
  }
  set page(
    paper: "a4",
    margin: (x: 1.3cm, top: 1.2cm, bottom: 1.6cm),
    footer: footer,
  )
  set text(font: "IBM Plex Sans", size: 9pt, lang: data.locale)
  set par(leading: 0.5em, spacing: 0.7em)
  set list(
    marker: text(fill: slate, sym.square.filled.tiny),
    indent: 0.2em,
    body-indent: 0.6em,
    spacing: 0.4em,
  )
  show strong: set text(font: semibold, weight: "regular")
  show "'": sym.quote.r.single

  header(data.person)
  for (i, (key, entries)) in shown-sections(data).enumerate() {
    section(str(i + 1), t(key), render-section(key, entries, data))
  }
}
