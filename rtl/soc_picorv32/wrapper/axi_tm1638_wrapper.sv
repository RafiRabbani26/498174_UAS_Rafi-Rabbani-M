// Wrapper: menghubungkan interface if_axi4_lite ke modul axi_tm1638
module axi_tm1638_wrapper (
        input         clk,
        input         rst_n,
        if_axi4_lite.slave s0,
        output        tm_stb,
        output        tm_clk,
        inout         tm_dio
    );

    axi_tm1638 u_axi_tm1638 (
        .clk(clk),
        .rst_n(rst_n),

        .axi_awaddr (s0.awaddr),
        .axi_awvalid(s0.awvalid),
        .axi_awready(s0.awready),

        .axi_wdata  (s0.wdata),
        .axi_wstrb  (s0.wstrb),
        .axi_wvalid (s0.wvalid),
        .axi_wready (s0.wready),

        .axi_bresp  (s0.bresp),
        .axi_bvalid (s0.bvalid),
        .axi_bready (s0.bready),

        .axi_araddr (s0.araddr),
        .axi_arvalid(s0.arvalid),
        .axi_arready(s0.arready),

        .axi_rdata  (s0.rdata),
        .axi_rresp  (s0.rresp),
        .axi_rvalid (s0.rvalid),
        .axi_rready (s0.rready),

        .tm_stb(tm_stb),
        .tm_clk(tm_clk),
        .tm_dio(tm_dio)
    );

endmodule
