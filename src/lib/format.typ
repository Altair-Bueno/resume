#import "@preview/datify:1.3.0": custom-date-format
#import "@preview/linguify:0.5.0": linguify

#let database = toml("lang.toml")

/// A label translated to the document's language.
#let t(key) = linguify(key, from: database)

/// "2024-10" as "Oct 2024", in the document's language.
#let month(value, lang, pattern: "MMM yyyy") = {
  let (year, month) = value.split("-").map(int)
  custom-date-format(
    datetime(year: year, month: month, day: 1),
    pattern: pattern,
    lang: lang,
  )
}

/// "Oct 2024 – Present", or with any other separator.
#let period(entry, lang, separator: [ – ], pattern: "MMM yyyy") = {
  month(entry.start, lang, pattern: pattern)
  separator
  if "end" in entry {
    month(entry.end, lang, pattern: pattern)
  } else {
    t("present")
  }
}

/// A URL as printed: no scheme, no trailing slash.
#let display-url(url) = (
  url
    .replace(regex("^https?://(www\.)?"), "")
    .trim(
      "/",
      at: end,
    )
)

/// "City, Region, Country", without repeated parts.
#let locality(address) = (
  (address.city, address.region, address.country).dedup().join(", ")
)

/// Icon files in /src/assets/icons for each contact kind, and for the
/// profile networks that have one. Other networks get `link`.
#let icons = (
  location: "map-pin",
  nationality: "flag",
  website: "world",
  email: "mail",
  phone: "phone",
  github: "brand-github",
  linkedin: "brand-linkedin",
  orcid: "id",
)

/// Every way to reach the person, in print order, as dictionaries with a
/// `kind` (location, nationality, website, profile, email or phone), a
/// `label` naming it, its `value`, an optional `url` and the name of its
/// `icon`.
#let contacts(person) = {
  let item(kind, value, url: none, label: none) = (
    kind: kind,
    label: if label == none { t(kind) } else { label },
    value: value,
    url: url,
    icon: icons.at(
      if kind == "profile" { lower(label) } else { kind },
      default: "link",
    ),
  )
  let items = (item("location", locality(person.address)),)
  if "nationality" in person {
    items.push(item("nationality", person.nationality))
  }
  if "website" in person {
    items.push(item(
      "website",
      display-url(person.website),
      url: person.website,
    ))
  }
  for profile in person.at("profiles", default: ()) {
    items.push(item(
      "profile",
      display-url(profile.url),
      url: profile.url,
      label: profile.network,
    ))
  }
  items.push(item("email", person.email, url: "mailto:" + person.email))
  items.push(item(
    "phone",
    person.phone,
    url: "tel:" + person.phone.replace(" ", ""),
  ))
  items
}

/// Spoken languages as "English (Native speaker), Spanish (C2)".
#let spoken(data) = {
  let languages = data.at("languages", default: ())
  if languages.len() == 0 { return none }
  languages.map(language => [#language.name (#language.level)]).join(", ")
}

/// Whether languages are shown as the last row of the skills, which happens
/// when the variant shows both sections and there are skills to join.
#let languages-in-skills(data) = (
  "skills" in data.order
    and "languages" in data.order
    and data.at("skills", default: ()).len() > 0
)

/// Publications as a bibliography in the given citation style.
#let publications(entries, style: "apa") = {
  let to-hayagriva(p) = (
    type: p.type,
    title: p.title,
    author: p.authors,
    date: p.year,
    parent: (
      type: "periodical",
      title: p.journal,
      ..if "volume" in p { (volume: p.volume) },
      ..if "issue" in p { (issue: p.issue) },
    ),
    ..if "pages" in p { (page-range: p.pages) },
    ..if "doi" in p { (serial-number: (doi: p.doi)) },
  )
  bibliography(
    bytes(yaml.encode(entries.map(p => (p.id, to-hayagriva(p))).to-dict())),
    title: none,
    full: true,
    style: style,
  )
}

/// The sections to print, in order, as `(key, entries)` pairs. Leaves out
/// empty sections and languages already shown as a row of the skills.
#let shown-sections(data) = (
  data
    .order
    .map(key => (key, data.at(key, default: ())))
    .filter(((key, entries)) => (
      entries.len() > 0
        and not (key == "languages" and languages-in-skills(data))
    ))
)

/// A contact's value, linked when it has a URL.
#let linked(contact) = if contact.url == none {
  contact.value
} else {
  link(contact.url, contact.value)
}

/// A contact's icon as an SVG image, drawn in `fill` and described by the
/// contact's label for screen readers.
#let icon(contact, fill: black, ..args) = context {
  // `alt` takes a string, so read the label from the language table rather
  // than through `t`, which returns content.
  let labels = database.lang.at(text.lang, default: database.lang.en)
  image(
    bytes(
      read("/src/assets/icons/" + contact.icon + ".svg").replace(
        "currentColor",
        fill.to-hex(),
      ),
    ),
    format: "svg",
    alt: if contact.kind == "profile" {
      contact.label
    } else {
      labels.at(contact.kind)
    },
    ..args,
  )
}


/// A contact's icon for use inside a line of text: one em tall, but laid out
/// in a cap-height box so it does not open up the line spacing.
#let inline-icon(contact, fill: black) = box(height: 0.7em, move(
  dy: -0.12em,
  icon(contact, fill: fill, height: 1em),
))

/// The contacts in a grid that spans the line, filled row by row. Columns
/// are as wide as their widest contact, and a value that wraps stays beside
/// its icon.
#let contact-grid(person, columns: 3, fill: black, gap: 0.3em, ..args) = grid(
  columns: (auto,) * columns,
  column-gutter: 1fr,
  row-gutter: 0.55em,
  ..args,
  ..contacts(person).map(c => grid(
    columns: 2,
    column-gutter: gap,
    inline-icon(c, fill: fill), linked(c),
  )),
)
