#import "/src/lib/resume.typ": frame, prepare

#let data = yaml(sys.inputs.at("data", default: "/data/resume.yml"))
#let template = sys.inputs.at("template", default: "classic")

#metadata(data.variants.keys()) <variants>

#import "/src/templates/" + template + ".typ": render

#let data = prepare(data, variant: sys.inputs.at("variant", default: "full"))
#show: frame.with(data)
#render(data)
