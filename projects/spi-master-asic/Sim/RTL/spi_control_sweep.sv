`timescale 1ns/1ps
`default_nettype none

// Supplemental regression for sections 4 and 5 of the SPI specification.
// All cycle indices refer to the system clock. Acceptance is cycle 0.
module spi_control_sweep;
    localparam integer DIV = 4;
    localparam integer PERIOD = 2 * DIV;
    localparam integer LAST = 8 * PERIOD;

    reg clk = 0, reset_n = 0, start = 0, miso = 0;
    reg [7:0] tx_data = 0;
    wire sclk, mosi, cs_n, busy, done;
    wire [7:0] rx_data;
    integer slot, trace;
    reg [7:0] previous_rx = 0;

    spi_master #(.CLK_DIV(DIV)) dut (.*);
    always #5 clk = ~clk;

    task automatic check_idle;
        if ({cs_n, sclk, mosi, busy, done, rx_data} !== {5'b10000, previous_rx})
            $fatal(1, "Incorrect idle outputs at time %0t", $time);
    endtask

    // Sample the registered outputs after nonblocking assignments settle.
    task automatic record_sample(input integer cycle);
        $fdisplay(trace, "%0d,%b,%b,%b,%b,%b,%b,%b,%02h",
                  cycle, start, busy, cs_n, sclk, mosi, miso, done, rx_data);
    endtask

    // A negative event index disables the corresponding fault stimulus.
    task automatic transfer(input [7:0] tx, rx,
                            input integer second_start, abort_after);
        integer cycle;
        reg expected_sclk;
        begin : transaction
            if (second_start == 28) record_sample(-1);
            for (cycle = 0; cycle <= LAST; cycle = cycle + 1) begin
                @(negedge clk);
                reset_n = 1;
                start = (cycle == 0 || cycle == second_start);
                tx_data = (cycle == second_start) ? ~tx : tx;
                // Present each bit before its rising SCLK sample.
                miso = (cycle == LAST) ? 0 : rx[7 - cycle / PERIOD];
                @(posedge clk);
                #1;
                if (second_start == 28) record_sample(cycle);
                if (cycle == LAST) begin
                    if ({cs_n, sclk, mosi, busy, done, rx_data} !== {5'b10001, rx})
                        $fatal(1, "Wrong completion at time %0t", $time);
                    previous_rx = rx;
                end else begin
                    expected_sclk = (cycle % PERIOD >= DIV);
                    if ({cs_n, busy, done, sclk, mosi, rx_data} !==
                        {3'b010, expected_sclk, tx[7 - cycle / PERIOD], previous_rx})
                        $fatal(1, "Transfer changed at cycle %0d, time %0t", cycle, $time);
                end

                if (cycle == abort_after) begin
                    // Assert two ns after a rising edge. Test before the next one.
                    #1 reset_n = 0;
                    start = 0;
                    previous_rx = 0;
                    #1 check_idle();
                    @(posedge clk);
                    #1 check_idle();
                    disable transaction;
                end
            end
            @(negedge clk);
            start = 0;
            repeat (2) begin
                @(posedge clk);
                #1 check_idle();
                if (second_start == 28) record_sample(cycle);
                cycle = cycle + 1;
            end
        end
    endtask

    initial begin
        trace = $fopen("build/spi-control.csv", "w");
        if (!trace) $fatal(1, "Create the build directory before running the test.");
        $fdisplay(trace, "cycle,start,busy,cs_n,sclk,mosi,miso,done,rx_data");
        repeat (2) @(posedge clk);
        #1 check_idle();
        // An isolated request at the completion edge also sees busy high.
        for (slot = 1; slot <= LAST; slot = slot + 1)
            transfer(8'hA5, slot % 2 ? 8'hC3 : 8'h3C, slot, -1);
        $fclose(trace);
        $display("PASS: %0d busy requests ignored, including the completion edge.", LAST);

        for (slot = 0; slot < LAST; slot = slot + 1) begin
            transfer(8'h96, 8'hF1, -1, slot);
            // First rising edge following reset release accepts a new byte.
            transfer(8'h69, 8'h0E, -1, -1);
        end
        $display("PASS: %0d asynchronous resets and %0d recovery transfers.", LAST, LAST);
        $finish;
    end

    initial #200000 $fatal(1, "Control regression timed out");
endmodule

`default_nettype wire
