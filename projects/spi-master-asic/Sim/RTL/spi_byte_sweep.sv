`timescale 1ns/1ps
`default_nettype none

// Supplemental RTL regression. Each sweep drives a separate instance.
// Check each half-cycle against a clock schedule independent of DUT outputs.
module byte_sweep #(parameter integer DIV = 4, FULL = 0) (
    input wire clk, output reg finished
);
    reg reset_n = 0, start = 0, miso = 0;
    reg [7:0] tx_data = 0;
    wire sclk, mosi, cs_n, busy, done;
    wire [7:0] rx_data;
    integer tx, rx, count = 0;

    spi_master #(.CLK_DIV(DIV)) dut (.*);

    task automatic transfer(input [7:0] out_byte, in_byte);
        integer bit_index, cycle;
        begin
            @(negedge clk);
            start = 1;
            tx_data = out_byte;
            miso = in_byte[7];
            @(posedge clk);
            #1;
            start = 0;
            if ({cs_n, busy, done, sclk, mosi} !== {4'b0100, out_byte[7]})
                $fatal(1, "DIV=%0d failed to start TX=%h", DIV, out_byte);
            for (bit_index = 7; bit_index >= 0; bit_index = bit_index - 1) begin
                miso = in_byte[bit_index];
                for (cycle = 1; cycle <= 2*DIV; cycle = cycle + 1) begin
                    @(posedge clk);
                    #1;
                    if (sclk !== (cycle >= DIV && cycle < 2*DIV))
                        $fatal(1, "DIV=%0d bad SCLK at bit %0d cycle %0d", DIV, bit_index, cycle);
                    if (cycle < 2*DIV && mosi !== out_byte[bit_index])
                        $fatal(1, "DIV=%0d TX=%h MOSI mismatch at bit %0d", DIV, out_byte, bit_index);
                    if (cycle == 2*DIV && bit_index > 0 && mosi !== out_byte[bit_index-1])
                        $fatal(1, "DIV=%0d MOSI failed to advance", DIV);
                    if (cycle == 2*DIV && bit_index == 0) begin
                        if ({cs_n, busy, done, rx_data} !== {3'b101, in_byte})
                            $fatal(1, "DIV=%0d RX expected %h got %h or bad handshake", DIV, in_byte, rx_data);
                    end else if ({cs_n, busy, done} !== 3'b010)
                        $fatal(1, "DIV=%0d early completion", DIV);
                end
            end
            @(posedge clk);
            #1;
            if ({cs_n, busy, done, sclk, rx_data} !== {4'b1000, in_byte})
                $fatal(1, "DIV=%0d incorrect idle state or done pulse", DIV);
            count = count + 1;
        end
    endtask

    initial begin
        finished = 0;
        repeat (2) @(negedge clk);
        reset_n = 1;
        for (tx = 0; tx < 256; tx = tx + 1)
            if (FULL)
                for (rx = 0; rx < 256; rx = rx + 1)
                    transfer(tx, rx);
            else
                transfer(tx, ~tx);
        if (count != (FULL ? 65536 : 256))
            $fatal(1, "Unexpected transfer count");
        $display("DIV=%0d: %0d transfers passed", DIV, count);
        finished = 1;
    end
endmodule

module spi_byte_sweep;
    reg clk = 0;
    wire [2:0] complete;
    always #5 clk = ~clk;
    byte_sweep #(.DIV(4), .FULL(1)) nominal(clk, complete[0]);
    byte_sweep #(.DIV(1)) minimum(clk, complete[1]);
    byte_sweep #(.DIV(3)) odd(clk, complete[2]);
    initial begin
        wait (&complete);
        $display("PASS: 65536 byte pairs at DIV=4 and 256 complementary pairs each at DIV=1 and DIV=3.");
        $finish;
    end
endmodule

`default_nettype wire
