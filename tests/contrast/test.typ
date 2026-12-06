#import "/src/templates/sidebar.typ": text-on

// WCAG relative luminance and contrast ratio.
#let luminance(colour) = {
  let (r, g, b, _) = rgb(colour).components(alpha: true).map(c => c / 100%)
  let linear(c) = if c <= 0.03928 {
    c / 12.92
  } else {
    calc.pow((c + 0.055) / 1.055, 2.4)
  }
  0.2126 * linear(r) + 0.7152 * linear(g) + 0.0722 * linear(b)
}
#let contrast(a, b) = {
  let (hi, lo) = (luminance(a), luminance(b)).sorted().rev()
  (hi + 0.05) / (lo + 0.05)
}

// Sidebar text stays legible in a black and white print. WCAG AAA asks for
// 7:1; 12:1 leaves room for the contrast a laser print loses. The navy on
// grey-blue palette this replaced measured about 9.5:1.
#for (ink, paper) in text-on {
  assert(
    contrast(ink, paper) >= 12,
    message: ink.to-hex()
      + " on "
      + paper.to-hex()
      + " has contrast "
      + str(calc.round(contrast(ink, paper), digits: 1)),
  )
}
#assert(contrast(rgb("#1e3a5f"), rgb("#e4eaf0")) < 12)
