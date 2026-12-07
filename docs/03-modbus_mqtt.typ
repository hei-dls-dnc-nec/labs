#import "/res/helpers.typ" : *

#import "/res/img/03-modbus_mqtt/plant-overview-fig.typ": *

#show: template.with(
  authors: authors,
  task_number: 4,
  serie_title: "Modbus & MQTT",
  pictures: none, //image("res/Task2.png", width: 75%),
  abstract: [
    #todo[]
  ]
)

= Introduction

In this laboratory, you will work on the water supply of a small mountain village. The plant is modelled on the water supply of Zeneggen, in the Upper Valais. Water from the springs flows by gravity into a reservoir and from there into three networks: *Habitat* (households and guests), *Irrigation* and *Fountains*. The plant, its sensors and its actuators are simulated from real meteorological data of the years 2021 to 2025, so the spring flows, the turbidity and the consumption follow the seasons, the snowmelt and the rain.

#figure(
  plant-overview-fig,
  caption: [Water supply plant - elements, controllers and protocols]
) <fig:plant-overview>

== The Plant Today

Until now, the plant has had a single spring, *Stafel*. A legacy controller (PLC) runs the whole plant. It:
- opens and closes the inlet valve of the spring and the valves of the three outlets,
- measures the turbidity of the spring water and cuts off the spring when the water gets cloudy, for example after heavy rain,
- detects leaks in the pipe by comparing the flow at the spring with the inflow at the reservoir,
- keeps a fire reserve in the reservoir: when the level drops, it first cuts off _Irrigation_, then _Fountains_. _Habitat_ is never cut off.

All the sensors and actuators of the existing plant are wired to the controller over Modbus/TCP. A SCADA system supervises the plant: it shows the current values and alarms, and the operator uses it to set the operating mode of each spring.

== A New Spring

To meet the growing demand, the municipality is adding a second spring, *Bodmen*. The legacy controller cannot take it over: its source code is lost, and reprogramming a controller that supplies drinking water is too risky. The legacy controller therefore stays as it is, and a *new controller* is added for the Bodmen spring.

The elements of the Bodmen spring are in two places:
- *Local elements*, at the reservoir: the inflow meter, the turbidity sensor and the inlet valve. Like for the *Stafel* spring, they are wired and reached over Modbus/TCP.
- *Remote elements*, at the spring itself: the flow meter and the spring valve. The spring lies high in the mountains, where no cable can be laid. These devices communicate over LoRaWAN, a low-power, long-range radio network. A LoRaWAN gateway receives their radio frames and passes them to a network server, which publishes the values on an MQTT broker and forwards the commands back to the devices. In this lab, everything up to the MQTT broker is simulated: you only deal with the broker.

The SCADA system has already been updated for the new spring. It gets all the Bodmen values over MQTT, and the operator sets the Bodmen operating mode the same way as for Stafel. @fig:plant-overview shows the plant, the controllers and the protocols that connect them.

== Your Task

You will implement the new controller for the Bodmen spring. It must behave like the legacy controller, so that for the operator Bodmen looks and works exactly like Stafel. Your controller reads the local values and commands the inlet valve over Modbus/TCP, reads the spring flow and commands the spring valve over MQTT, and reports to SCADA over MQTT. You first develop and test it in Python on your laptop, then deploy it as a Docker container on the WAGO controller of the IIoT Rack.

= Setup the Lab

You work on the IIoT Rack you already know from the previous labs: its Edge Router provides the rack LAN `192.168.1.0/24` and connects it to the school network (the blue network) on its WAN side. In this lab, you use the following devices:
- *Edge Router*: the rack LAN and the gateway to the school network.
- *WAGO CC100* (#wago-ip): runs the legacy controller and SCADA as Docker containers. Later, it will also run your controller.
- *Simulation device* (#simulation-ip): a Raspberry Pi Compute Module (CM4) that simulates the plant with its sensors and actuators. It is not part of the rack: you connect it to the rack LAN with its `eth0` port. It also has its own uplink to the school network, for its web page and the MQTT broker.
- *Your laptop*, on the rack LAN.

#figure(
  image("../res/img/03-modbus_mqtt/iiot-rack-simulation.svg", width: 80%),
  caption: [IIoT Rack with the simulation device connected]
) <fig:iiot-rack:simulation>

#task[Test the Setup and Simulation][

  You will now connect the simulation device and your laptop to the rack, then test your setup: you will modify some parameters of the simulation and observe the changes in SCADA.
  No deliverables required for this task.

  #subtask[
    Get a simulation device and its power supply.
  ]

  #subtask[
    Connect the `eth0` port of the simulation device to a free LAN port of the Edge Router.
  ]

  #subtask[
    Connect the simulation device to its power supply.
  ]

  #subtask[
    Connect your laptop to the Edge Router LAN with an Ethernet cable and turn off Wi-Fi.
  ]

  #subtask[
    Open the SCADA page in your browser: #scada-url.

    #infobox[
      SCADA shows the Bodmen spring as unreachable and its valves stay closed. This is expected: the Bodmen spring has no controller yet, until you run your own.
    ]
  ]

  #subtask[
    Open the simulation page in another browser tab: #simulation-url, where `<SIM_ID>` is the name printed on the Raspberry Pi of the simulation, for example `pi625d`.

    The simulation page is on the school network, not on the rack LAN. You can reach it from the rack LAN through the EdgeRouter, or directly from the school network.
  ]

  #subtask[
    On the simulation page, modify the *Reservoir volume* and observe the changes in SCADA.
  ]

  #subtask[
    Modify the *Spring Stafel x* factor and observe the changes in SCADA.
  ]

][][
  No deliverable.
]

== MQTTX

MQTTX is a desktop MQTT client: it connects to a broker, subscribes to topics and publishes messages. You will use it throughout the development of your controller, to watch what the simulation and SCADA publish and to send test messages by hand.

The MQTT broker runs on a school server (#mqtt-broker-host). You can reach it from the rack LAN or from the school network.

Download and install the MQTTX desktop application from the official website:\
https://mqttx.app/downloads

#task[Connect to the MQTT broker][

  You will generate your password, connect to the broker and subscribe to your topics.
  No deliverables required for this task.

  #subtask[
    Your user name is `dls` followed by the number of your rack with two digits, for example `dls07` for rack 7. Open the *Password Generator* on #link(mqtt-password-generator-link), enter the shared secret (#mqtt-shared-secret) and your user name, and copy the generated password.
  ]

  #subtask[
    In MQTTX, create a new connection with the following settings and leave all the others at their default values.

    - *Name:* your choice, for example `NEC Lab`
    - *Host:* `mqtt://`#mqtt-broker-host
    - *Port:* #mqtt-broker-port
    - *Username:* your user name, for example `dls07`
    - *Password:* the generated password

    #figure(
      image("../res/img/03-modbus_mqtt/mqttx-connection.png", width: 100%),
      caption: [MQTTX connection setup]
    ) <fig:mqttx:connection>

    #infobox[
      Keep the client ID that MQTTX generates. All the students of a rack use the same user name, and the broker accepts only one connection per client ID: two clients with the same ID keep disconnecting each other.
    ]

    Click *Connect* and check that MQTTX shows the connection as connected.
  ]

  #subtask[
    Add a subscription to the topic `<USER_NAME>/#`, for example `dls07/#`, and check that messages appear.

    #infobox[
      The access rights of the broker only allow you to subscribe and publish to topics under your user name. A subscription to `#` or to another user's topics is refused.
    ]
  ]
][][
  No deliverable.
]

= Working with MQTT

= The Spring Controller




#todo[
Part 2
  + Modbus to read bottom flow of source 2 and quality of source 2
  + Modbus to write the bottom valve of source 2
  + MQTT to read top flow of source 2
  + MQTT to write top valve of source 2
  + Close both valve if quality under treshold
  + Send modbus alarm to general controller if delta between both flow higher than treshold
]