#import "/res/helpers.typ" : *

// One colour per link type, the same colours are used in the legend
#let col-modbus = rgb(0, 112, 192)
#let col-mqtt = hei-magenta
#let col-lora = rgb(230, 130, 0)
#let col-water = rgb(90, 170, 230)

#let modbus-link = 1.2pt + col-modbus
#let mqtt-link = 1.2pt + col-mqtt
#let lora-link = (paint: col-lora, thickness: 1.2pt, dash: "dashed")
#let pipe = 3pt + col-water
#let wire = (paint: hei-gray, thickness: 0.6pt, dash: "dotted")

#let small(body) = text(size: 0.75em, body)
#let label(body) = text(size: 0.7em, body)

// Controllers and SCADA, solid frame
#let system(pos, body, ..args) = node(pos, stroke: 1pt + hei-gray, corner-radius: 4pt, inset: 6pt, body, ..args)
// Sensors and actuators, dashed frame
#let io(pos, body) = node(pos, stroke: (paint: hei-gray, thickness: 0.8pt, dash: "dashed"), corner-radius: 4pt, inset: 5pt, small(body))
// Process elements: springs, reservoir and outlets
#let process(pos, body, ..args) = node(pos, fill: col-water.lighten(80%), stroke: 1pt + col-water, corner-radius: 4pt, inset: 5pt, small(body), ..args)

#let legend-item(stroke, body) = box(baseline: -0.25em, line(length: 1.6em, stroke: stroke)) + h(0.4em) + label(body)

#let plant-overview-fig = {
  diagram(
    spacing: (14pt, 30pt),
    // --- Control level -------------------------------------------------------
    system((3, 0))[*SCADA*],
    system((5, 1))[*Legacy controller* \ #small[Stafel, reservoir, outlets]],
    system((2, 1), stroke: 1.5pt + hei-magenta)[*New controller* \ #small[Bodmen]],
    system((0, 1))[*MQTT broker*],
    node((0, 2), stroke: lora-link, corner-radius: 4pt, inset: 5pt, small[LoRaWAN gateway \ + network server]),

    // SCADA: Modbus/TCP to the legacy controller, MQTT for the Bodmen spring
    edge((3, 0), (5, 0), (5, 1), "<|-|>", stroke: modbus-link, label: label[Modbus/TCP], label-side: left, label-pos: 0.25),
    edge((3, 0), (0, 0), (0, 1), "<|-|>", stroke: mqtt-link, label: label[MQTT], label-side: right, label-pos: 0.25),
    edge((2, 1), (0, 1), "<|-|>", stroke: mqtt-link, label: label[MQTT], label-side: right),
    edge((0, 1), (0, 2), "<|-|>", stroke: mqtt-link, label: label[MQTT], label-side: right),

    // --- Field level: sensors and actuators ---------------------------------
    io((5, 3))[Stafel flow, turbidity \ inlet valve, outlet valves],
    io((2, 3))[Bodmen inflow, turbidity \ inlet valve],
    io((0, 3))[Bodmen spring flow \ spring valve],

    edge((5, 1), (5, 3), "<|-|>", stroke: modbus-link, label: label[Modbus/TCP], label-side: left),
    edge((2, 1), (2, 3), "<|-|>", stroke: modbus-link, label: label[Modbus/TCP], label-side: right),
    edge((0, 2), (0, 3), "<|-|>", stroke: lora-link, label: label[LoRaWAN \ (radio)], label-side: right),

    // --- Process: springs, pipes, reservoir and outlets ---------------------
    process((5, 4))[Spring *Stafel*],
    process((2, 4), inset: 8pt)[*Reservoir*],
    process((0, 4))[Spring *Bodmen* \ #small[(mountains)]],
    process((1, 5))[Habitat],
    process((2, 5))[Irrigation],
    process((3, 5))[Fountains],

    edge((5, 4), (2, 4), "-|>", stroke: pipe, mark-scale: 40%),
    edge((0, 4), (2, 4), "-|>", stroke: pipe, mark-scale: 40%),
    edge((2, 4), (3, 5), "-|>", stroke: pipe, mark-scale: 40%),
    edge((2, 4), (2, 5), "-|>", stroke: pipe, mark-scale: 40%),
    edge((2, 4), (1, 5), "-|>", stroke: pipe, mark-scale: 40%),

    // Sensors and actuators sit on the process element they act on
    edge((5, 3), (5, 4), "-", stroke: wire),
    edge((5, 3), (2, 4), "-", stroke: wire),
    edge((2, 3), (2, 4), "-", stroke: wire),
    edge((0, 3), (0, 4), "-", stroke: wire),

    // The whole field level is simulated
    node(enclose: ((5, 3), (2, 3), (0, 2), (0, 3), (0, 4), (5, 4), (3, 5), (1, 5)), inset: 10pt, layer: -2, snap: false, fill: hei-gray.lighten(90%), stroke: none),
    node((5, 5), small(emph[Simulated plant]), layer: 1),
  )
  v(0.5em)
  align(center, {
    legend-item(modbus-link)[Modbus/TCP (wired)]
    h(1.2em)
    legend-item(mqtt-link)[MQTT]
    h(1.2em)
    legend-item(lora-link)[LoRaWAN (radio)]
    h(1.2em)
    legend-item(pipe)[Water]
  })
}
