# Non-default routing rule for the clock network.
# Width/spacing values are conservative for the SAED32 teaching kit.

catch {
    create_routing_rule SPI_CLK_NDR \
        -widths  {M3 0.14 M4 0.14 M5 0.14 M6 0.14} \
        -spacings {M3 0.14 M4 0.14 M5 0.14 M6 0.14}
}

catch {
    set_clock_routing_rules \
        -rules SPI_CLK_NDR \
        -min_routing_layer M3 \
        -max_routing_layer M6
}
