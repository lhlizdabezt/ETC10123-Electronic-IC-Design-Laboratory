#set document(title: "SPI Mode 0 | Requests during a transfer and reset recovery", author: "ETC10123 laboratory portfolio")
#set page(paper: "a4", margin: (x: 18mm, y: 16mm))
#set text(font: "Libertinus Serif", size: 11.7pt, lang: "en", region: "US", hyphenate: false)
#set par(leading: 0.64em, spacing: 6pt)
#let ink = rgb("#111d2d")
#let teal = rgb("#00615d")
#let section(body) = {
  v(9pt)
  text(13pt, fill: teal, weight: "bold", body)
  v(1pt)
}

#text(10pt, fill: teal, weight: "bold")[ETC10123   /   ELECTRONIC INTEGRATED CIRCUIT DESIGN LABORATORY]
#v(2pt)
#text(22pt, fill: ink, weight: "bold")[SPI requests during a transfer and reset recovery]
#v(2pt)
#text(10pt, fill: teal)[Supplemental RTL simulation #h(1fr) Icarus Verilog 12.0 #h(1fr) December 16, 2026]
#v(9pt)

An 8-bit SPI master accepts a request on a rising system clock edge when #raw("busy") is low. The clock divider $D = 4$ sets the number of system cycles in each half of a serial clock period. At a system clock frequency of 100 MHz, one byte takes 64 system cycles from acceptance to completion.
$ f_"SCLK" = f_"sys" / (2 D) = 12.5 "MHz" quad quad T_"byte" = 8 / f_"SCLK" = 640 "ns" $

#image("../assets/spi-control.svg", width: 100%)
#v(3pt)
#text(10pt)[*Fig. 1.* The testbench records each signal 1 ns after the rising system clock edge. Dots mark the eight rising serial clock edges. The diagram shows sampled logic levels. It does not measure setup or hold time.]

#section[When does the master accept another request?]
The master sends #raw("0xA5") on MOSI and receives #raw("0x3C") on MISO in Fig. 1. Cycle 0 starts the byte. The test injects a second one-cycle request with the opposite transmit bits at each possible cycle from 1 through 64, one trial per cycle. In all 64 trials, the original byte completed on time. The request at cycle 64 also had no effect because #raw("busy") was high just before that edge. The test also checked two idle cycles for a delayed restart.

#section[What happens if reset interrupts the byte?]
The test asserts active-low reset 2 ns after each of the 64 rising edges from cycle 0 through cycle 63, one trial per edge. In each trial, chip select returned high, the serial clock and MOSI went low, and the receive register cleared before the next clock edge. The first rising edge after reset release started a new transfer. All 64 recovery trials sent #raw("0x69") and received #raw("0x0E").

#section[Scope and reproduction]
Both tests use ideal digital inputs at one clock divider. They supplement the eight directed course transactions. Only the directed transactions have recorded post-route results. The
#link("https://github.com/lhlizdabezt/ETC10123-Electronic-IC-Design-Laboratory/blob/v1.0.4/docs/REPRODUCIBILITY.md")[#text(fill: teal)[#underline[reproduction guide]]] lists the commands that regenerate the CSV samples and Fig. 1.
