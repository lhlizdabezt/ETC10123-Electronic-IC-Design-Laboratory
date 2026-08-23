`timescale 1ns/1ps

module spi_master_tb;

    reg        clk;
    reg        reset_n;
    reg        start;
    reg [7:0]  tx_data;
    reg        miso;

    wire       sclk;
    wire       mosi;
    wire       cs_n;
    wire [7:0] rx_data;
    wire       busy;
    wire       done;

    reg [7:0] slave_response;
    reg [7:0] slave_shift;
    reg [7:0] captured_mosi;

    integer captured_count;
    integer pass_count;
    integer fail_count;

    spi_master dut (
        .clk     (clk),
        .reset_n (reset_n),
        .start   (start),
        .tx_data (tx_data),
        .miso    (miso),
        .sclk    (sclk),
        .mosi    (mosi),
        .cs_n    (cs_n),
        .rx_data (rx_data),
        .busy    (busy),
        .done    (done)
    );

    initial begin
        clk = 1'b0;
        forever #5 clk = ~clk;
    end

    initial begin
`ifdef __ICARUS__
        $dumpfile("spi_master.vcd");
        $dumpvars(0, spi_master_tb);
`else
        $vcdplusfile("spi_master.vpd");
        $vcdpluson(0, spi_master_tb);
`endif
    end

    always @(negedge cs_n) begin
        slave_shift    = slave_response;
        miso           = slave_response[7];
        captured_mosi  = 8'h00;
        captured_count = 0;
    end

    always @(posedge sclk) begin
        if (!cs_n) begin
            captured_mosi  = {captured_mosi[6:0], mosi};
            captured_count = captured_count + 1;
        end
    end

    always @(negedge sclk) begin
        if (!cs_n) begin
            miso        <= slave_shift[6];
            slave_shift <= {slave_shift[6:0], 1'b0};
        end
    end

    task run_transaction;
        input [7:0] master_word;
        input [7:0] slave_word;
        reg transaction_ok;
        begin
            while (busy)
                @(negedge clk);

            tx_data        = master_word;
            slave_response = slave_word;

            @(negedge clk);
            start = 1'b1;
            @(negedge clk);
            start = 1'b0;

            @(posedge done);
            #1;

            transaction_ok = 1'b1;

            if (captured_mosi !== master_word)
                transaction_ok = 1'b0;
            if (rx_data !== slave_word)
                transaction_ok = 1'b0;
            if (captured_count != 8)
                transaction_ok = 1'b0;
            if (busy !== 1'b0)
                transaction_ok = 1'b0;
            if (cs_n !== 1'b1)
                transaction_ok = 1'b0;
            if (sclk !== 1'b0)
                transaction_ok = 1'b0;

            $display("--------------------------------------------------");
            $display("Master transmitted : 0x%02h", master_word);
            $display("Slave received      : 0x%02h", captured_mosi);
            $display("Slave transmitted   : 0x%02h", slave_word);
            $display("Master received     : 0x%02h", rx_data);
            $display("Number of bits      : %0d", captured_count);

            if (transaction_ok) begin
                pass_count = pass_count + 1;
                $display("TRANSACTION PASSED");
            end else begin
                fail_count = fail_count + 1;
                $display("TRANSACTION FAILED");
            end

            repeat (2) @(negedge clk);
        end
    endtask

    initial begin
        reset_n         = 1'b0;
        start           = 1'b0;
        tx_data         = 8'h00;
        miso            = 1'b0;
        slave_response  = 8'h00;
        slave_shift     = 8'h00;
        captured_mosi   = 8'h00;
        captured_count  = 0;
        pass_count      = 0;
        fail_count      = 0;

        repeat (4) @(posedge clk);
        @(negedge clk);
        reset_n = 1'b1;
        repeat (2) @(posedge clk);

        if ((sclk !== 1'b0) || (mosi !== 1'b0) ||
            (cs_n !== 1'b1) || (busy !== 1'b0) ||
            (done !== 1'b0) || (rx_data !== 8'h00)) begin
            $display("RESET CHECK FAILED");
            fail_count = fail_count + 1;
        end else begin
            $display("RESET CHECK PASSED");
        end

        run_transaction(8'hA5, 8'h3C);
        run_transaction(8'h5A, 8'hC3);
        run_transaction(8'hFF, 8'h00);
        run_transaction(8'h00, 8'hFF);
        run_transaction(8'h81, 8'h7E);
        run_transaction(8'h18, 8'hE7);
        run_transaction(8'hAA, 8'h55);
        run_transaction(8'h55, 8'hAA);

        $display("==================================================");
        $display("SPI TEST SUMMARY");
        $display("Passed transactions : %0d", pass_count);
        $display("Failed checks       : %0d", fail_count);
        $display("==================================================");

        if ((pass_count == 8) && (fail_count == 0))
            $display("TEST PASSED");
        else
            $display("TEST FAILED");

        #20;
`ifdef __ICARUS__
        $dumpoff;
`else
        $vcdplusoff;
`endif
        $finish;
    end

    initial begin
        #20000;
        $display("SIMULATION TIMEOUT");
        $display("TEST FAILED");
        $finish;
    end

endmodule

// BLOCK_012_TB_FILE_DONE
