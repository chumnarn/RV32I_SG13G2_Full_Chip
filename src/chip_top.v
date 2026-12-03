// SPDX-License-Identifier: Apache-2.0
// Adapted from the IHP SG13 LibreLane template.
`default_nettype none
module chip_top (
`ifdef USE_POWER_PINS
    inout wire VDD, VSS, IOVDD, IOVSS,
`endif
    inout wire clk_PAD, rst_n_PAD,
    inout wire [7:0] boot_data_PAD,
    inout wire boot_write_PAD, boot_run_PAD,
    inout wire [7:0] mailbox_PAD,
    inout wire valid_PAD, done_PAD
);
    wire clk_core, rst_n_core, boot_write, boot_run, valid, done;
    wire [7:0] boot_data, mailbox;

`ifdef USE_POWER_PINS
`define PG .iovdd(IOVDD), .iovss(IOVSS), .vdd(VDD), .vss(VSS),
`else
`define PG
`endif

    (* keep *) sg13g2_IOPadVdd vdd_pad (
`ifdef USE_POWER_PINS
        .iovdd(IOVDD), .iovss(IOVSS), .vdd(VDD), .vss(VSS)
`endif
    );
    (* keep *) sg13g2_IOPadVss vss_pad (
`ifdef USE_POWER_PINS
        .iovdd(IOVDD), .iovss(IOVSS), .vdd(VDD), .vss(VSS)
`endif
    );
    (* keep *) sg13g2_IOPadIOVdd iovdd_pad (
`ifdef USE_POWER_PINS
        .iovdd(IOVDD), .iovss(IOVSS), .vdd(VDD), .vss(VSS)
`endif
    );
    (* keep *) sg13g2_IOPadIOVss iovss_pad (
`ifdef USE_POWER_PINS
        .iovdd(IOVDD), .iovss(IOVSS), .vdd(VDD), .vss(VSS)
`endif
    );

    sg13g2_IOPadIn clk_pad (`PG .p2c(clk_core), .pad(clk_PAD));
    sg13g2_IOPadIn rst_n_pad (`PG .p2c(rst_n_core), .pad(rst_n_PAD));
    sg13g2_IOPadIn boot_write_pad (`PG .p2c(boot_write), .pad(boot_write_PAD));
    sg13g2_IOPadIn boot_run_pad (`PG .p2c(boot_run), .pad(boot_run_PAD));
    sg13g2_IOPadIn boot_data0_pad (`PG .p2c(boot_data[0]), .pad(boot_data_PAD[0]));
    sg13g2_IOPadIn boot_data1_pad (`PG .p2c(boot_data[1]), .pad(boot_data_PAD[1]));
    sg13g2_IOPadIn boot_data2_pad (`PG .p2c(boot_data[2]), .pad(boot_data_PAD[2]));
    sg13g2_IOPadIn boot_data3_pad (`PG .p2c(boot_data[3]), .pad(boot_data_PAD[3]));
    sg13g2_IOPadIn boot_data4_pad (`PG .p2c(boot_data[4]), .pad(boot_data_PAD[4]));
    sg13g2_IOPadIn boot_data5_pad (`PG .p2c(boot_data[5]), .pad(boot_data_PAD[5]));
    sg13g2_IOPadIn boot_data6_pad (`PG .p2c(boot_data[6]), .pad(boot_data_PAD[6]));
    sg13g2_IOPadIn boot_data7_pad (`PG .p2c(boot_data[7]), .pad(boot_data_PAD[7]));
    sg13g2_IOPadOut30mA mailbox0_pad (`PG .c2p(mailbox[0]), .pad(mailbox_PAD[0]));
    sg13g2_IOPadOut30mA mailbox1_pad (`PG .c2p(mailbox[1]), .pad(mailbox_PAD[1]));
    sg13g2_IOPadOut30mA mailbox2_pad (`PG .c2p(mailbox[2]), .pad(mailbox_PAD[2]));
    sg13g2_IOPadOut30mA mailbox3_pad (`PG .c2p(mailbox[3]), .pad(mailbox_PAD[3]));
    sg13g2_IOPadOut30mA mailbox4_pad (`PG .c2p(mailbox[4]), .pad(mailbox_PAD[4]));
    sg13g2_IOPadOut30mA mailbox5_pad (`PG .c2p(mailbox[5]), .pad(mailbox_PAD[5]));
    sg13g2_IOPadOut30mA mailbox6_pad (`PG .c2p(mailbox[6]), .pad(mailbox_PAD[6]));
    sg13g2_IOPadOut30mA mailbox7_pad (`PG .c2p(mailbox[7]), .pad(mailbox_PAD[7]));
    sg13g2_IOPadOut30mA valid_pad (`PG .c2p(valid), .pad(valid_PAD));
    sg13g2_IOPadOut30mA done_pad (`PG .c2p(done), .pad(done_PAD));

    chip_core i_chip_core (
        .clk(clk_core), .rst_n(rst_n_core),
        .boot_data(boot_data), .boot_write(boot_write), .boot_run(boot_run),
        .mailbox(mailbox), .mailbox_valid(valid), .done(done)
    );
endmodule
`undef PG
`default_nettype wire
