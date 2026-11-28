#import "/src/lib/resume.typ": frame, prepare
#import "/src/templates/terminal.typ": render

#let data = prepare(yaml("/tests/fixtures/resume.yml"))
#show: frame.with(data)
#render(data)
