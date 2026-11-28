#import "select.typ": check, select

/// The data as one variant shows it, after checking its cross-references.
#let prepare(data, variant: "full") = {
  let errors = check(data)
  if errors.len() > 0 { panic(errors.join("\n")) }
  select(data, variant)
}

/// Document metadata and the variant's page limit, for any template:
/// `#show: frame.with(data)`.
#let frame(data, body) = {
  set document(
    title: data.title,
    author: data.person.name,
    keywords: data.person.headline,
    date: none,
  )
  body
  if data.variant.pages != none {
    context {
      let pages = counter(page).final().first()
      assert(
        pages <= data.variant.pages,
        message: "variant `"
          + data.variant.name
          + "` takes "
          + str(pages)
          + " pages, more than its limit of "
          + str(data.variant.pages),
      )
    }
  }
}
