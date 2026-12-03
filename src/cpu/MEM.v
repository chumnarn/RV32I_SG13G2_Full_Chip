// SPDX-License-Identifier: Apache-2.0
// Lab adaptation of the multicycle data-memory interface.
module MEM (
    input wire clk, rst, mem_read, mem_write,
    input wire [31:0] alu_result, rs2_data,
    input wire load_signed,
    input wire [1:0] load_size, store_size,
    output reg [31:0] mem_data,
    output reg [7:0] mailbox,
    output reg mailbox_valid
);
    reg [31:0] ram [0:31];
    reg [31:0] addr_q, store_q;
    reg read_q, write_q, signed_q;
    reg [1:0] load_size_q, store_size_q;

    always @(posedge clk) begin
        addr_q <= alu_result;
        store_q <= rs2_data;
        read_q <= mem_read && !rst;
        write_q <= mem_write && !rst;
        signed_q <= load_signed;
        load_size_q <= load_size;
        store_size_q <= store_size;
    end

    wire [4:0] index = addr_q[6:2];
    wire [1:0] lane = addr_q[1:0];
    wire in_ram = addr_q[31:7] == 25'h0200000;
    wire [31:0] word_data = ram[index];
    wire [7:0] byte_data = word_data[8*lane +: 8];
    wire [15:0] half_data = word_data[16*lane[1] +: 16];

    always @(negedge clk) begin
        if (rst) begin
            mem_data <= 0;
            mailbox <= 0;
            mailbox_valid <= 0;
        end else begin
            if (write_q && in_ram) begin
                case (store_size_q)
                    0: ram[index][8*lane +: 8] <= store_q[7:0];
                    1: if (!lane[0]) ram[index][16*lane[1] +: 16] <= store_q[15:0];
                    2: if (lane == 0) ram[index] <= store_q;
                    default: ;
                endcase
            end
            if (write_q && addr_q == 32'h20000000) begin
                mailbox <= store_q[7:0];
                mailbox_valid <= 1;
            end
            if (read_q) begin
                mem_data <= 0;
                if (in_ram) begin
                    case (load_size_q)
                        0: mem_data <= {{24{signed_q && byte_data[7]}}, byte_data};
                        1: if (!lane[0]) mem_data <= {{16{signed_q && half_data[15]}}, half_data};
                        2: if (lane == 0) mem_data <= word_data;
                        default: ;
                    endcase
                end
            end
        end
    end
endmodule
