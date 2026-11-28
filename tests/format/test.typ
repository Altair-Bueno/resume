#import "/src/lib/format.typ": contact-grid, contacts

#let person = yaml("/tests/fixtures/resume.yml").person

// Contacts map to icons, and unknown networks fall back to a link.
#let icons = contacts(person).map(c => c.icon)
#assert("brand-github" in icons)
#assert.eq(
  contacts(person).find(c => c.label == "Mastodon").icon,
  "link",
)
#for name in icons.dedup() {
  read("/src/assets/icons/" + name + ".svg")
}

// The contact grid has one cell per contact, row by row.
#let cells = contact-grid(person, columns: 2).children
#assert.eq(cells.len(), contacts(person).len())
