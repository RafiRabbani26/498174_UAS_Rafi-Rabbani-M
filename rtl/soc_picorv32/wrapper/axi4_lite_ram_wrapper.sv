// Wrapper: menghubungkan interface if_axi4_lite ke modul axi4_lite_ram
module axi4_lite_ram_wrapper (
        input         clk,
        input         rst_n,
        if_axi4_lite.slave s0
    );

    axi4_lite_ram u_axi4_lite_ram (
        .clk(clk),
        .rst_n(rst_n),

        .axi_awvalid(s0.awvalid),
        .axi_awready(s0.awready),
        .axi_awaddr (s0.awaddr),

        .axi_wvalid (s0.wvalid),
        .axi_wready (s0.wready),
        .axi_wdata  (s0.wdata),
        .axi_wstrb  (s0.wstrb),

        .axi_bvalid (s0.bvalid),
        .axi_bready (s0.bready),

        .axi_arvalid(s0.arvalid),
        .axi_arready(s0.arready),
        .axi_araddr (s0.araddr),

        .axi_rvalid (s0.rvalid),
        .axi_rready (s0.rready),
        .axi_rdata  (s0.rdata)
    );

    // RAM tidak punya port respons -> selalu OKAY
    assign s0.bresp = 2'b00;
    assign s0.rresp = 2'b00;

endmodule
