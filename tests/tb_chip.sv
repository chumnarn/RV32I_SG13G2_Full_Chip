`timescale 1ns/1ps
module tb_chip;
    reg clk = 0, rst_n = 0, boot_write = 0, boot_run = 0;
    reg [7:0] boot_data = 0;
    wire [7:0] mailbox;
    wire valid, done;
    wire clk_pin = clk, rst_pin = rst_n;
    wire [7:0] data_pins = boot_data;
    wire write_pin = boot_write, run_pin = boot_run;
    reg [31:0] image [0:16];
    integer i, b;

    always #50 clk = ~clk;
    chip_top dut (
        .clk_PAD(clk_pin), .rst_n_PAD(rst_pin), .boot_data_PAD(data_pins),
        .boot_write_PAD(write_pin), .boot_run_PAD(run_pin),
        .mailbox_PAD(mailbox), .valid_PAD(valid), .done_PAD(done)
    );

    task drive(input [7:0] data, input wr, input run);
        // Drive 1 ns after falling edge, sample on the next rising edge.
        @(negedge clk);
        #1;
        boot_data = data;
        boot_write = wr;
        boot_run = run;
    endtask

    task expect_result(input [7:0] expected);
        begin : wait_for_completion
        repeat (250) begin
            @(negedge clk);
            #2;
            if (done === 1'b1) begin
                if (valid !== 1'b1 || mailbox !== expected)
                    $fatal(1, "done without expected mailbox: valid=%b data=%h expected=%h",
                        valid, mailbox, expected);
                $display("PASS mailbox=%02h valid=%b done=%b", mailbox, valid, done);
                disable wait_for_completion;
            end
        end
        $fatal(1, "timeout waiting for done");
        end
    endtask

    task reset_chip;
        drive(0,0,0);
        rst_n = 0;
        repeat (5) @(posedge clk);
        drive(0,0,0);
        rst_n = 1;
        repeat (5) @(posedge clk);
        @(negedge clk);
        #2;
        if ({valid, done, mailbox} !== 10'b0)
            $fatal(1, "mailbox and status did not reset");
    endtask

    initial begin
        if ($test$plusargs("vcd")) begin
            $dumpfile("build/chip.vcd");
            $dumpvars(1, tb_chip);
        end
        $readmemh("firmware/smoke.hex", image);
        reset_chip();
        drive(image[0][7:0], 1, 0);
        drive(0, 0, 1);  // Attempt to start before the first word is complete.
        drive(0, 0, 0);
        for (i = 0; i < 17; i = i + 1)
            for (b = (i == 0 ? 1 : 0); b < 4; b = b + 1)
                drive(image[i][8*b +: 8], 1, 0);
        drive(0, 0, 1);
        drive(0, 0, 0);
        expect_result(8'ha5);

        // Force the firmware's taken branch by changing the comparison value.
        reset_chip();
        image[5] = 32'h0a400213;
        for (i = 0; i < 17; i = i + 1)
            for (b = 0; b < 4; b = b + 1)
                drive(image[i][8*b +: 8], 1, 0);
        drive(0, 0, 1);
        drive(0, 0, 0);
        expect_result(8'h00);
        $finish;
    end
endmodule
