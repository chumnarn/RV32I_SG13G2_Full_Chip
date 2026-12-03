// SPDX-License-Identifier: Apache-2.0
module chip_core (
    input wire clk, rst_n,
    input wire [7:0] boot_data,
    input wire boot_write, boot_run,
    output wire [7:0] mailbox,
    output wire mailbox_valid,
    output reg done
);
    localparam [31:0] NOP = 32'h00000013;
    (* async_reg = "true" *) reg [1:0] reset_release;
    always @(posedge clk or negedge rst_n)
        if (!rst_n) reset_release <= 0;
        else reset_release <= {reset_release[0], 1'b1};

    wire reset = !reset_release[1];
    reg [31:0] program_mem [0:63];
    reg [23:0] pending;
    reg [1:0] lane;
    reg [6:0] words;
    reg running;
    wire [31:0] pc;
    wire fetch_en, ebreak_pulse;
    wire core_rst = reset || !running;

    always @(posedge clk) begin
        if (reset) begin
            lane <= 0;
            words <= 0;
            running <= 0;
            done <= 0;
        end else if (!running) begin
            // A run request during a partial word is ignored.
            if (boot_run && !boot_write && lane == 0 && words != 0)
                running <= 1;
            else if (boot_write && !boot_run && words < 64) begin
                if (lane == 3) begin
                    program_mem[words[5:0]] <= {boot_data, pending};
                    words <= words + 1'b1;
                end else begin
                    pending[8*lane +: 8] <= boot_data;
                end
                lane <= lane + 1'b1;
            end
        end else if (ebreak_pulse) begin
            done <= 1;
        end
    end

    reg [31:0] fetch_pc, instruction;
    always @(posedge clk)
        if (core_rst) fetch_pc <= 0;
        else if (fetch_en) fetch_pc <= pc;

    always @(negedge clk)
        if (core_rst) instruction <= NOP;
        else if (fetch_pc[31:8] == 0 && fetch_pc[1:0] == 0 &&
                 {1'b0, fetch_pc[7:2]} < words)
            instruction <= program_mem[fetch_pc[7:2]];
        else instruction <= NOP;

    top cpu (
        .clk(clk), .rst(core_rst), .pc(pc), .instr(),
        .fetch_en(fetch_en), .instr_raw(instruction),
        .ebreak_pulse(ebreak_pulse), .mailbox(mailbox),
        .mailbox_valid(mailbox_valid)
    );
endmodule
