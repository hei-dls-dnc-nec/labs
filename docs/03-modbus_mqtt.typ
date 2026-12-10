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

In this section, you will watch the MQTT traffic between MQTTX and the broker with Wireshark, and learn how the simulation and the broker use some MQTT features. Keep MQTTX connected and subscribed to `<USER_NAME>/#` during the whole section.

The simulation device reaches the broker through its own uplink to the school network, so its traffic never passes through your laptop. Your capture only shows what your laptop exchanges with the broker: the messages that MQTTX publishes, and the messages that the broker forwards to MQTTX because of its subscription.

#task[Observe the Simulation Status][

  You will capture the MQTT messages while the simulation starts and stops, then explain them. Answer the questions in your report and illustrate them with screenshots.

  #subtask[
    Start Wireshark and select your Ethernet interface. The broker uses port #mqtt-broker-port instead of the standard MQTT port `1883`, so Wireshark does not decode it as MQTT by default. Open `Edit` $->$ `Preferences` $->$ `Protocols` $->$ `MQTT` and separated by a comma add #mqtt-broker-port to `MQTT TCP port(s)`. Then use the display filter `mqtt`.
  ]

  #subtask[
    Disconnect the simulation device from its power supply.
    Start a capture, then connect the simulation device to its power supply again and wait until MQTT messages arrive.
  ]

  #subtask[
    Disconnect the simulation device from its power supply again, wait about 20 s, then stop the capture.
  ]

  #subtask[
    In your capture, find the two `Publish Message` packets on the topic\
    `<USER_NAME>/simulation/status`, and answer the following questions:
    + Who published the message `online`, and when?
    + The simulation device was off when the message `offline` arrived. Who published it, and how did it know what to send?
    + Why did the message `offline` arrive some time after you cut the power?
    + What is the retained flag of a message for?
    + Which MQTT concepts are involved?
  ]

  #subtask[
    Verify your claims: in MQTTX, add a subscription to `<USER_NAME>/simulation/status`, then disconnect and reconnect the connection. Explain what you observe.
  ]

][][
  #todo[Reference capture: tshark excerpts and Wireshark screenshot of the two `Publish Message` packets, verified on the rack]

  + *Decode As:* `TCP port 1884 → MQTT`. Without it, Wireshark shows the traffic as plain TCP.

  + No answer expected.

  + On power-up, the simulation connects to the broker and publishes its current state. Under `<USER_NAME>/#`, MQTTX receives `simulation/status` = `online`, `simulation/time`, and the `flow_lpm` and `valve/state` of the springs.

  + The message `offline` arrives about 15 s after the power cut.

  + *Model answer:*
    - `online` is published by the *simulation* itself, every time it connects (or reconnects) to the broker. The capture shows it as a message from the broker to MQTTX, because the broker forwards it to all the subscribers.
    - `offline` is published by the *broker*. When the simulation connects, it registers a *Last Will* (topic `<USER_NAME>/simulation/status`, message `offline`, retained, QoS 1). The broker publishes the Last Will when the client disappears without a regular disconnect, for example after a power cut.
    - The broker only notices the dead client through the *keep-alive*. The simulation connects with a keep-alive of 10 s. The broker considers the client dead after 1.5 × keep-alive without any packet, so about 15 s.
    - A *retained* message is stored by the broker, the last one per topic, and is sent immediately to every new subscriber of the topic. A new subscriber therefore learns the current status at once, without waiting for the next change.
    - Concepts: Last Will and Testament, keep-alive, retained messages. Together they give the status of a client (online/offline) at any time.

    *Check for:* `offline` is attributed to the broker, not to the simulation, and the delay is explained with the keep-alive.

    *Common mistakes:* "the simulation sent `offline` before switching off" (it had no power); confusing the retained flag with QoS.

  + After the reconnect, MQTTX immediately receives `offline` on\
    `<USER_NAME>/simulation/status`, marked as retained, although the simulation is off. The broker kept the last message of the topic and delivered it on subscription: this confirms the retained flag. A regular disconnect of MQTTX does not trigger a Last Will, so this step does not verify the Last Will.
]

#task[Command the Spring Valve][

  You will open and close the spring valve of Bodmen by hand from MQTTX, and follow the messages in MQTTX and in Wireshark. Answer the questions in your report and illustrate them with screenshots.

  #subtask[
    Start a new capture with the display filter `mqtt`.
  ]

  #subtask[
    In MQTTX, publish the message `open` to the topic\
    `<USER_NAME>/spring/bodmen/valve/set`.
    Do not tick *Retain* when you publish a command.

  ]

  #subtask[
    Answer the following questions:
    + Which messages appear in MQTTX after you published?
    + Who sent each of these messages? Confirm it with your capture.
  ]

  #subtask[
    Publish the message `closed` to the same topic, and answer the same questions. Then stop the capture.
  ]

][][
  #todo[Reference capture: tshark excerpts and Wireshark screenshot of the publish and the answers, verified on the rack]

  + No answer expected.

  + No answer expected.

  + *Model answer:* MQTTX shows:
    - its own message `open` on `<USER_NAME>/spring/bodmen/valve/set`. MQTTX sent it to the broker, and the broker sends it back because MQTTX is subscribed to `<USER_NAME>/#`, which also matches this topic.
    - `open` on `<USER_NAME>/spring/bodmen/valve/state`, published by the simulation after it opened the valve.
    - a new value on `<USER_NAME>/spring/bodmen/flow_lpm`, published by the simulation when the spring flow changes.

    In the capture, the first `Publish Message` goes from the laptop to the broker (destination port #mqtt-broker-port). All the others come from the broker (source port #mqtt-broker-port): the broker forwards the messages of the simulation, which never talks to the laptop directly.

    *Check for:* the student distinguishes the command (`valve/set`) from the state reported by the simulation (`valve/state`), and uses the direction of the packets as evidence.

    *Common mistakes:* "MQTTX shows the message because it sent it" (it shows it because the broker forwarded it back); "the simulation sent the messages to the laptop".

  + The same sequence with `closed`: the echo of `valve/set`, then `valve/state` = `closed` and the new `flow_lpm` value.
]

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