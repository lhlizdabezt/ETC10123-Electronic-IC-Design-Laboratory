`timescale 1ns/1ps

module spi_master #(
    parameter integer CLK_DIV = 4
) (
    input  wire       clk,
    input  wire       reset_n,
    input  wire       start,
    input  wire [7:0] tx_data,
    input  wire       miso,
    output reg        sclk,
    output reg        mosi,
    output reg        cs_n,
    output reg  [7:0] rx_data,
    output reg        busy,
    output reg        done
);

    function integer clog2;
        input integer value;
        integer temp;
        begin
            temp = value - 1;
            for (clog2 = 0; temp > 0; clog2 = clog2 + 1)
                temp = temp >> 1;
        end
    endfunction

    localparam integer DIV_WIDTH = (CLK_DIV <= 1) ? 1 : clog2(CLK_DIV);
    localparam [DIV_WIDTH-1:0] DIV_LAST = CLK_DIV - 1;

    reg [DIV_WIDTH-1:0] div_count;
    reg [2:0]           bit_count;
    reg [7:0]           tx_shift;
    reg [7:0]           rx_shift;

    always @(posedge clk or negedge reset_n) begin
        if (!reset_n) begin
            sclk      <= 1'b0;
            mosi      <= 1'b0;
            cs_n      <= 1'b1;
            rx_data   <= 8'h00;
            busy      <= 1'b0;
            done      <= 1'b0;
            div_count <= {DIV_WIDTH{1'b0}};
            bit_count <= 3'd0;
            tx_shift  <= 8'h00;
            rx_shift  <= 8'h00;
        end else begin
            done <= 1'b0;

            if (start && !busy) begin
                sclk      <= 1'b0;
                mosi      <= tx_data[7];
                cs_n      <= 1'b0;
                busy      <= 1'b1;
                div_count <= {DIV_WIDTH{1'b0}};
                bit_count <= 3'd0;
                tx_shift  <= tx_data;
                rx_shift  <= 8'h00;
            end else if (busy) begin
                if (div_count == DIV_LAST) begin
                    div_count <= {DIV_WIDTH{1'b0}};

                    if (!sclk) begin
                        sclk     <= 1'b1;
                        rx_shift <= {rx_shift[6:0], miso};
                    end else begin
                        sclk <= 1'b0;

                        if (bit_count == 3'd7) begin
                            cs_n    <= 1'b1;
                            busy    <= 1'b0;
                            done    <= 1'b1;
                            mosi    <= 1'b0;
                            rx_data <= rx_shift;
                        end else begin
                            bit_count <= bit_count + 3'd1;
                            tx_shift  <= {tx_shift[6:0], 1'b0};
                            mosi      <= tx_shift[6];
                        end
                    end
                end else begin
                    div_count <= div_count + 1'b1;
                end
            end else begin
                sclk <= 1'b0;
                cs_n <= 1'b1;
                mosi <= 1'b0;
            end
        end
    end

endmodule

// BLOCK_011_RTL_FILE_DONE
